from django.contrib import admin
from apps.core.models import ExchangeRate


@admin.register(ExchangeRate)
class ExchangeRateAdmin(admin.ModelAdmin):
    list_display = ('usd_to_zwg', 'updated_by', 'created_at')
    readonly_fields = ('id', 'usd_to_zwg', 'updated_by', 'created_at', 'updated_at')

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_view_permission(self, request, obj=None):
        return bool(request.user and request.user.is_superuser)


