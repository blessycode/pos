from django.contrib import admin
from apps.locations.models import Location

@admin.register(Location)
class LocationAdmin(admin.ModelAdmin):
    list_display = ('name', 'code', 'location_type', 'department', 'phone', 'is_active')
    list_filter = ('location_type', 'department', 'is_active')
    search_fields = ('name', 'code', 'address')



