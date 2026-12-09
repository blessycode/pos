# SoftSynq POS: Mass Deployment and Commercialization Plan

## 1. Purpose

This document defines what is required to turn the current Prime Choice POS application into a product that can be sold to many independent businesses and shops.

The intended product must support businesses such as:

- A single grocery tuckshop
- A butchery
- A grocery and butchery business
- A wholesaler with retail and wholesale pricing
- A business with several branches and a central warehouse
- A shop with one till or several tills

Each customer must be able to configure their own business name, logo, receipt details, branches, departments, users, products, payment methods and operating rules without seeing another customer's data.

## 2. Current position

The current application is a strong working foundation for one business. It already includes:

- Flutter Android application
- Django REST API
- PostgreSQL-compatible backend
- Administrator, manager, warehouse officer and cashier roles
- Product and inventory management
- Retail and wholesale pricing
- Sales, receipts, PDF export and thermal printing
- Offline cashier login and queued offline sales
- Held sales
- Cash sessions
- Expenses, suppliers, purchases and transfers
- Reports, analytics and top-selling products
- Audit trail
- Receipt voiding with stock reversal

However, the current build is still specifically configured for Prime Choice:

- Prime Choice branding and contact details are embedded in receipt code.
- The application assumes Grocery, Butchery and Warehouse departments.
- Several screens contain fixed Grocery and Butchery filters and till buttons.
- Database records do not currently belong to a tenant/business.
- A user on the shared backend can potentially query records belonging to the same installation because there is no business-level data boundary.
- The current application package is named `pos` and needs commercial product identity, versioning and release signing.

Therefore, the current backend must **not** be shared by unrelated paying customers until tenant isolation is implemented.

## 3. Safe ways to sell the product

### Option A: Dedicated installation per customer

Deploy a separate backend and database for every customer.

Advantages:

- Safest short-term route to market
- Strong separation between customers
- Requires fewer code changes before the first sales
- One customer's outage or configuration does not directly expose another customer's data

Disadvantages:

- More deployments, databases and environment variables to maintain
- Updates must be rolled out to every customer
- Higher operational cost as the customer count grows
- Central billing and subscription control require additional work

This is the recommended approach for the first pilot customers while the multi-tenant SaaS version is being built.

### Option B: Shared multi-tenant SaaS

Run one managed service for many businesses, with every request and database query restricted to the authenticated user's business.

Advantages:

- One application to update
- Easier centralized billing, support and monitoring
- Lower cost per customer at scale
- Customers can onboard themselves

Disadvantages:

- Tenant isolation must be designed, implemented and tested carefully
- A query-scoping error could expose customer data
- Requires stronger operations, monitoring, backups and security processes

This is the correct long-term product architecture.

## 4. Required multi-tenant data model

Add a `Business` or `Tenant` model containing at least:

| Field | Purpose |
| --- | --- |
| `id` | Internal UUID |
| `name` | Registered or trading name |
| `slug` | Unique account identifier |
| `logo` | Business logo |
| `address` | Receipt and profile address |
| `phone` | Receipt and support phone |
| `email` | Account email |
| `currency` | Primary currency |
| `timezone` | Reporting timezone |
| `tax_number` | Optional tax/VAT number |
| `receipt_footer` | Customer-specific receipt message |
| `subscription_plan` | Current plan |
| `subscription_status` | Trial, active, suspended or cancelled |
| `trial_ends_at` | Trial expiry |
| `is_active` | Business access control |

Every operational model must belong to a business. This includes:

- Users
- Locations and branches
- Departments
- Categories and units
- Products and product barcodes
- Inventory and stock movements
- Sales, sale items and payments
- Customers and customer payments
- Suppliers
- Purchases
- Transfers
- Expenses
- Cash sessions
- Held and offline sales where server-side records exist
- Audit logs
- Exchange rates and business settings

Database uniqueness must be tenant-aware. For example, a SKU, operator ID, location code or receipt number may repeat in different businesses but not within the same business. Replace global uniqueness with constraints such as:

```text
Unique(business, sku)
Unique(business, operator_id)
Unique(business, location_code)
Unique(business, receipt_number)
```

