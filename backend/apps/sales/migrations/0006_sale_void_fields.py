from django.conf import settings
from django.db import migrations, models
import django.db.models.deletion


class Migration(migrations.Migration):
    dependencies = [
        ('sales', '0005_preserve_sales_when_cashier_deleted'),
        migrations.swappable_dependency(settings.AUTH_USER_MODEL),
    ]

    operations = [
        migrations.AddField(
            model_name='sale', name='void_reason',
            field=models.TextField(blank=True, default=''),
        ),
        migrations.AddField(
            model_name='sale', name='voided_at',
            field=models.DateTimeField(blank=True, null=True),
        ),
        migrations.AddField(
            model_name='sale', name='voided_by',
            field=models.ForeignKey(
                blank=True, null=True, on_delete=django.db.models.deletion.SET_NULL,
                related_name='voided_sales', to=settings.AUTH_USER_MODEL,
            ),
        ),
        migrations.AlterField(
            model_name='sale', name='status',
            field=models.CharField(
                choices=[
                    ('COMPLETED', 'Completed'), ('REFUNDED', 'Refunded'),
                    ('VOIDED', 'Voided'), ('CANCELLED', 'Cancelled'),
                ], default='COMPLETED', db_index=True, max_length=20,
            ),
        ),
    ]
