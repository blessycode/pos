from django.contrib import admin
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from rest_framework_simplejwt.views import TokenRefreshView
from drf_spectacular.views import SpectacularAPIView, SpectacularSwaggerView, SpectacularRedocView

# Accounts
from apps.accounts.views import (
    CustomTokenObtainPairView,
    PinLoginView,
    CurrentUserView,
    ChangeOwnPasswordView,
    ProductionDataResetView,
    ProductionUserResetView,
    UserViewSet
)

# Locations
from apps.locations.views import LocationViewSet

# Products
from apps.products.views import (
    CategoryViewSet,
    UnitOfMeasurementViewSet,
    ProductViewSet
)

# Inventory
from apps.inventory.views import (
    InventoryViewSet,
    StockMovementViewSet,
    StockAdjustmentView
)

# Transfers
from apps.transfers.views import StockTransferViewSet

# Purchases
from apps.purchases.views import PurchaseViewSet

# Suppliers & Customers
from apps.suppliers.views import SupplierViewSet
from apps.customers.views import CustomerViewSet

# Cash Sessions
from apps.cash_sessions.views import (
    CashSessionViewSet,
    OpenSessionView,
    CloseSessionView
)

# Sales
from apps.sales.views import POSCheckoutView, SaleViewSet, OfflineBootstrapView, OfflineSalesSyncView

# Expenses
from apps.expenses.views import ExpenseViewSet

# Audit
from apps.audit.views import AuditLogViewSet
from apps.core.views import ExchangeRateView, OperationalDataPruneView

# Reports & Exports
from apps.reports.views import (
    DailySalesSummaryView, BusinessOverviewView,
    StockValuationView,
    LowStockAlertView
)
from apps.exports.views import (
    ExportSalesExcelView,
    ExportInventoryExcelView,
    ExportGrossProfitExcelView,
    ExportManagementReportExcelView,
    ExportReceiptPdfView
)

router = DefaultRouter()
router.register(r'users', UserViewSet, basename='user')
router.register(r'locations', LocationViewSet, basename='location')
router.register(r'categories', CategoryViewSet, basename='category')
router.register(r'units', UnitOfMeasurementViewSet, basename='unit')
router.register(r'products', ProductViewSet, basename='product')
router.register(r'inventory', InventoryViewSet, basename='inventory')
router.register(r'stock-movements', StockMovementViewSet, basename='stock-movement')
router.register(r'transfers', StockTransferViewSet, basename='transfer')
router.register(r'purchases', PurchaseViewSet, basename='purchase')
router.register(r'suppliers', SupplierViewSet, basename='supplier')
router.register(r'customers', CustomerViewSet, basename='customer')
router.register(r'cash-sessions', CashSessionViewSet, basename='cash-session')
router.register(r'sales', SaleViewSet, basename='sale')
router.register(r'expenses', ExpenseViewSet, basename='expense')
router.register(r'audit-logs', AuditLogViewSet, basename='audit-log')

urlpatterns = [
    # Admin Interface
    path('admin/', admin.site.urls),

    # Authentication
    path('api/v1/auth/token/', CustomTokenObtainPairView.as_view(), name='token_obtain_pair'),
    path('api/v1/auth/token/refresh/', TokenRefreshView.as_view(), name='token_refresh'),
    path('api/v1/auth/pin-login/', PinLoginView.as_view(), name='pin_login'),
    path('api/v1/auth/me/', CurrentUserView.as_view(), name='current_user'),
    path('api/v1/auth/change-password/', ChangeOwnPasswordView.as_view(), name='change_own_password'),
    path('api/v1/maintenance/reset-production-data/', ProductionDataResetView.as_view(), name='reset_production_data'),
    path('api/v1/maintenance/reset-production-users/', ProductionUserResetView.as_view(), name='reset_production_users'),
    path('api/v1/maintenance/prune/', OperationalDataPruneView.as_view(), name='prune_operational_data'),
    path('api/v1/settings/exchange-rate/', ExchangeRateView.as_view(), name='exchange_rate'),

    # POS Operational Endpoints
    path('api/v1/sales/checkout/', POSCheckoutView.as_view(), name='pos_checkout'),
    path('api/v1/offline/bootstrap/', OfflineBootstrapView.as_view(), name='offline_bootstrap'),
    path('api/v1/offline/sales-sync/', OfflineSalesSyncView.as_view(), name='offline_sales_sync'),
    path('api/v1/inventory/adjust/', StockAdjustmentView.as_view(), name='inventory_adjust'),
    path('api/v1/cash-sessions/open/', OpenSessionView.as_view(), name='session_open'),
    path('api/v1/cash-sessions/close/', CloseSessionView.as_view(), name='session_close'),

    # Reports
    path('api/v1/reports/daily-sales/', DailySalesSummaryView.as_view(), name='report_daily_sales'),
    path('api/v1/reports/business-overview/', BusinessOverviewView.as_view(), name='report_business_overview'),
    path('api/v1/reports/stock-valuation/', StockValuationView.as_view(), name='report_stock_valuation'),
    path('api/v1/reports/low-stock/', LowStockAlertView.as_view(), name='report_low_stock'),

    # Data Exports
    path('api/v1/exports/sales/excel/', ExportSalesExcelView.as_view(), name='export_sales_excel'),
    path('api/v1/exports/inventory/excel/', ExportInventoryExcelView.as_view(), name='export_inventory_excel'),
    path('api/v1/exports/gross-profit/excel/', ExportGrossProfitExcelView.as_view(), name='export_gross_profit_excel'),
    path('api/v1/exports/management/excel/', ExportManagementReportExcelView.as_view(), name='export_management_report_excel'),
    path('api/v1/exports/receipts/<str:receipt_number>/pdf/', ExportReceiptPdfView.as_view(), name='export_receipt_pdf'),

    # CRUD ViewSets
    path('api/v1/', include(router.urls)),
    path('api/v1/sync/', include('apps.syncing.urls')),

    # OpenAPI Schema & Docs
    path('api/schema/', SpectacularAPIView.as_view(), name='schema'),
    path('api/docs/swagger/', SpectacularSwaggerView.as_view(url_name='schema'), name='swagger-ui'),
    path('api/docs/redoc/', SpectacularRedocView.as_view(url_name='schema'), name='redoc'),
]


