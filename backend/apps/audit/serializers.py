from rest_framework import serializers, viewsets, permissions
from apps.audit.models import AuditLog
from apps.core.permissions import IsManagerOrAdmin

class AuditLogSerializer(serializers.ModelSerializer):
    user_name = serializers.ReadOnlyField(source='user.username')

    class Meta:
        model = AuditLog
        fields = ['id', 'user', 'user_name', 'action', 'entity_type', 'entity_id', 'ip_address', 'details', 'created_at']
        read_only_fields = fields


class AuditLogViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = AuditLog.objects.all().select_related('user')
    serializer_class = AuditLogSerializer
    permission_classes = [IsManagerOrAdmin]
    filterset_fields = ['action', 'entity_type', 'user']
    search_fields = ['action', 'entity_type', 'entity_id']



