from decimal import Decimal
from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('products', '0001_initial')]

    operations = [
        migrations.AddField(
            model_name='product',
            name='pack_count',
            field=models.PositiveSmallIntegerField(default=1, help_text='Number of items inside the sellable pack or case'),
        ),
        migrations.AddField(
            model_name='product',
            name='pack_item',
            field=models.CharField(blank=True, default='', help_text='Inner item name, such as bottles or bags', max_length=30),
        ),
        migrations.AddField(
            model_name='product',
            name='pack_size',
            field=models.DecimalField(decimal_places=3, default=Decimal('1.000'), max_digits=10),
        ),
        migrations.AddField(
            model_name='product',
            name='pack_size_unit',
            field=models.CharField(blank=True, default='', help_text='Inner item size unit, such as L or kg', max_length=20),
        ),
    ]


