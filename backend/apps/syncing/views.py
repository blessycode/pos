import json
import uuid
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen
from django.apps import apps
from django.conf import settings
from django.core import serializers
from django.db import transaction
from django.utils import timezone
from rest_framework import permissions, status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.response import Response
from .models import SyncBatchReceipt, SyncEvent, SyncState

DOMAIN_APPS = {
    'accounts', 'audit', 'cash_sessions', 'core', 'customers', 'expenses',
    'inventory', 'locations', 'products', 'purchases', 'sales', 'suppliers', 'transfers',
}

BOOTSTRAP_MODELS = (
    'locations.Location', 'products.Category', 'products.UnitOfMeasurement',
    'accounts.User', 'products.Product', 'customers.Customer', 'suppliers.Supplier',
    'cash_sessions.CashSession', 'purchases.Purchase', 'purchases.PurchaseItem',
    'transfers.StockTransfer', 'transfers.StockTransferItem', 'sales.Sale',
    'sales.SaleItem', 'sales.Payment', 'customers.CustomerAccountPayment',
    'inventory.Inventory', 'inventory.StockMovement', 'expenses.Expense',
    'core.ExchangeRate', 'audit.AuditLog',
)

def _ensure_bootstrap_events(store_id):
    if SyncState.objects.filter(store_id=store_id, last_synced_at__isnull=False).exists() or SyncEvent.objects.exists():
        return
    for label in BOOTSTRAP_MODELS:
        model = apps.get_model(label)
        for instance in model.objects.all().iterator():
            payload = json.loads(serializers.serialize('json', [instance]))[0]
            SyncEvent.objects.create(
                model_label=instance._meta.label_lower,
                operation='UPSERT', object_pk=str(instance.pk), payload=payload,
            )

def _send_batch(events, batch_id):
    body = json.dumps({
        'batch_id': str(batch_id), 'store_id': settings.STORE_ID, 'events': events,
    }, default=str).encode('utf-8')
    request = Request(
        f'{settings.CLOUD_SYNC_URL}/sync/receive/', data=body, method='POST',
        headers={'Content-Type': 'application/json', 'X-Sync-Secret': settings.SYNC_SHARED_SECRET},
    )
    with urlopen(request, timeout=45) as response:
        return json.loads(response.read().decode('utf-8'))

@api_view(['GET', 'POST'])
def sync_now(request):
    if settings.IS_CLOUD:
        return Response({'detail': 'Cloud servers receive sync; they cannot initiate store uploads.'}, status=400)
    if request.user.role != 'ADMINISTRATOR' and not request.user.is_superuser:
        return Response({'detail': 'Administrator access required.'}, status=403)
    state, _ = SyncState.objects.get_or_create(store_id=settings.STORE_ID)
    if request.method == 'GET':
        return Response({
            'pending': SyncEvent.objects.filter(synced_at__isnull=True).count(),
            'last_synced_at': state.last_synced_at,
            'last_record_count': state.last_record_count,
            'last_error': state.last_error,
            'online_configured': bool(settings.CLOUD_SYNC_URL and settings.SYNC_SHARED_SECRET),
        })
    if not settings.CLOUD_SYNC_URL or not settings.SYNC_SHARED_SECRET:
        return Response({'detail': 'Cloud synchronization is not configured on this store server.'}, status=503)
    _ensure_bootstrap_events(settings.STORE_ID)
    total = 0
    try:
        while True:
            events = list(SyncEvent.objects.filter(synced_at__isnull=True).values(
                'event_id', 'model_label', 'operation', 'object_pk', 'payload',
            )[:500])
            if not events:
                break
            batch_id = uuid.uuid4()
            _send_batch(events, batch_id)
            ids = [event['event_id'] for event in events]
            now = timezone.now()
            SyncEvent.objects.filter(event_id__in=ids).update(synced_at=now)
            state.last_batch_id = batch_id
            state.last_synced_at = now
            state.last_record_count = len(events)
            state.last_error = ''
            state.save()
            total += len(events)
    except HTTPError as error:
        message = error.read().decode('utf-8') or str(error)
        state.last_error = message
        state.save(update_fields=['last_error'])
        return Response({'detail': f'Cloud rejected synchronization: {message}', 'synced': total}, status=502)
    except (URLError, TimeoutError) as error:
        state.last_error = str(error)
        state.save(update_fields=['last_error'])
        return Response({'detail': 'Cloud is unreachable. Local operations remain safe and pending.', 'synced': total}, status=503)
    return Response({'detail': 'Synchronization completed.', 'synced': total, 'pending': 0})

@api_view(['POST'])
@permission_classes([permissions.AllowAny])
def sync_receive(request):
    if not settings.IS_CLOUD:
        return Response({'detail': 'Sync receiver is disabled on this store server.'}, status=404)
    if not settings.SYNC_SHARED_SECRET or request.headers.get('X-Sync-Secret') != settings.SYNC_SHARED_SECRET:
        return Response({'detail': 'Invalid sync credentials.'}, status=403)
    try:
        batch_id = uuid.UUID(str(request.data['batch_id']))
    except (KeyError, TypeError, ValueError):
        return Response({'batch_id': ['A valid batch ID is required.']}, status=400)
    receipt = SyncBatchReceipt.objects.filter(batch_id=batch_id).first()
    if receipt:
        return Response({'accepted': receipt.record_count, 'duplicate': True})
    events = request.data.get('events') or []
    try:
        with transaction.atomic():
            for event in events:
                model = apps.get_model(event['model_label'])
                if model._meta.app_label not in DOMAIN_APPS:
                    raise ValueError(f"Unsupported sync model: {event['model_label']}")
                if event['operation'] == 'DELETE':
                    model.objects.filter(pk=event['object_pk']).delete()
                    continue
                for obj in serializers.deserialize('json', json.dumps([event['payload']]), handle_forward_references=True):
                    obj.save()
                    if obj.m2m_data:
                        obj.save_deferred_fields()
            SyncBatchReceipt.objects.create(
                batch_id=batch_id, store_id=request.data.get('store_id', 'unknown'), record_count=len(events),
            )
    except (LookupError, KeyError, ValueError) as error:
        return Response({'detail': str(error)}, status=status.HTTP_400_BAD_REQUEST)
    return Response({'accepted': len(events), 'duplicate': False})
