from rest_framework import serializers, viewsets, permissions
from apps.expenses.models import Expense
from apps.core.permissions import IsManagerOrAdmin
from apps.audit.models import AuditLog

class ExpenseSerializer(serializers.ModelSerializer):
    recorded_by_name = serializers.SerializerMethodField()

    def get_recorded_by_name(self, obj):
        return obj.recorded_by.username if obj.recorded_by_id else 'Deleted user'
    location_name = serializers.ReadOnlyField(source='location.name')
    location_code = serializers.ReadOnlyField(source='location.code')

    class Meta:
        model = Expense
        fields = [
            'id', 'location', 'location_name', 'location_code',
            'recorded_by', 'recorded_by_name', 'category', 'title',
            'amount', 'payment_method', 'date', 'receipt_voucher', 'notes', 'created_at'
        ]
        read_only_fields = ['id', 'recorded_by', 'created_at']

    def create(self, validated_data):
        return Expense.objects.create(
            recorded_by=self.context['request'].user,
            **validated_data
        )


class ExpenseViewSet(viewsets.ModelViewSet):
    queryset = Expense.objects.all().select_related('location', 'recorded_by')
    serializer_class = ExpenseSerializer
    permission_classes = [IsManagerOrAdmin]
    filterset_fields = ['location', 'category', 'date']
    search_fields = ['title', 'receipt_voucher', 'notes']

    def get_permissions(self):
        return [IsManagerOrAdmin()]

    def perform_create(self, serializer):
        expense = serializer.save()
        AuditLog.objects.create(
            user=self.request.user, action='EXPENSE_CREATED', entity_type='Expense', entity_id=str(expense.pk),
            details={'title': expense.title, 'amount': str(expense.amount), 'category': expense.category,
                     'location_code': expense.location.code},
        )

    def perform_update(self, serializer):
        expense = serializer.save()
        AuditLog.objects.create(
            user=self.request.user, action='EXPENSE_UPDATED', entity_type='Expense', entity_id=str(expense.pk),
            details={'title': expense.title, 'amount': str(expense.amount), 'category': expense.category,
                     'location_code': expense.location.code},
        )

    def perform_destroy(self, instance):
        details = {'title': instance.title, 'amount': str(instance.amount), 'category': instance.category,
                   'location_code': instance.location.code}
        expense_id = str(instance.pk)
        instance.delete()
        AuditLog.objects.create(
            user=self.request.user, action='EXPENSE_DELETED', entity_type='Expense', entity_id=expense_id, details=details,
        )



