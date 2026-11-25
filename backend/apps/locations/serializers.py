from rest_framework import serializers, viewsets, permissions
from apps.locations.models import Location

class LocationSerializer(serializers.ModelSerializer):
    class Meta:
        model = Location
        fields = [
            'id', 'name', 'code', 'location_type', 'department',
            'address', 'phone', 'is_active', 'created_at'
        ]
        read_only_fields = ['id', 'created_at']


class LocationViewSet(viewsets.ModelViewSet):
    queryset = Location.objects.all()
    serializer_class = LocationSerializer
    permission_classes = [permissions.IsAuthenticated]
    filterset_fields = ['location_type', 'department', 'is_active']
    search_fields = ['name', 'code', 'address']

    def get_queryset(self):
        queryset = super().get_queryset()
        user = self.request.user
        if user.role == 'CASHIER' and user.default_location_id:
            return queryset.filter(pk=user.default_location_id)
        return queryset



