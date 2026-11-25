from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class LocationType(models.TextChoices):
    WAREHOUSE = 'WAREHOUSE', 'Central Warehouse'
    OUTLET = 'OUTLET', 'Retail Outlet'

class DepartmentCode(models.TextChoices):
    CENTRAL_WH = 'CENTRAL_WH', 'Central Warehouse'
    GROCERY_TS_1 = 'GROCERY_TS_1', 'Grocery Tuckshop 1'
    GROCERY_TS_2 = 'GROCERY_TS_2', 'Grocery Tuckshop 2'
    BUTCHERY_MAIN = 'BUTCHERY_MAIN', 'Prime Choice Butchery'

class Location(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=150)
    code = models.CharField(max_length=50, unique=True, db_index=True)
    location_type = models.CharField(
        max_length=20,
        choices=LocationType.choices,
        default=LocationType.OUTLET
    )
    department = models.CharField(
        max_length=50,
        choices=[
            ('WAREHOUSE', 'Warehouse'),
            ('GROCERY', 'Grocery'),
            ('BUTCHERY', 'Butchery'),
        ],
        default='GROCERY'
    )
    address = models.TextField(blank=True, default='')
    phone = models.CharField(max_length=50, blank=True, default='')
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['name']
        verbose_name = 'Location'
        verbose_name_plural = 'Locations'

    def __str__(self):
        return f"{self.name} ({self.code})"



