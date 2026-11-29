from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [('sales', '0003_sale_customer_name')]
    operations = [
        migrations.AddField(model_name='sale', name='client_created_at', field=models.DateTimeField(blank=True, null=True)),
    ]
