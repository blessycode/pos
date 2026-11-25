from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class TransferStatus(models.TextChoices):
    PENDING = 'PENDING', 'Pending Dispatch'
    DISPATCHED = 'DISPATCHED', 'Dispatched / In Transit'
    RECEIVED = 'RECEIVED', 'Received at Outlet'
    CANCELLED = 'CANCELLED', 'Cancelled'

class StockTransfer(UUIDModel, TimeStampedModel):
    transfer_number = models.CharField(max_length=50, unique=True, db_index=True)
    source_location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='outgoing_transfers'
    )
    destination_location = models.ForeignKey(
        'locations.Location',
        on_delete=models.PROTECT,
        related_name='incoming_transfers'
    )
    status = models.CharField(
        max_length=20,
        choices=TransferStatus.choices,
        default=TransferStatus.PENDING
    )
    requested_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='transfers_requested'
    )
    dispatched_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='transfers_dispatched'
    )
    received_by = models.ForeignKey(
        'accounts.User',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='transfers_received'
    )
    dispatched_at = models.DateTimeField(null=True, blank=True)
    received_at = models.DateTimeField(null=True, blank=True)
    notes = models.TextField(blank=True, default='')

    class Meta:
        ordering = ['-created_at']
        verbose_name = 'Stock Transfer'
        verbose_name_plural = 'Stock Transfers'

    def __str__(self):
        return f"{self.transfer_number}: {self.source_location.code} -> {self.destination_location.code} ({self.status})"


class StockTransferItem(UUIDModel, TimeStampedModel):
    transfer = models.ForeignKey(StockTransfer, on_delete=models.CASCADE, related_name='items')
    product = models.ForeignKey('products.Product', on_delete=models.PROTECT, related_name='transfer_items')
    quantity_requested = models.DecimalField(max_digits=18, decimal_places=4)
    quantity_sent = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    quantity_received = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))

    class Meta:
        ordering = ['product__name']
        verbose_name = 'Stock Transfer Item'
        verbose_name_plural = 'Stock Transfer Items'

    def __str__(self):
        return f"{self.product.name} (Req: {self.quantity_requested}, Sent: {self.quantity_sent}, Recv: {self.quantity_received})"



