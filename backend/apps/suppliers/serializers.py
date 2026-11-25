from rest_framework import serializers, viewsets, permissions
from apps.suppliers.models import Supplier
from apps.core.permissions import IsManagerOrAdmin
from apps.audit.models import AuditLog

class SupplierSerializer(serializers.ModelSerializer):
    class Meta:
        model = Supplier
        fields = ['id', 'name', 'code', 'contact_person', 'email', 'phone', 'address', 'balance', 'is_active', 'created_at']
        read_only_fields = ['id', 'created_at']


class SupplierViewSet(viewsets.ModelViewSet):
    queryset = Supplier.objects.all()
    serializer_class = SupplierSerializer
    permission_classes = [IsManagerOrAdmin]
    filterset_fields = ['is_active']
    search_fields = ['name', 'code', 'contact_person', 'phone', 'email']

    def get_permissions(self):
        return [IsManagerOrAdmin()]

    def perform_create(self, serializer):
        supplier = serializer.save()
        AuditLog.objects.create(
            user=self.request.user, action='SUPPLIER_CREATED', entity_type='Supplier', entity_id=str(supplier.pk),
            details={'name': supplier.name, 'code': supplier.code},
        )

    def perform_update(self, serializer):
        supplier = serializer.save()
        AuditLog.objects.create(
            user=self.request.user, action='SUPPLIER_UPDATED', entity_type='Supplier', entity_id=str(supplier.pk),
            details={'name': supplier.name, 'code': supplier.code},
        )

    def perform_destroy(self, instance):
        details = {'name': instance.name, 'code': instance.code}
        supplier_id = str(instance.pk)
        instance.delete()
        AuditLog.objects.create(
            user=self.request.user, action='SUPPLIER_DELETED', entity_type='Supplier', entity_id=supplier_id, details=details,
        )



