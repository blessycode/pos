from rest_framework import serializers
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer
from django.contrib.auth import get_user_model
from apps.locations.models import Location
from apps.audit.models import AuditLog

User = get_user_model()

class CustomTokenObtainPairSerializer(TokenObtainPairSerializer):
    @classmethod
    def get_token(cls, user):
        token = super().get_token(user)
        token['username'] = user.username
        token['role'] = user.role
        token['operator_id'] = user.operator_id or ''
        if user.default_location:
            token['location_id'] = str(user.default_location.id)
            token['location_code'] = user.default_location.code
        return token

    def validate(self, attrs):
        data = super().validate(attrs)
        request = self.context.get('request')
        forwarded_for = request.META.get('HTTP_X_FORWARDED_FOR', '') if request else ''
        ip_address = forwarded_for.split(',')[0].strip() if forwarded_for else (
            request.META.get('REMOTE_ADDR') if request else None
        )
        AuditLog.objects.create(
            user=self.user,
            action='USER_LOGIN',
            entity_type='User',
            entity_id=str(self.user.pk),
            ip_address=ip_address or None,
            details={'role': self.user.role, 'method': 'password'},
        )
        data['user'] = {
            'id': str(self.user.id),
            'username': self.user.username,
            'first_name': self.user.first_name,
            'last_name': self.user.last_name,
            'role': self.user.role,
            'operator_id': self.user.operator_id,
            'default_location': {
                'id': str(self.user.default_location.id) if self.user.default_location else None,
                'code': self.user.default_location.code if self.user.default_location else None,
                'name': self.user.default_location.name if self.user.default_location else None,
                'department': self.user.default_location.department if self.user.default_location else None,
            } if self.user.default_location else None
        }
        return data


class UserSerializer(serializers.ModelSerializer):
    default_location_name = serializers.ReadOnlyField(source='default_location.name')
    default_location_code = serializers.ReadOnlyField(source='default_location.code')
    password = serializers.CharField(write_only=True, required=False, min_length=10)
    pin = serializers.CharField(write_only=True, required=False, allow_blank=True)

    class Meta:
        model = User
        fields = [
            'id', 'username', 'first_name', 'last_name', 'email',
            'role', 'operator_id', 'phone', 'default_location',
            'default_location_name', 'default_location_code', 'is_active',
            'created_at', 'password', 'pin', 'is_superuser', 'is_staff'
        ]
        read_only_fields = ['id', 'created_at', 'is_superuser', 'is_staff']

    def validate(self, attrs):
        role = attrs.get('role', getattr(self.instance, 'role', 'CASHIER'))
        if self.instance is None and role == 'CASHIER':
            operator_id = attrs.get('operator_id', '').strip()
            pin = attrs.get('pin', '')
            if not operator_id:
                raise serializers.ValidationError({'operator_id': 'An operator ID is required for cashier sign-in.'})
            if not pin or not pin.isdigit() or not 4 <= len(pin) <= 8:
                raise serializers.ValidationError({'pin': 'Cashier PIN must contain 4 to 8 digits.'})
        elif 'pin' in attrs:
            pin = attrs.get('pin', '')
            if pin and (not pin.isdigit() or not 4 <= len(pin) <= 8):
                raise serializers.ValidationError({'pin': 'Cashier PIN must contain 4 to 8 digits.'})
        if self.instance is not None and attrs.get('is_active') is False:
            from apps.cash_sessions.models import CashSession, CashSessionStatus
            if CashSession.objects.filter(
                operator=self.instance,
                status=CashSessionStatus.OPEN,
            ).exists():
                raise serializers.ValidationError({
                    'is_active': 'Close this cashier\'s open shift before deleting the account.'
                })
        return attrs

    def create(self, validated_data):
        password = validated_data.pop('password', None)
        pin = validated_data.pop('pin', '')
        if not password:
            raise serializers.ValidationError({'password': 'Set a password for the new user.'})
        user = User(**validated_data)
        user.set_password(password)
        user.set_pin(pin)
        user.save()
        return user

    def update(self, instance, validated_data):
        password = validated_data.pop('password', None)
        pin = validated_data.pop('pin', None)
        for field, value in validated_data.items():
            setattr(instance, field, value)
        if password:
            instance.set_password(password)
        if pin is not None:
            instance.set_pin(pin)
        instance.save()
        return instance


class PinLoginSerializer(serializers.Serializer):
    operator_id = serializers.CharField(required=True)
    pin = serializers.CharField(required=True)



