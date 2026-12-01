from decimal import Decimal
from django.db import models
from django.conf import settings
from apps.core.models import UUIDModel, TimeStampedModel

class Customer(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=150, db_index=True)
    phone = models.CharField(max_length=50, blank=True, default='', db_index=True)
    email = models.EmailField(blank=True, default='')
    address = models.TextField(blank=True, default='')
    credit_limit = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    current_balance = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['name']
        verbose_name = 'Customer'
        verbose_name_plural = 'Customers'

    def __str__(self):
        return f"{self.name} ({self.phone})" if self.phone else self.name


class CustomerAccountPayment(UUIDModel, TimeStampedModel):
    class Method(models.TextChoices):
        CASH_USD = 'CASH_USD', 'Cash USD'
        CASH_ZWG = 'CASH_ZWG', 'Cash ZWG'
        ECOCASH = 'ECOCASH', 'EcoCash'
        CARD = 'CARD', 'Card'
        BANK_TRANSFER = 'BANK_TRANSFER', 'Bank Transfer'

    customer = models.ForeignKey(Customer, on_delete=models.PROTECT, related_name='account_payments')
    received_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='customer_account_payments',
    )
    cash_session = models.ForeignKey('cash_sessions.CashSession', on_delete=models.SET_NULL, null=True, blank=True, related_name='customer_account_payments')
    amount = models.DecimalField(max_digits=18, decimal_places=4)
    currency = models.CharField(max_length=10, default='USD')
    exchange_rate = models.DecimalField(max_digits=18, decimal_places=6, default=Decimal('1.000000'))
    base_amount = models.DecimalField(max_digits=18, decimal_places=4)
    method = models.CharField(max_length=20, choices=Method.choices)
    reference_code = models.CharField(max_length=100, blank=True, default='')

    class Meta:
        ordering = ['-created_at']
        indexes = [models.Index(fields=['customer', 'created_at'])]



