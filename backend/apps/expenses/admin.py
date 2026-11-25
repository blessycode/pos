from django.contrib import admin
from apps.expenses.models import Expense

@admin.register(Expense)
class ExpenseAdmin(admin.ModelAdmin):
    list_display = ('title', 'category', 'amount', 'location', 'recorded_by', 'date')
    list_filter = ('category', 'location', 'date')
    search_fields = ('title', 'receipt_voucher', 'notes')



