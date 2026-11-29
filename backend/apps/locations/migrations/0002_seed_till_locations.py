from django.db import migrations


def seed_till_locations(apps, schema_editor):
    Location = apps.get_model('locations', 'Location')
    defaults = (
        ('GROCERY', 'Grocery Till', 'GROCERY-TILL'),
        ('BUTCHERY', 'Butchery Till', 'BUTCHERY-TILL'),
    )
    for department, name, code in defaults:
        if not Location.objects.filter(department=department, is_active=True).exists():
            Location.objects.create(
                name=name,
                code=code,
                department=department,
                location_type='OUTLET',
                is_active=True,
            )


class Migration(migrations.Migration):
    dependencies = [
        ('locations', '0001_initial'),
        ('syncing', '0001_initial'),
    ]
    operations = [migrations.RunPython(seed_till_locations, migrations.RunPython.noop)]
