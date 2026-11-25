from decimal import Decimal
from rest_framework import serializers, viewsets, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from django_filters.rest_framework import DjangoFilterBackend
from rest_framework import filters
from rest_framework.decorators import action
from django.db import transaction
from django.db.models import Sum
from apps.sales.models import Sale, SaleItem, Payment
from apps.sales.services import process_sale_transaction
from apps.locations.models import Location
from apps.customers.models import Customer
from apps.cash_sessions.models import CashSession, CashSessionStatus
from apps.inventory.services import adjust_stock
from apps.inventory.models import MovementType
from apps.audit.models import AuditLog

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
    cashier_name = serializers.ReadOnlyField(source='cashier.username')
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')
    customer_name = serializers.SerializerMethodField()

    def get_customer_name(self, obj):
        return obj.customer.name if obj.customer_id else obj.customer_name or 'Walk-in'

    class Meta:
        model = Sale
        fields = [
            'id', 'receipt_number', 'idempotency_key', 'location', 'location_name',
            'location_code', 'cashier', 'cashier_name', 'customer', 'customer_name',
            'subtotal_amount', 'discount_amount', 'tax_amount', 'total_amount',
            'amount_paid', 'change_returned', 'status', 'sale_type', 'notes',
            'items', 'payments', 'created_at'
        ]
        read_only_fields = ['id', 'receipt_number', 'created_at']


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

    @action(detail=True, methods=['post'])
    @transaction.atomic
    def refund(self, request, pk=None):
        if not request.user.is_admin_or_manager:
            return Response({'detail': 'Only managers and administrators can refund sales.'}, status=status.HTTP_403_FORBIDDEN)
        sale = self.get_object()
        if sale.status != 'COMPLETED':
            return Response({'detail': 'Only completed sales can be refunded.'}, status=status.HTTP_400_BAD_REQUEST)
        for item in sale.items.select_related('product'):
            adjust_stock(
                location=sale.location, product=item.product, quantity_delta=item.quantity,
                movement_type=MovementType.SALE_RETURN, reference=sale.receipt_number,
                performed_by=request.user, notes=f'Return for sale {sale.receipt_number}',
            )
        if sale.customer_id:
            credit = sale.payments.filter(method=PaymentMethod.STORE_CREDIT).aggregate(total=Sum('base_amount'))['total'] or 0
            if credit:
                sale.customer.current_balance = max(0, sale.customer.current_balance - credit)
                sale.customer.save(update_fields=['current_balance', 'updated_at'])
        sale.status = 'REFUNDED'
        sale.save(update_fields=['status', 'updated_at'])
        AuditLog.objects.create(user=request.user, action='REFUND_SALE', entity_type='Sale', entity_id=str(sale.id), details={'receipt_number': sale.receipt_number})
        return Response(self.get_serializer(sale).data)


