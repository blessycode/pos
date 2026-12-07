from decimal import Decimal
from rest_framework import serializers, viewsets, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from django_filters.rest_framework import DjangoFilterBackend
from rest_framework import filters
from rest_framework.decorators import action
from django.db import transaction
from django.db.models import Sum
from apps.sales.models import Sale, SaleItem, Payment, PaymentMethod, SaleStatus
from apps.sales.services import process_sale_transaction
from apps.locations.models import Location
from apps.customers.models import Customer
from apps.cash_sessions.models import CashSession, CashSessionStatus
from apps.inventory.services import adjust_stock
from apps.inventory.models import MovementType
from apps.audit.models import AuditLog
from apps.accounts.models import User
from apps.products.models import Product
from apps.inventory.models import Inventory
from django.utils.dateparse import parse_datetime
from django.utils import timezone
from django.db.models import Q
from django.shortcuts import get_object_or_404

class SaleItemSerializer(serializers.ModelSerializer):
    product_name = serializers.ReadOnlyField(source='product.name')
    product_sku = serializers.ReadOnlyField(source='product.sku')
    product_unit = serializers.ReadOnlyField(source='product.unit.short_code')

    class Meta:
        model = SaleItem
        fields = [
            'id', 'product', 'product_name', 'product_sku', 'product_unit',
            'quantity', 'unit_cost_price', 'unit_sale_price', 'tax_rate',
            'line_total', 'created_at'
        ]
        read_only_fields = ['id', 'unit_cost_price', 'created_at']


class PaymentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Payment
        fields = [
            'id', 'method', 'amount', 'currency', 'exchange_rate',
            'base_amount', 'reference_code', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class SaleSerializer(serializers.ModelSerializer):
    items = SaleItemSerializer(many=True, read_only=True)
    payments = PaymentSerializer(many=True, read_only=True)
    cashier_name = serializers.SerializerMethodField()
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')
    customer_name = serializers.SerializerMethodField()

    def get_customer_name(self, obj):
        return obj.customer.name if obj.customer_id else obj.customer_name or 'Walk-in'

    def get_cashier_name(self, obj):
        return obj.cashier.username if obj.cashier_id else 'Deleted cashier'

    class Meta:
        model = Sale
        fields = [
            'id', 'receipt_number', 'idempotency_key', 'location', 'location_name',
            'location_code', 'cashier', 'cashier_name', 'customer', 'customer_name',
            'subtotal_amount', 'discount_amount', 'tax_amount', 'total_amount',
            'amount_paid', 'change_returned', 'status', 'sale_type', 'notes',
            'void_reason', 'voided_at', 'voided_by',
            'items', 'payments', 'client_created_at', 'created_at'
        ]
        read_only_fields = [
            'id', 'receipt_number', 'status', 'void_reason', 'voided_at',
            'voided_by', 'created_at'
        ]


class POSCheckoutView(APIView):
    """
    Primary endpoint called by the Next.js POS register when completing a sale.
    Processes stock decrement, payment recording, and receipt generation atomically.
    """
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = SaleSerializer

    def post(self, request):
        data = request.data
        items_data = data.get('items', [])
        payments_data = data.get('payments', [])
        idempotency_key = data.get('idempotency_key')
        location_id = data.get('location_id')
        customer_id = data.get('customer_id')
        notes = data.get('notes', '')
        customer_name = str(data.get('customer_name', '')).strip()

        # Resolve location
        if location_id:
            try:
                location = Location.objects.get(id=location_id)
            except Location.DoesNotExist:
                return Response({"detail": "Invalid location ID specified."}, status=status.HTTP_400_BAD_REQUEST)
        elif request.user.default_location:
            location = request.user.default_location
        else:
            return Response({"detail": "Operating location not specified."}, status=status.HTTP_400_BAD_REQUEST)

        if request.user.role == 'CASHIER':
            if request.user.default_location_id != location.id:
                return Response({"detail": "Cashiers can only sell from their assigned location."}, status=status.HTTP_403_FORBIDDEN)
            if Decimal(str(data.get('discount_amount', '0') or '0')) > 0:
                return Response({"detail": "A manager must approve discounts."}, status=status.HTTP_403_FORBIDDEN)
            if data.get('sale_type', 'RETAIL') == 'WHOLESALE':
                return Response({"detail": "A manager must approve wholesale pricing."}, status=status.HTTP_403_FORBIDDEN)

        # Resolve customer if provided
        customer = None
        if customer_id:
            customer = Customer.objects.filter(id=customer_id, is_active=True).first()
            if not customer:
                return Response({"detail": "The selected customer account is no longer active. Choose another customer."}, status=status.HTTP_400_BAD_REQUEST)

        # Find active cash session for this operator & location
        cash_session = CashSession.objects.filter(
            location=location,
            operator=request.user,
            status=CashSessionStatus.OPEN
        ).first()

        try:
            sale, created = process_sale_transaction(
                cashier=request.user,
                location=location,
                items_data=items_data,
                payments_data=payments_data,
                idempotency_key=idempotency_key,
                customer=customer,
                customer_name=customer_name,
                cash_session=cash_session,
                notes=notes,
                discount_amount=data.get('discount_amount', '0'),
                sale_type=data.get('sale_type', 'RETAIL')
            )
            serializer = SaleSerializer(sale)
            resp_status = status.HTTP_201_CREATED if created else status.HTTP_200_OK
            return Response(serializer.data, status=resp_status)
        except Exception as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)