All API viewsets must automatically filter by `request.user.business`. The API must never accept a business ID from an ordinary client and trust it without authorization. Business ownership must come from the authenticated user or an authorized platform administrator.

Add automated security tests proving that users from Business A cannot read, update, delete, export, print or void any record belonging to Business B.

## 5. Configurable departments and shop types

Departments must become database records instead of fixed `GROCERY` and `BUTCHERY` values.

Suggested `Department` fields:

- Business
- Name, for example Grocery, Butchery, Hardware or Clothing
- Code
- Display colour
- Icon identifier
- Active status
- Sort order
- Default sale type
- Whether weighed products are enabled

During onboarding, the owner should choose one of the following:

- Grocery/tuckshop only
- Butchery only
- Grocery and butchery
- Wholesale and retail
- Custom setup

These choices should create editable starting departments; they must not permanently restrict the customer.

The Flutter application must load departments from the API and build dynamically:

- Department filters
- Till-opening buttons
- POS department selector
- Product forms
- Dashboard cards
- Reports
- Expense allocations
- Receipt labels

A grocery-only shop should see only Grocery and should not see empty Butchery buttons, filters or reports.

Locations and departments must be separate concepts. A business may have a branch called `Kuwadzana Shop` containing Grocery and Butchery departments, or a small business may have one branch and one Grocery department.

## 6. Branding and business configuration

Remove Prime Choice-specific values from Flutter and Django receipt code. Store and load the following per business:

- Product/app display name
- Business trading name
- Logo
- Address
- Phone and email
- Branch name
- Tax number
- Receipt header and footer
- Receipt paper size, normally 58 mm or 80 mm
- Currency and exchange-rate rules
- Enabled payment methods
- Default customer label
- Return/exchange policy
- Receipt-number prefix

The receipt screen, generated PDF and thermal print output must all use the same server-provided business and branch configuration.

The commercial product itself should use neutral branding such as **SoftSynq POS**, while each customer's receipt uses that customer's identity.

## 7. Customer onboarding flow

The administrator onboarding journey should be:

1. Create an account and verify phone or email.
2. Create the business profile.
3. Select a business type or custom setup.
4. Add the first branch.
5. Select or create departments.
6. Choose currencies and payment methods.
7. Upload a logo and enter receipt information.
8. Create the first administrator and cashier.
9. Add or import products and opening stock.
10. Connect and test the thermal printer.
11. Complete a test sale, void and reprint.
12. Activate the subscription.

Provide CSV/Excel product import with validation for customers migrating from notebooks or other systems.

## 8. Recommended production architecture

### Cloud service

Use:

- Django REST API in a managed container service such as Render, Railway, Fly.io, Azure App Service, AWS ECS or Google Cloud Run
- Managed PostgreSQL
- Managed object storage for logos and exports, such as S3-compatible storage
- Redis for background jobs, locks and rate limiting when required
- Celery, RQ or a managed queue for scheduled reports, email and long-running work
- HTTPS on a custom API domain such as `api.softsynq.com`

Vercel can serve the current Django API, but a managed container platform is a better long-term fit for background jobs, predictable migrations, longer processes and operational control.

### Customer-facing applications

- Signed Android app distributed through Google Play or managed direct installation
- Optional web management portal for owners and accountants
- Optional Windows desktop build for counter computers
- A public marketing and subscription website

Use environment-based API configuration for development, staging and production. Do not create a different APK for every customer unless operating the early dedicated-installation model.

## 9. Offline operation strategy

Two supported modes should be defined clearly.

### Small shop: device offline queue

One or a small number of tills may cache products and queue sales locally. When connectivity returns, sales synchronize through the existing idempotent offline-sales endpoint.

Required controls:

- Display online/offline state visibly
- Display pending sale count
- Prevent clearing app data while sales are pending
- Retry synchronization safely
- Show rejected sales and the reason
- Preserve the original cashier and transaction time
- Test duplicate submission prevention
- Define how stale stock and prices are handled

### Multi-till shop: local edge server

For several tills operating during an internet outage, use one local shop server shared over the LAN. This avoids multiple phones independently selling the same last stock item.

Required equipment:

