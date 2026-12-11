
import 'package:flutter/material.dart';

// â”€â”€â”€ User / Auth â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
enum UserRole { administrator, manager, cashier, warehouseOfficer }

class AppUser {
  final String id;
  final String username;
  final String firstName;
  final String lastName;
  final UserRole role;
  final String? department;
  final String? operatorId;
  final String? phone;
  final String? locationId;
  final String? locationName;

  const AppUser({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.department,
    this.operatorId,
    this.phone,
    this.locationId,
    this.locationName,
  });

  String get fullName => '$firstName $lastName';
  String get initials =>
      '${firstName.isNotEmpty ? firstName[0] : ''}${lastName.isNotEmpty ? lastName[0] : ''}';
  bool get isAdmin => role == UserRole.administrator;
  bool get isManager =>
      role == UserRole.manager || role == UserRole.administrator;
  bool get isCashier => role == UserRole.cashier;
}

// â”€â”€â”€ Product â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Product {
  final String id;
  final String name;
  final String sku;
  final String? barcode;
  final String? plu;
  final String category;
  final String department; // GROCERY or BUTCHERY
  final String unit;
  final double costPrice;
  final double retailPrice;
  final double wholesalePrice;
  final double stock;
  final double reorderLevel;
  final bool isWeighed;
  final bool isActive;
  final double taxRate;
  final String? packDescription;

  const Product({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode,
    this.plu,
    required this.category,
    required this.department,
    required this.unit,
    required this.costPrice,
    required this.retailPrice,
    required this.wholesalePrice,
    required this.stock,
    this.reorderLevel = 10,
    this.isWeighed = false,
    this.isActive = true,
    this.taxRate = 0,
    this.packDescription,
  });

  bool get isLowStock => isActive && stock > 0 && stock <= reorderLevel;
  bool get isOutOfStock => isActive && stock <= 0;
  bool get isGrocery => department == 'GROCERY';
  bool get isButchery => department == 'BUTCHERY';
  String get stockDisplay => isWeighed
      ? '${stock.toStringAsFixed(3)} $unit'
      : '${stock.toInt()} $unit${stock != 1 ? 's' : ''}';
  String get statusLabel =>
      !isActive ? 'Inactive' : isOutOfStock ? 'Out of stock' : isLowStock ? 'Low stock' : 'In stock';
  Color get statusColor =>
      !isActive ? const Color(0xFF64748B) : isOutOfStock ? const Color(0xFFE11D48) : isLowStock ? const Color(0xFFD98A25) : const Color(0xFF087443);

  Product withStock(double value) => Product(
        id: id, name: name, sku: sku, barcode: barcode, plu: plu,
        category: category, department: department, unit: unit,
        costPrice: costPrice, retailPrice: retailPrice,
        wholesalePrice: wholesalePrice, stock: value,
        reorderLevel: reorderLevel, isWeighed: isWeighed,
        isActive: isActive, taxRate: taxRate,
        packDescription: packDescription,
      );
}

// â”€â”€â”€ Category â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Category {
  final String id;
  final String name;
  final String department;
  const Category({required this.id, required this.name, required this.department});
}

// â”€â”€â”€ Customer â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Customer {
  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final String type; // retail / wholesale
  final double creditLimit;
  final double outstandingBalance;
  final bool isActive;

  const Customer({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.type = 'retail',
    this.creditLimit = 0,
    this.outstandingBalance = 0,
    this.isActive = true,
  });
}

// â”€â”€â”€ Supplier â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Supplier {
  final String id;
  final String name;
  final String? contactPerson;
  final String? phone;
  final String? email;
  final String? address;
  final double balanceOwed;
  final bool isActive;
  final String code;

  const Supplier({
    required this.id,
    required this.name,
    this.contactPerson,
    this.phone,
    this.email,
    this.address,
    this.balanceOwed = 0,
    this.isActive = true,
    required this.code,
  });
}

// â”€â”€â”€ Expense â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Expense {
  final String id;
  final String reference;
  final String category;
  final String description;
  final String allocation;
  final String paymentMethod;
  final double amount;
  final DateTime date;

  const Expense({
    required this.id,
    required this.reference,
    required this.category,
    required this.description,
    required this.allocation,
    required this.paymentMethod,
    required this.amount,
    required this.date,
  });
}

// â”€â”€â”€ Sale â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class SaleItem {
  final String productId;
  final String productName;
  final double quantity;
  final String unit;
  final double unitPrice;
  final double? unitCostPrice;
  final double lineTotal;

  const SaleItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
    this.unitCostPrice,
    required this.lineTotal,
  });
}

class Sale {
  final String id;
  final String receiptNumber;
  final DateTime dateTime;
  final String customerName;
  final String cashierName;
  final String tillNumber;
  final String saleType;
  final String paymentMethod;
  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final String status; // completed, refunded, voided
  final String voidReason;
  final String department;
  final List<SaleItem> items;
  final double? tenderedAmount;
  final double? changeAmount;
  final double? exchangeRate;
  final double? zwgTotal;

