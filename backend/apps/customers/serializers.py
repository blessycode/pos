from decimal import Decimal
from django.db import transaction
from django.db.models import F
from rest_framework import serializers, viewsets, permissions, status
from rest_framework.decorators import action
from rest_framework.response import Response
from apps.customers.models import Customer, CustomerAccountPayment
from apps.core.permissions import IsManagerOrAdmin
from apps.cash_sessions.models import CashSession, CashSessionStatus
from apps.audit.models import AuditLog
from apps.core.models import current_exchange_rate

class CustomerSerializer(serializers.ModelSerializer):
    class Meta:
        model = Customer
        fields = ['id', 'name', 'phone', 'email', 'address', 'credit_limit', 'current_balance', 'is_active', 'created_at']
        read_only_fields = ['id', 'created_at', 'current_balance']

    def validate_credit_limit(self, value):
        user = self.context['request'].user
        if user.role == 'CASHIER' and value > 0:
            raise serializers.ValidationError('A manager must set a customer credit limit.')
        return value


class CustomerAccountPaymentSerializer(serializers.ModelSerializer):
    class Meta:
        model = CustomerAccountPayment
        fields = ['id', 'amount', 'currency', 'exchange_rate', 'base_amount', 'method', 'reference_code', 'created_at']
        read_only_fields = ['id', 'base_amount', 'created_at']


class CustomerViewSet(viewsets.ModelViewSet):
    queryset = Customer.objects.all()
    serializer_class = CustomerSerializer
    permission_classes = [permissions.IsAuthenticated]
    filterset_fields = ['is_active']
    search_fields = ['name', 'phone', 'email']

    def get_permissions(self):
        if self.action in ['update', 'partial_update', 'destroy', 'receive_payment']:
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]

    def destroy(self, request, *args, **kwargs):
        customer = self.get_object()
        if customer.current_balance > 0:
            return Response(
                {'detail': 'Clear the customer outstanding balance before removing this account.'},
                status=status.HTTP_409_CONFLICT,
            )
        if customer.sales.exists() or customer.account_payments.exists():
            customer.is_active = False
            customer.save(update_fields=['is_active', 'updated_at'])
            AuditLog.objects.create(
                user=request.user, action='CUSTOMER_DEACTIVATED', entity_type='Customer',
                entity_id=str(customer.pk), details={'name': customer.name},
            )
            return Response(status=status.HTTP_204_NO_CONTENT)
        customer_id = str(customer.pk)
        customer_name = customer.name
        customer.delete()
        AuditLog.objects.create(
            user=request.user, action='CUSTOMER_DELETED', entity_type='Customer',
            entity_id=customer_id, details={'name': customer_name},
        )
        return Response(status=status.HTTP_204_NO_CONTENT)

    @action(detail=True, methods=['post'], url_path='payments')
    def receive_payment(self, request, pk=None):
        serializer = CustomerAccountPaymentSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        amount = serializer.validated_data['amount']
        method = serializer.validated_data['method']
        currency = serializer.validated_data.get('currency', 'USD')
        if currency == 'ZWG':
            rate = current_exchange_rate()
            if rate is None:
                return Response({'detail': 'The administrator must set the USD to ZWG exchange rate before ZiG payments can be accepted.'}, status=status.HTTP_400_BAD_REQUEST)
        else:
            rate = Decimal('1')
        if amount <= 0 or rate <= 0:
            return Response({'detail': 'Payment amount and exchange rate must be greater than zero.'}, status=status.HTTP_400_BAD_REQUEST)
        base_amount = amount if currency == 'USD' else (amount / rate).quantize(Decimal('0.0001'))
        if base_amount <= 0:
            return Response({'detail': 'Payment must be greater than zero USD.'}, status=status.HTTP_400_BAD_REQUEST)

        with transaction.atomic():
            customer = Customer.objects.select_for_update().filter(pk=pk, is_active=True).first()
            if not customer:
                return Response({'detail': 'Active customer not found.'}, status=status.HTTP_404_NOT_FOUND)
            if base_amount > customer.current_balance:
                return Response({'detail': 'Payment cannot exceed the customer outstanding balance.'}, status=status.HTTP_400_BAD_REQUEST)
            session = CashSession.objects.filter(operator=request.user, status=CashSessionStatus.OPEN).first()
            payment = CustomerAccountPayment.objects.create(
                customer=customer, received_by=request.user, cash_session=session,
                amount=amount, currency=currency, exchange_rate=rate,
                base_amount=base_amount, method=method,
                reference_code=serializer.validated_data.get('reference_code', ''),
            )
            Customer.objects.filter(pk=customer.pk).update(current_balance=F('current_balance') - base_amount)
            AuditLog.objects.create(
                user=request.user, action='CUSTOMER_ACCOUNT_PAYMENT', entity_type='Customer',
                entity_id=str(customer.pk),
                details={'amount': str(amount), 'base_amount': str(base_amount), 'method': method},
            )
            customer.refresh_from_db(fields=['current_balance'])
        return Response({
            'payment': CustomerAccountPaymentSerializer(payment).data,
            'customer': CustomerSerializer(customer).data,
        }, status=status.HTTP_201_CREATED)



