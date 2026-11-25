
import 'package:flutter/material.dart';

// ─── User / Auth ───────────────────────────────────────────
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

// ─── Product ───────────────────────────────────────────────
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
}

// ─── Category ──────────────────────────────────────────────
class Category {
  final String id;
  final String name;
  final String department;
  const Category({required this.id, required this.name, required this.department});
}

// ─── Customer ──────────────────────────────────────────────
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

// ─── Supplier ──────────────────────────────────────────────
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

// ─── Expense ───────────────────────────────────────────────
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

// ─── Sale ──────────────────────────────────────────────────
class SaleItem {
  final String productId;
  final String productName;
  final double quantity;
  final String unit;
  final double unitPrice;
  final double lineTotal;

  const SaleItem({
    required this.productId,
    required this.productName,
    required this.quantity,
    required this.unit,
    required this.unitPrice,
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
}

// ─── Cash Session / Till ───────────────────────────────────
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
}

// ─── Cashier Operator ──────────────────────────────────────
class CashierOperator {
  final String id;
  final String code;
  final String name;
  final String phone;
  final String department;
  final String? currentAssignment;
  final int totalShifts;
  final bool onDuty;

  const CashierOperator({
    required this.id,
    required this.code,
    required this.name,
    required this.phone,
    required this.department,
    this.currentAssignment,
    this.totalShifts = 0,
    this.onDuty = false,
  });
}

// ─── Purchase ──────────────────────────────────────────────
class Purchase {
  final String id;
  final String poNumber;
  final String supplierName;
  final String destination;
  final int itemCount;
  final double total;
  final String receivedDate;
  final String status;

  const Purchase({
    required this.id,
    required this.poNumber,
    required this.supplierName,
    required this.destination,
    required this.itemCount,
    required this.total,
    required this.receivedDate,
    required this.status,
  });
}

// ─── Stock Transfer ────────────────────────────────────────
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

// ─── Audit Log ─────────────────────────────────────────────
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

// ─── Cart Item ─────────────────────────────────────────────
class CartItem {
  final Product product;
  double quantity;
  final double unitPrice;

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

// ─── Held Sale ─────────────────────────────────────────────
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

// ═════════════════════════════════════════════════════════════
// DUMMY DATA
// ═════════════════════════════════════════════════════════════

/// Runtime business state populated exclusively from the Django API.
/// The historical class name is retained temporarily to avoid a broad UI rename.
class DummyData {
  DummyData._();

  static AppUser currentUser = const AppUser(
    id: '', username: '', firstName: '', lastName: '', role: UserRole.cashier,
  );

  static double? exchangeRate;
  static Map<String,String> locationIds = {};

  static List<Category> categories = [
    Category(id: 'c1', name: 'Grains & Staples', department: 'GROCERY'),
    Category(id: 'c2', name: 'Bakery', department: 'GROCERY'),
    Category(id: 'c3', name: 'Dairy', department: 'GROCERY'),
    Category(id: 'c4', name: 'Oils & Fats', department: 'GROCERY'),
    Category(id: 'c5', name: 'Beverages', department: 'GROCERY'),
    Category(id: 'c6', name: 'Canned Goods', department: 'GROCERY'),
    Category(id: 'c7', name: 'Household', department: 'GROCERY'),
    Category(id: 'c8', name: 'Beef', department: 'BUTCHERY'),
    Category(id: 'c9', name: 'Chicken', department: 'BUTCHERY'),
    Category(id: 'c10', name: 'Pork', department: 'BUTCHERY'),
    Category(id: 'c11', name: 'Lamb', department: 'BUTCHERY'),
    Category(id: 'c12', name: 'Processed Meats', department: 'BUTCHERY'),
  ];