  const Sale({
    required this.id,
    required this.receiptNumber,
    required this.dateTime,
    required this.customerName,
    required this.cashierName,
    required this.tillNumber,
    required this.saleType,
    required this.paymentMethod,
    required this.subtotal,
    this.discount = 0,
    this.tax = 0,
    required this.total,
    this.status = 'completed',
    this.voidReason = '',
    required this.department,
    this.items = const [],
    this.tenderedAmount,
    this.changeAmount,
    this.exchangeRate,
    this.zwgTotal,
  });

  Color get statusColor => switch (status) {
    'completed' => const Color(0xFF087443),
    'refunded' => const Color(0xFFE11D48),
    'voided' => const Color(0xFF64748B),
    _ => const Color(0xFF087443),
  };

  Sale withVoidReason(String reason) => Sale(
    id: id,
    receiptNumber: receiptNumber,
    dateTime: dateTime,
    customerName: customerName,
    cashierName: cashierName,
    tillNumber: tillNumber,
    saleType: saleType,
    paymentMethod: paymentMethod,
    subtotal: subtotal,
    discount: discount,
    tax: tax,
    total: total,
    status: 'voided',
    voidReason: reason,
    department: department,
    items: items,
    tenderedAmount: tenderedAmount,
    changeAmount: changeAmount,
    exchangeRate: exchangeRate,
    zwgTotal: zwgTotal,
  );
}

// â”€â”€â”€ Cash Session / Till â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class CashSession {
  final String id;
  final String tillNumber;
  final String locationName;
  final String department;
  final String? operatorName;
  final String? operatorId;
  final DateTime openedAt;
  final DateTime? closedAt;
  final double openingFloat;
  final double cashSales;
  final double expectedCash;
  final double? actualCash;
  final double? variance;
  final String status; // OPEN, CLOSED

  const CashSession({
    required this.id,
    required this.tillNumber,
    required this.locationName,
    required this.department,
    this.operatorName,
    this.operatorId,
    required this.openedAt,
    this.closedAt,
    this.openingFloat = 100,
    this.cashSales = 0,
    this.expectedCash = 0,
    this.actualCash,
    this.variance,
    this.status = 'OPEN',
  });

  bool get isOpen => status == 'OPEN';

  CashSession withAdditionalCashSale(double amount) => CashSession(
        id: id, tillNumber: tillNumber, locationName: locationName,
        department: department, operatorName: operatorName,
        operatorId: operatorId, openedAt: openedAt, closedAt: closedAt,
        openingFloat: openingFloat, cashSales: cashSales + amount,
        expectedCash: expectedCash + amount, actualCash: actualCash,
        variance: variance, status: status,
      );
}

// â”€â”€â”€ Cashier Operator â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class CashierOperator {
  final String id;
  final String username;
  final String code;
  final String name;
  final String phone;
  final String department;
  final String? currentAssignment;
  final int totalShifts;
  final bool onDuty;

  const CashierOperator({
    required this.id,
    required this.username,
    required this.code,
    required this.name,
    required this.phone,
    required this.department,
    this.currentAssignment,
    this.totalShifts = 0,
    this.onDuty = false,
  });
}

// â”€â”€â”€ Purchase â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class Purchase {
  final String id;
  final String poNumber;
  final String supplierName;
  final String destination;
  final int itemCount;
  final double total;
  final String receivedDate;
  final DateTime date;
  final String department;
  final String status;

  const Purchase({
    required this.id,
    required this.poNumber,
    required this.supplierName,
    required this.destination,
    required this.itemCount,
    required this.total,
    required this.receivedDate,
    required this.date,
    required this.department,
    required this.status,
  });
}

// â”€â”€â”€ Stock Transfer â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class StockTransfer {
  final String id;
  final String transferNumber;
  final String source;
  final String destination;
  final int itemCount;
  final String createdDate;
  final String status;

  const StockTransfer({
    required this.id,
    required this.transferNumber,
    required this.source,
    required this.destination,
    required this.itemCount,
    required this.createdDate,
    required this.status,
  });
}

// â”€â”€â”€ Audit Log â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class AuditLog {
  final String id;
  final String timestamp;
  final String userName;
  final String module;
  final String action;
  final String department;
  final String reference;
  final String details;

  const AuditLog({
    required this.id,
    required this.timestamp,
    required this.userName,
    required this.module,
    required this.action,
    required this.department,
    required this.reference,
    required this.details,
  });
}

class DashboardTopSeller {
  final String name;
  final String unit;
  final double quantity;
  final double revenue;

  const DashboardTopSeller({
    required this.name,
    required this.unit,
    required this.quantity,
    required this.revenue,
  });
}

