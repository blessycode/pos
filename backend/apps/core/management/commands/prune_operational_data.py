from datetime import timedelta

from django.core.management import BaseCommand, call_command
from django.utils import timezone

from apps.syncing.models import SyncBatchReceipt, SyncEvent


class Command(BaseCommand):
    help = (
        "Remove expired authentication tokens and old completed sync metadata. "
        "Sales, payments, stock movements, and audit records are never deleted."
    )

    def add_arguments(self, parser):
        parser.add_argument(
            "--days",
            type=int,
            default=30,
            help="Keep completed sync metadata for this many days (default: 30).",
        )
        parser.add_argument(
            "--dry-run",
            action="store_true",
            help="Show what would be removed without changing the database.",
        )

    def handle(self, *args, **options):
        days = options["days"]
        if days < 1:
            self.stderr.write(self.style.ERROR("--days must be at least 1."))
            return

        cutoff = timezone.now() - timedelta(days=days)
        events = SyncEvent.objects.filter(
            synced_at__isnull=False,
            synced_at__lt=cutoff,
        )
        receipts = SyncBatchReceipt.objects.filter(received_at__lt=cutoff)
        event_count = events.count()
        receipt_count = receipts.count()

        if options["dry_run"]:
            self.stdout.write(
                f"Would remove {event_count} completed sync events and "
                f"{receipt_count} sync batch receipts."
            )
            return

        events.delete()
        receipts.delete()
        call_command("flushexpiredtokens", verbosity=0)
        self.stdout.write(self.style.SUCCESS(
            f"Removed {event_count} completed sync events and "
            f"{receipt_count} sync batch receipts; expired JWT records cleared."
        ))