- Small PC, mini-PC or approved Android/Linux edge device
- Local router
- UPS for the edge server and router
- Automated encrypted backup
- Cloud synchronization health monitoring

The product plan and price should distinguish cloud-only, device-offline and managed edge-server packages.

## 10. Thermal printing

Support must be tested against the actual printer connection types offered to customers:

- Android system print service
- Bluetooth ESC/POS
- USB ESC/POS
- LAN/Wi-Fi printer

The current `printing` package can open the platform print workflow for a PDF, but automatic direct Bluetooth ESC/POS printing usually requires a dedicated Bluetooth/ESC-POS integration, Android permissions and tested printer profiles.

Add a Printer Settings screen containing:

- Connection type
- Paired/selected printer
- Paper width
- Character set
- Logo on/off
- Auto-cut option where supported
- Cash drawer pulse where supported
- Number of copies
- Test print

Do not advertise universal Bluetooth printing until representative 58 mm and 80 mm models have passed physical-device tests.

## 11. Security requirements

Before mass deployment:

- Enforce tenant scoping on every API query and object lookup.
- Use HTTPS only.
- Store secrets only in the deployment secret manager.
- Keep JWT and sensitive device credentials in secure storage.
- Add login rate limiting and PIN lockout.
- Require strong administrator passwords.
- Offer administrator two-factor authentication.
- Record security-sensitive actions in the audit trail.
- Prevent audit-log modification through ordinary APIs.
- Validate permissions for exports, refunds, voids, price changes and stock adjustments.
- Encrypt backups and object storage.
- Add dependency and container vulnerability scanning.
- Establish a security incident and customer-notification process.
- Complete an independent penetration test before a large public launch.

## 12. Reliability, backups and monitoring

Production must include:

- Daily automated PostgreSQL backups
- Point-in-time recovery where supported
- Regular restore tests
- Error monitoring such as Sentry
- API uptime and latency monitoring
- Database connection and storage alerts
- Offline synchronization failure alerts
- Structured server logs with request correlation IDs
- Audit-log retention policy
- Status page and incident procedure
- Staging environment matching production

Recommended starting service objectives:

- 99.9% monthly cloud availability
- Critical incident acknowledgement within one hour during support hours
- Recovery point objective of 15 minutes for cloud data
- Recovery time objective of four hours for a major cloud failure

Only publish service commitments that the hosting and support operation can actually meet.

## 13. Subscriptions and commercial controls

Possible pricing dimensions:

- Number of branches
- Number of active tills
- Number of users
- Offline/edge-server capability
- Advanced inventory and transfers
- Accounting exports
- Premium support

Suggested packages:

| Plan | Intended customer | Example capability |
| --- | --- | --- |
| Starter | One tuckshop | One branch, one or two tills, basic reports |
| Business | Growing retailer | Multiple tills, expenses, suppliers and advanced reports |
| Multi-Branch | Retail chain | Several branches, warehouse and transfers |
| Enterprise | Larger operation | Edge server, custom integrations and priority support |

The backend must enforce subscription status and plan limits. The mobile app alone must not be trusted to enforce billing.

Include a grace period for temporary payment failure and a safe read-only mode after suspension. Never hold a customer's lawful data hostage; provide an export and account-closure procedure.

## 14. Legal and business requirements

Prepare:

- Customer service agreement
- Subscription terms
- Privacy policy
- Data-processing agreement
- Support policy
- Acceptable-use policy
- Refund and cancellation policy
- Data retention and deletion policy
- Printer/hardware warranty boundary

Confirm Zimbabwean tax, fiscal-device, receipt and data-protection obligations with qualified local legal and accounting professionals. If fiscal integration is required, treat it as a separate certified integration project.

Decide whether SoftSynq is the data processor and the shop is the data controller, and document responsibilities clearly.

## 15. Testing required before sale

### Automated testing

- Tenant-isolation tests for every module
- Role and permission tests
- Checkout concurrency and idempotency tests
- Offline sync and duplicate prevention tests
- Stock reversal tests for voids and refunds
- Cash-session calculation tests
- Department configuration tests
- Subscription enforcement tests
- Database migration tests
- Receipt generation tests

### Physical testing

