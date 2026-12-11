from decimal import Decimal
from django.test import TestCase
from django.contrib.auth import get_user_model
from django.core.exceptions import ValidationError
from apps.locations.models import Location, LocationType
from apps.products.models import Category, UnitOfMeasurement, Product
from apps.suppliers.models import Supplier
from apps.inventory.models import Inventory, StockMovement, MovementType
from apps.inventory.services import adjust_stock
from apps.sales.models import Sale, PaymentMethod, SaleStatus
from apps.audit.models import AuditLog
from apps.sales.services import process_sale_transaction
from apps.transfers.models import StockTransfer, StockTransferItem, TransferStatus
from apps.transfers.services import dispatch_stock_transfer, receive_stock_transfer
from apps.purchases.models import Purchase, PurchaseItem, PurchaseStatus
from apps.purchases.services import receive_purchase_order
from apps.cash_sessions.models import CashSession, CashSessionStatus
from apps.customers.models import Customer
from apps.expenses.models import Expense

User = get_user_model()

class PrimeChoiceEnterprisePOSBackendTests(TestCase):
    def setUp(self):
        # 1. Create Warehouse and Outlet
        self.wh = Location.objects.create(
            code="CENTRAL_WH",
            name="Central Warehouse",
            location_type=LocationType.WAREHOUSE,
            department="WAREHOUSE"
        )
        self.outlet = Location.objects.create(
            code="GROCERY_TS_1",
            name="Grocery Tuckshop 1",
            location_type=LocationType.OUTLET,
            department="GROCERY"
        )

        # 2. Users
        self.admin = User.objects.create_user(
            username="admin",
            password="adminpassword",
            operator_id="ADMIN",
            pin="1111",
            role="ADMINISTRATOR"
        )
        self.teller = User.objects.create_user(
            username="teller1",
            password="tellerpassword",
            operator_id="GRC-01",
            pin="1234",
            role="CASHIER",
            default_location=self.outlet
        )

        # 3. Product & Unit & Category
        self.unit_bag = UnitOfMeasurement.objects.create(name="Bag", short_code="bag", allow_decimals=False)
        self.category = Category.objects.create(name="Grains", code="GRAINS", department="GROCERY")
        self.rice = Product.objects.create(
            name="White Rice (2kg)",
            sku="GRC-001",
            category=self.category,
            unit=self.unit_bag,
            cost_price=Decimal("4.0000"),
            retail_price=Decimal("6.0000"),
            tax_rate=Decimal("0.00")
        )

        # 4. Initial stock
        self.outlet_inv = Inventory.objects.create(
            location=self.outlet,
            product=self.rice,
            quantity_on_hand=Decimal("10.0000")
        )
        self.wh_inv = Inventory.objects.create(
            location=self.wh,
            product=self.rice,
            quantity_on_hand=Decimal("100.0000")
        )

    def test_pos_sale_atomic_processing(self):
        """
        Verify that processing a sale atomically computes server prices,
        decrements stock, and generates stock movements.
        """
        items_data = [{'product_id': str(self.rice.id), 'quantity': '2'}]
        payments_data = [{
            'method': PaymentMethod.CASH_USD,
            'amount': '12.00',
            'currency': 'USD',
            'exchange_rate': '1.000000',
            'base_amount': '12.00'
        }]

        sale, created = process_sale_transaction(
            cashier=self.teller,
            location=self.outlet,
            items_data=items_data,
            payments_data=payments_data,
            idempotency_key="TEST-SALE-001"
        )

        self.assertTrue(created)
        self.assertEqual(sale.total_amount, Decimal("12.0000"))
        self.assertEqual(sale.amount_paid, Decimal("12.0000"))
        self.assertEqual(sale.change_returned, Decimal("0.0000"))

        # Verify inventory was decremented from 10 to 8
        self.outlet_inv.refresh_from_db()
        self.assertEqual(self.outlet_inv.quantity_on_hand, Decimal("8.0000"))

        # Verify stock movement ledger
        movement = StockMovement.objects.filter(reference=sale.receipt_number).first()
        self.assertIsNotNone(movement)
        self.assertEqual(movement.movement_type, MovementType.SALE)
        self.assertEqual(movement.quantity, Decimal("-2.0000"))
        self.assertEqual(movement.balance_after, Decimal("8.0000"))

    def test_pos_sale_idempotency(self):
        """
        Submitting the same idempotency key twice must return the existing sale
        without deducting stock twice.
        """
        items_data = [{'product_id': str(self.rice.id), 'quantity': '1'}]
        sale1, created1 = process_sale_transaction(
            cashier=self.teller,
            location=self.outlet,
            items_data=items_data,
            payments_data=[],
            idempotency_key="IDEMPOTENT-KEY-999"
        )
        self.assertTrue(created1)

        sale2, created2 = process_sale_transaction(
            cashier=self.teller,
            location=self.outlet,
            items_data=items_data,
            payments_data=[],
            idempotency_key="IDEMPOTENT-KEY-999"
        )
        self.assertFalse(created2)
        self.assertEqual(sale1.id, sale2.id)

        # Inventory only deducted once
        self.outlet_inv.refresh_from_db()
        self.assertEqual(self.outlet_inv.quantity_on_hand, Decimal("9.0000"))

    def test_pos_sale_insufficient_stock_prevention(self):
        """
        Attempting to sell more stock than available must raise a ValidationError
        and make zero changes to inventory.
        """
        items_data = [{'product_id': str(self.rice.id), 'quantity': '50'}] # only 10 available
        with self.assertRaises(ValidationError):
            process_sale_transaction(
                cashier=self.teller,
                location=self.outlet,
                items_data=items_data,
                payments_data=[]
            )

        self.outlet_inv.refresh_from_db()
        self.assertEqual(self.outlet_inv.quantity_on_hand, Decimal("10.0000"))

    def test_warehouse_to_outlet_transfer_flow(self):
        """
        Test the complete transfer lifecycle:
        1. Request transfer from Central WH to Grocery Tuckshop 1
        2. Dispatch: Central WH stock decrements, TRANSFER_OUT logged
        3. Receive: Outlet stock increments, TRANSFER_IN logged
        """
        transfer = StockTransfer.objects.create(
            transfer_number="TRF-TEST-001",
            source_location=self.wh,
            destination_location=self.outlet,
            requested_by=self.teller
        )
        item = StockTransferItem.objects.create(
            transfer=transfer,
            product=self.rice,
            quantity_requested=Decimal("20.0000")
        )

        # Dispatch
        dispatch_stock_transfer(transfer, self.admin)
        self.wh_inv.refresh_from_db()
        self.assertEqual(self.wh_inv.quantity_on_hand, Decimal("80.0000")) # 100 - 20 = 80
        self.assertEqual(transfer.status, TransferStatus.DISPATCHED)

        # Receive at outlet
        receive_stock_transfer(transfer, self.teller)
        self.outlet_inv.refresh_from_db()
        self.assertEqual(self.outlet_inv.quantity_on_hand, Decimal("30.0000")) # 10 + 20 = 30
        self.assertEqual(transfer.status, TransferStatus.RECEIVED)

    def test_supplier_purchase_order_flow(self):
        """
        Test supplier purchase goods receipt at Central Warehouse.
        """
        supplier = Supplier.objects.create(name="NatFoods", code="NATFOODS")
        po = Purchase.objects.create(
            po_number="PO-TEST-001",
            supplier=supplier,
            destination_location=self.wh,
            ordered_by=self.admin
        )
        PurchaseItem.objects.create(
            purchase=po,
            product=self.rice,
            quantity_ordered=Decimal("50.0000"),
            unit_cost=Decimal("4.0000"),
            subtotal=Decimal("200.0000")
        )

        receive_purchase_order(po, self.admin)
        self.wh_inv.refresh_from_db()
        self.assertEqual(self.wh_inv.quantity_on_hand, Decimal("150.0000")) # 100 + 50 = 150
        self.assertEqual(po.status, PurchaseStatus.RECEIVED)


