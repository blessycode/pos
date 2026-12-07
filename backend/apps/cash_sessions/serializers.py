from decimal import Decimal
from django.utils import timezone
from django.db import transaction
from django.db.models import Sum
from rest_framework import serializers, viewsets, permissions, status
from rest_framework.views import APIView
from rest_framework.response import Response
from apps.cash_sessions.models import CashSession, CashSessionStatus
from django.contrib.auth import get_user_model
from apps.locations.models import Location
from apps.sales.models import Sale, PaymentMethod, SaleStatus
from apps.customers.models import CustomerAccountPayment
from apps.audit.models import AuditLog

User = get_user_model()

class CashSessionSerializer(serializers.ModelSerializer):
    operator_name = serializers.SerializerMethodField()
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')
    cash_sales = serializers.SerializerMethodField()
    expected_cash = serializers.SerializerMethodField()

    def get_operator_name(self, obj):
        return obj.operator.username if obj.operator_id else 'Deleted cashier'

    def get_cash_sales(self, obj):
        completed = Sale.objects.filter(cash_session=obj, status=SaleStatus.COMPLETED)
        paid = completed.filter(payments__method__in=[PaymentMethod.CASH_USD, PaymentMethod.CASH_ZWG]).aggregate(total=Sum('payments__base_amount'))['total'] or Decimal('0.0000')
        changes = completed.filter(payments__method__in=[PaymentMethod.CASH_USD, PaymentMethod.CASH_ZWG]).aggregate(total=Sum('change_returned'))['total'] or Decimal('0.0000')
        account_payments = CustomerAccountPayment.objects.filter(
            cash_session=obj,
            method__in=[CustomerAccountPayment.Method.CASH_USD, CustomerAccountPayment.Method.CASH_ZWG],
        ).aggregate(total=Sum('base_amount'))['total'] or Decimal('0.0000')
        return max(Decimal('0.0000'), paid - changes) + account_payments

    def get_expected_cash(self, obj):
        if obj.status == CashSessionStatus.CLOSED and obj.expected_cash is not None:
            return obj.expected_cash
        return obj.opening_float + self.get_cash_sales(obj)

    class Meta:
        model = CashSession
        fields = [
            'id', 'location', 'location_name', 'location_code',
            'operator', 'operator_name', 'till_number',
            'opening_float', 'closing_cash', 'expected_cash',
            'cash_sales', 'variance', 'opened_at', 'closed_at', 'status', 'notes'
        ]
        read_only_fields = ['id', 'opened_at', 'closed_at', 'status']


class CashSessionViewSet(viewsets.ModelViewSet):
    queryset = CashSession.objects.all().select_related('location', 'operator')
    serializer_class = CashSessionSerializer
    permission_classes = [permissions.IsAuthenticated]
    filterset_fields = ['status', 'location', 'operator', 'till_number']
    ordering_fields = ['opened_at']

    def get_queryset(self):
        queryset = super().get_queryset()
        return queryset.filter(operator=self.request.user) if self.request.user.role == 'CASHIER' else queryset


