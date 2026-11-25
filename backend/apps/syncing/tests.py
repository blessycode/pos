import uuid
from django.test import override_settings
from rest_framework.test import APITestCase
from apps.products.models import Category
from .models import SyncBatchReceipt, SyncEvent

class OfflineSyncTests(APITestCase):
    def test_domain_writes_create_pending_outbox_events(self):
        category = Category.objects.create(name='Dry Goods', code='DRY', department='GROCERY')
        event = SyncEvent.objects.filter(model_label='products.category', object_pk=str(category.pk)).latest('created_at')
        self.assertEqual(event.operation, 'UPSERT')
        self.assertIsNone(event.synced_at)

    @override_settings(IS_CLOUD=True, SYNC_SHARED_SECRET='test-secret')
    def test_cloud_batch_retries_are_idempotent(self):
        category = Category.objects.create(name='Meat', code='MEAT', department='BUTCHERY')
        event = {
            'event_id': str(uuid.uuid4()), 'model_label': 'products.category',
            'operation': 'UPSERT', 'object_pk': str(category.pk),
            'payload': {'model': 'products.category', 'pk': str(category.pk), 'fields': {
                'name': 'Fresh Meat', 'code': 'MEAT', 'department': 'BUTCHERY',
                'description': '', 'is_active': True,
                'created_at': category.created_at.isoformat(), 'updated_at': category.updated_at.isoformat(),
            }},
        }
        batch_id = str(uuid.uuid4())
        body = {'batch_id': batch_id, 'store_id': 'test-store', 'events': [event]}
        first = self.client.post('/api/v1/sync/receive/', body, format='json', HTTP_X_SYNC_SECRET='test-secret')
        second = self.client.post('/api/v1/sync/receive/', body, format='json', HTTP_X_SYNC_SECRET='test-secret')
        self.assertEqual(first.status_code, 200)
        self.assertFalse(first.data['duplicate'])
        self.assertTrue(second.data['duplicate'])
        self.assertEqual(SyncBatchReceipt.objects.filter(batch_id=batch_id).count(), 1)
        category.refresh_from_db()
        self.assertEqual(category.name, 'Fresh Meat')