from rest_framework.test import APITestCase
from rest_framework import status

class PrimeChoiceRESTAPITests(APITestCase):
    def setUp(self):
        self.outlet = Location.objects.create(
            code="GROCERY_TS_1",
            name="Grocery Tuckshop 1",
            location_type=LocationType.OUTLET,
            department="GROCERY"
        )
        self.teller = User.objects.create_user(
            username="teller1",
            password="tellerpassword",
            operator_id="GRC-01",
            pin="1234",
            role="CASHIER",
            default_location=self.outlet
        )
        self.unit_bag = UnitOfMeasurement.objects.create(name="Bag", short_code="bag", allow_decimals=False)
        self.category = Category.objects.create(name="Grains", code="GRAINS", department="GROCERY")
        self.rice = Product.objects.create(
            name="White Rice (2kg)",
            sku="GRC-001",
            category=self.category,
            unit=self.unit_bag,
            cost_price=Decimal("4.0000"),
            retail_price=Decimal("6.0000"),
            tax_rate=Decimal("0.00")
        )
        Inventory.objects.create(
            location=self.outlet,
            product=self.rice,
            quantity_on_hand=Decimal("25.0000")
        )
        self.admin = User.objects.create_user(
            username="admin-api",
            password="strong-admin-password",
            role="ADMINISTRATOR",
        )

    def test_pin_login_endpoint(self):
        response = self.client.post('/api/v1/auth/pin-login/', {
            'operator_id': 'GRC-01',
            'pin': '1234'
        }, format='json')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('access', response.data)
        self.assertIn('user', response.data)
        self.assertEqual(response.data['user']['operator_id'], 'GRC-01')

    def test_pos_checkout_endpoint(self):
        # Authenticate teller
        self.client.force_authenticate(user=self.teller)

        payload = {
            'location_id': str(self.outlet.id),
            'idempotency_key': 'REST-SALE-001',
            'items': [
                {'product_id': str(self.rice.id), 'quantity': '3'}
            ],
            'payments': [
                {
                    'method': 'CASH_USD',
                    'amount': '18.00',
                    'currency': 'USD',
                    'exchange_rate': '1.000000'
                }
            ]
        }
        response = self.client.post('/api/v1/sales/checkout/', payload, format='json')
        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['total_amount'], '18.0000')
        self.assertEqual(response.data['status'], 'COMPLETED')
        self.assertTrue(response.data['receipt_number'].startswith('RCP-'))

    def test_admin_can_void_receipt_and_restore_stock_once(self):
        self.client.force_authenticate(user=self.teller)
        checkout = self.client.post('/api/v1/sales/checkout/', {
            'location_id': str(self.outlet.id),
            'idempotency_key': 'VOID-TEST-SALE-001',
            'items': [{'product_id': str(self.rice.id), 'quantity': '3'}],
            'payments': [{
                'method': 'CASH_USD', 'amount': '18.00',
                'currency': 'USD', 'exchange_rate': '1.000000',
            }],
        }, format='json')
        self.assertEqual(checkout.status_code, status.HTTP_201_CREATED)
        sale_id = checkout.data['id']
        inventory = Inventory.objects.get(location=self.outlet, product=self.rice)
        self.assertEqual(inventory.quantity_on_hand, Decimal('22.0000'))

        cashier_attempt = self.client.post(
            f'/api/v1/sales/{sale_id}/void/',
            {'reason': 'Wrong items captured'}, format='json',
        )
        self.assertEqual(cashier_attempt.status_code, status.HTTP_403_FORBIDDEN)

        self.client.force_authenticate(user=self.admin)
        response = self.client.post(
            f'/api/v1/sales/{sale_id}/void/',
            {'reason': 'Wrong items captured'}, format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['status'], SaleStatus.VOIDED)
        inventory.refresh_from_db()
        self.assertEqual(inventory.quantity_on_hand, Decimal('25.0000'))
        self.assertTrue(AuditLog.objects.filter(
            action='VOID_SALE', entity_id=str(sale_id),
            details__reason='Wrong items captured',
        ).exists())

        second_attempt = self.client.post(
            f'/api/v1/sales/{sale_id}/void/',
            {'reason': 'Trying twice'}, format='json',
        )
        self.assertEqual(second_attempt.status_code, status.HTTP_400_BAD_REQUEST)
        inventory.refresh_from_db()
        self.assertEqual(inventory.quantity_on_hand, Decimal('25.0000'))

    def test_daily_sales_report_endpoint(self):
        manager = User.objects.create_user(
            username="manager1",
            password="managerpassword",
            role="MANAGER",
            default_location=self.outlet
        )
        self.client.force_authenticate(user=manager)
        response = self.client.get('/api/v1/reports/daily-sales/')
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('total_revenue', response.data)
        self.assertIn('outlets', response.data)

    def test_business_overview_uses_database_figures_and_excludes_voids(self):
        Customer.objects.create(
            name='Credit Customer', current_balance=Decimal('12.50')
        )
        Expense.objects.create(
            location=self.outlet, recorded_by=self.admin,
            title='Generator fuel', amount=Decimal('4.25'),
        )
        self.client.force_authenticate(user=self.teller)
        completed = self.client.post('/api/v1/sales/checkout/', {
            'location_id': str(self.outlet.id),
            'idempotency_key': 'OVERVIEW-COMPLETED-001',
            'items': [{'product_id': str(self.rice.id), 'quantity': '2'}],
            'payments': [{
                'method': 'CASH_USD', 'amount': '12.00',
                'currency': 'USD', 'exchange_rate': '1.000000',
            }],
        }, format='json')
        voided = self.client.post('/api/v1/sales/checkout/', {
            'location_id': str(self.outlet.id),
            'idempotency_key': 'OVERVIEW-VOIDED-001',
            'items': [{'product_id': str(self.rice.id), 'quantity': '1'}],
            'payments': [{
                'method': 'CASH_USD', 'amount': '6.00',
                'currency': 'USD', 'exchange_rate': '1.000000',
            }],
        }, format='json')
        self.assertEqual(completed.status_code, status.HTTP_201_CREATED)
        self.assertEqual(voided.status_code, status.HTTP_201_CREATED)

        self.client.force_authenticate(user=self.admin)
        self.client.post(
            f"/api/v1/sales/{voided.data['id']}/void/",
            {'reason': 'Duplicate receipt'}, format='json',
        )
        response = self.client.get(
            '/api/v1/reports/business-overview/?period=today&department=GROCERY'
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data['net_sales'], '12')
        self.assertEqual(response.data['transactions'], 1)
        self.assertEqual(response.data['gross_profit'], '4.00000000')
        self.assertEqual(response.data['operating_expenses'], '4.25')
        self.assertEqual(response.data['customer_credit'], '12.5')

    def test_management_modules_persist_and_return_data(self):
        self.client.force_authenticate(user=self.admin)
        supplier_response = self.client.post('/api/v1/suppliers/', {
            'name': 'Module Test Supplier', 'code': 'MOD-SUP', 'balance': '0.00',
            'is_active': True,
        }, format='json')
        self.assertEqual(supplier_response.status_code, status.HTTP_201_CREATED)

        expense_response = self.client.post('/api/v1/expenses/', {
            'location': str(self.outlet.id), 'category': 'UTILITIES',
            'title': 'Electricity test', 'amount': '25.00',
            'payment_method': 'Cash USD', 'receipt_voucher': 'EXP-TEST-1',
        }, format='json')
        self.assertEqual(expense_response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(self.client.get('/api/v1/expenses/').status_code, status.HTTP_200_OK)

        purchase_response = self.client.post('/api/v1/purchases/', {
            'supplier': supplier_response.data['id'],
            'destination_location': str(self.outlet.id),
            'items': [{
                'product': str(self.rice.id), 'quantity_ordered': '2',
                'unit_cost': '4.00',
            }],
        }, format='json')
        self.assertEqual(purchase_response.status_code, status.HTTP_201_CREATED)
        received = self.client.post(
            f"/api/v1/purchases/{purchase_response.data['id']}/receive/", {}, format='json'
        )
        self.assertEqual(received.status_code, status.HTTP_200_OK)
        supplier = Supplier.objects.get(pk=supplier_response.data['id'])
        self.assertEqual(supplier.balance, Decimal('8.0000'))

        destination = Location.objects.create(
            code='BUTCHERY_TEST', name='Butchery Test',
            location_type=LocationType.OUTLET, department='BUTCHERY',
        )
        transfer_response = self.client.post('/api/v1/transfers/', {
            'source_location': str(self.outlet.id),
            'destination_location': str(destination.id),
            'items': [{'product': str(self.rice.id), 'quantity_requested': '1'}],
        }, format='json')
        self.assertEqual(transfer_response.status_code, status.HTTP_201_CREATED)
        transfer_id = transfer_response.data['id']
        self.assertEqual(
            self.client.post(f'/api/v1/transfers/{transfer_id}/dispatch/', {}, format='json').status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(
            self.client.post(f'/api/v1/transfers/{transfer_id}/receive/', {}, format='json').status_code,
            status.HTTP_200_OK,
        )
        audit_response = self.client.get('/api/v1/audit-logs/')
        self.assertEqual(audit_response.status_code, status.HTTP_200_OK)
        self.assertGreater(audit_response.data['count'], 0)

    def test_products_allow_same_category_with_blank_or_colliding_sku(self):
        self.client.force_authenticate(user=self.admin)
        base_payload = {
            'category': str(self.category.id),
            'unit': str(self.unit_bag.id),
            'department': 'GROCERY',
            'cost_price': '1.00',
            'retail_price': '1.50',
            'wholesale_price': '1.20',
            'is_active': True,
        }
        unit_response = self.client.post('/api/v1/products/', {
            **base_payload, 'name': 'Test Drink Unit', 'sku': '',
        }, format='json')
        self.assertEqual(unit_response.status_code, status.HTTP_201_CREATED)
        self.assertTrue(unit_response.data['sku'].startswith('AUTO-'))

        box_response = self.client.post('/api/v1/products/', {
            **base_payload, 'name': 'Test Drink Box', 'sku': unit_response.data['sku'],
        }, format='json')
        self.assertEqual(box_response.status_code, status.HTTP_201_CREATED)
        self.assertNotEqual(box_response.data['sku'], unit_response.data['sku'])

        duplicate_name = self.client.post('/api/v1/products/', {
            **base_payload, 'name': 'test drink unit', 'sku': '',
        }, format='json')
        self.assertEqual(duplicate_name.status_code, status.HTTP_400_BAD_REQUEST)

    def test_admin_closes_shift_then_deactivates_cashier(self):
        session = CashSession.objects.create(
            location=self.outlet,
            operator=self.teller,
            till_number='TILL-01',
            opening_float=Decimal('100.00'),
        )
        self.client.force_authenticate(user=self.admin)

        blocked = self.client.patch(
            f'/api/v1/users/{self.teller.id}/',
            {'is_active': False},
            format='json',
        )
        self.assertEqual(blocked.status_code, status.HTTP_400_BAD_REQUEST)

        closed = self.client.post('/api/v1/cash-sessions/close/', {
            'session_id': str(session.id),
            'closing_cash': '100.00',
            'notes': 'End of shift',
        }, format='json')
        self.assertEqual(closed.status_code, status.HTTP_200_OK)
        session.refresh_from_db()
        self.assertEqual(session.status, CashSessionStatus.CLOSED)

        deactivated = self.client.patch(
            f'/api/v1/users/{self.teller.id}/',
            {'is_active': False},
            format='json',
        )
        self.assertEqual(deactivated.status_code, status.HTTP_200_OK)
        self.teller.refresh_from_db()
        self.assertFalse(self.teller.is_active)