class OpenSessionView(APIView):
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = CashSessionSerializer

    def post(self, request):
        location_id = request.data.get('location_id')
        till_number = request.data.get('till_number', 'TILL-01')
        opening_float = Decimal(str(request.data.get('opening_float', '0.00')))
        operator_id = request.data.get('operator_id')

        # If user has a default location and none was provided
        if not location_id and request.user.default_location:
            location = request.user.default_location
        elif location_id:
            try:
                location = Location.objects.get(id=location_id)
            except Location.DoesNotExist:
                return Response({"detail": "Invalid location ID."}, status=status.HTTP_400_BAD_REQUEST)
        else:
            return Response({"detail": "location_id is required."}, status=status.HTTP_400_BAD_REQUEST)

        if request.user.role == 'CASHIER' and request.user.default_location_id != location.id:
            return Response({"detail": "Cashiers can only open sessions at their assigned location."}, status=status.HTTP_403_FORBIDDEN)

        operator = request.user
        if operator_id:
            if not request.user.is_admin_or_manager:
                return Response({"detail": "Only a manager can open a session for another operator."}, status=status.HTTP_403_FORBIDDEN)
            operator = User.objects.filter(id=operator_id, role='CASHIER', is_active=True).first()
            if not operator:
                return Response({"detail": "Select an active cashier."}, status=status.HTTP_400_BAD_REQUEST)
            if operator.default_location_id != location.id:
                return Response({"detail": "Cashiers can only be assigned to a shift at their authorized outlet."}, status=status.HTTP_400_BAD_REQUEST)
        if opening_float < 0:
            return Response({"detail": "Opening float cannot be negative."}, status=status.HTTP_400_BAD_REQUEST)

        # Check if already has an open session on this till
        active = CashSession.objects.filter(
            location=location,
            operator=operator,
            status=CashSessionStatus.OPEN
        ).first()

        if active:
            serializer = CashSessionSerializer(active)
            return Response({
                "detail": "Session already open for operator.",
                "session": serializer.data
            })

        session = CashSession.objects.create(
            location=location,
            operator=operator,
            till_number=till_number,
            opening_float=opening_float,
            status=CashSessionStatus.OPEN
        )
        AuditLog.objects.create(
            user=request.user, action='TILL_OPENED', entity_type='CashSession', entity_id=str(session.pk),
            details={'operator': operator.username, 'location_code': location.code, 'department': location.department,
                     'till_number': till_number, 'opening_float': str(opening_float)},
        )

        serializer = CashSessionSerializer(session)
        return Response(serializer.data, status=status.HTTP_201_CREATED)


class CloseSessionView(APIView):
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = CashSessionSerializer

    @transaction.atomic
    def post(self, request, pk=None):
        session_id = pk or request.data.get('session_id')
        session = CashSession.objects.select_for_update().filter(
            id=session_id,
            status=CashSessionStatus.OPEN,
        ).first() if session_id else None
        if not session and not session_id:
            # Try finding the active session for the user
            session = CashSession.objects.select_for_update().filter(
                operator=request.user,
                status=CashSessionStatus.OPEN,
            ).first()

        if not session:
            return Response({"detail": "No active open session found to close."}, status=status.HTTP_404_NOT_FOUND)
        if session.operator_id != request.user.id and not request.user.is_admin_or_manager:
            return Response({"detail": "You cannot close another operator's session."}, status=status.HTTP_403_FORBIDDEN)

        closing_cash = Decimal(str(request.data.get('closing_cash', '0.00')))
        if closing_cash < 0:
            return Response({"detail": "Closing cash cannot be negative."}, status=status.HTTP_400_BAD_REQUEST)
        notes = request.data.get('notes', '')

        # Calculate expected cash from sales in this session
        cash_sales = Sale.objects.filter(
            cash_session=session,
            status=SaleStatus.COMPLETED,
            payments__method__in=[PaymentMethod.CASH_USD, PaymentMethod.CASH_ZWG]
        ).aggregate(total_cash=Sum('payments__base_amount'))['total_cash'] or Decimal('0.0000')

        cash_change = Sale.objects.filter(
            cash_session=session,
            status=SaleStatus.COMPLETED,
            payments__method__in=[PaymentMethod.CASH_USD, PaymentMethod.CASH_ZWG]
        ).aggregate(total_change=Sum('change_returned'))['total_change'] or Decimal('0.0000')

        account_cash = CustomerAccountPayment.objects.filter(
            cash_session=session,
            method__in=[CustomerAccountPayment.Method.CASH_USD, CustomerAccountPayment.Method.CASH_ZWG],
        ).aggregate(total=Sum('base_amount'))['total'] or Decimal('0.0000')

        expected_cash = session.opening_float + max(Decimal('0.0000'), cash_sales - cash_change) + account_cash
        variance = closing_cash - expected_cash

        session.closing_cash = closing_cash
        session.expected_cash = expected_cash
        session.variance = variance
        session.status = CashSessionStatus.CLOSED
        session.closed_at = timezone.now()
        session.notes = notes
        session.save()
        AuditLog.objects.create(
            user=request.user, action='TILL_CLOSED', entity_type='CashSession', entity_id=str(session.pk),
            details={'operator': session.operator.username, 'location_code': session.location.code,
                     'department': session.location.department, 'till_number': session.till_number,
                     'closing_cash': str(closing_cash), 'expected_cash': str(expected_cash), 'variance': str(variance)},
        )

        serializer = CashSessionSerializer(session)
        return Response({
            "detail": "Cash session closed successfully.",
            "session": serializer.data
        })


