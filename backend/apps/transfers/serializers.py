from rest_framework import serializers, viewsets, permissions, status
from rest_framework.decorators import action
from rest_framework.response import Response
from apps.transfers.models import StockTransfer, StockTransferItem, TransferStatus
from apps.transfers.services import (
    generate_transfer_number,
    dispatch_stock_transfer,
    receive_stock_transfer
)
from apps.products.models import Product
from apps.locations.models import Location
from apps.core.permissions import IsInventoryOperator

class StockTransferItemSerializer(serializers.ModelSerializer):
    product_name = serializers.ReadOnlyField(source='product.name')
    product_sku = serializers.ReadOnlyField(source='product.sku')
    product_unit = serializers.ReadOnlyField(source='product.unit.short_code')

    class Meta:
        model = StockTransferItem
        fields = [
            'id', 'product', 'product_name', 'product_sku', 'product_unit',
            'quantity_requested', 'quantity_sent', 'quantity_received'
        ]
        read_only_fields = ['id', 'quantity_sent', 'quantity_received']


class StockTransferSerializer(serializers.ModelSerializer):
    items = StockTransferItemSerializer(many=True, required=False)
    source_location_name = serializers.ReadOnlyField(source='source_location.name')
    source_location_code = serializers.ReadOnlyField(source='source_location.code')
    destination_location_name = serializers.ReadOnlyField(source='destination_location.name')
    destination_location_code = serializers.ReadOnlyField(source='destination_location.code')
    requested_by_name = serializers.ReadOnlyField(source='requested_by.username')
    dispatched_by_name = serializers.ReadOnlyField(source='dispatched_by.username')
    received_by_name = serializers.ReadOnlyField(source='received_by.username')

    class Meta:
        model = StockTransfer
        fields = [
            'id', 'transfer_number', 'source_location', 'source_location_name',
            'source_location_code', 'destination_location', 'destination_location_name',
            'destination_location_code', 'status', 'requested_by', 'requested_by_name',
            'dispatched_by', 'dispatched_by_name', 'received_by', 'received_by_name',
            'dispatched_at', 'received_at', 'notes', 'items', 'created_at'
        ]
        read_only_fields = ['id', 'transfer_number', 'status', 'created_at']

    def create(self, validated_data):
        items_data = self.context['request'].data.get('items', [])
        validated_data.pop('items', None)
        source = validated_data['source_location']
        destination = validated_data['destination_location']

        transfer_number = generate_transfer_number(source, destination)
        transfer = StockTransfer.objects.create(
            transfer_number=transfer_number,
            requested_by=self.context['request'].user,
            **validated_data
        )

        for item_data in items_data:
            StockTransferItem.objects.create(
                transfer=transfer,
                product_id=item_data.get('product_id', item_data.get('product')),
                quantity_requested=item_data['quantity_requested']
            )

        return transfer


class StockTransferViewSet(viewsets.ModelViewSet):
    queryset = StockTransfer.objects.all().select_related(
        'source_location', 'destination_location', 'requested_by', 'dispatched_by', 'received_by'
    ).prefetch_related('items__product', 'items__product__unit')
    serializer_class = StockTransferSerializer
    permission_classes = [IsInventoryOperator]
    filterset_fields = ['status', 'source_location', 'destination_location']
    search_fields = ['transfer_number', 'notes']

    @action(detail=True, methods=['post'], url_path='dispatch')
    def dispatch_transfer(self, request, pk=None):
        transfer = self.get_object()
        try:
            updated_transfer = dispatch_stock_transfer(transfer, request.user)
            return Response(self.get_serializer(updated_transfer).data)
        except Exception as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)

    @action(detail=True, methods=['post'])
    def receive(self, request, pk=None):
        transfer = self.get_object()
        items_map = request.data.get('received_quantities', {})
        try:
            updated_transfer = receive_stock_transfer(transfer, request.user, items_map)
            return Response(self.get_serializer(updated_transfer).data)
        except Exception as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)



