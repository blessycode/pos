import json
from django.conf import settings
from django.core import serializers
from django.db.models.signals import post_delete, post_save
from django.dispatch import receiver
from .models import SyncEvent

DOMAIN_APPS = {
    'accounts', 'audit', 'cash_sessions', 'core', 'customers', 'expenses',
    'inventory', 'locations', 'products', 'purchases', 'sales', 'suppliers', 'transfers',
}

def _tracked(sender):
    return sender._meta.app_label in DOMAIN_APPS and not sender._meta.abstract

@receiver(post_save)
def record_upsert(sender, instance, raw=False, **kwargs):
    if settings.IS_CLOUD or raw or not _tracked(sender):
        return
    payload = json.loads(serializers.serialize('json', [instance]))[0]
    SyncEvent.objects.create(
        model_label=instance._meta.label_lower,
        operation='UPSERT',
        object_pk=str(instance.pk),
        payload=payload,
    )

@receiver(post_delete)
def record_delete(sender, instance, **kwargs):
    if settings.IS_CLOUD or not _tracked(sender):
        return
    SyncEvent.objects.create(
        model_label=instance._meta.label_lower,
        operation='DELETE',
        object_pk=str(instance.pk),
    )
