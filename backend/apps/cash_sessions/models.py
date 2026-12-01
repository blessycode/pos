from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class CashSessionStatus(models.TextChoices):
    OPEN = 'OPEN', 'Open'
    CLOSED = 'CLOSED', 'Closed'

class CashSession(UUIDModel, TimeStampedModel):
    location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='cash_sessions'
    )
    operator = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='cash_sessions'
    )
    till_number = models.CharField(max_length=50, default='TILL-01')
    opening_float = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    closing_cash = models.DecimalField(max_digits=18, decimal_places=4, null=True, blank=True)
    expected_cash = models.DecimalField(max_digits=18, decimal_places=4, null=True, blank=True)
    variance = models.DecimalField(max_digits=18, decimal_places=4, null=True, blank=True)
    opened_at = models.DateTimeField(auto_now_add=True)
    closed_at = models.DateTimeField(null=True, blank=True)
    status = models.CharField(
        max_length=20,
        choices=CashSessionStatus.choices,
        default=CashSessionStatus.OPEN
    )
    notes = models.TextField(blank=True, default='')

    class Meta:
        ordering = ['-opened_at']
        verbose_name = 'Cash Session'
        verbose_name_plural = 'Cash Sessions'

    def __str__(self):
        operator = self.operator.username if self.operator else 'Deleted cashier'
        return f"{self.till_number} - {operator} ({self.status}) [{self.location.code}]"



