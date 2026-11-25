from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class Supplier(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=150, unique=True)
    code = models.CharField(max_length=50, unique=True, db_index=True)
    contact_person = models.CharField(max_length=100, blank=True, default='')
    email = models.EmailField(blank=True, default='')
    phone = models.CharField(max_length=50, blank=True, default='')
    address = models.TextField(blank=True, default='')
    balance = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['name']
        verbose_name = 'Supplier'
        verbose_name_plural = 'Suppliers'

    def __str__(self):
        return self.name



