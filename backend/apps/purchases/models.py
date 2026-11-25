from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class PurchaseStatus(models.TextChoices):
    DRAFT = 'DRAFT', 'Draft'
    ORDERED = 'ORDERED', 'Ordered'
    RECEIVED = 'RECEIVED', 'Received at Warehouse'
    CANCELLED = 'CANCELLED', 'Cancelled'

class Purchase(UUIDModel, TimeStampedModel):
    po_number = models.CharField(max_length=50, unique=True, db_index=True)
    supplier = models.ForeignKey(
        'suppliers.Supplier',
        on_delete=models.PROTECT,
        related_name='purchases'
    )
    destination_location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='purchases',
        help_text="Stock arrives at Central Warehouse or specified receiving dock"
    )
    status = models.CharField(
        max_length=20,
        choices=PurchaseStatus.choices,
        default=PurchaseStatus.DRAFT
    )
    total_cost = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    ordered_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='purchases_ordered'
    )
    received_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='purchases_received'
    )
    received_at = models.DateTimeField(null=True, blank=True)
    notes = models.TextField(blank=True, default='')

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Purchase Order'
        verbose_name_plural = 'Purchase Orders'

    def __str__(self):
        return f"{self.po_number} - {self.supplier.name} ({self.status})"


class PurchaseItem(UUIDModel, TimeStampedModel):
    purchase = models.ForeignKey(Purchase, on_delete=models.CASCADE, related_name='items')
    product = models.ForeignKey('products.Product', on_delete=models.PROTECT, related_name='purchase_items')
    quantity_ordered = models.DecimalField(max_digits=18, decimal_places=4)
    quantity_received = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    unit_cost = models.DecimalField(max_digits=18, decimal_places=4)
    subtotal = models.DecimalField(max_digits=18, decimal_places=4)

    class Meta:
        ordering = ['product__name']
        verbose_name = 'Purchase Item'
        verbose_name_plural = 'Purchase Items'

    def __str__(self):
        return f"{self.product.name} x {self.quantity_ordered} @ {self.unit_cost}"



