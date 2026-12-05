import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'dummy_data.dart';

class OfflineStore {
  OfflineStore._();
  static final instance = OfflineStore._();
  static const _uuid = Uuid();
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      path.join(root, 'primechoice_till.db'),
      version: 3,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE cashiers(
          user_id TEXT PRIMARY KEY, username TEXT NOT NULL, name TEXT NOT NULL,
          operator_id TEXT UNIQUE NOT NULL, department TEXT NOT NULL,
          location_id TEXT, location_name TEXT, is_active INTEGER NOT NULL,
          pin_salt TEXT NOT NULL, pin_hash TEXT NOT NULL,
          pin_iterations INTEGER NOT NULL, pin_encoding TEXT NOT NULL)''');
        await db.execute('''CREATE TABLE products(
          id TEXT PRIMARY KEY, payload TEXT NOT NULL, stock REAL NOT NULL,
          is_active INTEGER NOT NULL)''');
        await db.execute('''CREATE TABLE pending_sales(
          uuid TEXT PRIMARY KEY, payload TEXT NOT NULL,
          sync_status TEXT NOT NULL DEFAULT 'pending', created_at TEXT NOT NULL,
          last_error TEXT)''');
        await db.execute('''CREATE TABLE held_sales(
          id TEXT PRIMARY KEY, payload TEXT NOT NULL, held_at TEXT NOT NULL)''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          final columns = await db.rawQuery('PRAGMA table_info(cashiers)');
          final names = columns
              .map((column) => column['name']?.toString())
              .toSet();
          if (!names.contains('pin_encoding')) {
            await db.execute(
              "ALTER TABLE cashiers ADD COLUMN pin_encoding TEXT NOT NULL DEFAULT 'hex'",
            );
          }
        }
        if (oldVersion < 3) {
          await db.execute('''CREATE TABLE held_sales(
            id TEXT PRIMARY KEY, payload TEXT NOT NULL, held_at TEXT NOT NULL)''');
        }
      },
    );
    return _database!;
  }

  Future<void> replaceBootstrap(Map<String, dynamic> data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('cashiers');
      for (final raw in (data['cashiers'] as List? ?? const [])) {
        final row = Map<String, dynamic>.from(raw as Map);
        await txn.insert('cashiers', {
          'user_id': row['user_id'],
          'username': row['username'],
          'name': row['name'],
          'operator_id': row['operator_id'],
          'department': row['assigned_department'] ?? '',
          'location_id': row['location_id'],
          'location_name': row['location_name'],
          'is_active': row['is_active'] == false ? 0 : 1,
          'pin_salt': row['pin_salt']?.toString() ?? '',
          'pin_hash': row['pin_hash']?.toString() ?? '',
          'pin_iterations': row['pin_iterations'] ?? 120000,
          'pin_encoding': row['pin_encoding'] ?? 'hex',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.delete('products');
      for (final raw in (data['products'] as List? ?? const [])) {
        final row = Map<String, dynamic>.from(raw as Map);
        await txn.insert('products', {
          'id': row['id'].toString(),
          'payload': jsonEncode(row),
          'stock': _number(row['stock']),
          'is_active': row['is_active'] == false ? 0 : 1,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<AppUser?> authenticate(String operatorId, String pin) async {
    final db = await database;
    final rows = await db.query(
      'cashiers',
      where: 'UPPER(operator_id) = ? AND is_active = 1',
      whereArgs: [operatorId.trim().toUpperCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.first;
    final calculated = _pbkdf2(
      pin,
      row['pin_salt'].toString(),
      row['pin_iterations'] as int,
      hexSalt: row['pin_encoding'] == 'hex',
      base64Output: row['pin_encoding'] == 'base64',
    );
    if (!_constantTimeEquals(calculated, row['pin_hash'].toString()))
      return null;
    final names = row['name'].toString().trim().split(RegExp(r'\s+'));
    return AppUser(
      id: row['user_id'].toString(),
      username: row['username'].toString(),
      firstName: names.isEmpty ? '' : names.first,
      lastName: names.length < 2 ? '' : names.sublist(1).join(' '),
      role: UserRole.cashier,
      operatorId: row['operator_id'].toString(),
      department: row['department'].toString(),
      locationId: row['location_id']?.toString(),
      locationName: row['location_name']?.toString(),
    );
  }

  Future<bool> hasCashierCache() async {
    final result = await (await database).rawQuery(
      'SELECT COUNT(*) AS count FROM cashiers WHERE is_active = 1',
    );
    return (result.first['count'] as int? ?? 0) > 0;
  }

  Future<void> loadProducts() async {
    final rows = await (await database).query(
      'products',
      where: 'is_active = 1',
    );
    if (rows.isEmpty) return;
    DummyData.products = rows.map((stored) {
      final row =
          jsonDecode(stored['payload'].toString()) as Map<String, dynamic>;
      return Product(
        id: row['id'].toString(),
        name: row['name'].toString(),
        sku: row['sku'].toString(),
        barcode: row['barcode']?.toString(),
        plu: row['plu']?.toString(),
        category: row['category']?.toString() ?? '',
        department: row['department'].toString(),
        unit: row['unit']?.toString() ?? '',
        costPrice: 0,
        retailPrice: _number(row['retail_price']),
        wholesalePrice: _number(row['wholesale_price']),
        stock: _number(stored['stock']),
        isWeighed: row['is_weighed'] == true,
        isActive: row['is_active'] != false,
        taxRate: _number(row['tax_rate']),
      );
    }).toList();
    final categoryNames = DummyData.products
        .map((p) => '${p.department}|${p.category}')
        .toSet();
    DummyData.categories = categoryNames.map((value) {
      final parts = value.split('|');
      return Category(
        id: value,
        department: parts.first,
        name: parts.sublist(1).join('|'),
      );
    }).toList();
  }

  Future<String> queueSale(Map<String, dynamic> payload) async {
    final db = await database;
    final id = _uuid.v4();
    payload['uuid'] = id;
    payload['timestamp'] = DateTime.now().toUtc().toIso8601String();
    await db.transaction((txn) async {
      for (final item in payload['items'] as List) {
        final productId = (item as Map)['product_id'].toString();
        final quantity = _number(item['quantity']);
        final rows = await txn.query(
          'products',
          columns: ['stock'],
          where: 'id = ?',
          whereArgs: [productId],
          limit: 1,
        );
        if (rows.isEmpty)
          throw StateError('Product is not available in the offline catalog.');
        final remaining = _number(rows.first['stock']) - quantity;
        if (remaining < 0)
          throw StateError('Insufficient offline stock for this sale.');
        await txn.update(
          'products',
          {'stock': remaining},
          where: 'id = ?',
          whereArgs: [productId],
        );
      }
      await txn.insert('pending_sales', {
        'uuid': id,
        'payload': jsonEncode(payload),
        'sync_status': 'pending',
        'created_at': payload['timestamp'],
      });
    });
    await loadProducts();
    return id;
  }

  Future<List<Map<String, dynamic>>> pendingSales() async {
    final rows = await (await database).query(
      'pending_sales',
      where: "sync_status = 'pending'",
      orderBy: 'created_at',
    );
    return rows
        .map(
          (row) =>
              jsonDecode(row['payload'].toString()) as Map<String, dynamic>,
        )
        .toList();
  }

  Future<void> saveHeldSale(HeldSale sale) async {
    final payload = {
      'id': sale.id,
      'held_at': sale.heldAt.toUtc().toIso8601String(),
      'customer_name': sale.customerName,
      'customer_id': sale.customerId,
      'department': sale.department,
      'total': sale.total,
      'sale_type': sale.saleType,
      'discount_percent': sale.discountPercent,
      'items': sale.items
          .map((item) => {
                'product_id': item.product.id,
                'quantity': item.quantity,
                'unit_price': item.unitPrice,
              })
          .toList(),
    };
    await (await database).insert(
      'held_sales',
      {'id': sale.id, 'payload': jsonEncode(payload), 'held_at': payload['held_at']},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<HeldSale>> loadHeldSales() async {
    final rows = await (await database).query('held_sales', orderBy: 'held_at DESC');
    final products = {for (final product in DummyData.products) product.id: product};
    final sales = <HeldSale>[];
    for (final row in rows) {
      final data = jsonDecode(row['payload'].toString()) as Map<String, dynamic>;
      final items = <CartItem>[];
      for (final raw in data['items'] as List? ?? const []) {
        final item = Map<String, dynamic>.from(raw as Map);
        final product = products[item['product_id']?.toString()];
        if (product == null) continue;
        items.add(CartItem(
          product: product,
          quantity: _number(item['quantity']),
          unitPrice: _number(item['unit_price']),
        ));
      }
      if (items.isEmpty) continue;
      sales.add(HeldSale(
        id: data['id'].toString(),
        heldAt: DateTime.parse(data['held_at'].toString()).toLocal(),
        customerName: data['customer_name']?.toString(),
        customerId: data['customer_id']?.toString(),
        items: items,
        department: data['department'].toString(),
        total: _number(data['total']),
        saleType: data['sale_type']?.toString() ?? 'RETAIL',
        discountPercent: _number(data['discount_percent']),
      ));
    }
    return sales;
  }

  Future<void> deleteHeldSale(String id) async {
    await (await database).delete('held_sales', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> markSynced(Iterable<String> ids) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final id in ids) {
        await txn.update(
          'pending_sales',
          {'sync_status': 'synced', 'last_error': null},
          where: 'uuid = ?',
          whereArgs: [id],
        );
      }
    });
  }

  static double _number(dynamic value) =>
      double.tryParse(value?.toString() ?? '') ?? 0;

  static String _pbkdf2(
    String pin,
    String saltValue,
    int iterations, {
    required bool hexSalt,
    required bool base64Output,
  }) {
    final salt = hexSalt
        ? Uint8List.fromList(
            List.generate(
              saltValue.length ~/ 2,
              (i) =>
                  int.parse(saltValue.substring(i * 2, i * 2 + 2), radix: 16),
            ),
          )
        : Uint8List.fromList(utf8.encode(saltValue));
    final key = utf8.encode(pin);
    final first = Uint8List(salt.length + 4)
      ..setAll(0, salt)
      ..setAll(salt.length, [0, 0, 0, 1]);
    var u = Hmac(sha256, key).convert(first).bytes;
    final result = Uint8List.fromList(u);
    for (var round = 1; round < iterations; round++) {
      u = Hmac(sha256, key).convert(u).bytes;
      for (var i = 0; i < result.length; i++) {
        result[i] ^= u[i];
      }
    }
    return base64Output
        ? base64.encode(result)
        : result.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return difference == 0;
  }
}
