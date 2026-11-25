from django.contrib.auth.hashers import identify_hasher, make_password
from django.db import migrations


def hash_existing_pins(apps, schema_editor):
    User = apps.get_model('accounts', 'User')
    for user in User.objects.exclude(pin='').iterator():
        try:
            identify_hasher(user.pin)
        except (ValueError, TypeError):
            user.pin = make_password(user.pin)
            user.save(update_fields=['pin'])


class Migration(migrations.Migration):
    dependencies = [('accounts', '0001_initial')]

    operations = [migrations.RunPython(hash_existing_pins, migrations.RunPython.noop)]


