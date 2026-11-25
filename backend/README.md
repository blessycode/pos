# Prime Choice Retail & Central Inventory - Django REST API Backend

For production deployment on Vercel with Neon or Supabase PostgreSQL, see the repository's [`DEPLOYMENT.md`](../DEPLOYMENT.md).

Enterprise Django REST API backend for Prime Choice (Harare, Zimbabwe), powering:
1. **Central Warehouse** (`CENTRAL_WH`)
2. **Prime Choice Grocery 1** (`GROCERY_TS_1`)
3. **Prime Choice Grocery 2** (`GROCERY_TS_2`)
4. **Prime Choice Butchery** (`BUTCHERY_MAIN`)

## Offline edge and cloud sync

All tills in a store connect to one Django server on the shop LAN. That server uses SQLite, so tills continue sharing stock, shifts, customers, sales, purchases, transfers, and expenses without internet. Do not create an independent SQLite database per till.

Every committed domain write is recorded transactionally in `syncing.SyncEvent`. `POST /api/v1/sync/` uploads all pending changes in batches. The PostgreSQL receiver stores batch IDs so retries cannot duplicate operations; failed uploads remain pending locally.

Cloud configuration uses `DATABASE_URL`, `IS_CLOUD=True`, and `SYNC_SHARED_SECRET`. The edge server uses `DATABASE_URL=sqlite:///db.sqlite3`, `IS_CLOUD=False`, `CLOUD_SYNC_URL`, the same shared secret, and a stable `STORE_ID`. See `.env.example` for the complete configuration.

---

## 1. Quickstart

### Activate Virtual Environment
```bash
# Windows PowerShell
.\backend\venv\Scripts\Activate.ps1

# Linux / macOS
source backend/venv/bin/activate
```

### Install Dependencies
```bash
pip install -r backend/requirements.txt
```

### Configure Environment Variables (`backend/.env`)
Create `backend/.env` for local development:
```env
DEBUG=True
SECRET_KEY=local-development-key-only
# For Local PostgreSQL (database created in pgAdmin):
DATABASE_URL=postgres://postgres:YOUR_PASSWORD@127.0.0.1:5432/primechoice
# For Supabase PostgreSQL:
# DATABASE_URL=postgres://postgres:[YOUR-PASSWORD]@db.[YOUR-PROJECT-REF].supabase.co:5432/postgres
```

### Apply Migrations
```bash
python backend/manage.py migrate
```

### Create the First Administrator
```bash
python backend/manage.py createsuperuser
```
The database intentionally starts empty. Create real locations, categories, units, products, inventory, and teller accounts through the authenticated API or Django administration. No example accounts or catalogue records are installed.

### Run Server
```bash
python backend/manage.py runserver 8000
```

---

## 2. No Default Credentials

No username, password, PIN, or operator account is created automatically. Provision the first administrator with `createsuperuser`, then create real teller accounts through the application.

---

## 3. Core REST API Endpoints

- **Authentication**:
  - `POST /api/v1/auth/token/` - JWT login (username & password)
  - `POST /api/v1/auth/pin-login/` - POS Teller PIN login (Operator ID + PIN)
  - `GET /api/v1/auth/me/` - Current user profile & outlet
- **POS Operations**:
  - `POST /api/v1/sales/checkout/` - Atomic checkout with idempotency and stock deduction
  - `POST /api/v1/cash-sessions/open/` - Open register shift with float
  - `POST /api/v1/cash-sessions/close/` - Close register shift with cash count
- **Inventory & Multi-Outlet Transfers**:
  - `GET /api/v1/inventory/` - Location stock balances
  - `GET /api/v1/stock-movements/` - Complete audit movement ledger
  - `POST /api/v1/inventory/adjust/` - Authorized stock reconciliation
  - `POST /api/v1/transfers/{id}/dispatch/` - Central WH dispatch to outlet
  - `POST /api/v1/transfers/{id}/receive/` - Outlet goods receipt
  - `POST /api/v1/purchases/{id}/receive/` - Supplier purchase receipt at Central WH
- **Reports & Data Exports**:
  - `GET /api/v1/reports/daily-sales/` - Sales aggregated by outlet and payment method
  - `GET /api/v1/reports/stock-valuation/` - Cost vs. Retail valuation
  - `GET /api/v1/reports/low-stock/` - Automated reorder alerts
  - `GET /api/v1/exports/sales/excel/` - Excel export (`.xlsx`)
  - `GET /api/v1/exports/inventory/excel/` - Excel inventory sheet (`.xlsx`)
  - `GET /api/v1/exports/receipts/{receipt_number}/pdf/` - PDF thermal receipt (`.pdf`)
- **API Documentation**:
  - Swagger UI: `http://localhost:8000/api/docs/swagger/`
  - ReDoc: `http://localhost:8000/api/docs/redoc/`
  - Admin Panel: `http://localhost:8000/admin/`



