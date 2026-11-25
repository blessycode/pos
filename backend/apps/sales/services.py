import uuid
from decimal import Decimal
from django.db import transaction
from django.utils import timezone
from django.core.exceptions import ValidationError
from apps.sales.models import Sale, SaleItem, Payment, SaleStatus, PaymentMethod
from apps.products.models import Product
from apps.locations.models import Location
from apps.inventory.services import adjust_stock
from apps.inventory.models import MovementType
from apps.audit.models import AuditLog
from apps.customers.models import Customer
from apps.core.models import current_exchange_rate

def generate_receipt_number(location):
    date_str = timezone.now().strftime('%Y%m%d')
    short_uuid = uuid.uuid4().hex[:6].upper()
    return f"RCP-{location.code[:4]}-{date_str}-{short_uuid}"

@transaction.atomic
def process_sale_transaction(
    cashier,
    location,
    items_data,
    payments_data,
    idempotency_key=None,
    customer=None,
    customer_name='',
    cash_session=None,
    notes='',
    discount_amount=Decimal('0.0000'),
    sale_type='RETAIL'
):
    """
    Processes a complete sale transaction atomically:
    1. Checks idempotency.
    2. Validates and recalculates line items using DB prices.
    3. Verifies stock and locks inventory rows.
    4. Creates Sale, SaleItem, Payment records.
    5. Decrements inventory with SALE stock movements.
    """
    if idempotency_key:
        existing = Sale.objects.filter(idempotency_key=idempotency_key).first()
        if existing:
            return existing, False

    if not items_data:
        raise ValidationError("Cannot process a sale with no items.")

    receipt_number = generate_receipt_number(location)

    total_subtotal = Decimal('0.0000')
    total_tax = Decimal('0.0000')
    prepared_items = []

    # 1. Validate items and fetch prices directly from Product table
    for item_input in items_data:
        product_id = item_input.get('product_id')
        qty = Decimal(str(item_input.get('quantity', '1')))
        if qty <= Decimal('0.0000'):
            raise ValidationError(f"Quantity must be greater than zero for product ID {product_id}.")

        try:
            product = Product.objects.get(id=product_id, is_active=True)
        except (Product.DoesNotExist, ValueError):
            raise ValidationError(f"Product '{product_id}' not found or inactive.")

        if product.department not in [location.department, 'BOTH']:
            raise ValidationError(f"{product.name} is not stocked for {location.name}.")

        unit_cost = product.cost_price
        unit_price = product.wholesale_price if sale_type == 'WHOLESALE' and product.wholesale_price is not None else product.retail_price
        tax_rate = product.tax_rate

        line_subtotal = (unit_price * qty).quantize(Decimal('0.0001'))
        line_tax = (line_subtotal * (tax_rate / Decimal('100.0'))).quantize(Decimal('0.0001'))
        line_total = line_subtotal + line_tax

        total_subtotal += line_subtotal
        total_tax += line_tax

        prepared_items.append({
            'product': product,
            'quantity': qty,
            'unit_cost': unit_cost,
            'unit_price': unit_price,
            'tax_rate': tax_rate,
            'line_total': line_total
        })

    discount_amount = Decimal(str(discount_amount or '0'))
    if discount_amount < 0 or discount_amount > total_subtotal:
        raise ValidationError("Discount must be between zero and the sale subtotal.")
    total_amount = (total_subtotal - discount_amount + total_tax).quantize(Decimal('0.01'))

    # 2. Validate payments
    if not payments_data:
        # Default to full cash USD payment if omitted
        payments_data = [{
            'method': PaymentMethod.CASH_USD,
            'amount': total_amount,
            'currency': 'USD',
            'exchange_rate': Decimal('1.000000'),
            'base_amount': total_amount
        }]

    total_base_paid = Decimal('0.0000')
    prepared_payments = []
    for pay in payments_data:
        method = pay.get('method', PaymentMethod.CASH_USD)
        amount = Decimal(str(pay.get('amount', '0.00')))
        currency = pay.get('currency', 'USD')
        if currency == 'ZWG':
            configured_rate = current_exchange_rate()
            if configured_rate is None:
                raise ValidationError("The administrator must set the USD to ZWG exchange rate before ZiG payments can be accepted.")
            rate = configured_rate
        else:
            rate = Decimal('1.000000')
        ref = pay.get('reference_code', '')

        # base_amount is in USD
        if currency == 'USD':
            base = amount
        else:
            base = (amount / rate).quantize(Decimal('0.0001')) if rate > 0 else amount

        total_base_paid += base
        prepared_payments.append({
            'method': method,
            'amount': amount,
            'currency': currency,
            'exchange_rate': rate,
            'base_amount': base,
            'reference_code': ref
        })

    credit_payments = [p for p in prepared_payments if p['method'] == PaymentMethod.STORE_CREDIT]
    if credit_payments:
        other_payments = [p for p in prepared_payments if p['method'] != PaymentMethod.STORE_CREDIT]
        other_total = sum((p['base_amount'] for p in other_payments), Decimal('0.0000'))
        if other_total > total_amount:
            raise ValidationError("Payment total cannot exceed the sale total when store credit is used.")
        # The server owns tax/rounding, so charge the exact remaining amount to
        # the customer account rather than trusting a client-side estimate.
        credit_due = (total_amount - other_total).quantize(Decimal('0.0001'))
        remaining_credit = credit_due
        for index, payment in enumerate(credit_payments):
            allocation = remaining_credit if index == len(credit_payments) - 1 else (credit_due / len(credit_payments)).quantize(Decimal('0.0001'))
            remaining_credit -= allocation
            payment.update(amount=allocation, currency='USD', exchange_rate=Decimal('1.000000'), base_amount=allocation)
        total_base_paid = other_total + credit_due

    if total_base_paid < total_amount:
        raise ValidationError("Payment total does not cover the sale total.")

    credit_amount = sum((p['base_amount'] for p in prepared_payments if p['method'] == PaymentMethod.STORE_CREDIT), Decimal('0.0000'))
    if credit_amount:
        if not customer:
            raise ValidationError("A registered customer is required for store credit.")
        customer = Customer.objects.select_for_update().get(pk=customer.pk)
        if customer.current_balance + credit_amount > customer.credit_limit:
            raise ValidationError("This sale exceeds the customer's credit limit.")
        customer.current_balance += credit_amount
        customer.save(update_fields=['current_balance', 'updated_at'])

    change_due = max(Decimal('0.0000'), total_base_paid - total_amount)

    # 3. Create Sale record
    sale = Sale.objects.create(
        receipt_number=receipt_number,
        idempotency_key=idempotency_key,
        location=location,
        cashier=cashier,
        customer=customer,
        customer_name=customer_name or (customer.name if customer else ''),
        cash_session=cash_session,
        subtotal_amount=total_subtotal,
        discount_amount=discount_amount,
        tax_amount=total_tax,
        total_amount=total_amount,
        amount_paid=total_base_paid,
        change_returned=change_due,
        status=SaleStatus.COMPLETED,
        sale_type=sale_type,
        notes=notes
    )

    # 4. Save items & deduct inventory atomically
    for p_item in prepared_items:
        SaleItem.objects.create(
            sale=sale,
            product=p_item['product'],
            quantity=p_item['quantity'],
            unit_cost_price=p_item['unit_cost'],
            unit_sale_price=p_item['unit_price'],
            tax_rate=p_item['tax_rate'],
            line_total=p_item['line_total']
        )

        # Deduct stock
        adjust_stock(
            location=location,
            product=p_item['product'],
            quantity_delta=-p_item['quantity'],
            movement_type=MovementType.SALE,
            reference=receipt_number,
            performed_by=cashier,
            unit_cost=p_item['unit_cost'],
            notes=f"POS Sale at {location.name} (Receipt: {receipt_number})"
        )

    # 5. Save payment records
    for p_pay in prepared_payments:
        Payment.objects.create(
            sale=sale,
            method=p_pay['method'],
            amount=p_pay['amount'],
            currency=p_pay['currency'],
            exchange_rate=p_pay['exchange_rate'],
            base_amount=p_pay['base_amount'],
            reference_code=p_pay['reference_code']
        )

    AuditLog.objects.create(
        user=cashier,
        action="PROCESS_SALE",
        entity_type="Sale",
        entity_id=str(sale.id),
        details={
            "receipt_number": receipt_number,
            "total_amount": str(total_amount),
            "items_count": len(prepared_items),
            "location": location.code
        }
    )

    return sale, True



