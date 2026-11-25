from django.contrib import admin
from apps.purchases.models import Purchase, PurchaseItem

class PurchaseItemInline(admin.TabularInline):
    model = PurchaseItem
    extra = 1

@admin.register(Purchase)
class PurchaseAdmin(admin.ModelAdmin):
    list_display = ('po_number', 'supplier', 'destination_location', 'status', 'total_cost', 'ordered_by', 'created_at')
    list_filter = ('status', 'supplier', 'destination_location')
    search_fields = ('po_number', 'notes')
    inlines = [PurchaseItemInline]



