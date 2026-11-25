from rest_framework import serializers, viewsets, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from django_filters.rest_framework import DjangoFilterBackend
from rest_framework import filters
from apps.inventory.models import Inventory, StockMovement, MovementType
from apps.inventory.services import adjust_stock
from apps.products.models import Product
from apps.locations.models import Location

class InventorySerializer(serializers.ModelSerializer):
    product_name = serializers.ReadOnlyField(source='product.name')
    product_sku = serializers.ReadOnlyField(source='product.sku')
    product_unit = serializers.ReadOnlyField(source='product.unit.short_code')
    product_cost_price = serializers.ReadOnlyField(source='product.cost_price')
    product_retail_price = serializers.ReadOnlyField(source='product.retail_price')
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')
    is_low_stock = serializers.ReadOnlyField()

    class Meta:
        model = Inventory
        fields = [
            'id', 'location', 'location_name', 'location_code',
            'product', 'product_name', 'product_sku', 'product_unit',
            'product_cost_price', 'product_retail_price',
            'quantity_on_hand', 'allocated_quantity', 'available_quantity',
            'reorder_level', 'is_low_stock', 'updated_at'
        ]
        read_only_fields = ['id', 'updated_at']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        if self.context['request'].user.role == 'CASHIER':
            data.pop('product_cost_price', None)
        return data


class StockMovementSerializer(serializers.ModelSerializer):
    product_name = serializers.ReadOnlyField(source='product.name')
    product_sku = serializers.ReadOnlyField(source='product.sku')
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')
    performed_by_name = serializers.ReadOnlyField(source='performed_by.username')

    class Meta:
        model = StockMovement
        fields = [
            'id', 'location', 'location_name', 'location_code',
            'product', 'product_name', 'product_sku', 'movement_type',
            'quantity', 'balance_before', 'balance_after', 'unit_cost',
            'reference', 'performed_by', 'performed_by_name', 'notes', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class InventoryViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = Inventory.objects.all().select_related('location', 'product', 'product__unit')
    serializer_class = InventorySerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['location', 'product', 'location__code']
    search_fields = ['product__name', 'product__sku', 'location__name', 'location__code']
    ordering_fields = ['quantity_on_hand', 'updated_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(location=user.default_location) if user.role == 'CASHIER' and user.default_location else queryset


class StockMovementViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = StockMovement.objects.all().select_related('location', 'product', 'performed_by')
    serializer_class = StockMovementSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['location', 'product', 'movement_type', 'reference']
    search_fields = ['product__name', 'product__sku', 'reference', 'notes']
    ordering_fields = ['created_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        return queryset.filter(location=user.default_location) if user.role == 'CASHIER' and user.default_location else queryset


class StockAdjustmentView(APIView):
    """
    Manual stock reconciliation / adjustment endpoint.
    Restricted to Managers and Administrators.
    """
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        if not request.user.is_admin_or_manager:
            return Response({"detail": "Only managers and administrators can adjust stock."}, status=status.HTTP_403_FORBIDDEN)
        location_id = request.data.get('location_id')
        product_id = request.data.get('product_id')
        delta = request.data.get('quantity_delta')
        reason = request.data.get('reason', 'Manual physical count adjustment')

        if not location_id or not product_id or delta is None:
            return Response(
                {"detail": "location_id, product_id, and quantity_delta are required."},
                status=status.HTTP_400_BAD_REQUEST
            )

        try:
            location = Location.objects.get(id=location_id)
            product = Product.objects.get(id=product_id)
            inv, movement = adjust_stock(
                location=location,
                product=product,
                quantity_delta=delta,
                movement_type=MovementType.STOCK_ADJUSTMENT,
                reference=f"ADJ-{request.user.username.upper()}",
                performed_by=request.user,
                notes=reason
            )
            return Response({
                "detail": "Stock adjusted successfully.",
                "product": product.name,
                "location": location.name,
                "new_balance": str(inv.quantity_on_hand),
                "movement_id": str(movement.id)
            })
        except Exception as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)



