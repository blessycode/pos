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
        location = request.user.default_location
        data['default_location'] = {
            'id': str(location.id), 'code': location.code, 'name': location.name,
            'department': location.department,
        } if location else None
        return Response(data)


class UserViewSet(viewsets.ModelViewSet):
    queryset = User.objects.all().select_related('default_location')
    serializer_class = UserSerializer
    permission_classes = [permissions.IsAuthenticated]
    search_fields = ['username', 'first_name', 'last_name', 'operator_id', 'email']
    filterset_fields = ['role', 'default_location', 'is_active']

    def get_permissions(self):
        if self.action in ['create', 'update', 'partial_update', 'destroy']:
            return [IsAdministrator()]
        if self.action == 'list':
            return [IsManagerOrAdmin()]
        return [permissions.IsAuthenticated()]


