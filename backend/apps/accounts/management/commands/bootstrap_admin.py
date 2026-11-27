import os
from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand, CommandError


class Command(BaseCommand):
    help = 'Create or update the initial administrator from temporary environment variables.'

    def handle(self, *args, **options):
        username = os.environ.get('BOOTSTRAP_ADMIN_USERNAME', '').strip()
        email = os.environ.get('BOOTSTRAP_ADMIN_EMAIL', '').strip()
        password = os.environ.get('BOOTSTRAP_ADMIN_PASSWORD', '')

        if not username and not password:
            self.stdout.write('Administrator bootstrap skipped (variables not configured).')
            return
        if not username or not password:
            raise CommandError('Set both BOOTSTRAP_ADMIN_USERNAME and BOOTSTRAP_ADMIN_PASSWORD.')
        if len(password) < 12:
            raise CommandError('BOOTSTRAP_ADMIN_PASSWORD must contain at least 12 characters.')

        User = get_user_model()
        user, created = User.objects.get_or_create(username=username)
        user.email = email
        user.role = 'ADMINISTRATOR'
        user.is_active = True
        user.is_staff = True
        user.is_superuser = True
        user.set_password(password)
        user.save()

        action = 'created' if created else 'updated'
        self.stdout.write(self.style.SUCCESS(f'Administrator {action}: {username}'))