  static List<Product> products = [
    const Product(id: 'p1', name: 'Premium Rice 2kg', sku: 'GR-0024', barcode: '6001234000024', category: 'Grains & Staples', department: 'GROCERY', unit: 'bag', costPrice: 3.10, retailPrice: 4.50, wholesalePrice: 4.05, stock: 42, reorderLevel: 10),
    const Product(id: 'p2', name: 'Brown Bread', sku: 'GR-0108', barcode: '6001234001085', category: 'Bakery', department: 'GROCERY', unit: 'loaf', costPrice: 0.85, retailPrice: 1.20, wholesalePrice: 1.05, stock: 18, reorderLevel: 15),
    const Product(id: 'p3', name: 'Fresh Milk 1L', sku: 'GR-0142', barcode: '6001234001429', category: 'Dairy', department: 'GROCERY', unit: 'bottle', costPrice: 1.10, retailPrice: 1.65, wholesalePrice: 1.48, stock: 4, reorderLevel: 8),
    const Product(id: 'p4', name: 'Cooking Oil 2L', sku: 'GR-0063', barcode: '6001234000635', category: 'Oils & Fats', department: 'GROCERY', unit: 'bottle', costPrice: 2.80, retailPrice: 3.95, wholesalePrice: 3.55, stock: 31, reorderLevel: 8),
    const Product(id: 'p5', name: 'Coca-Cola 2L', sku: 'GR-0201', barcode: '5449000000996', category: 'Beverages', department: 'GROCERY', unit: 'bottle', costPrice: 1.20, retailPrice: 1.95, wholesalePrice: 1.75, stock: 56, reorderLevel: 20),
    const Product(id: 'p6', name: 'Baked Beans 410g', sku: 'GR-0089', barcode: '6001234000895', category: 'Canned Goods', department: 'GROCERY', unit: 'can', costPrice: 0.95, retailPrice: 1.45, wholesalePrice: 1.30, stock: 72, reorderLevel: 15),
    const Product(id: 'p7', name: 'Sunlight Soap 500ml', sku: 'GR-0154', barcode: '6001234001542', category: 'Household', department: 'GROCERY', unit: 'bottle', costPrice: 1.60, retailPrice: 2.40, wholesalePrice: 2.15, stock: 28, reorderLevel: 10),
    const Product(id: 'p8', name: 'Mealie Meal 10kg', sku: 'GR-0001', barcode: '6001234000017', category: 'Grains & Staples', department: 'GROCERY', unit: 'bag', costPrice: 5.50, retailPrice: 7.99, wholesalePrice: 7.20, stock: 35, reorderLevel: 12),
    const Product(id: 'p9', name: 'White Sugar 2kg', sku: 'GR-0032', barcode: '6001234000321', category: 'Grains & Staples', department: 'GROCERY', unit: 'pack', costPrice: 1.90, retailPrice: 2.80, wholesalePrice: 2.50, stock: 0, reorderLevel: 10),
    const Product(id: 'p10', name: 'Beef Steak', sku: 'BT-0018', plu: '4018', category: 'Beef', department: 'BUTCHERY', unit: 'kg', costPrice: 5.80, retailPrice: 8.50, wholesalePrice: 7.90, stock: 77.550, reorderLevel: 15, isWeighed: true),
    const Product(id: 'p11', name: 'Chicken Portions', sku: 'BT-0027', plu: '4027', category: 'Chicken', department: 'BUTCHERY', unit: 'kg', costPrice: 3.20, retailPrice: 4.80, wholesalePrice: 4.35, stock: 35.200, reorderLevel: 10, isWeighed: true),
    const Product(id: 'p12', name: 'Pork Chops', sku: 'BT-0031', plu: '4031', category: 'Pork', department: 'BUTCHERY', unit: 'kg', costPrice: 4.20, retailPrice: 6.75, wholesalePrice: 6.10, stock: 0, reorderLevel: 8, isWeighed: true),
    const Product(id: 'p13', name: 'Lamb Shoulder', sku: 'BT-0045', plu: '4045', category: 'Lamb', department: 'BUTCHERY', unit: 'kg', costPrice: 7.50, retailPrice: 11.00, wholesalePrice: 10.00, stock: 12.800, reorderLevel: 5, isWeighed: true),
    const Product(id: 'p14', name: 'Beef Mince', sku: 'BT-0019', plu: '4019', category: 'Beef', department: 'BUTCHERY', unit: 'kg', costPrice: 4.50, retailPrice: 6.80, wholesalePrice: 6.20, stock: 22.000, reorderLevel: 10, isWeighed: true),
    const Product(id: 'p15', name: 'Boerewors', sku: 'BT-0051', plu: '4051', category: 'Processed Meats', department: 'BUTCHERY', unit: 'kg', costPrice: 4.80, retailPrice: 7.20, wholesalePrice: 6.50, stock: 18.500, reorderLevel: 8, isWeighed: true),
    const Product(id: 'p16', name: 'Chicken Drumsticks', sku: 'BT-0028', plu: '4028', category: 'Chicken', department: 'BUTCHERY', unit: 'kg', costPrice: 2.80, retailPrice: 4.20, wholesalePrice: 3.80, stock: 28.750, reorderLevel: 10, isWeighed: true),
    const Product(id: 'p17', name: 'Margarine 500g', sku: 'GR-0071', barcode: '6001234000710', category: 'Dairy', department: 'GROCERY', unit: 'tub', costPrice: 1.30, retailPrice: 1.95, wholesalePrice: 1.75, stock: 15, reorderLevel: 8),
    const Product(id: 'p18', name: 'Flour 2kg', sku: 'GR-0044', barcode: '6001234000444', category: 'Grains & Staples', department: 'GROCERY', unit: 'pack', costPrice: 1.60, retailPrice: 2.40, wholesalePrice: 2.15, stock: 50, reorderLevel: 15),
  ];

