from decimal import Decimal
from django.db import models
from django.utils import timezone
from apps.core.models import UUIDModel, TimeStampedModel

class ExpenseCategory(models.TextChoices):
    UTILITIES = 'UTILITIES', 'Utilities & Generator Fuel'
    MAINTENANCE = 'MAINTENANCE', 'Equipment & Butchery Maintenance'
    SUPPLIES = 'SUPPLIES', 'Packaging & Consumables'
    TRANSPORT = 'TRANSPORT', 'Logistics & Inter-branch Transport'
    STAFF = 'STAFF', 'Staff Meals & Welfare'
    OTHER = 'OTHER', 'Other Operational Expense'

class Expense(UUIDModel, TimeStampedModel):
    location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='expenses'
    )
    recorded_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='expenses_recorded'
    )
    category = models.CharField(
        max_length=30,
        choices=ExpenseCategory.choices,
        default=ExpenseCategory.OTHER
    )
    title = models.CharField(max_length=200)
    amount = models.DecimalField(max_digits=18, decimal_places=4)
    payment_method = models.CharField(max_length=30, blank=True, default='')
    date = models.DateField(default=timezone.localdate)
    receipt_voucher = models.CharField(max_length=100, blank=True, default='')
    notes = models.TextField(blank=True, default='')

    class Meta:
        ordering = ['-date', '-created_at']
        verbose_name = 'Expense'
        verbose_name_plural = 'Expenses'

    def __str__(self):
        return f"{self.title} - ${self.amount:.2f} ({self.location.code})"



