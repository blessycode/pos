from django.contrib import admin
from apps.cash_sessions.models import CashSession

@admin.register(CashSession)
class CashSessionAdmin(admin.ModelAdmin):
    list_display = ('till_number', 'operator', 'location', 'opening_float', 'closing_cash', 'expected_cash', 'variance', 'status', 'opened_at', 'closed_at')
    list_filter = ('status', 'location', 'till_number')
    search_fields = ('operator__username', 'till_number', 'notes')