  static List<Customer> customers = [
    const Customer(id: 'cust1', name: 'Tendai Moyo', phone: '+263 77 123 4567', email: 'tendai@email.com', type: 'retail', creditLimit: 250, outstandingBalance: 42.50),
    const Customer(id: 'cust2', name: 'Dube Catering', phone: '+263 71 892 4410', email: 'orders@dube.co.zw', type: 'wholesale', creditLimit: 1500, outstandingBalance: 320.00),
    const Customer(id: 'cust3', name: 'Rudo Stores', phone: '+263 78 220 1588', type: 'wholesale', creditLimit: 500, outstandingBalance: 0, isActive: false),
    const Customer(id: 'cust4', name: 'Grace Chikwanha', phone: '+263 77 445 6789', email: 'grace@gmail.com', type: 'retail', creditLimit: 100, outstandingBalance: 0),
    const Customer(id: 'cust5', name: 'Makoni Superette', phone: '+263 71 334 5566', email: 'info@makoni.co.zw', type: 'wholesale', creditLimit: 2000, outstandingBalance: 890.00),
  ];

  static List<Supplier> suppliers = [
    const Supplier(id: 's1', name: 'National Foods', contactPerson: 'S. Maposa', phone: '+263 24 275 1000', email: 'sales@natfoods.co.zw', balanceOwed: 1820, code: 'SUP-NATIONAL-FOODS'),
    const Supplier(id: 's2', name: 'Colcom Foods', contactPerson: 'P. Chari', phone: '+263 24 248 7500', email: 'orders@colcom.co.zw', balanceOwed: 760.50, code: 'SUP-COLCOM-FOODS'),
    const Supplier(id: 's3', name: 'Dairibord', contactPerson: 'K. Moyo', phone: '+263 24 262 1800', email: 'trade@dairibord.co.zw', balanceOwed: 0, code: 'SUP-DAIRIBORD'),
    const Supplier(id: 's4', name: 'Proton Bakery', contactPerson: 'T. Mufudza', phone: '+263 24 275 3300', email: 'sales@proton.co.zw', balanceOwed: 450, code: 'SUP-PROTON-BAKERY'),
  ];

  static List<Expense> expenses = [
    Expense(id: 'e1', reference: 'EXP-0084', category: 'Electricity', description: 'Monthly ZETDC bill', allocation: 'Business-Wide', paymentMethod: 'Bank Transfer', amount: 480, date: DateTime(2026, 11, 23)),
    Expense(id: 'e2', reference: 'EXP-0083', category: 'Packaging', description: 'Butchery trays and cling wrap', allocation: 'Butchery', paymentMethod: 'Cash USD', amount: 92.40, date: DateTime(2026, 11, 22)),
    Expense(id: 'e3', reference: 'EXP-0082', category: 'Transport', description: 'Supplier collection run', allocation: 'Grocery', paymentMethod: 'Cash USD', amount: 65, date: DateTime(2026, 11, 21)),
    Expense(id: 'e4', reference: 'EXP-0081', category: 'Wages', description: 'Weekly casual labor', allocation: 'Business-Wide', paymentMethod: 'Cash USD', amount: 320, date: DateTime(2026, 11, 20)),
    Expense(id: 'e5', reference: 'EXP-0080', category: 'Maintenance', description: 'Cold room service', allocation: 'Butchery', paymentMethod: 'Bank Transfer', amount: 185, date: DateTime(2026, 11, 19)),
    Expense(id: 'e6', reference: 'EXP-0079', category: 'Rent', description: 'Monthly premises rental', allocation: 'Business-Wide', paymentMethod: 'Bank Transfer', amount: 1200, date: DateTime(2026, 11, 18)),
  ];

