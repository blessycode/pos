from django.contrib import admin
from apps.sales.models import Sale, SaleItem, Payment

class SaleItemInline(admin.TabularInline):
    model = SaleItem
    extra = 0
    readonly_fields = ('product', 'quantity', 'unit_cost_price', 'unit_sale_price', 'line_total')

class PaymentInline(admin.TabularInline):
    model = Payment
    extra = 0
    readonly_fields = ('method', 'amount', 'currency', 'exchange_rate', 'base_amount', 'reference_code')

@admin.register(Sale)
class SaleAdmin(admin.ModelAdmin):
    list_display = ('receipt_number', 'location', 'cashier', 'total_amount', 'amount_paid', 'status', 'created_at')
    list_filter = ('location', 'status', 'created_at')
    search_fields = ('receipt_number', 'cashier__username', 'notes')
    readonly_fields = ('receipt_number', 'idempotency_key', 'subtotal_amount', 'discount_amount', 'tax_amount', 'total_amount', 'amount_paid', 'change_returned', 'created_at', 'updated_at')
    inlines = [SaleItemInline, PaymentInline]



