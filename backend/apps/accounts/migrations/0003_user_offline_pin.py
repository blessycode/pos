from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('accounts', '0002_hash_existing_pins')]
    operations = [
        migrations.AddField(model_name='user', name='offline_pin_hash', field=models.CharField(blank=True, default='', max_length=64)),
        migrations.AddField(model_name='user', name='offline_pin_salt', field=models.CharField(blank=True, default='', max_length=64)),
    ]
