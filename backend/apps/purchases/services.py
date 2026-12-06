import uuid
from decimal import Decimal
from django.db import transaction
from django.utils import timezone
from django.core.exceptions import ValidationError
from apps.purchases.models import Purchase, PurchaseItem, PurchaseStatus
from apps.inventory.services import adjust_stock
from apps.inventory.models import MovementType
from apps.audit.models import AuditLog

@transaction.atomic
def receive_purchase_order(purchase, user, received_quantities=None):
    """
    Receives goods from a supplier purchase into Central Warehouse inventory.
    """
    if purchase.status not in [PurchaseStatus.DRAFT, PurchaseStatus.ORDERED]:
        raise ValidationError(f"Purchase order cannot be received in status '{purchase.status}'.")

    for item in purchase.items.all():
        if received_quantities and str(item.id) in received_quantities:
            qty_recv = Decimal(str(received_quantities[str(item.id)]))
        else:
            qty_recv = item.quantity_ordered

        item.quantity_received = qty_recv
        item.save(update_fields=['quantity_received'])

        # Increment Central Warehouse stock
        adjust_stock(
            location=purchase.destination_location,
            product=item.product,
            quantity_delta=qty_recv,
            movement_type=MovementType.PURCHASE_RECEIPT,
            reference=purchase.po_number,
            performed_by=user,
            unit_cost=item.unit_cost,
            notes=f"Supplier Purchase receipt from {purchase.supplier.name}"
        )

    purchase.status = PurchaseStatus.RECEIVED
    purchase.received_by = user
    purchase.received_at = timezone.now()
    purchase.save(update_fields=['status', 'received_by', 'received_at', 'updated_at'])

    purchase.supplier.balance += purchase.total_cost
    purchase.supplier.save(update_fields=['balance', 'updated_at'])

    AuditLog.objects.create(
        user=user,
        action="RECEIVE_PURCHASE",
        entity_type="Purchase",
        entity_id=str(purchase.id),
        details={"po_number": purchase.po_number, "supplier": purchase.supplier.name}
    )
    return purchase



