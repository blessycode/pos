from django.contrib import admin
from apps.transfers.models import StockTransfer, StockTransferItem

class StockTransferItemInline(admin.TabularInline):
    model = StockTransferItem
    extra = 1

@admin.register(StockTransfer)
class StockTransferAdmin(admin.ModelAdmin):
    list_display = ('transfer_number', 'source_location', 'destination_location', 'status', 'requested_by', 'created_at')
    list_filter = ('status', 'source_location', 'destination_location')
    search_fields = ('transfer_number', 'notes')
    inlines = [StockTransferItemInline]



