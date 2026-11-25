from django.contrib import admin
from apps.customers.models import Customer, CustomerAccountPayment

@admin.register(Customer)
class CustomerAdmin(admin.ModelAdmin):
    list_display = ('name', 'phone', 'email', 'credit_limit', 'current_balance', 'is_active')
    search_fields = ('name', 'phone', 'email')


@admin.register(CustomerAccountPayment)
class CustomerAccountPaymentAdmin(admin.ModelAdmin):
    list_display = ('customer', 'amount', 'currency', 'base_amount', 'method', 'received_by', 'created_at')
    list_filter = ('method', 'currency', 'created_at')
    search_fields = ('customer__name', 'reference_code', 'received_by__username')
    readonly_fields = ('id', 'created_at', 'updated_at')



