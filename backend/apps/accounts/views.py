import os
import secrets

from rest_framework import status, viewsets, permissions
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework_simplejwt.views import TokenObtainPairView
from rest_framework_simplejwt.tokens import RefreshToken
from django.contrib.auth import get_user_model
from apps.accounts.serializers import (
    CustomTokenObtainPairSerializer,
    PinLoginSerializer,
    UserSerializer
)
from apps.core.permissions import IsManagerOrAdmin, IsAdministrator
from apps.audit.models import AuditLog
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db import connection, transaction
from django.db.models.deletion import ProtectedError
from django.apps import apps

User = get_user_model()

class CustomTokenObtainPairView(TokenObtainPairView):
    serializer_class = CustomTokenObtainPairSerializer


class PinLoginView(APIView):
    """
    Authenticate cashiers at POS terminals via Operator ID and PIN.
    """
    permission_classes = [permissions.AllowAny]
    serializer_class = PinLoginSerializer

    def post(self, request):
        serializer = PinLoginSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        operator_id = serializer.validated_data['operator_id'].strip().upper()
        pin = serializer.validated_data['pin'].strip()

        # Quick-PIN authentication is only for teller accounts. Management and
        # administrative users must sign in with their username and password.
        candidates = User.objects.filter(
            operator_id__iexact=operator_id,
            role='CASHIER',
            is_active=True,
        )
        user = next((candidate for candidate in candidates if candidate.check_pin(pin)), None)

        if not user:
            return Response(
                {"detail": "Invalid Operator ID or PIN."},
                status=status.HTTP_401_UNAUTHORIZED
            )

        refresh = RefreshToken.for_user(user)
        refresh['username'] = user.username
        refresh['role'] = user.role
        refresh['operator_id'] = user.operator_id or ''
        if user.default_location:
            refresh['location_id'] = str(user.default_location.id)
            refresh['location_code'] = user.default_location.code

        forwarded_for = request.META.get('HTTP_X_FORWARDED_FOR', '')
        ip_address = forwarded_for.split(',')[0].strip() if forwarded_for else request.META.get('REMOTE_ADDR')
        AuditLog.objects.create(
            user=user,
            action='USER_LOGIN',
            entity_type='User',
            entity_id=str(user.pk),
            ip_address=ip_address or None,
            details={
                'role': user.role,
                'method': 'pin',
                'department': user.default_location.department if user.default_location else '',
                'location': user.default_location.code if user.default_location else '',
            },
        )

        return Response({
            'access': str(refresh.access_token),
            'refresh': str(refresh),
            'user': {
                'id': str(user.id),
                'username': user.username,
                'first_name': user.first_name,
                'last_name': user.last_name,
                'role': user.role,
                'operator_id': user.operator_id,
                'default_location': {
                    'id': str(user.default_location.id) if user.default_location else None,
                    'code': user.default_location.code if user.default_location else None,
                    'name': user.default_location.name if user.default_location else None,
                    'department': user.default_location.department if user.default_location else None,
                } if user.default_location else None
            }
        })


class CurrentUserView(APIView):
    permission_classes = [permissions.IsAuthenticated]
    serializer_class = UserSerializer

    def get(self, request):
        serializer = UserSerializer(request.user)
        data = serializer.data
        if request.user.is_superuser:
            data['role'] = 'ADMINISTRATOR'
        location = request.user.default_location
        data['default_location'] = {
            'id': str(location.id), 'code': location.code, 'name': location.name,
            'department': location.department,
        } if location else None
        return Response(data)


class ChangeOwnPasswordView(APIView):
    permission_classes = [IsAdministrator]

    def post(self, request):
        current_password = str(request.data.get('current_password', ''))
        new_password = str(request.data.get('new_password', ''))
        if not request.user.check_password(current_password):
            return Response({'detail': 'The current password is incorrect.'}, status=status.HTTP_400_BAD_REQUEST)
        if current_password == new_password:
            return Response({'detail': 'The new password must be different from the current password.'}, status=status.HTTP_400_BAD_REQUEST)
        try:
            validate_password(new_password, user=request.user)
        except ValidationError as error:
            return Response({'detail': ' '.join(error.messages)}, status=status.HTTP_400_BAD_REQUEST)
        request.user.set_password(new_password)
        request.user.save(update_fields=['password', 'updated_at'])
        return Response({'detail': 'Administrator password changed successfully.'})


