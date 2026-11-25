import uuid
from django.db import models

class SyncEvent(models.Model):
    event_id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    model_label = models.CharField(max_length=120)
    operation = models.CharField(max_length=10, choices=[('UPSERT', 'Upsert'), ('DELETE', 'Delete')])
    object_pk = models.CharField(max_length=120)
    payload = models.JSONField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    synced_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ('created_at', 'event_id')
        indexes = [models.Index(fields=('synced_at', 'created_at'), name='syncing_syn_synced__58c2e3_idx')]

class SyncBatchReceipt(models.Model):
    batch_id = models.UUIDField(primary_key=True, editable=False)
    store_id = models.CharField(max_length=120)
    record_count = models.PositiveIntegerField(default=0)
    received_at = models.DateTimeField(auto_now_add=True)

class SyncState(models.Model):
    store_id = models.CharField(max_length=120, unique=True)
    last_batch_id = models.UUIDField(null=True, blank=True)
    last_synced_at = models.DateTimeField(null=True, blank=True)
    last_record_count = models.PositiveIntegerField(default=0)
    last_error = models.TextField(blank=True, default='')