class BusinessOverview {
  final double netSales;
  final int transactions;
  final double grossProfit;
  final double grossMargin;
  final int stockAlerts;
  final double operatingExpenses;
  final double customerCredit;
  final List<DashboardTopSeller> topSellers;

  const BusinessOverview({
    required this.netSales,
    required this.transactions,
    required this.grossProfit,
    required this.grossMargin,
    required this.stockAlerts,
    required this.operatingExpenses,
    required this.customerCredit,
    required this.topSellers,
  });
}

// â”€â”€â”€ Cart Item â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class CartItem {
  final Product product;
  double quantity;
  double unitPrice;

  CartItem({
    required this.product,
    required this.quantity,
    required this.unitPrice,
  });

  double get lineTotal => double.parse((unitPrice * quantity).toStringAsFixed(2));
  double get quantityStep => product.isWeighed
      ? (product.unit.toLowerCase().contains('l') ||
              product.unit.toLowerCase().contains('ml')
          ? 0.1
          : 0.25)
      : 1;
}

// â”€â”€â”€ Held Sale â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
class HeldSale {
  final String id;
  final DateTime heldAt;
  final String? customerName;
  final String? customerId;
  final List<CartItem> items;
  final String department;
  final double total;
  final String saleType;
  final double discountPercent;

  const HeldSale({
    required this.id,
    required this.heldAt,
    this.customerName,
    this.customerId,
    required this.items,
    required this.department,
    required this.total,
    required this.saleType,
    required this.discountPercent,
  });
}

// â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•â•

/// Runtime business state. Lists start empty and are populated only from
/// Django/SQLite API responses; no demo records ship in the application.
class DummyData {
  DummyData._();

  static AppUser currentUser = const AppUser(
    id: '', username: '', firstName: '', lastName: '', role: UserRole.cashier,
  );
  static double? exchangeRate;
  static Map<String, String> locationIds = {};
  static Map<String, String> locationsByName = {};
  static List<Category> categories = [];
  static List<Product> products = [];
  static List<Customer> customers = [];
  static List<Supplier> suppliers = [];
  static List<Expense> expenses = [];
  static List<Sale> sales = [];
  static List<CashSession> cashSessions = [];
  static List<CashierOperator> cashiers = [];
  static List<Purchase> purchases = [];
  static List<StockTransfer> transfers = [];
  static List<AuditLog> auditLogs = [];

  static double get totalSales => sales.where((s) => s.status == 'completed').fold(0.0, (sum, s) => sum + s.total);
  static int get totalTransactions => sales.where((s) => s.status == 'completed').length;
  static double get grossProfit {
    double profit = 0;
    for (final sale in sales.where((s) => s.status == 'completed')) {
      var costOfGoods = 0.0;
      for (final item in sale.items) {
        final product = products.where((p) => p.id == item.productId).firstOrNull;
        final cost = item.unitCostPrice ?? product?.costPrice;
        if (cost != null) costOfGoods += cost * item.quantity;
      }
      profit += sale.subtotal - sale.discount - costOfGoods;
    }
    return profit;
  }
  static double get grossMargin {
    final netSalesBeforeTax = sales
        .where((sale) => sale.status == 'completed')
        .fold<double>(0, (sum, sale) => sum + sale.subtotal - sale.discount);
    return netSalesBeforeTax > 0 ? grossProfit / netSalesBeforeTax * 100 : 0;
  }
  static int get lowStockCount => products.where((p) => p.isLowStock).length;
  static int get outOfStockCount => products.where((p) => p.isOutOfStock).length;
  static double get inventoryCostValue => products.where((p) => p.isActive).fold(0.0, (sum, p) => sum + p.costPrice * p.stock);
  static double get inventoryRetailValue => products.where((p) => p.isActive).fold(0.0, (sum, p) => sum + p.retailPrice * p.stock);
  static int get activeProductCount => products.where((p) => p.isActive).length;
  static double get grocerySales => sales.where((s) => s.status == 'completed' && s.department == 'GROCERY').fold(0.0, (sum, s) => sum + s.total);
  static double get butcherySales => sales.where((s) => s.status == 'completed' && s.department == 'BUTCHERY').fold(0.0, (sum, s) => sum + s.total);
  static double get retailSales => sales.where((s) => s.status == 'completed' && s.saleType == 'RETAIL').fold(0.0, (sum, s) => sum + s.total);
  static double get wholesaleSales => sales.where((s) => s.status == 'completed' && s.saleType == 'WHOLESALE').fold(0.0, (sum, s) => sum + s.total);

  static void clearAll() {
    currentUser = const AppUser(id: '', username: '', firstName: '', lastName: '', role: UserRole.cashier);
    exchangeRate = null;
    locationIds.clear();
    locationsByName.clear();
    categories.clear(); products.clear(); customers.clear(); suppliers.clear();
    expenses.clear(); sales.clear(); cashSessions.clear(); cashiers.clear();
    purchases.clear(); transfers.clear(); auditLogs.clear();
  }
}

