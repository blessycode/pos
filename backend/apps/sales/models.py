from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class SaleStatus(models.TextChoices):
    COMPLETED = 'COMPLETED', 'Completed'
    REFUNDED = 'REFUNDED', 'Refunded'
    VOIDED = 'VOIDED', 'Voided'
    CANCELLED = 'CANCELLED', 'Cancelled'

class SaleType(models.TextChoices):
    RETAIL = 'RETAIL', 'Retail'
    WHOLESALE = 'WHOLESALE', 'Wholesale'

class PaymentMethod(models.TextChoices):
    CASH_USD = 'CASH_USD', 'Cash (USD)'
    CASH_ZWG = 'CASH_ZWG', 'Cash (ZiG / ZWG)'
    ECOCASH = 'ECOCASH', 'EcoCash Mobile Money'
    CARD = 'CARD', 'Debit / Credit Card'
    STORE_CREDIT = 'STORE_CREDIT', 'Store Credit'

class Sale(UUIDModel, TimeStampedModel):
    receipt_number = models.CharField(max_length=60, unique=True, db_index=True)
    idempotency_key = models.CharField(max_length=100, unique=True, null=True, blank=True, db_index=True)
    client_created_at = models.DateTimeField(null=True, blank=True)
    location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='sales'
    )
    cashier = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='sales'
    )
    customer = models.ForeignKey(
        'customers.Customer',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='sales'
    )
    customer_name = models.CharField(max_length=200, blank=True, default='', db_index=True)
    cash_session = models.ForeignKey(
        'cash_sessions.CashSession',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='sales'
    )
    subtotal_amount = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    discount_amount = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    tax_amount = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    total_amount = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    amount_paid = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    change_returned = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    status = models.CharField(
        max_length=20,
        choices=SaleStatus.choices,
        default=SaleStatus.COMPLETED,
        db_index=True
    )
    sale_type = models.CharField(max_length=20, choices=SaleType.choices, default=SaleType.RETAIL)
    notes = models.TextField(blank=True, default='')
    void_reason = models.TextField(blank=True, default='')
    voided_at = models.DateTimeField(null=True, blank=True)
    voided_by = models.ForeignKey(
        'accounts.User', on_delete=models.SET_NULL, null=True, blank=True,
        related_name='voided_sales'
    )

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Sale'
        verbose_name_plural = 'Sales'
        indexes = [
            models.Index(fields=['receipt_number']),
            models.Index(fields=['location', 'created_at']),
            models.Index(fields=['cashier', 'created_at']),
        ]

    def __str__(self):
        return f"{self.receipt_number} - ${self.total_amount:.2f} ({self.location.code})"


class SaleItem(UUIDModel, TimeStampedModel):
    sale = models.ForeignKey(Sale, on_delete=models.CASCADE, related_name='items')
    product = models.ForeignKey('products.Product', on_delete=models.PROTECT, related_name='sale_items')
    quantity = models.DecimalField(max_digits=18, decimal_places=4)
    unit_cost_price = models.DecimalField(max_digits=18, decimal_places=4)
    unit_sale_price = models.DecimalField(max_digits=18, decimal_places=4)
    discount_rate = models.DecimalField(max_digits=5, decimal_places=2, default=Decimal('0.00'))
    tax_rate = models.DecimalField(max_digits=5, decimal_places=2, default=Decimal('0.00'))
    line_total = models.DecimalField(max_digits=18, decimal_places=4)

    class Meta:
        ordering = ['created_at']
        verbose_name = 'Sale Item'
        verbose_name_plural = 'Sale Items'

    def __str__(self):
        return f"{self.product.name} x {self.quantity} = ${self.line_total:.2f}"


class Payment(UUIDModel, TimeStampedModel):
    sale = models.ForeignKey(Sale, on_delete=models.CASCADE, related_name='payments')
    method = models.CharField(
        max_length=30,
        choices=PaymentMethod.choices,
        default=PaymentMethod.CASH_USD
    )
    amount = models.DecimalField(max_digits=18, decimal_places=4)
    currency = models.CharField(max_length=10, default='USD')
    exchange_rate = models.DecimalField(max_digits=18, decimal_places=6, default=Decimal('1.000000'))
    base_amount = models.DecimalField(
        max_digits=18,
        decimal_places=4,
        help_text="Normalized amount in base currency (USD)"
    )
    reference_code = models.CharField(max_length=100, blank=True, default='')

    class Meta:
        ordering = ['created_at']
        verbose_name = 'Payment'
        verbose_name_plural = 'Payments'

    def __str__(self):
        return f"{self.method}: {self.amount} {self.currency} (Base: ${self.base_amount:.2f})"



