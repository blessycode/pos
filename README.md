# Prime Choice POS

Flutter client and Django REST backend for Prime Choice Grocery & Butchery. Runtime data is server-owned; the app clears its in-memory state at launch and does not ship usable example credentials.

## Backend

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver 0.0.0.0:8000
```

The database starts empty. Create real locations, users, categories, units, products, and inventory through Django/API administration. A cashier PIN must be stored with `user.set_pin(...)`; never store a raw PIN. No schema from another backend is required or modified because none was present in this workspace.

## Flutter

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1
```

Use `10.0.2.2` instead of `localhost` on the Android emulator. Use the host machine's LAN address for physical devices. iOS simulator, Windows, Linux, macOS, and web can normally use `localhost` when Django runs on the same machine. For production, disable permissive development CORS and provide explicit HTTPS origins.

Authentication supports Django username/password and hyphenated operator-ID/PIN sign-in. JWT access and refresh tokens use platform secure storage. Checkout is confirmed only after Django commits the sale, payment, and inventory deduction.

## Checks

```powershell
cd backend
python manage.py check
python manage.py test

cd ..
flutter analyze
flutter test
```

The API base URL is build-configurable and contains no committed production secret.

## Offline tills and cloud synchronization

Offline mode uses one Django edge server on the shop LAN with SQLite. Every till must point `API_BASE_URL` to that machine's LAN address, for example `http://192.168.1.20:8000/api/v1`. Do not run an independent SQLite database on every till: tills must share the edge server so checkout locking and stock quantities remain consistent while the internet is unavailable.

The edge server records every business create, update, and delete in a transactional `SyncEvent` outbox. Administrators can press the cloud-upload icon in the management header. Sync uploads pending events in order to the cloud endpoint, where batch IDs make retries idempotent. Network failures do not mark local events as synced.

Local edge environment:

```powershell
$env:IS_CLOUD='0'
$env:CLOUD_SYNC_URL='https://primechoice-utju.vercel.app/api/v1'
$env:SYNC_SHARED_SECRET='<same secret configured in Vercel>'
$env:STORE_ID='prime-choice-main'
cd backend
python manage.py migrate
python manage.py runserver 0.0.0.0:8000
```

Cloud environment uses `DATABASE_URL`/`POSTGRES_URL`, `IS_CLOUD=1`, and the same `SYNC_SHARED_SECRET`. SQLite is never used for persistent data inside Vercel because function filesystems are ephemeral. PostgreSQL is the authoritative consolidated cloud database; the store SQLite database is authoritative for store operations until synchronization succeeds.

Important operational rule: tills can continue sharing the LAN edge server during an internet outage, but the LAN server and router must remain powered. Back up `backend/db.sqlite3` regularly and use a UPS for the edge machine and network equipment.
