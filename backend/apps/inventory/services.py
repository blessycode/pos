from decimal import Decimal
from django.db import transaction
from django.core.exceptions import ValidationError
from apps.inventory.models import Inventory, StockMovement, MovementType
from apps.audit.models import AuditLog

def get_or_create_inventory(location, product):
    """
    Retrieves or initializes an Inventory row for a given location and product.
    """
    inventory, _ = Inventory.objects.get_or_create(
        location=location,
        product=product,
        defaults={
            'quantity_on_hand': Decimal('0.0000'),
            'allocated_quantity': Decimal('0.0000'),
            'reorder_level': getattr(product, 'reorder_threshold', Decimal('5.0000'))
        }
    )
    return inventory

@transaction.atomic
def adjust_stock(location, product, quantity_delta, movement_type, reference, performed_by=None, unit_cost=None, notes=''):
    """
    Atomically updates stock for a location and product, locking the inventory row
    and creating an immutable StockMovement ledger entry.
    """
    if unit_cost is None:
        unit_cost = product.cost_price

    # Lock inventory record for update
    inventory, _ = Inventory.objects.select_for_update().get_or_create(
        location=location,
        product=product,
        defaults={
            'quantity_on_hand': Decimal('0.0000'),
            'allocated_quantity': Decimal('0.0000'),
            'reorder_level': getattr(product, 'reorder_threshold', Decimal('5.0000'))
        }
    )

    balance_before = inventory.quantity_on_hand
    balance_after = balance_before + Decimal(str(quantity_delta))

    if balance_after < Decimal('0.0000'):
        raise ValidationError(
            f"Insufficient stock for '{product.name}' at {location.name}. "
            f"Available: {balance_before}, Requested: {abs(quantity_delta)}"
        )

    inventory.quantity_on_hand = balance_after
    inventory.save(update_fields=['quantity_on_hand', 'updated_at'])

    # Create immutable audit movement
    movement = StockMovement.objects.create(
        location=location,
        product=product,
        movement_type=movement_type,
        quantity=Decimal(str(quantity_delta)),
        balance_before=balance_before,
        balance_after=balance_after,
        unit_cost=Decimal(str(unit_cost)),
        reference=reference,
        performed_by=performed_by,
        notes=notes
    )

    AuditLog.objects.create(
        user=performed_by,
        action=f"STOCK_CHANGE_{movement_type}",
        entity_type="Inventory",
        entity_id=str(inventory.id),
        details={
            "product_id": str(product.id),
            "product_name": product.name,
            "location_code": location.code,
            "quantity_delta": str(quantity_delta),
            "balance_before": str(balance_before),
            "balance_after": str(balance_after),
            "reference": reference
        }
    )

    return inventory, movement



