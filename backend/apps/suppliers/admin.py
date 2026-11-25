from django.contrib import admin
from apps.suppliers.models import Supplier

@admin.register(Supplier)
class SupplierAdmin(admin.ModelAdmin):
    list_display = ('name', 'code', 'contact_person', 'phone', 'email', 'is_active')
    search_fields = ('name', 'code', 'contact_person')



