from django.db import migrations


def align_superuser_roles(apps, schema_editor):
    User = apps.get_model('accounts', 'User')
    User.objects.filter(is_superuser=True).update(
        role='ADMINISTRATOR',
        is_staff=True,
        is_active=True,
    )


class Migration(migrations.Migration):
    dependencies = [
        ('accounts', '0003_user_offline_pin'),
    ]

    operations = [
        migrations.RunPython(align_superuser_roles, migrations.RunPython.noop),
    ]
