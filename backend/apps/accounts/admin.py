from django.contrib import admin
from django.contrib.auth.admin import UserAdmin
from apps.accounts.models import User

@admin.register(User)
class CustomUserAdmin(UserAdmin):
    list_display = ('username', 'operator_id', 'role', 'default_location', 'email', 'is_staff', 'is_active')
    list_filter = ('role', 'default_location', 'is_staff', 'is_active')
    search_fields = ('username', 'first_name', 'last_name', 'operator_id', 'email')
    fieldsets = UserAdmin.fieldsets + (
        ('POS & Role Configuration', {'fields': ('role', 'operator_id', 'pin', 'default_location', 'phone')}),
    )