  static final List<Sale> sales = [
    Sale(
      id: 'sale1', receiptNumber: 'INV-1048', dateTime: DateTime(2026, 11, 24, 14, 32),
      customerName: 'T. Moyo', cashierName: 'B. Zhou', tillNumber: 'TILL-01',
      saleType: 'RETAIL', paymentMethod: 'Cash USD', subtotal: 84.20, total: 84.20,
      department: 'GROCERY', status: 'completed',
      items: [
        const SaleItem(productId: 'p1', productName: 'Premium Rice 2kg', quantity: 5, unit: 'bag', unitPrice: 4.50, lineTotal: 22.50),
        const SaleItem(productId: 'p2', productName: 'Brown Bread', quantity: 10, unit: 'loaf', unitPrice: 1.20, lineTotal: 12.00),
        const SaleItem(productId: 'p4', productName: 'Cooking Oil 2L', quantity: 3, unit: 'bottle', unitPrice: 3.95, lineTotal: 11.85),
        const SaleItem(productId: 'p8', productName: 'Mealie Meal 10kg', quantity: 4, unit: 'bag', unitPrice: 7.99, lineTotal: 31.96),
      ],
      tenderedAmount: 90, changeAmount: 5.80,
    ),
    Sale(
      id: 'sale2', receiptNumber: 'INV-1047', dateTime: DateTime(2026, 11, 24, 14, 18),
      customerName: 'Walk-in', cashierName: 'B. Zhou', tillNumber: 'TILL-01',
      saleType: 'RETAIL', paymentMethod: 'EcoCash', subtotal: 46.75, total: 46.75,
      department: 'GROCERY', status: 'completed',
      items: [
        const SaleItem(productId: 'p5', productName: 'Coca-Cola 2L', quantity: 5, unit: 'bottle', unitPrice: 1.95, lineTotal: 9.75),
        const SaleItem(productId: 'p3', productName: 'Fresh Milk 1L', quantity: 4, unit: 'bottle', unitPrice: 1.65, lineTotal: 6.60),
        const SaleItem(productId: 'p6', productName: 'Baked Beans 410g', quantity: 8, unit: 'can', unitPrice: 1.45, lineTotal: 11.60),
        const SaleItem(productId: 'p7', productName: 'Sunlight Soap 500ml', quantity: 2, unit: 'bottle', unitPrice: 2.40, lineTotal: 4.80),
        const SaleItem(productId: 'p18', productName: 'Flour 2kg', quantity: 6, unit: 'pack', unitPrice: 2.40, lineTotal: 14.40),
      ],
    ),
    Sale(
      id: 'sale3', receiptNumber: 'INV-1046', dateTime: DateTime(2026, 11, 24, 12, 06),
      customerName: 'R. Dube', cashierName: 'T. Ncube', tillNumber: 'TILL-02',
      saleType: 'WHOLESALE', paymentMethod: 'Card', subtotal: 210, total: 210,
      department: 'BUTCHERY', status: 'refunded',
      items: [
        const SaleItem(productId: 'p10', productName: 'Beef Steak', quantity: 12, unit: 'kg', unitPrice: 7.90, lineTotal: 94.80),
        const SaleItem(productId: 'p11', productName: 'Chicken Portions', quantity: 15, unit: 'kg', unitPrice: 4.35, lineTotal: 65.25),
        const SaleItem(productId: 'p15', productName: 'Boerewors', quantity: 7, unit: 'kg', unitPrice: 6.50, lineTotal: 45.50),
      ],
    ),
    Sale(
      id: 'sale4', receiptNumber: 'INV-1045', dateTime: DateTime(2026, 11, 24, 11, 42),
      customerName: 'Walk-in', cashierName: 'B. Zhou', tillNumber: 'TILL-01',
      saleType: 'RETAIL', paymentMethod: 'Cash USD', subtotal: 21.40, total: 21.40,
      department: 'GROCERY', status: 'completed',
      items: [
        const SaleItem(productId: 'p2', productName: 'Brown Bread', quantity: 3, unit: 'loaf', unitPrice: 1.20, lineTotal: 3.60),
        const SaleItem(productId: 'p3', productName: 'Fresh Milk 1L', quantity: 2, unit: 'bottle', unitPrice: 1.65, lineTotal: 3.30),
        const SaleItem(productId: 'p17', productName: 'Margarine 500g', quantity: 1, unit: 'tub', unitPrice: 1.95, lineTotal: 1.95),
        const SaleItem(productId: 'p1', productName: 'Premium Rice 2kg', quantity: 2, unit: 'bag', unitPrice: 4.50, lineTotal: 9.00),
      ],
      tenderedAmount: 25, changeAmount: 3.60,
    ),
    Sale(
      id: 'sale5', receiptNumber: 'INV-1044', dateTime: DateTime(2026, 11, 23, 16, 48),
      customerName: 'Grace Chikwanha', cashierName: 'B. Zhou', tillNumber: 'TILL-01',
      saleType: 'RETAIL', paymentMethod: 'Cash ZWG', subtotal: 55.80, total: 55.80,
      department: 'GROCERY', status: 'completed', exchangeRate: 36.50, zwgTotal: 2036.70,
      items: [
        const SaleItem(productId: 'p8', productName: 'Mealie Meal 10kg', quantity: 5, unit: 'bag', unitPrice: 7.99, lineTotal: 39.95),
        const SaleItem(productId: 'p18', productName: 'Flour 2kg', quantity: 2, unit: 'pack', unitPrice: 2.40, lineTotal: 4.80),
        const SaleItem(productId: 'p4', productName: 'Cooking Oil 2L', quantity: 2, unit: 'bottle', unitPrice: 3.95, lineTotal: 7.90),
      ],
    ),
    Sale(
      id: 'sale6', receiptNumber: 'INV-1043', dateTime: DateTime(2026, 11, 23, 15, 22),
      customerName: 'Dube Catering', cashierName: 'T. Ncube', tillNumber: 'TILL-02',
      saleType: 'WHOLESALE', paymentMethod: 'Store Credit', subtotal: 185.50, total: 185.50,
      department: 'BUTCHERY', status: 'completed',
      items: [
        const SaleItem(productId: 'p10', productName: 'Beef Steak', quantity: 8, unit: 'kg', unitPrice: 7.90, lineTotal: 63.20),
        const SaleItem(productId: 'p14', productName: 'Beef Mince', quantity: 10, unit: 'kg', unitPrice: 6.20, lineTotal: 62.00),
        const SaleItem(productId: 'p16', productName: 'Chicken Drumsticks', quantity: 12, unit: 'kg', unitPrice: 3.80, lineTotal: 45.60),
        const SaleItem(productId: 'p15', productName: 'Boerewors', quantity: 2, unit: 'kg', unitPrice: 6.50, lineTotal: 13.00),
      ],
    ),
  ];

