from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('sales', '0002_sale_sale_type')]

    operations = [
        migrations.AddField(
            model_name='sale',
            name='customer_name',
            field=models.CharField(blank=True, db_index=True, default='', max_length=200),
        ),
    ]


