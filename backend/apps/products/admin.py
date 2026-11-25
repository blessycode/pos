from django.contrib import admin
from apps.products.models import Category, UnitOfMeasurement, Product

@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ('name', 'code', 'department', 'is_active')
    list_filter = ('department', 'is_active')
    search_fields = ('name', 'code')

@admin.register(UnitOfMeasurement)
class UnitOfMeasurementAdmin(admin.ModelAdmin):
    list_display = ('name', 'short_code', 'allow_decimals')

@admin.register(Product)
class ProductAdmin(admin.ModelAdmin):
    list_display = ('name', 'sku', 'barcode', 'plu', 'category', 'department', 'retail_price', 'cost_price', 'is_weighed', 'is_active')
    list_filter = ('department', 'category', 'is_weighed', 'is_active')
    search_fields = ('name', 'sku', 'barcode', 'plu')
    ordering = ('name',)



