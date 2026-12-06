import uuid
from decimal import Decimal
from django.utils import timezone
from rest_framework import serializers, viewsets, permissions, status
from rest_framework.decorators import action
from rest_framework.response import Response
from apps.purchases.models import Purchase, PurchaseItem, PurchaseStatus
from apps.purchases.services import receive_purchase_order
from apps.core.permissions import IsInventoryOperator

class PurchaseItemSerializer(serializers.ModelSerializer):
    product_name = serializers.ReadOnlyField(source='product.name')
    product_sku = serializers.ReadOnlyField(source='product.sku')
    product_unit = serializers.ReadOnlyField(source='product.unit.short_code')

    class Meta:
        model = PurchaseItem
        fields = [
            'id', 'product', 'product_name', 'product_sku', 'product_unit',
            'quantity_ordered', 'quantity_received', 'unit_cost', 'subtotal'
        ]
        read_only_fields = ['id', 'quantity_received', 'subtotal']


class PurchaseSerializer(serializers.ModelSerializer):
    items = PurchaseItemSerializer(many=True, required=False)
    supplier_name = serializers.ReadOnlyField(source='supplier.name')
    destination_location_name = serializers.ReadOnlyField(source='destination_location.name')
    ordered_by_name = serializers.ReadOnlyField(source='ordered_by.username')
    received_by_name = serializers.ReadOnlyField(source='received_by.username')

    class Meta:
        model = Purchase
        fields = [
            'id', 'po_number', 'supplier', 'supplier_name',
            'destination_location', 'destination_location_name', 'status',
            'total_cost', 'ordered_by', 'ordered_by_name',
            'received_by', 'received_by_name', 'received_at', 'notes',
            'items', 'created_at'
        ]
        read_only_fields = ['id', 'po_number', 'status', 'total_cost', 'created_at']

    def create(self, validated_data):
        items_data = self.context['request'].data.get('items', [])
        validated_data.pop('items', None)
        date_str = timezone.now().strftime('%Y%m%d')
        short_id = uuid.uuid4().hex[:6].upper()
        po_number = f"PO-{date_str}-{short_id}"

        total_cost = Decimal('0.0000')
        prepared_items = []
        for item in items_data:
            qty = Decimal(str(item['quantity_ordered']))
            cost = Decimal(str(item['unit_cost']))
            subtotal = (qty * cost).quantize(Decimal('0.0001'))
            total_cost += subtotal
            prepared_items.append({
                'product_id': item.get('product_id', item.get('product')),
                'quantity_ordered': qty,
                'unit_cost': cost,
                'subtotal': subtotal
            })

        purchase = Purchase.objects.create(
            po_number=po_number,
            ordered_by=self.context['request'].user,
            total_cost=total_cost,
            **validated_data
        )

        for p_item in prepared_items:
            PurchaseItem.objects.create(
                purchase=purchase,
                **p_item
            )

        return purchase


class PurchaseViewSet(viewsets.ModelViewSet):
    queryset = Purchase.objects.all().select_related(
        'supplier', 'destination_location', 'ordered_by', 'received_by'
    ).prefetch_related('items__product', 'items__product__unit')
    serializer_class = PurchaseSerializer
    permission_classes = [IsInventoryOperator]
    filterset_fields = ['status', 'supplier', 'destination_location']
    search_fields = ['po_number', 'notes', 'supplier__name']

    @action(detail=True, methods=['post'])
    def receive(self, request, pk=None):
        purchase = self.get_object()
        quantities = request.data.get('received_quantities', {})
        try:
            updated = receive_purchase_order(purchase, request.user, quantities)
            return Response(self.get_serializer(updated).data)
        except Exception as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)



