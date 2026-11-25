from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class MovementType(models.TextChoices):
    PURCHASE_RECEIPT = 'PURCHASE_RECEIPT', 'Purchase Receipt'
    TRANSFER_OUT = 'TRANSFER_OUT', 'Transfer Out'
    TRANSFER_IN = 'TRANSFER_IN', 'Transfer In'
    SALE = 'SALE', 'Sale Deduction'
    SALE_RETURN = 'SALE_RETURN', 'Sale Return'
    PURCHASE_RETURN = 'PURCHASE_RETURN', 'Purchase Return'
    STOCK_ADJUSTMENT = 'STOCK_ADJUSTMENT', 'Stock Adjustment'
    WASTAGE = 'WASTAGE', 'Wastage / Spoilage'

class Inventory(UUIDModel, TimeStampedModel):
    location = models.ForeignKey(
        'locations.Location',
        on_delete=models.CASCADE,
        related_name='inventory_records'
    )
    product = models.ForeignKey(
        'products.Product',
        on_delete=models.CASCADE,
        related_name='inventory_records'
    )
    quantity_on_hand = models.DecimalField(
        max_digits=18,
        decimal_places=4,
        default=Decimal('0.0000')
    )
    allocated_quantity = models.DecimalField(
        max_digits=18,
        decimal_places=4,
        default=Decimal('0.0000')
    )
    reorder_level = models.DecimalField(
        max_digits=18,
        decimal_places=4,
        default=Decimal('5.0000')
    )

    class Meta:
        ordering = ['location', 'product']
        verbose_name = 'Inventory Level'
        verbose_name_plural = 'Inventory Levels'
        constraints = [
            models.UniqueConstraint(
                fields=['location', 'product'],
                name='unique_inventory_location_product'
            )
        ]
        indexes = [
            models.Index(fields=['location', 'product']),
        ]

    def __str__(self):
        return f"{self.product.name} @ {self.location.code}: {self.quantity_on_hand} {self.product.unit.short_code}"

    @property
    def available_quantity(self):
        return max(Decimal('0.0000'), self.quantity_on_hand - self.allocated_quantity)

    @property
    def is_low_stock(self):
        return self.quantity_on_hand <= self.reorder_level


class StockMovement(UUIDModel, TimeStampedModel):
    location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='stock_movements'
    )
    product = models.ForeignKey(
        'products.Product',
        on_delete=models.PROTECT,
        related_name='stock_movements'
    )
    movement_type = models.CharField(
        max_length=30,
        choices=MovementType.choices,
        db_index=True
    )
    quantity = models.DecimalField(
        max_digits=18,
        decimal_places=4,
        help_text="Signed delta: positive for incoming stock, negative for outgoing"
    )
    balance_before = models.DecimalField(max_digits=18, decimal_places=4)
    balance_after = models.DecimalField(max_digits=18, decimal_places=4)
    unit_cost = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    reference = models.CharField(max_length=100, db_index=True)
    performed_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='stock_movements_logged'
    )
    notes = models.TextField(blank=True, default='')

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Stock Movement'
        verbose_name_plural = 'Stock Movements'
        indexes = [
            models.Index(fields=['location', 'product']),
            models.Index(fields=['movement_type']),
            models.Index(fields=['reference']),
            models.Index(fields=['created_at']),
        ]

    def __str__(self):
        return f"[{self.movement_type}] {self.product.name} {self.quantity:+} @ {self.location.code} (Ref: {self.reference})"