class OfflineBootstrapView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get(self, request):
        inventory = Inventory.objects.all()
        if request.user.role == 'CASHIER' and request.user.default_location_id:
            inventory = inventory.filter(location_id=request.user.default_location_id)
        stock = {
            str(row['product_id']): str(row['total'])
            for row in inventory.values('product_id').annotate(total=Sum('quantity_on_hand'))
        }
        products = Product.objects.select_related('category', 'unit').all()
        cashiers = User.objects.filter(
            role='CASHIER', is_superuser=False, operator_id__isnull=False,
        ).exclude(operator_id='').select_related('default_location')
        cashier_cache = []
        for u in cashiers:
            legacy = u.pin.split('$') if u.pin.startswith('pbkdf2_sha256$') else []
            cashier_cache.append({
                'user_id': str(u.id), 'username': u.username,
                'name': u.get_full_name() or u.username,
                'operator_id': u.operator_id,
                'assigned_department': u.default_location.department if u.default_location else '',
                'location_id': str(u.default_location_id) if u.default_location_id else None,
                'location_name': u.default_location.name if u.default_location else '',
                'is_active': u.is_active,
                'pin_salt': u.offline_pin_salt or (legacy[2] if len(legacy) == 4 else ''),
                'pin_hash': u.offline_pin_hash or (legacy[3] if len(legacy) == 4 else ''),
                'pin_iterations': 120000 if u.offline_pin_hash else (int(legacy[1]) if len(legacy) == 4 else 0),
                'pin_encoding': 'hex' if u.offline_pin_hash else 'base64',
            })
        return Response({
            'products': [{
                'id': str(p.id), 'name': p.name, 'sku': p.sku,
                'barcode': p.barcode, 'plu': p.plu,
                'category': p.category.name, 'department': p.department,
                'unit': p.unit.short_code, 'unit_allows_decimals': p.unit.allow_decimals,
                'retail_price': str(p.retail_price),
                'wholesale_price': str(p.wholesale_price or p.retail_price),
                'tax_rate': str(p.tax_rate), 'is_weighed': p.is_weighed,
                'stock': stock.get(str(p.id), '0'), 'is_active': p.is_active,
            } for p in products],
            'cashiers': cashier_cache,
        })


class OfflineSalesSyncView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request):
        accepted, rejected = [], []
        for payload in request.data.get('sales', []):
            client_uuid = str(payload.get('uuid', '')).strip()
            try:
                if not client_uuid:
                    raise ValueError('Sale UUID is required.')
                cashier = User.objects.get(id=payload.get('cashier_id'), role='CASHIER')
                if request.user.role == 'CASHIER' and cashier.id != request.user.id:
                    raise ValueError("A cashier cannot sync another cashier's sale.")
                location = Location.objects.get(id=payload.get('location_id'), is_active=True)
                if cashier.default_location_id != location.id:
                    raise ValueError('Cashier is not assigned to this till location.')
                timestamp = parse_datetime(str(payload.get('timestamp', '')))
                session_at_sale = timestamp or timezone.now()
                cash_session = CashSession.objects.filter(
                    location=location,
                    operator=cashier,
                    opened_at__lte=session_at_sale,
                ).filter(
                    Q(closed_at__isnull=True) | Q(closed_at__gte=session_at_sale)
                ).order_by('-opened_at').first()
                sale, _ = process_sale_transaction(
                    cashier=cashier, location=location,
                    items_data=payload.get('items', []),
                    payments_data=payload.get('payments', []),
                    idempotency_key=client_uuid,
                    customer_name=str(payload.get('customer_name', '')).strip(),
                    notes='Offline till sale',
                    discount_amount=payload.get('discount_amount', '0'),
                    sale_type=payload.get('sale_type', 'RETAIL'),
                    cash_session=cash_session,
                )
                if timestamp and sale.client_created_at is None:
                    Sale.objects.filter(pk=sale.pk).update(client_created_at=timestamp)
                accepted.append(client_uuid)
            except Exception as exc:
                rejected.append({'uuid': client_uuid, 'detail': str(exc)})
        return Response({'accepted': accepted, 'rejected': rejected})


class SaleViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = Sale.objects.all().select_related(
        'location', 'cashier', 'customer', 'cash_session'
    ).prefetch_related('items__product', 'items__product__unit', 'payments')
    serializer_class = SaleSerializer
    permission_classes = [permissions.IsAuthenticated]
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_fields = ['location', 'cashier', 'status']
    search_fields = ['receipt_number', 'notes', 'customer__name', 'customer_name']
    ordering_fields = ['created_at', 'total_amount']

    def get_queryset(self):
        queryset = super().get_queryset()
        return queryset.filter(cashier=self.request.user) if self.request.user.role == 'CASHIER' else queryset

    def _reverse_sale(self, sale, request, movement_note):
        for item in sale.items.select_related('product'):
            adjust_stock(
                location=sale.location, product=item.product,
                quantity_delta=item.quantity,
                movement_type=MovementType.SALE_RETURN,
                reference=sale.receipt_number, performed_by=request.user,
                notes=movement_note,
            )
        if sale.customer_id:
            credit = sale.payments.filter(
                method=PaymentMethod.STORE_CREDIT
            ).aggregate(total=Sum('base_amount'))['total'] or 0
            if credit:
                sale.customer.current_balance = max(
                    Decimal('0'), sale.customer.current_balance - credit
                )
                sale.customer.save(update_fields=['current_balance', 'updated_at'])

    @action(detail=True, methods=['post'])
    @transaction.atomic
    def void(self, request, pk=None):
        if request.user.role != 'ADMINISTRATOR' and not request.user.is_superuser:
            return Response(
                {'detail': 'Only administrators can void receipts.'},
                status=status.HTTP_403_FORBIDDEN,
            )
        reason = str(request.data.get('reason', '')).strip()
        if len(reason) < 3:
            return Response(
                {'detail': 'Enter a clear reason for voiding this receipt.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        sale = get_object_or_404(
            self.get_queryset().select_for_update(), pk=pk
        )
        if sale.status != SaleStatus.COMPLETED:
            return Response(
                {'detail': 'Only completed receipts can be voided.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        self._reverse_sale(
            sale, request, f'Void of receipt {sale.receipt_number}: {reason}'
        )
        sale.status = SaleStatus.VOIDED
        sale.void_reason = reason
        sale.voided_at = timezone.now()
        sale.voided_by = request.user
        sale.save(update_fields=[
            'status', 'void_reason', 'voided_at', 'voided_by', 'updated_at'
        ])
        AuditLog.objects.create(
            user=request.user, action='VOID_SALE', entity_type='Sale',
            entity_id=str(sale.id),
            details={
                'receipt_number': sale.receipt_number,
                'reason': reason,
                'total_amount': str(sale.total_amount),
                'location': sale.location.code,
            },
        )
        return Response(self.get_serializer(sale).data)

    @action(detail=True, methods=['post'])
    @transaction.atomic
    def refund(self, request, pk=None):
        if not request.user.is_admin_or_manager:
            return Response({'detail': 'Only managers and administrators can refund sales.'}, status=status.HTTP_403_FORBIDDEN)
        sale = get_object_or_404(
            self.get_queryset().select_for_update(), pk=pk
        )
        if sale.status != 'COMPLETED':
            return Response({'detail': 'Only completed sales can be refunded.'}, status=status.HTTP_400_BAD_REQUEST)
        self._reverse_sale(sale, request, f'Return for sale {sale.receipt_number}')
        sale.status = 'REFUNDED'
        sale.save(update_fields=['status', 'updated_at'])
        AuditLog.objects.create(user=request.user, action='REFUND_SALE', entity_type='Sale', entity_id=str(sale.id), details={'receipt_number': sale.receipt_number})
        return Response(self.get_serializer(sale).data)


