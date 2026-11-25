from django.contrib import admin
from apps.audit.models import AuditLog

@admin.register(AuditLog)
class AuditLogAdmin(admin.ModelAdmin):
    list_display = ('created_at', 'action', 'entity_type', 'entity_id', 'user', 'ip_address')
    list_filter = ('action', 'entity_type', 'created_at')
    search_fields = ('action', 'entity_type', 'entity_id')
    readonly_fields = ('created_at', 'updated_at', 'action', 'entity_type', 'entity_id', 'user', 'ip_address', 'details')