  static final cashSessions = [
    CashSession(id: 'cs1', tillNumber: 'TILL-01', locationName: 'Grocery Shop', department: 'GROCERY', operatorName: 'Blessed Zhou', operatorId: 'u1', openedAt: DateTime(2026, 11, 24, 8, 2), openingFloat: 100, cashSales: 1284.20, expectedCash: 1384.20),
    CashSession(id: 'cs2', tillNumber: 'TILL-02', locationName: 'Butchery', department: 'BUTCHERY', operatorName: 'Tariro Ncube', operatorId: 'u3', openedAt: DateTime(2026, 11, 24, 8, 14), openingFloat: 100, cashSales: 842.50, expectedCash: 942.50),
  ];

  static List<CashierOperator> cashiers = [
    CashierOperator(id: 'u1', code: 'CASH-001', name: 'Blessed Zhou', phone: '+263 77 111 2200', department: 'Grocery', currentAssignment: 'TILL-01', totalShifts: 48, onDuty: true),
    CashierOperator(id: 'u3', code: 'CASH-002', name: 'Tariro Ncube', phone: '+263 78 420 1020', department: 'Butchery', currentAssignment: 'TILL-02', totalShifts: 41, onDuty: true),
    CashierOperator(id: 'u4', code: 'CASH-003', name: 'Rudo Dube', phone: '+263 77 998 7766', department: 'Grocery', totalShifts: 32, onDuty: false),
    CashierOperator(id: 'u5', code: 'CASH-004', name: 'Peter Moyo', phone: '+263 71 554 3321', department: 'Butchery', totalShifts: 26, onDuty: false),
  ];

