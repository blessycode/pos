import uuid
from decimal import Decimal
from django.db import transaction
from django.utils import timezone
from django.core.exceptions import ValidationError
from apps.transfers.models import StockTransfer, StockTransferItem, TransferStatus
from apps.inventory.services import adjust_stock
from apps.inventory.models import MovementType
from apps.audit.models import AuditLog

def generate_transfer_number(source, destination):
    date_str = timezone.now().strftime('%Y%m%d')
    short_uuid = uuid.uuid4().hex[:5].upper()
    return f"TRF-{source.code[:3]}-{destination.code[:3]}-{date_str}-{short_uuid}"

@transaction.atomic
def dispatch_stock_transfer(transfer, user):
    """
    Dispatches a transfer: locks source inventory, deducts quantity,
    records TRANSFER_OUT movements, and marks the transfer DISPATCHED.
    """
    if transfer.status != TransferStatus.PENDING:
        raise ValidationError(f"Transfer is in state '{transfer.status}', only PENDING transfers can be dispatched.")

    for item in transfer.items.all():
        qty_to_send = item.quantity_sent if item.quantity_sent > 0 else item.quantity_requested
        item.quantity_sent = qty_to_send
        item.save(update_fields=['quantity_sent'])

        # Deduct from source warehouse/outlet
        adjust_stock(
            location=transfer.source_location,
            product=item.product,
            quantity_delta=-qty_to_send,
            movement_type=MovementType.TRANSFER_OUT,
            reference=transfer.transfer_number,
            performed_by=user,
            unit_cost=item.product.cost_price,
            notes=f"Stock Transfer to {transfer.destination_location.name}"
        )

    transfer.status = TransferStatus.DISPATCHED
    transfer.dispatched_by = user
    transfer.dispatched_at = timezone.now()
    transfer.save(update_fields=['status', 'dispatched_by', 'dispatched_at', 'updated_at'])

    AuditLog.objects.create(
        user=user,
        action="DISPATCH_TRANSFER",
        entity_type="StockTransfer",
        entity_id=str(transfer.id),
        details={"transfer_number": transfer.transfer_number}
    )
    return transfer

@transaction.atomic
def receive_stock_transfer(transfer, user, items_received_map=None):
    """
    Receives a transfer at destination outlet: adds stock to destination inventory,
    records TRANSFER_IN movements, and marks the transfer RECEIVED.
    """
    if transfer.status != TransferStatus.DISPATCHED:
        raise ValidationError(f"Transfer is in state '{transfer.status}', only DISPATCHED transfers can be received.")

    for item in transfer.items.all():
        if items_received_map and str(item.id) in items_received_map:
            qty_recv = Decimal(str(items_received_map[str(item.id)]))
        else:
            qty_recv = item.quantity_sent

        item.quantity_received = qty_recv
        item.save(update_fields=['quantity_received'])

        # Add to destination outlet
        adjust_stock(
            location=transfer.destination_location,
            product=item.product,
            quantity_delta=qty_recv,
            movement_type=MovementType.TRANSFER_IN,
            reference=transfer.transfer_number,
            performed_by=user,
            unit_cost=item.product.cost_price,
            notes=f"Stock Transfer received from {transfer.source_location.name}"
        )

    transfer.status = TransferStatus.RECEIVED
    transfer.received_by = user
    transfer.received_at = timezone.now()
    transfer.save(update_fields=['status', 'received_by', 'received_at', 'updated_at'])

    AuditLog.objects.create(
        user=user,
        action="RECEIVE_TRANSFER",
        entity_type="StockTransfer",
        entity_id=str(transfer.id),
        details={"transfer_number": transfer.transfer_number}
    )
    return transfer



