import uuid
import hashlib
import secrets
from django.contrib.auth.models import AbstractUser
from django.contrib.auth.hashers import check_password, is_password_usable, make_password
from django.db import models
from apps.core.models import UUIDModel, TimeStampedModel

class RoleChoices(models.TextChoices):
    ADMINISTRATOR = 'ADMINISTRATOR', 'Administrator'
    MANAGER = 'MANAGER', 'Store Manager'
    WAREHOUSE_OFFICER = 'WAREHOUSE_OFFICER', 'Warehouse Officer'
    CASHIER = 'CASHIER', 'Cashier / Teller'
    MANAGEMENT = 'MANAGEMENT', 'Executive Management'

class User(AbstractUser, UUIDModel, TimeStampedModel):
    operator_id = models.CharField(
        max_length=50,
        unique=True,
        null=True,
        blank=True,
        db_index=True,
        help_text="Unique operator identifier used at POS registers (e.g. GRC-01, BUTCH-01, ADMIN)"
    )
    role = models.CharField(
        max_length=30,
        choices=RoleChoices.choices,
        default=RoleChoices.CASHIER,
        db_index=True
    )
    default_location = models.ForeignKey(
        'locations.Location',
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='assigned_users'
    )
    phone = models.CharField(max_length=50, blank=True, default='')
    pin = models.CharField(
        max_length=128,
        blank=True,
        default='',
        help_text="Optional POS Quick PIN for teller shifts"
    )
    offline_pin_salt = models.CharField(max_length=64, blank=True, default='')
    offline_pin_hash = models.CharField(max_length=64, blank=True, default='')

    class Meta:
        ordering = ['username']
        verbose_name = 'User'
        verbose_name_plural = 'Users'

    def set_pin(self, raw_pin):
        self.pin = make_password(raw_pin) if raw_pin else ''
        if raw_pin:
            self.offline_pin_salt = secrets.token_hex(16)
            self.offline_pin_hash = hashlib.pbkdf2_hmac(
                'sha256', raw_pin.encode(), bytes.fromhex(self.offline_pin_salt), 120000
            ).hex()
        else:
            self.offline_pin_salt = ''
            self.offline_pin_hash = ''

    def check_pin(self, raw_pin):
        return bool(self.pin and check_password(raw_pin, self.pin))

    def save(self, *args, **kwargs):
        # A Django superuser is always an application administrator. Keeping
        # these flags aligned prevents it from appearing in cashier workflows.
        if self.is_superuser:
            self.role = RoleChoices.ADMINISTRATOR
            self.is_staff = True
        # PINs are credentials too; never persist them as readable text.
        if self.pin and not is_password_usable(self.pin):
            self.pin = make_password(self.pin)
        else:
            try:
                from django.contrib.auth.hashers import identify_hasher
                identify_hasher(self.pin)
            except (ValueError, TypeError):
                if self.pin:
                    self.pin = make_password(self.pin)
        return super().save(*args, **kwargs)

    def __str__(self):
        full_name = self.get_full_name()
        display = full_name if full_name else self.username
        return f"{display} [{self.get_role_display()}]"

    @property
    def is_admin_or_manager(self):
        return self.role in [RoleChoices.ADMINISTRATOR, RoleChoices.MANAGER, RoleChoices.MANAGEMENT] or self.is_superuser