  static List<Purchase> purchases = [
    Purchase(id: 'pu1', poNumber: 'PO-0028', supplierName: 'National Foods', destination: 'Central Warehouse', itemCount: 4, total: 1240, receivedDate: '22 Nov 2026', status: 'Received'),
    Purchase(id: 'pu2', poNumber: 'PO-0027', supplierName: 'Colcom Foods', destination: 'Butchery', itemCount: 6, total: 980.50, receivedDate: '21 Nov 2026', status: 'Received'),
    Purchase(id: 'pu3', poNumber: 'PO-0026', supplierName: 'Dairibord', destination: 'Grocery Shop', itemCount: 3, total: 520, receivedDate: '20 Nov 2026', status: 'Received'),
  ];

  static List<StockTransfer> transfers = [
    StockTransfer(id: 'tr1', transferNumber: 'TR-0017', source: 'Central Warehouse', destination: 'Grocery Shop', itemCount: 8, createdDate: 'Today · 10:12', status: 'Received'),
    StockTransfer(id: 'tr2', transferNumber: 'TR-0016', source: 'Central Warehouse', destination: 'Butchery', itemCount: 3, createdDate: 'Yesterday', status: 'In Transit'),
    StockTransfer(id: 'tr3', transferNumber: 'TR-0015', source: 'Grocery Shop', destination: 'Butchery', itemCount: 2, createdDate: '21 Nov 2026', status: 'Received'),
  ];

  static List<AuditLog> auditLogs = [
    AuditLog(id: 'a1', timestamp: '24 Nov · 14:32', userName: 'Blessed Zhou', module: 'Sales', action: 'Created', department: 'Grocery', reference: 'INV-1048', details: 'Completed cash sale · 4 items · \$84.20'),
    AuditLog(id: 'a2', timestamp: '24 Nov · 14:18', userName: 'Blessed Zhou', module: 'Sales', action: 'Created', department: 'Grocery', reference: 'INV-1047', details: 'Completed EcoCash sale · 5 items · \$46.75'),
    AuditLog(id: 'a3', timestamp: '24 Nov · 13:46', userName: 'Tariro Ncube', module: 'Inventory', action: 'Adjusted', department: 'Butchery', reference: 'BT-0018', details: 'Stocktake variance · +2.500 kg beef steak'),
    AuditLog(id: 'a4', timestamp: '24 Nov · 12:18', userName: 'Administrator', module: 'Settings', action: 'Updated', department: 'System', reference: 'FX-RATE', details: 'USD / ZWG exchange rate updated to 36.50'),
    AuditLog(id: 'a5', timestamp: '24 Nov · 08:14', userName: 'System', module: 'Cash Session', action: 'Opened', department: 'Butchery', reference: 'TILL-02', details: 'Shift opened for Tariro Ncube · Float \$100.00'),
    AuditLog(id: 'a6', timestamp: '24 Nov · 08:02', userName: 'System', module: 'Cash Session', action: 'Opened', department: 'Grocery', reference: 'TILL-01', details: 'Shift opened for Blessed Zhou · Float \$100.00'),
    AuditLog(id: 'a7', timestamp: '23 Nov · 18:04', userName: 'Blessed Zhou', module: 'Cash Session', action: 'Closed', department: 'Grocery', reference: 'SH-0104', details: 'Shift reconciled · Variance \$0.00'),
    AuditLog(id: 'a8', timestamp: '23 Nov · 16:48', userName: 'Grace Chikwanha', module: 'Sales', action: 'Created', department: 'Grocery', reference: 'INV-1044', details: 'Cash ZWG sale · 3 items · \$55.80 (ZWG 2,036.70)'),
  ];

  // Computed dashboard values
  static double get totalSales => sales.where((s) => s.status == 'completed').fold(0.0, (sum, s) => sum + s.total);
  static int get totalTransactions => sales.where((s) => s.status == 'completed').length;
  static double get grossProfit {
    double profit = 0;
    for (final sale in sales.where((s) => s.status == 'completed')) {
      for (final item in sale.items) {
        final product = products.where((p) => p.id == item.productId).firstOrNull;
        if (product != null) {
          profit += (item.unitPrice - product.costPrice) * item.quantity;
        }
      }
    }
    return profit;
  }
  static double get grossMargin => totalSales > 0 ? (grossProfit / totalSales * 100) : 0;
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
    exchangeRate = null;
    locationIds.clear();
    categories.clear(); products.clear(); customers.clear(); suppliers.clear();
    expenses.clear(); sales.clear(); cashSessions.clear(); cashiers.clear();
    purchases.clear(); transfers.clear(); auditLogs.clear();
  }
}
