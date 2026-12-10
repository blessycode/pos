import os
import secrets

from django.core.management import call_command
from rest_framework import permissions, serializers, status
from rest_framework.response import Response
from rest_framework.views import APIView
from apps.core.models import ExchangeRate
from apps.core.permissions import IsAdministrator
from apps.audit.models import AuditLog


class OperationalDataPruneView(APIView):
    permission_classes = [permissions.AllowAny]
    authentication_classes = []

    def get(self, request):
        expected = os.environ.get('CRON_SECRET', '')
        supplied = request.headers.get('Authorization', '')
        if not expected or not secrets.compare_digest(supplied, f'Bearer {expected}'):
            return Response({'detail': 'Not authorized.'}, status=status.HTTP_401_UNAUTHORIZED)
        call_command('prune_operational_data', days=30, verbosity=0)
        return Response({'detail': 'Operational data cleanup completed.'})


class ExchangeRateSerializer(serializers.ModelSerializer):
    updated_by_name = serializers.ReadOnlyField(source='updated_by.username')

    class Meta:
        model = ExchangeRate
        fields = ['id', 'usd_to_zwg', 'updated_by_name', 'created_at']
        read_only_fields = ['id', 'updated_by_name', 'created_at']

    def validate_usd_to_zwg(self, value):
        if value <= 0:
            raise serializers.ValidationError('Exchange rate must be greater than zero.')
        return value


class ExchangeRateView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def get_permissions(self):
        if self.request.method == 'POST':
            return [IsAdministrator()]
        return [permissions.IsAuthenticated()]

    def get(self, request):
        latest = ExchangeRate.objects.first()
        if not latest:
            return Response({'rate': None, 'updated_at': None, 'updated_by': None})
        return Response({
            'rate': str(latest.usd_to_zwg),
            'updated_at': latest.created_at,
            'updated_by': latest.updated_by.username if latest.updated_by else 'Deleted user',
        })

    def post(self, request):
        serializer = ExchangeRateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        previous = ExchangeRate.objects.first()
        rate = serializer.save(updated_by=request.user)
        AuditLog.objects.create(
            user=request.user, action='EXCHANGE_RATE_UPDATED', entity_type='ExchangeRate', entity_id=str(rate.pk),
            details={'previous_rate': str(previous.usd_to_zwg) if previous else None,
                     'new_rate': str(rate.usd_to_zwg)},
        )
        return Response(ExchangeRateSerializer(rate).data, status=status.HTTP_201_CREATED)