- Low-cost Android phones
- Current Android versions and at least two older supported versions
- Bluetooth, USB and LAN thermal printers
- 58 mm and 80 mm paper
- Slow and unstable mobile data
- Full internet outage and recovery
- Multiple simultaneous tills
- Power interruption during checkout or synchronization
- Large product catalogues and long sales histories

### Business acceptance testing

Run pilots with at least:

- One grocery-only tuckshop
- One butchery or weighed-product business
- One wholesale/retail business
- One multi-till or multi-branch business

## 16. Release and deployment pipeline

Use separate environments:

- Development
- Staging
- Production

The release pipeline should:

1. Run backend tests.
2. Run Flutter analysis and tests.
3. Check that Django migrations are committed.
4. Scan dependencies.
5. Build the backend container.
6. Back up the production database.
7. Apply migrations using a one-off release job.
8. Deploy the API.
9. Run health and smoke tests.
10. Build a signed Android App Bundle/APK.
11. Distribute to internal testing before production rollout.
12. Monitor errors and support requests after release.

Never run production on SQLite inside a serverless deployment. Use managed PostgreSQL. SQLite is acceptable only for a controlled local edge installation with backups.

## 17. Product support operation

Create:

- Customer onboarding checklist
- Administrator and cashier user guides
- Short training videos
- Hardware compatibility list
- Troubleshooting guide
- Support phone/email/WhatsApp process
- Customer and installation register
- Remote diagnostics with customer consent
- Version and migration history
- Escalation process for sales-blocking incidents

The application should show app version, API version, business ID, device ID and last successful synchronization time on a Support screen.

## 18. Recommended delivery phases

### Phase 1: Commercial pilot

- Rebrand the product as SoftSynq POS.
- Move all receipt branding into settings.
- Deploy a separate backend/database for each pilot customer.
- Add basic customer onboarding and documentation.
- Complete printer and offline field testing.
- Pilot with two to five paying businesses.

### Phase 2: Configurable retail product

- Replace fixed departments with dynamic departments.
- Add configurable branches, payments, receipt templates and business types.
- Add catalogue import.
- Add subscription and device registration.
- Improve direct thermal-printer support.

### Phase 3: Multi-tenant SaaS

- Add the Business/Tenant model and tenant ownership to all records.
- Apply tenant scoping and tenant-aware constraints everywhere.
- Build self-service onboarding and billing.
- Add platform administration and support tooling.
- Complete security testing and staged data migration.

### Phase 4: Scale

- Add background jobs, centralized monitoring and service dashboards.
- Add web management and accounting integrations.
- Add managed edge deployments for multi-till customers.
- Expand hardware certification and reseller/support partnerships.

## 19. Launch decision checklist

The product is ready for broad sale only when all of the following are true:

- [ ] Every customer has a secure data boundary.
- [ ] Departments are configurable and no unwanted Grocery/Butchery UI appears.
- [ ] Branding and receipt information are customer-configurable.
- [ ] Production uses managed PostgreSQL and HTTPS.
- [ ] Backups and restore tests are operating.
- [ ] Administrator, cashier and support permissions are tested.
- [ ] Offline sales survive real outages and synchronize safely.
- [ ] Supported thermal printers have passed physical tests.
- [ ] Monitoring and support processes are active.
- [ ] Signed Android releases and upgrade procedures are working.
- [ ] Terms, privacy and data-processing documents are published.
- [ ] At least four representative pilot businesses have completed acceptance testing.
- [ ] Tenant isolation and security have received independent review.

## 20. Immediate next actions

1. Choose the commercial product name and branding.
2. Start with dedicated deployments for pilot customers.
3. Replace hard-coded receipt identity with business settings.
4. Implement dynamic departments throughout backend and Flutter.
5. Design the tenant model before onboarding unrelated shops to one database.
6. Select managed container hosting, PostgreSQL and object storage.
7. Implement direct printer configuration and run hardware tests.
8. Add subscription, device registration and platform administration.
9. Complete automated tenant-isolation and offline-sync testing.
10. Pilot, collect feedback and only then open mass onboarding.

---

**Critical rule:** Until tenant isolation is complete, each unrelated customer must use a separate backend and database. A single shared Prime Choice-style deployment is not safe for mass commercial use.