class ProductionDataResetView(APIView):
    """One-time production reset, disabled unless a temporary token is configured."""

    permission_classes = [permissions.AllowAny]

    def post(self, request):
        configured = os.environ.get('PRIMECHOICE_PURGE_TOKEN', '')
        provided = request.headers.get('X-Primechoice-Purge-Token', '')
        if not configured or not provided or not secrets.compare_digest(configured, provided):
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        if request.data.get('confirm') != 'CLEAR_ONLINE_BUSINESS_DATA':
            return Response({'detail': 'Reset confirmation is invalid.'}, status=status.HTTP_400_BAD_REQUEST)

        user_table = User._meta.db_table
        system_apps = {'admin', 'auth', 'contenttypes', 'sessions', 'token_blacklist'}
        tables = {
            model._meta.db_table
            for model in apps.get_models(include_auto_created=True)
            if model is not User
            and model._meta.app_label not in system_apps
            and model._meta.db_table != user_table
        }
        superuser_ids = list(User.objects.filter(is_superuser=True).values_list('id', flat=True))
        if not superuser_ids:
            return Response(
                {'detail': 'Reset refused because the production database has no superuser.'},
                status=status.HTTP_409_CONFLICT,
            )

        with transaction.atomic():
            with connection.cursor() as cursor:
                quoted = ', '.join(connection.ops.quote_name(table) for table in sorted(tables))
                if connection.vendor == 'postgresql':
                    cursor.execute(f'TRUNCATE TABLE {quoted} RESTART IDENTITY CASCADE')
                else:
                    cursor.execute('PRAGMA foreign_keys = OFF')
                    for table in sorted(tables):
                        cursor.execute(f'DELETE FROM {connection.ops.quote_name(table)}')
                    cursor.execute('PRAGMA foreign_keys = ON')
            User.objects.filter(is_superuser=False).delete()

            Location = apps.get_model('locations', 'Location')
            for department, name, code in (
                ('GROCERY', 'Grocery Till', 'GROCERY-TILL'),
                ('BUTCHERY', 'Butchery Till', 'BUTCHERY-TILL'),
            ):
                Location.objects.create(
                    name=name,
                    code=code,
                    department=department,
                    location_type='OUTLET',
                    is_active=True,
                )

        remaining_business_rows = sum(
            model.objects.count()
            for model in apps.get_models()
            if model is not User and model._meta.app_label not in system_apps
        )
        return Response({
            'detail': 'Online business data was cleared successfully.',
            'superusers_remaining': User.objects.filter(is_superuser=True).count(),
            'other_users_remaining': User.objects.filter(is_superuser=False).count(),
            'required_locations_remaining': 2,
            'business_rows_remaining': remaining_business_rows,
        })


class ProductionUserResetView(APIView):
    """One-time user reset that preserves all non-user business records."""

    permission_classes = [permissions.AllowAny]

    def post(self, request):
        configured = os.environ.get('PRIMECHOICE_USER_RESET_TOKEN', '')
        provided = request.headers.get('X-Primechoice-User-Reset-Token', '')
        if not configured or not provided or not secrets.compare_digest(configured, provided):
            return Response({'detail': 'Not found.'}, status=status.HTTP_404_NOT_FOUND)
        if request.data.get('confirm') != 'DELETE_ALL_ONLINE_USERS_KEEP_BUSINESS_DATA':
            return Response({'detail': 'Reset confirmation is invalid.'}, status=status.HTTP_400_BAD_REQUEST)

        before = User.objects.count()
        with transaction.atomic():
            User.objects.all().delete()
        return Response({
            'detail': 'All online user accounts were deleted. Business data was preserved.',
            'users_deleted': before,
            'users_remaining': User.objects.count(),
        })


class UserViewSet(viewsets.ModelViewSet):
    queryset = User.objects.all().select_related('default_location')
    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]
    search_fields = ['username', 'first_name', 'last_name', 'operator_id', 'email']
    filterset_fields = ['role', 'default_location', 'is_active']

    def get_queryset(self):
        queryset = super().get_queryset()
        # Superusers are managed only through Django administration and must
        # never appear as editable cashier rows in the POS application.
        if self.action == 'list':
            queryset = queryset.filter(is_superuser=False)
        return queryset

    def get_permissions(self):
        if self.action in ['create', 'update', 'partial_update', 'destroy']:
            return [IsAdministrator()]
        if self.action == 'list':
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]

    def update(self, request, *args, **kwargs):
        if self.get_object().is_superuser:
            return Response(
                {'detail': 'Superuser details cannot be changed through cashier management.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        return super().update(request, *args, **kwargs)

    def destroy(self, request, *args, **kwargs):
        user = self.get_object()
        if user.is_superuser:
            return Response(
                {'detail': 'Superuser accounts cannot be deleted from the application.'},
                status=status.HTTP_400_BAD_REQUEST,
            )
        try:
            user.delete()
        except ProtectedError:
            return Response(
                {
                    'detail': (
                        'This cashier has sales, shifts, payments, expenses, or other historical records. '
                        'Those records must be cleared before the cashier can be permanently deleted.'
                    )
                },
                status=status.HTTP_409_CONFLICT,
            )
        return Response(status=status.HTTP_204_NO_CONTENT)


