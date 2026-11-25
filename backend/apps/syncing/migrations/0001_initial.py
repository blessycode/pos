import uuid
from django.db import migrations, models

class Migration(migrations.Migration):
    initial = True
    dependencies = []
    operations = [
        migrations.CreateModel(
            name='SyncBatchReceipt',
            fields=[
                ('batch_id', models.UUIDField(editable=False, primary_key=True, serialize=False)),
                ('store_id', models.CharField(max_length=120)),
                ('record_count', models.PositiveIntegerField(default=0)),
                ('received_at', models.DateTimeField(auto_now_add=True)),
            ],
        ),
        migrations.CreateModel(
            name='SyncState',
            fields=[
                ('id', models.BigAutoField(auto_created=True, primary_key=True, serialize=False, verbose_name='ID')),
                ('store_id', models.CharField(max_length=120, unique=True)),
                ('last_batch_id', models.UUIDField(blank=True, null=True)),
                ('last_synced_at', models.DateTimeField(blank=True, null=True)),
                ('last_record_count', models.PositiveIntegerField(default=0)),
                ('last_error', models.TextField(blank=True, default='')),
            ],
        ),
        migrations.CreateModel(
            name='SyncEvent',
            fields=[
                ('event_id', models.UUIDField(default=uuid.uuid4, editable=False, primary_key=True, serialize=False)),
                ('model_label', models.CharField(max_length=120)),
                ('operation', models.CharField(choices=[('UPSERT', 'Upsert'), ('DELETE', 'Delete')], max_length=10)),
                ('object_pk', models.CharField(max_length=120)),
                ('payload', models.JSONField(blank=True, null=True)),
                ('created_at', models.DateTimeField(auto_now_add=True)),
                ('synced_at', models.DateTimeField(blank=True, null=True)),
            ],
            options={'ordering': ('created_at', 'event_id')},
        ),
        migrations.AddIndex(model_name='syncevent', index=models.Index(fields=['synced_at', 'created_at'], name='syncing_syn_synced__58c2e3_idx')),
    ]
