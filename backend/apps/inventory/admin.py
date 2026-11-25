from django.contrib import admin
from apps.inventory.models import Inventory, StockMovement

@admin.register(Inventory)
class InventoryAdmin(admin.ModelAdmin):
    list_display = ('product', 'location', 'quantity_on_hand', 'allocated_quantity', 'reorder_level', 'is_low_stock', 'updated_at')
    list_filter = ('location', 'product__category', 'product__department')
    search_fields = ('product__name', 'product__sku', 'location__name')
    readonly_fields = ('updated_at', 'created_at')

@admin.register(StockMovement)
class StockMovementAdmin(admin.ModelAdmin):
    list_display = ('created_at', 'movement_type', 'product', 'location', 'quantity', 'balance_after', 'reference', 'performed_by')
    list_filter = ('movement_type', 'location', 'created_at')
    search_fields = ('product__name', 'product__sku', 'reference', 'notes')
    readonly_fields = ('created_at', 'updated_at', 'location', 'product', 'movement_type', 'quantity', 'balance_before', 'balance_after', 'unit_cost', 'reference', 'performed_by')



