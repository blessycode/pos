from decimal import Decimal
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class Category(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=100, unique=True)
    code = models.CharField(max_length=50, unique=True, db_index=True)
    department = models.CharField(
        max_length=30,
        choices=[
            ('GROCERY', 'Grocery'),
            ('BUTCHERY', 'Butchery'),
            ('GENERAL', 'General'),
        ],
        default='GROCERY'
    )
    description = models.TextField(blank=True, default='')
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['name']
        verbose_name = 'Product Category'
        verbose_name_plural = 'Product Categories'

    def __str__(self):
        return f"{self.name} ({self.get_department_display()})"


class UnitOfMeasurement(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=50) # Kilogram, Litre, Bottle, Piece, Bag, Pack
    short_code = models.CharField(max_length=20, unique=True) # kg, L, btl, pc, bag, pkt
    allow_decimals = models.BooleanField(default=False) # True for weight/volume (e.g. butchery kg)

    class Meta:
        ordering = ['name']
        verbose_name = 'Unit of Measurement'
        verbose_name_plural = 'Units of Measurement'

    def __str__(self):
        return f"{self.name} ({self.short_code})"


class Product(UUIDModel, TimeStampedModel):
    name = models.CharField(max_length=200, db_index=True)
    sku = models.CharField(max_length=60, unique=True, db_index=True)
    barcode = models.CharField(max_length=100, blank=True, null=True, db_index=True)
    plu = models.CharField(max_length=30, blank=True, null=True, db_index=True)
    category = models.ForeignKey(Category, on_delete=models.PROTECT, related_name='products')
    unit = models.ForeignKey(UnitOfMeasurement, on_delete=models.PROTECT, related_name='products')
    department = models.CharField(
        max_length=30,
        choices=[
            ('GROCERY', 'Grocery'),
            ('BUTCHERY', 'Butchery'),
            ('BOTH', 'Both'),
        ],
        default='GROCERY'
    )
    cost_price = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    retail_price = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('0.0000'))
    wholesale_price = models.DecimalField(max_digits=18, decimal_places=4, null=True, blank=True)
    tax_rate = models.DecimalField(
        max_digits=5,
        decimal_places=2,
        default=Decimal('0.00'),
        help_text="Standard Zimbabwe VAT is 0.00% or 15.00%"
    )
    is_weighed = models.BooleanField(
        default=False,
        help_text="True for butchery scale items sold by kg/g"
    )
    pack_count = models.PositiveSmallIntegerField(default=1, help_text='Number of items inside the sellable pack or case')
    pack_item = models.CharField(max_length=30, blank=True, default='', help_text='Inner item name, such as bottles or bags')
    pack_size = models.DecimalField(max_digits=10, decimal_places=3, default=Decimal('1.000'))
    pack_size_unit = models.CharField(max_length=20, blank=True, default='', help_text='Inner item size unit, such as L or kg')
    reorder_threshold = models.DecimalField(max_digits=18, decimal_places=4, default=Decimal('10.0000'))
    image_url = models.URLField(blank=True, default='')
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ['name']
        verbose_name = 'Product'
        verbose_name_plural = 'Products'
        indexes = [
            models.Index(fields=['sku']),
            models.Index(fields=['barcode']),
            models.Index(fields=['plu']),
            models.Index(fields=['name']),
        ]

    def __str__(self):
        return f"{self.name} [{self.sku}]"



