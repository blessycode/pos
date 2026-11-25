from rest_framework import serializers, viewsets, permissions, filters, status
from rest_framework.response import Response
from django_filters.rest_framework import DjangoFilterBackend
from django.db.models.deletion import ProtectedError
from apps.products.models import Category, UnitOfMeasurement, Product
from apps.core.permissions import IsManagerOrAdmin
from apps.audit.models import AuditLog

class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ['id', 'name', 'code', 'department', 'description', 'is_active']


class UnitOfMeasurementSerializer(serializers.ModelSerializer):
    class Meta:
        model = UnitOfMeasurement
        fields = ['id', 'name', 'short_code', 'allow_decimals']


class ProductSerializer(serializers.ModelSerializer):
    category_name = serializers.ReadOnlyField(source='category.name')
    unit_code = serializers.ReadOnlyField(source='unit.short_code')
    unit_allows_decimals = serializers.ReadOnlyField(source='unit.allow_decimals')

    class Meta:
        model = Product
        fields = [
            'id', 'name', 'sku', 'barcode', 'plu',
            'category', 'category_name', 'unit', 'unit_code',
            'unit_allows_decimals', 'department', 'cost_price',
            'retail_price', 'wholesale_price', 'tax_rate',
            'is_weighed', 'reorder_threshold', 'image_url',
            'pack_count', 'pack_item', 'pack_size', 'pack_size_unit',
            'is_active', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']

    def to_representation(self, instance):
        data = super().to_representation(instance)
        user = self.context['request'].user
        if user.role == 'CASHIER':
            data.pop('cost_price', None)
            data.pop('wholesale_price', None)
        return data


class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.filter(is_active=True)
    serializer_class = CategorySerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter]
    filterset_fields = ['department', 'is_active']
    search_fields = ['name', 'code']

    def get_permissions(self):
        if self.action in ['create', 'update', 'partial_update', 'destroy']:
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]


class UnitOfMeasurementViewSet(viewsets.ModelViewSet):
    queryset = UnitOfMeasurement.objects.all()
    serializer_class = UnitOfMeasurementSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_permissions(self):
        if self.action in ['create', 'update', 'partial_update', 'destroy']:
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]


class ProductViewSet(viewsets.ModelViewSet):
    queryset = Product.objects.all().select_related('category', 'unit')
    serializer_class = ProductSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['department', 'category', 'is_weighed', 'is_active']
    search_fields = ['name', 'sku', 'barcode', 'plu']
    ordering_fields = ['name', 'retail_price', 'created_at']

    def get_permissions(self):
        if self.action in ['create', 'update', 'partial_update', 'destroy']:
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        if user.role == 'CASHIER' and user.default_location:
            queryset = queryset.filter(department__in=[user.default_location.department, 'BOTH'])
        return queryset

    def perform_create(self, serializer):
        product = serializer.save()
        AuditLog.objects.create(
            user=self.request.user,
            action='PRODUCT_CREATED',
            entity_type='Product',
            entity_id=str(product.pk),
            details={'name': product.name, 'sku': product.sku, 'department': product.department},
        )

    def perform_update(self, serializer):
        product = serializer.instance
        previous = {
            'name': product.name,
            'sku': product.sku,
            'retail_price': str(product.retail_price),
            'wholesale_price': str(product.wholesale_price) if product.wholesale_price is not None else None,
            'cost_price': str(product.cost_price),
            'unit': product.unit.short_code,
            'department': product.department,
            'is_active': product.is_active,
        }
        product = serializer.save()
        current = {
            'name': product.name,
            'sku': product.sku,
            'retail_price': str(product.retail_price),
            'wholesale_price': str(product.wholesale_price) if product.wholesale_price is not None else None,
            'cost_price': str(product.cost_price),
            'unit': product.unit.short_code,
            'department': product.department,
            'is_active': product.is_active,
        }
        changes = {key: {'from': previous[key], 'to': value} for key, value in current.items() if previous[key] != value}
        if changes:
            AuditLog.objects.create(
                user=self.request.user,
                action='PRODUCT_UPDATED',
                entity_type='Product',
                entity_id=str(product.pk),
                details={'name': product.name, 'department': product.department, 'changes': changes},
            )

    def destroy(self, request, *args, **kwargs):
        product = self.get_object()
        product_name = product.name
        try:
            product.delete()
            AuditLog.objects.create(
                user=request.user,
                action='PRODUCT_DELETED',
                entity_type='Product',
                entity_id=str(product.pk),
                details={'name': product_name, 'department': product.department},
            )
            return Response(status=status.HTTP_204_NO_CONTENT)
        except ProtectedError:
            # Keep receipt, purchase, and stock movement history intact.
            product.is_active = False
            product.save(update_fields=['is_active', 'updated_at'])
            AuditLog.objects.create(
                user=request.user,
                action='PRODUCT_ARCHIVED',
                entity_type='Product',
                entity_id=str(product.pk),
                details={'name': product_name, 'department': product.department, 'reason': 'Existing transaction history'},
            )
            return Response({
                'detail': f'{product_name} has transaction history, so it was archived and removed from sale.'
            }, status=status.HTTP_200_OK)



