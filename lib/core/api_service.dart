import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dummy_data.dart';
import 'formatters.dart';
import 'offline_store.dart';

class ApiException implements Exception {
  const ApiException(this.message, [this.statusCode = 0]);
  final String message;
  final int statusCode;
  @override String toString() => message;
}

class ApiService {
  ApiService._();
  static final instance = ApiService._();
  static const _storage = FlutterSecureStorage();
  static const _accessKey = 'primechoice_access_token';
  static const _refreshKey = 'primechoice_refresh_token';
  static const _userKey = 'primechoice_verified_user';
  static const _offlineCacheTimeKey = 'primechoice_offline_cache_updated_at';

  final String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://primechoice-api-gamma.vercel.app/api/v1',
  );
  String? _accessToken;
  String? _refreshToken;
  List<dynamic> _cachedLocations = const [];
  DateTime? _locationsCachedAt;
  Future<List<dynamic>>? _locationsInFlight;
  DateTime? _offlineCacheUpdatedAt;

  Future<AppUser> login(String identifier, String secret) async {
    // Cashiers use a 4-8 digit PIN; management uses a full password.
    final operator = RegExp(r'^\d{4,8}$').hasMatch(secret);
    final endpoint = operator ? '/auth/pin-login/' : '/auth/token/';
    final payload = operator
        ? {'operator_id': identifier, 'pin': secret}
        : {'username': identifier, 'password': secret};
    Map<String, dynamic> data;
    try {
      data = await _send(
        'POST', endpoint, body: payload, authenticated: false,
        timeout: const Duration(seconds: 15),
      ) as Map<String, dynamic>;
    } on ApiException catch (error) {
      if (operator && error.statusCode == 0) {
        return _loginCachedCashier(identifier, secret);
      }
      rethrow;
    }
    _accessToken = data['access']?.toString();
    _refreshToken = data['refresh']?.toString();
    if (_accessToken == null || _refreshToken == null) {
      throw const ApiException('The server returned an incomplete login response.');
    }
    await Future.wait([
      _storage.write(key: _accessKey, value: _accessToken),
      _storage.write(key: _refreshKey, value: _refreshToken),
    ]);
    final loginUser = data['user'];
    final user = operator && loginUser is Map
        ? await _useUserData(Map<String, dynamic>.from(loginUser))
        : await loadCurrentUser();
    if (user.isCashier) {
      unawaited(_finishLoginInBackground(user));
    } else {
      await refreshBusinessData();
    }
    return user;
  }

  Future<void> _finishLoginInBackground(AppUser user) async {
    if (!user.isCashier) return;
    try {
      await refreshOfflineCache();
      await OfflineStore.instance.loadProducts();
    } catch (_) {}
    try {
      await Future.wait([
        _refreshCustomers(), _refreshSales(),
        _refreshSessionsAndCashiers(), _refreshExchangeRate(),
      ]);
    } catch (_) {}
    try {
      final sync = await syncPendingSales();
      if ((sync['synced'] as int? ?? 0) > 0) {
        await Future.wait([_refreshSales(), _refreshCatalog()]);
      }
    } catch (_) {}
  }

  Future<AppUser> _loginCachedCashier(String identifier, String pin) async {
    final cached = await OfflineStore.instance.authenticate(identifier, pin);
    if (cached == null) {
      final hasCache = await OfflineStore.instance.hasCashierCache();
      throw ApiException(hasCache
          ? 'Offline login failed. Check the Operator ID and PIN.'
          : 'This till has no offline cache. Connect once and sign in as the cashier first.');
    }
    DummyData.currentUser = cached;
    if (cached.department != null && cached.locationId != null) {
      DummyData.locationIds[cached.department!.toUpperCase()] = cached.locationId!;
    }
    await _cacheUser(cached);
    await OfflineStore.instance.loadProducts();
    return cached;
  }

  Future<bool> restoreSession() async {
    _accessToken = await _storage.read(key: _accessKey);
    _refreshToken = await _storage.read(key: _refreshKey);
    if (_accessToken == null) return false;
    try {
      await loadCurrentUser();
      if (DummyData.currentUser.isCashier) {
        try { await _refreshOfflineCacheIfStale(); } catch (_) {}
        await OfflineStore.instance.loadProducts();
        try {
          await Future.wait([
            _refreshCustomers(), _refreshSales(),
            _refreshSessionsAndCashiers(), _refreshExchangeRate(),
          ]);
        } catch (_) {}
      } else {
        try { await refreshBusinessData(); } catch (_) {}
      }
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 0) {
        final cached = await _loadCachedUser();
          if (cached != null && cached.isCashier) {
          DummyData.currentUser = cached;
            if (cached.department != null && cached.locationId != null) {
              DummyData.locationIds[cached.department!.toUpperCase()] = cached.locationId!;
            }
            await OfflineStore.instance.loadProducts();
          return true;
        }
      }
      await logout();
      return false;
    } catch (_) {
      await logout();
      return false;
    }
  }

  Future<AppUser> loadCurrentUser() async {
    final data = await _send('GET', '/auth/me/') as Map<String, dynamic>;
    return _useUserData(data);
  }

  Future<AppUser> _useUserData(Map<String, dynamic> data) async {
    final location = data['default_location'] as Map<String, dynamic>?;
    final roleName = data['is_superuser'] == true
        ? 'ADMINISTRATOR'
        : data['role']?.toString() ?? 'CASHIER';
    final role = switch (roleName) {
      'ADMINISTRATOR' => UserRole.administrator,
      'MANAGER' || 'MANAGEMENT' => UserRole.manager,
      'WAREHOUSE_OFFICER' => UserRole.warehouseOfficer,
      _ => UserRole.cashier,
    };
    final user = AppUser(
      id: data['id']?.toString() ?? '',
      username: data['username']?.toString() ?? '',
      firstName: data['first_name']?.toString() ?? '',
      lastName: data['last_name']?.toString() ?? '',
      role: role,
      operatorId: data['operator_id']?.toString(),
      phone: data['phone']?.toString(),
      locationId: location?['id']?.toString(),
      locationName: location?['name']?.toString(),
      department: location?['department']?.toString(),
    );
    DummyData.currentUser = user;
    await _cacheUser(user);
    return user;
  }

  Future<void> _cacheUser(AppUser user) async {
    final role = switch (user.role) {
      UserRole.administrator => 'ADMINISTRATOR',
      UserRole.manager => 'MANAGER',
      UserRole.warehouseOfficer => 'WAREHOUSE_OFFICER',
      UserRole.cashier => 'CASHIER',
    };
    await _storage.write(
      key: _userKey,
      value: jsonEncode({
        'id': user.id,
        'username': user.username,
        'first_name': user.firstName,
        'last_name': user.lastName,
        'role': role,
        'department': user.department,
        'operator_id': user.operatorId,
        'phone': user.phone,
        'location_id': user.locationId,
        'location_name': user.locationName,
        'verified_at': DateTime.now().toUtc().toIso8601String(),
      }),
    );
  }

  Future<AppUser?> _loadCachedUser() async {
    final raw = await _storage.read(key: _userKey);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final verifiedAt = DateTime.parse(data['verified_at'].toString());
      if (DateTime.now().toUtc().difference(verifiedAt) > const Duration(days: 30)) return null;
      final role = switch (data['role']) {
        'ADMINISTRATOR' => UserRole.administrator,
        'MANAGER' || 'MANAGEMENT' => UserRole.manager,
        'WAREHOUSE_OFFICER' => UserRole.warehouseOfficer,
        _ => UserRole.cashier,
      };
      return AppUser(
        id: data['id']?.toString() ?? '',
        username: data['username']?.toString() ?? '',
        firstName: data['first_name']?.toString() ?? '',
        lastName: data['last_name']?.toString() ?? '',
        role: role,
        department: data['department']?.toString(),
        operatorId: data['operator_id']?.toString(),
        phone: data['phone']?.toString(),
        locationId: data['location_id']?.toString(),
        locationName: data['location_name']?.toString(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> logout() async {
    _accessToken = null;
    _refreshToken = null;
    _cachedLocations = const [];
    _locationsCachedAt = null;
    _locationsInFlight = null;
    _offlineCacheUpdatedAt = null;
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _userKey);
    await _storage.delete(key: _offlineCacheTimeKey);
    DummyData.clearAll();
  }

  double _number(dynamic value) => double.tryParse(value?.toString() ?? '') ?? 0;

  Future<List<dynamic>> _all(String path, {int? limit}) async {
    final rows = <dynamic>[];
    final initial = Uri.parse(path);
    String? next = initial.replace(queryParameters: {
      ...initial.queryParameters,
      'page_size': '${limit == null ? 100 : limit.clamp(1, 100)}',
    }).toString();
    while (next != null) {
      final data = await _send('GET', next, absolute: next.startsWith('http'));
      if (data is List) { rows.addAll(data); break; }
      if (data is! Map) break;
      rows.addAll((data['results'] as List?) ?? const []);
      if (limit != null && rows.length >= limit) {
        return rows.take(limit).toList();
      }
      next = data['next']?.toString();
    }
    return rows;
  }

  Future<void> refreshBusinessData() async {
    final results = await Future.wait([
      _all('/products/'), _all('/inventory/'), _all('/categories/'),
      _all('/customers/'), _all('/sales/?ordering=-created_at', limit: 100),
      _all('/cash-sessions/?ordering=-opened_at', limit: 100),
      _all('/locations/'), _send('GET', '/settings/exchange-rate/'),
    ]);
    final inventory = results[1] as List;
    final stock = <String, double>{};
    for (final row in inventory) {
      stock.update('${row['product']}', (value) => value + _number(row['quantity_on_hand']), ifAbsent: () => _number(row['quantity_on_hand']));
    }
    final locations = results[6] as List;
    _cachedLocations = locations;
    _locationsCachedAt = DateTime.now();
    final locationById = {for (final row in locations) '${row['id']}': row};
    DummyData.locationIds = {for (final row in locations) if (row['is_active'] != false) '${row['department']}': '${row['id']}'};
    DummyData.locationsByName = {
      for (final row in locations)
        if (row['is_active'] != false) '${row['name']}': '${row['id']}',
    };
    DummyData.products = (results[0] as List)
        .where((row) => row['is_active'] != false)
        .map((row) => Product(
      id: '${row['id']}', name: '${row['name']}', sku: '${row['sku']}',
      barcode: row['barcode']?.toString(), plu: row['plu']?.toString(),
      category: '${row['category_name'] ?? ''}', department: '${row['department']}',
      unit: '${row['unit_code'] ?? ''}', costPrice: _number(row['cost_price']),
      retailPrice: _number(row['retail_price']), wholesalePrice: _number(row['wholesale_price']),
      stock: stock['${row['id']}'] ?? 0, reorderLevel: _number(row['reorder_threshold']),
      isWeighed: row['is_weighed'] == true, isActive: row['is_active'] != false,
      taxRate: _number(row['tax_rate']),
    )).toList();
    DummyData.categories = (results[2] as List).map((row) => Category(id: '${row['id']}', name: '${row['name']}', department: '${row['department']}')).toList();
    DummyData.customers = (results[3] as List).map((row) => Customer(
      id: '${row['id']}', name: '${row['name']}', phone: row['phone']?.toString(),
      email: row['email']?.toString(), address: row['address']?.toString(),
      creditLimit: _number(row['credit_limit']), outstandingBalance: _number(row['current_balance']),
      isActive: row['is_active'] != false,
    )).toList();
    DummyData.sales = (results[4] as List).map((row) {
      final location = locationById['${row['location']}'];
      final payments = (row['payments'] as List?) ?? const [];
      return Sale(
        id: '${row['id']}', receiptNumber: '${row['receipt_number']}',
        dateTime: DateTime.tryParse('${row['created_at']}') ?? DateTime.now(),
        customerName: '${row['customer_name']}'.isEmpty ? 'Walk-in' : '${row['customer_name']}',
        cashierName: '${row['cashier_name']}', tillNumber: '${row['till_number'] ?? 'TILL-01'}',
        saleType: '${row['sale_type']}', paymentMethod: payments.isEmpty ? '' : '${payments.first['method']}',
        subtotal: _number(row['subtotal_amount']), discount: _number(row['discount_amount']),
        tax: _number(row['tax_amount']), total: _number(row['total_amount']),
        status: '${row['status']}'.toLowerCase(), department: '${location?['department'] ?? ''}',
        voidReason: row['void_reason']?.toString() ?? '',
        items: ((row['items'] as List?) ?? const []).map((item) => SaleItem(
          productId: '${item['product']}', productName: '${item['product_name']}',
          quantity: _number(item['quantity']), unit: '${item['product_unit'] ?? ''}',
          unitPrice: _number(item['unit_sale_price']),
          unitCostPrice: _number(item['unit_cost_price']),
          lineTotal: _number(item['line_total']),
        )).toList(),
      );
    }).toList();
    DummyData.cashSessions = (results[5] as List).map((row) {
      final location = locationById['${row['location']}'];
      return CashSession(
        id: '${row['id']}', tillNumber: '${row['till_number']}', locationName: '${row['location_name']}',
        department: '${location?['department'] ?? ''}', operatorName: '${row['operator_name']}',
        operatorId: '${row['operator']}', openedAt: DateTime.tryParse('${row['opened_at']}') ?? DateTime.now(),
        closedAt: DateTime.tryParse('${row['closed_at']}'),
        openingFloat: _number(row['opening_float']), cashSales: _number(row['cash_sales']),
        expectedCash: _number(row['expected_cash']), actualCash: row['closing_cash'] == null ? null : _number(row['closing_cash']),
        variance: row['variance'] == null ? null : _number(row['variance']), status: '${row['status']}',
      );
    }).toList();
    final rate = results[7] as Map;
    final exchangeValue = rate['rate'] ?? rate['usd_to_zwg'];
    DummyData.exchangeRate = exchangeValue == null ? null : _number(exchangeValue);
    if (DummyData.currentUser.role != UserRole.cashier) {
      final managementResults = await Future.wait([
        _all('/users/?role=CASHIER&is_active=true'),
        _all('/expenses/'),
        _all('/suppliers/'),
        _all('/purchases/'),
        _all('/transfers/'),
      ]);
      final users = managementResults[0];
      DummyData.cashiers = users.map((row) {
        final locationId = row['default_location']?.toString();
        final location = locationById[locationId];
        final name = '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
        final sessions = DummyData.cashSessions.where((s) => s.operatorId == '${row['id']}');
        final open = sessions.where((s) => s.isOpen);
        return CashierOperator(
          id: '${row['id']}', username: '${row['username'] ?? ''}',
          code: '${row['operator_id'] ?? ''}',
          name: name.isEmpty ? '${row['username']}' : name,
          phone: '${row['phone'] ?? ''}',
          department: '${location?['department'] ?? ''}',
          currentAssignment: open.isEmpty ? null : open.first.tillNumber,
          totalShifts: sessions.length, onDuty: open.isNotEmpty,
        );
      }).toList();

      const expenseLabels = {
        'UTILITIES': 'Electricity',
        'MAINTENANCE': 'Maintenance',
        'SUPPLIES': 'Packaging',
        'TRANSPORT': 'Transport',
        'STAFF': 'Wages',
        'OTHER': 'Other',
      };
      DummyData.expenses = (managementResults[1] as List).map((row) {
        final location = locationById['${row['location']}'];
        final department = '${location?['department'] ?? ''}';
        return Expense(
          id: '${row['id']}',
          reference: '${row['receipt_voucher'] ?? ''}'.isEmpty ? '${row['id']}'.substring(0, 8) : '${row['receipt_voucher']}',
          category: expenseLabels['${row['category']}'] ?? '${row['category']}',
          description: '${row['title']}',
          allocation: department == 'GROCERY' ? 'Grocery' : department == 'BUTCHERY' ? 'Butchery' : '${row['location_name'] ?? 'Business-Wide'}',
          paymentMethod: '${row['payment_method']}',
          amount: _number(row['amount']),
          date: DateTime.tryParse('${row['date']}') ?? DateTime.now(),
        );
      }).toList();
      DummyData.suppliers = (managementResults[2] as List).map((row) => Supplier(
        id: '${row['id']}', name: '${row['name']}', code: '${row['code']}',
        contactPerson: row['contact_person']?.toString(), phone: row['phone']?.toString(),
        email: row['email']?.toString(), address: row['address']?.toString(),
        balanceOwed: _number(row['balance']), isActive: row['is_active'] != false,
      )).toList();
      DummyData.purchases = (managementResults[3] as List).map((row) {
        final date = DateTime.tryParse('${row['received_at'] ?? row['created_at']}') ?? DateTime.now();
        final destination = locationById['${row['destination_location']}'];
        final status = '${row['status']}';
        return Purchase(
          id: '${row['id']}', poNumber: '${row['po_number']}', supplierName: '${row['supplier_name']}',
          destination: '${row['destination_location_name']}', itemCount: ((row['items'] as List?) ?? const []).length,
          total: _number(row['total_cost']), receivedDate: Fmt.date(date.toLocal()),
          date: date, department: '${destination?['department'] ?? ''}',
          status: status.isEmpty ? '' : '${status[0]}${status.substring(1).toLowerCase()}',
        );
      }).toList();
      DummyData.transfers = (managementResults[4] as List).map((row) {
        final date = DateTime.tryParse('${row['created_at']}');
        final status = '${row['status']}';
        return StockTransfer(
          id: '${row['id']}', transferNumber: '${row['transfer_number']}',
          source: '${row['source_location_name']}', destination: '${row['destination_location_name']}',
          itemCount: ((row['items'] as List?) ?? const []).length,
          createdDate: date == null ? '' : Fmt.date(date.toLocal()),
          status: status.isEmpty ? '' : '${status[0]}${status.substring(1).toLowerCase()}',
        );
      }).toList();
    }
  }

  Future<List<dynamic>> _locations({bool force = false}) async {
    final fresh = _locationsCachedAt != null &&
        DateTime.now().difference(_locationsCachedAt!) < const Duration(minutes: 10);
    if (!force && fresh && _cachedLocations.isNotEmpty) return _cachedLocations;
    if (_locationsInFlight != null) return _locationsInFlight!;
    final request = _all('/locations/');
    _locationsInFlight = request;
    try {
      _cachedLocations = await request;
      _locationsCachedAt = DateTime.now();
      DummyData.locationIds = {
        for (final row in _cachedLocations)
          if (row['is_active'] != false) '${row['department']}': '${row['id']}',
      };
      DummyData.locationsByName = {
        for (final row in _cachedLocations)
          if (row['is_active'] != false) '${row['name']}': '${row['id']}',
      };
      return _cachedLocations;
    } finally {
      _locationsInFlight = null;
    }
  }

  Future<void> _refreshCatalog() async {
    final results = await Future.wait([
      _all('/products/'),
      _all('/inventory/'),
      _all('/categories/'),
      _locations(),
    ]);
    final inventory = results[1] as List;
    final stock = <String, double>{};
    for (final row in inventory) {
      stock.update(
        '${row['product']}',
        (value) => value + _number(row['quantity_on_hand']),
        ifAbsent: () => _number(row['quantity_on_hand']),
      );
    }
    DummyData.products = (results[0] as List)
        .where((row) => row['is_active'] != false)
        .map((row) => Product(
              id: '${row['id']}', name: '${row['name']}', sku: '${row['sku']}',
              barcode: row['barcode']?.toString(), plu: row['plu']?.toString(),
              category: '${row['category_name'] ?? ''}', department: '${row['department']}',
              unit: '${row['unit_code'] ?? ''}', costPrice: _number(row['cost_price']),
              retailPrice: _number(row['retail_price']), wholesalePrice: _number(row['wholesale_price']),
              stock: stock['${row['id']}'] ?? 0, reorderLevel: _number(row['reorder_threshold']),
              isWeighed: row['is_weighed'] == true, isActive: row['is_active'] != false,
              taxRate: _number(row['tax_rate']),
            ))
        .toList();
    DummyData.categories = (results[2] as List)
        .map((row) => Category(
              id: '${row['id']}', name: '${row['name']}', department: '${row['department']}',
            ))
        .toList();
  }

  Future<void> _refreshCustomers() async {
    final rows = await _all('/customers/');
    DummyData.customers = rows.map((row) => Customer(
          id: '${row['id']}', name: '${row['name']}', phone: row['phone']?.toString(),
          email: row['email']?.toString(), address: row['address']?.toString(),
          creditLimit: _number(row['credit_limit']), outstandingBalance: _number(row['current_balance']),
          isActive: row['is_active'] != false,
        )).toList();
  }

  Future<void> _refreshExchangeRate() async {
    final rate = await _send('GET', '/settings/exchange-rate/') as Map;
    final value = rate['rate'] ?? rate['usd_to_zwg'];
    DummyData.exchangeRate = value == null ? null : _number(value);
  }

  Future<void> _refreshSales() async {
    final results = await Future.wait([
      _all('/sales/?ordering=-created_at', limit: 100),
      _locations(),
    ]);
    final locations = results[1] as List;
    final locationById = {for (final row in locations) '${row['id']}': row};
    DummyData.sales = (results[0] as List).map((row) {
      final location = locationById['${row['location']}'];
      final payments = (row['payments'] as List?) ?? const [];
      return Sale(
        id: '${row['id']}', receiptNumber: '${row['receipt_number']}',
        dateTime: DateTime.tryParse('${row['created_at']}') ?? DateTime.now(),
        customerName: '${row['customer_name']}'.isEmpty ? 'Walk-in' : '${row['customer_name']}',
        cashierName: '${row['cashier_name']}', tillNumber: '${row['till_number'] ?? 'TILL-01'}',
        saleType: '${row['sale_type']}', paymentMethod: payments.isEmpty ? '' : '${payments.first['method']}',
        subtotal: _number(row['subtotal_amount']), discount: _number(row['discount_amount']),
        tax: _number(row['tax_amount']), total: _number(row['total_amount']),
        status: '${row['status']}'.toLowerCase(), department: '${location?['department'] ?? ''}',
        voidReason: row['void_reason']?.toString() ?? '',
        items: ((row['items'] as List?) ?? const []).map((item) => SaleItem(
              productId: '${item['product']}', productName: '${item['product_name']}',
              quantity: _number(item['quantity']), unit: '${item['product_unit'] ?? ''}',
              unitPrice: _number(item['unit_sale_price']), unitCostPrice: _number(item['unit_cost_price']),
              lineTotal: _number(item['line_total']),
            )).toList(),
      );
    }).toList();
  }

  void _applyCheckoutResponse(
    Map<String, dynamic> row,
    String department,
    List<Map<String, dynamic>> requestedItems,
  ) {
    final payments = (row['payments'] as List?) ?? const [];
    final sale = Sale(
      id: '${row['id']}', receiptNumber: '${row['receipt_number']}',
      dateTime: DateTime.tryParse('${row['created_at']}') ?? DateTime.now(),
      customerName: '${row['customer_name']}'.isEmpty ? 'Walk-in' : '${row['customer_name']}',
      cashierName: '${row['cashier_name']}', tillNumber: '${row['till_number'] ?? department}',
      saleType: '${row['sale_type']}', paymentMethod: payments.isEmpty ? '' : '${payments.first['method']}',
      subtotal: _number(row['subtotal_amount']), discount: _number(row['discount_amount']),
      tax: _number(row['tax_amount']), total: _number(row['total_amount']),
      status: '${row['status']}'.toLowerCase(), department: department,
      items: ((row['items'] as List?) ?? const []).map((item) => SaleItem(
            productId: '${item['product']}', productName: '${item['product_name']}',
            quantity: _number(item['quantity']), unit: '${item['product_unit'] ?? ''}',
            unitPrice: _number(item['unit_sale_price']), unitCostPrice: _number(item['unit_cost_price']),
            lineTotal: _number(item['line_total']),
          )).toList(),
    );
    DummyData.sales.removeWhere((existing) => existing.id == sale.id);
    DummyData.sales.insert(0, sale);
    if (DummyData.sales.length > 100) {
      DummyData.sales.removeRange(100, DummyData.sales.length);
    }
    final sold = <String, double>{
      for (final item in requestedItems)
        '${item['product_id']}': _number(item['quantity']),
    };
    DummyData.products = DummyData.products.map((product) {
      final quantity = sold[product.id];
      return quantity == null
          ? product
          : product.withStock((product.stock - quantity).clamp(0.0, double.infinity).toDouble());
    }).toList();
    final paymentMethod = payments.isEmpty ? '' : '${payments.first['method']}';
    if (paymentMethod == 'CASH_USD' || paymentMethod == 'CASH_ZWG') {
      final cashAmount = _number(row['total_amount']);
      DummyData.cashSessions = DummyData.cashSessions.map((session) {
        final currentOperator = session.operatorId == DummyData.currentUser.id;
        final currentDepartment = session.department == department;
        return session.isOpen && currentOperator && currentDepartment
            ? session.withAdditionalCashSale(cashAmount)
            : session;
      }).toList();
    }
  }

  Future<void> _refreshSessionsAndCashiers() async {
    final includeCashiers = DummyData.currentUser.role != UserRole.cashier;
    final results = await Future.wait([
      _all('/cash-sessions/?ordering=-opened_at', limit: 100),
      if (includeCashiers) _all('/users/?role=CASHIER&is_active=true'),
      _locations(),
    ]);
    final locations = results[includeCashiers ? 2 : 1] as List;
    final locationById = {for (final row in locations) '${row['id']}': row};
    DummyData.cashSessions = (results[0] as List).map((row) {
      final location = locationById['${row['location']}'];
      return CashSession(
        id: '${row['id']}', tillNumber: '${row['till_number']}', locationName: '${row['location_name']}',
        department: '${location?['department'] ?? ''}', operatorName: '${row['operator_name']}',
        operatorId: '${row['operator']}', openedAt: DateTime.tryParse('${row['opened_at']}') ?? DateTime.now(),
        closedAt: DateTime.tryParse('${row['closed_at']}'), openingFloat: _number(row['opening_float']),
        cashSales: _number(row['cash_sales']), expectedCash: _number(row['expected_cash']),
        actualCash: row['closing_cash'] == null ? null : _number(row['closing_cash']),
        variance: row['variance'] == null ? null : _number(row['variance']), status: '${row['status']}',
      );
    }).toList();
    if (!includeCashiers) return;
    DummyData.cashiers = (results[1] as List).map((row) {
      final location = locationById[row['default_location']?.toString()];
      final name = '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
      final sessions = DummyData.cashSessions.where((session) => session.operatorId == '${row['id']}');
      final open = sessions.where((session) => session.isOpen);
      return CashierOperator(
        id: '${row['id']}', username: '${row['username'] ?? ''}', code: '${row['operator_id'] ?? ''}',
        name: name.isEmpty ? '${row['username']}' : name, phone: '${row['phone'] ?? ''}',
        department: '${location?['department'] ?? ''}',
        currentAssignment: open.isEmpty ? null : open.first.tillNumber,
        totalShifts: sessions.length, onDuty: open.isNotEmpty,
      );
    }).toList();
  }

  Future<void> _refreshExpenses() async {
    final results = await Future.wait([_all('/expenses/'), _locations()]);
    final locationById = {for (final row in results[1] as List) '${row['id']}': row};
    const labels = {
      'UTILITIES': 'Electricity', 'MAINTENANCE': 'Maintenance',
      'SUPPLIES': 'Packaging', 'TRANSPORT': 'Transport',
      'STAFF': 'Wages', 'OTHER': 'Other',
    };
    DummyData.expenses = (results[0] as List).map((row) {
      final location = locationById['${row['location']}'];
      final department = '${location?['department'] ?? ''}';
      return Expense(
        id: '${row['id']}',
        reference: '${row['receipt_voucher'] ?? ''}'.isEmpty ? '${row['id']}'.substring(0, 8) : '${row['receipt_voucher']}',
        category: labels['${row['category']}'] ?? '${row['category']}', description: '${row['title']}',
        allocation: department == 'GROCERY' ? 'Grocery' : department == 'BUTCHERY' ? 'Butchery' : '${row['location_name'] ?? 'Business-Wide'}',
        paymentMethod: '${row['payment_method']}', amount: _number(row['amount']),
        date: DateTime.tryParse('${row['date']}') ?? DateTime.now(),
      );
    }).toList();
  }

  Future<void> _refreshSuppliers() async {
    final rows = await _all('/suppliers/');
    DummyData.suppliers = rows.map((row) => Supplier(
          id: '${row['id']}', name: '${row['name']}', code: '${row['code']}',
          contactPerson: row['contact_person']?.toString(), phone: row['phone']?.toString(),
          email: row['email']?.toString(), address: row['address']?.toString(),
          balanceOwed: _number(row['balance']), isActive: row['is_active'] != false,
        )).toList();
  }

  Future<void> _refreshPurchases() async {
    final results = await Future.wait([_all('/purchases/'), _locations()]);
    final locationById = {for (final row in results[1] as List) '${row['id']}': row};
    DummyData.purchases = (results[0] as List).map((row) {
      final date = DateTime.tryParse('${row['received_at'] ?? row['created_at']}') ?? DateTime.now();
      final destination = locationById['${row['destination_location']}'];
      final status = '${row['status']}';
      return Purchase(
        id: '${row['id']}', poNumber: '${row['po_number']}', supplierName: '${row['supplier_name']}',
        destination: '${row['destination_location_name']}', itemCount: ((row['items'] as List?) ?? const []).length,
        total: _number(row['total_cost']), receivedDate: Fmt.date(date.toLocal()), date: date,
        department: '${destination?['department'] ?? ''}',
        status: status.isEmpty ? '' : '${status[0]}${status.substring(1).toLowerCase()}',
      );
    }).toList();
  }

  Future<void> _refreshTransfers() async {
    final rows = await _all('/transfers/');
    DummyData.transfers = rows.map((row) {
      final date = DateTime.tryParse('${row['created_at']}');
      final status = '${row['status']}';
      return StockTransfer(
        id: '${row['id']}', transferNumber: '${row['transfer_number']}',
        source: '${row['source_location_name']}', destination: '${row['destination_location_name']}',
        itemCount: ((row['items'] as List?) ?? const []).length,
        createdDate: date == null ? '' : Fmt.date(date.toLocal()),
        status: status.isEmpty ? '' : '${status[0]}${status.substring(1).toLowerCase()}',
      );
    }).toList();
  }

  Future<void> refreshAuditLogs() async {
    final rows = await _all('/audit-logs/', limit: 100);
    DummyData.auditLogs = rows.map((row) {
      final details = Map<String, dynamic>.from(row['details'] as Map? ?? const {});
      final entity = row['entity_type']?.toString() ?? 'System';
      final rawAction = row['action']?.toString() ?? 'EVENT';
      final action = rawAction
          .split('_')
          .where((part) => part.isNotEmpty)
          .map((part) => '${part[0]}${part.substring(1).toLowerCase()}')
          .join(' ');
      final module = switch (entity.toLowerCase()) {
        'sale' || 'payment' => 'Sales',
        'inventory' || 'product' || 'purchase' || 'stockmovement' || 'stocktransfer' => 'Inventory',
        'cashsession' => 'Cash Session',
        'exchangerate' || 'user' => 'Settings',
        _ => 'Operations',
      };
      final departmentValue = details['department']?.toString() ??
          details['location']?.toString() ??
          details['location_code']?.toString() ??
          '';
      final upperDepartment = departmentValue.toUpperCase();
      final department = upperDepartment.contains('GROC')
          ? 'Grocery'
          : upperDepartment.contains('BUTCH')
              ? 'Butchery'
              : 'All';
      final reference = details['receipt_number']?.toString() ??
          details['reference']?.toString() ??
          details['sku']?.toString() ??
          row['entity_id']?.toString() ??
          '';
      final detailText = details.isEmpty
          ? '$action on $entity'
          : details.entries.map((entry) {
              final label = entry.key.replaceAll('_', ' ');
              final value = entry.value is Map || entry.value is List
                  ? jsonEncode(entry.value)
                  : entry.value.toString();
              return '$label: $value';
            }).join(' · ');
      final createdAt = DateTime.tryParse(row['created_at']?.toString() ?? '');
      return AuditLog(
        id: row['id']?.toString() ?? '',
        timestamp: createdAt == null ? '' : Fmt.dateTime(createdAt.toLocal()),
        userName: row['user_name']?.toString().trim().isNotEmpty == true
            ? row['user_name'].toString()
            : 'System',
        module: module,
        action: action,
        department: department,
        reference: reference,
        details: detailText,
      );
    }).toList();
  }

  Future<BusinessOverview> fetchBusinessOverview({
    required String period,
    required String department,
  }) async {
    final periodCode = switch (period) {
      'Today' => 'today',
      'Yesterday' => 'yesterday',
      'This month' => 'month',
      _ => 'week',
    };
    final query = Uri(queryParameters: {
      'period': periodCode,
      if (department != 'All') 'department': department,
    }).query;
    final row = await _send('GET', '/reports/business-overview/?$query')
        as Map<String, dynamic>;
    return BusinessOverview(
      netSales: _number(row['net_sales']),
      transactions: int.tryParse('${row['transactions']}') ?? 0,
      grossProfit: _number(row['gross_profit']),
      grossMargin: _number(row['gross_margin']),
      stockAlerts: int.tryParse('${row['stock_alerts']}') ?? 0,
      operatingExpenses: _number(row['operating_expenses']),
      customerCredit: _number(row['customer_credit']),
      topSellers: ((row['top_sellers'] as List?) ?? const [])
          .map((item) => DashboardTopSeller(
                name: '${item['name']}', unit: '${item['unit']}',
                quantity: _number(item['quantity']),
                revenue: _number(item['revenue']),
              ))
          .toList(),
    );
  }

  Future<void> createCashier({
    required String fullName, required String phone, required String department,
    required String operatorId, required String username, required String password,
    required String pin,
  }) async {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final locationId = DummyData.locationIds[department.toUpperCase()];
    if (locationId == null) throw ApiException('No active $department location exists. Add the location first.');
    await _send('POST', '/users/', body: {
      'username': username.trim(), 'first_name': parts.first,
      'last_name': parts.length > 1 ? parts.sublist(1).join(' ') : '',
      'phone': phone.trim(), 'role': 'CASHIER', 'operator_id': operatorId.trim(),
      'password': password, 'pin': pin, 'default_location': locationId, 'is_active': true,
    });
    await _refreshSessionsAndCashiers();
  }

  Future<void> refreshOfflineCache() async {
    final data = await _send('GET', '/offline/bootstrap/') as Map<String, dynamic>;
    await OfflineStore.instance.replaceBootstrap(data);
    _offlineCacheUpdatedAt = DateTime.now();
    await _storage.write(
      key: _offlineCacheTimeKey,
      value: _offlineCacheUpdatedAt!.toUtc().toIso8601String(),
    );
  }

  Future<void> _refreshOfflineCacheIfStale() async {
    if (_offlineCacheUpdatedAt == null) {
      final stored = await _storage.read(key: _offlineCacheTimeKey);
      _offlineCacheUpdatedAt = stored == null
          ? null
          : DateTime.tryParse(stored)?.toLocal();
    }
    final fresh = _offlineCacheUpdatedAt != null &&
        DateTime.now().difference(_offlineCacheUpdatedAt!) < const Duration(minutes: 15);
    if (!fresh) await refreshOfflineCache();
  }

  Future<void> updateCashier({
    required String id,
    required String fullName,
    required String phone,
    required String department,
    required String operatorId,
    required String username,
    String password = '',
    String pin = '',
  }) async {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final locationId = DummyData.locationIds[department.toUpperCase()];
    if (locationId == null) {
      throw ApiException('No active $department location exists. Add the location first.');
    }
    final body = <String, dynamic>{
      'username': username.trim(),
      'first_name': parts.first,
      'last_name': parts.length > 1 ? parts.sublist(1).join(' ') : '',
      'phone': phone.trim(),
      'role': 'CASHIER',
      'operator_id': operatorId.trim(),
      'default_location': locationId,
      'is_active': true,
    };
    if (password.isNotEmpty) body['password'] = password;
    if (pin.isNotEmpty) body['pin'] = pin;
    await _send('PATCH', '/users/$id/', body: body);
    await _refreshSessionsAndCashiers();
  }

  Future<void> createCustomer({
    required String name,
    required String phone,
    required String email,
    required String address,
    required double creditLimit,
  }) async {
    await _send('POST', '/customers/', body: {
      'name': name.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'address': address.trim(),
      'credit_limit': creditLimit,
      'is_active': true,
    });
    await _refreshCustomers();
  }

  Future<void> createExpense({
    required String category,
    required double amount,
    required String paymentMethod,
    required String allocation,
    required String description,
    required String reference,
  }) async {
    final department = allocation == 'Butchery' ? 'BUTCHERY' : 'GROCERY';
    final locationId = DummyData.locationIds[department] ??
        (DummyData.locationsByName.values.isEmpty ? null : DummyData.locationsByName.values.first);
    if (locationId == null) throw const ApiException('No active location exists for this expense.');
    final categoryCode = switch (category) {
      'Electricity' || 'Rent' || 'Security' => 'UTILITIES',
      'Maintenance' => 'MAINTENANCE',
      'Packaging' || 'Office Supplies' => 'SUPPLIES',
      'Transport' => 'TRANSPORT',
      'Wages' => 'STAFF',
      _ => 'OTHER',
    };
    await _send('POST', '/expenses/', body: {
      'location': locationId,
      'category': categoryCode,
      'title': description.trim().isEmpty ? category : description.trim(),
      'amount': amount,
      'payment_method': paymentMethod,
      'date': DateTime.now().toIso8601String().substring(0, 10),
      'receipt_voucher': reference.trim(),
      'notes': allocation == 'Business-Wide' ? 'Business-Wide allocation' : '',
    });
    await _refreshExpenses();
  }

  Future<void> createSupplier({
    required String name,
    required String contactPerson,
    required String phone,
    required String email,
    required String address,
    required double openingBalance,
  }) async {
    final cleanCode = name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    await _send('POST', '/suppliers/', body: {
      'name': name.trim(),
      'code': 'SUP-${cleanCode.isEmpty ? DateTime.now().millisecondsSinceEpoch : cleanCode}',
      'contact_person': contactPerson.trim(),
      'phone': phone.trim(),
      'email': email.trim(),
      'address': address.trim(),
      'balance': openingBalance,
      'is_active': true,
    });
    await _refreshSuppliers();
  }

  Future<void> updateSupplierBalance(Supplier supplier, double newBalance) async {
    await _send('PATCH', '/suppliers/${supplier.id}/', body: {
      'name': supplier.name,
      'code': supplier.code,
      'contact_person': supplier.contactPerson ?? '',
      'phone': supplier.phone ?? '',
      'email': supplier.email ?? '',
      'address': supplier.address ?? '',
      'balance': newBalance,
      'is_active': supplier.isActive,
    });
    await _refreshSuppliers();
  }

  Future<void> receivePurchase({
    required String supplierId,
    required String destinationLocationId,
    required String productId,
    required double quantity,
    required double unitCost,
    required String notes,
  }) async {
    final purchase = await _send('POST', '/purchases/', body: {
      'supplier': supplierId,
      'destination_location': destinationLocationId,
      'notes': notes.trim(),
      'items': [
        {'product': productId, 'quantity_ordered': quantity, 'unit_cost': unitCost},
      ],
    }) as Map<String, dynamic>;
    await _send('POST', '/purchases/${purchase['id']}/receive/', body: const {});
    await Future.wait([_refreshCatalog(), _refreshPurchases(), _refreshSuppliers()]);
  }

  Future<void> createAndReceiveTransfer({
    required String sourceLocationId,
    required String destinationLocationId,
    required String productId,
    required double quantity,
  }) async {
    if (sourceLocationId == destinationLocationId) {
      throw const ApiException('Source and destination must differ.');
    }
    final transfer = await _send('POST', '/transfers/', body: {
      'source_location': sourceLocationId,
      'destination_location': destinationLocationId,
      'items': [
        {'product': productId, 'quantity_requested': quantity},
      ],
    }) as Map<String, dynamic>;
    final id = transfer['id'];
    await _send('POST', '/transfers/$id/dispatch/', body: const {});
    await _send('POST', '/transfers/$id/receive/', body: const {});
    await Future.wait([_refreshCatalog(), _refreshTransfers()]);
  }

  Future<void> recordCustomerPayment({
    required String customerId,
    required double amountUsd,
    required String paymentMethod,
  }) async {
    final isZwg = paymentMethod == 'Cash ZWG';
    final rate = DummyData.exchangeRate;
    if (isZwg && rate == null) {
      throw const ApiException('Set the USD to ZWG exchange rate before recording this payment.');
    }
    final method = switch (paymentMethod) {
      'EcoCash' => 'ECOCASH',
      'Bank Transfer' => 'BANK_TRANSFER',
      'Card/Swipe' => 'CARD',
      'Cash ZWG' => 'CASH_ZWG',
      _ => 'CASH_USD',
    };
    await _send('POST', '/customers/$customerId/payments/', body: {
      'amount': isZwg ? amountUsd * rate! : amountUsd,
      'currency': isZwg ? 'ZWG' : 'USD',
      'method': method,
    });
    await _refreshCustomers();
  }

  Future<void> createProduct({
    required String name,
    required String sku,
    String? barcode,
    required String categoryName,
    required String department,
    required String unitCode,
    required double costPrice,
    required double retailPrice,
    required double wholesalePrice,
    required double openingStock,
    required double reorderLevel,
  }) async {
    final cleanCategory = categoryName.trim();
    if (cleanCategory.isEmpty) throw const ApiException('Enter a product category.');
    final categories = await _all('/categories/');
    final units = await _all('/units/');
    Map? category;
    for (final row in categories.cast<Map>()) {
      if (row['name']?.toString().toLowerCase() == cleanCategory.toLowerCase()) {
        category = row;
        break;
      }
    }
    Map? unit;
    for (final row in units.cast<Map>()) {
      final requested = unitCode.toLowerCase();
      if (row['short_code']?.toString().toLowerCase() == requested ||
          row['name']?.toString().toLowerCase() == requested) {
        unit = row;
        break;
      }
    }
    if (category == null) {
      category = await _send('POST', '/categories/', body: {
        'name': cleanCategory,
        'code': '${department.substring(0, 2)}-${cleanCategory.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase()}',
        'department': department,
        'description': 'Created during product setup',
        'is_active': true,
      }) as Map<String, dynamic>;
    }
    if (unit == null) {
      unit = await _send('POST', '/units/', body: {
        'name': unitCode[0].toUpperCase() + unitCode.substring(1),
        'short_code': unitCode.toLowerCase(),
        'allow_decimals': unitCode.toLowerCase() == 'kg',
      }) as Map<String, dynamic>;
    }

    final created = await _send('POST', '/products/', body: {
      'name': name.trim(),
      'sku': sku.trim(),
      'barcode': barcode?.trim().isEmpty == true ? null : barcode?.trim(),
      'category': category['id'],
      'unit': unit['id'],
      'department': department,
      'cost_price': costPrice,
      'retail_price': retailPrice,
      'wholesale_price': wholesalePrice,
      'is_weighed': unitCode.toLowerCase() == 'kg',
      'reorder_threshold': reorderLevel,
      'is_active': true,
    }) as Map<String, dynamic>;
    if (openingStock > 0) {
      await adjustStock(
        productId: created['id'].toString(),
        department: department,
        quantityDelta: openingStock,
        reason: 'Opening stock',
        refresh: false,
      );
    }
    await _refreshCatalog();
  }

  Future<void> updateProduct({
    required Product product,
    required String name,
    required double costPrice,
    required double retailPrice,
    required double wholesalePrice,
    required double reorderLevel,
  }) async {
    await _send('PATCH', '/products/${product.id}/', body: {
      'name': name.trim(),
      'cost_price': costPrice,
      'retail_price': retailPrice,
      'wholesale_price': wholesalePrice,
      'reorder_threshold': reorderLevel,
    });
    await _refreshCatalog();
  }

  Future<void> updateExchangeRate(double rate) async {
    await _send('POST', '/settings/exchange-rate/', body: {'usd_to_zwg': rate});
    DummyData.exchangeRate = rate;
  }

  Future<void> adjustStock({
    required String productId,
    required String department,
    required double quantityDelta,
    required String reason,
    bool refresh = true,
  }) async {
    final locationId = DummyData.locationIds[department.toUpperCase()];
    if (locationId == null) {
      throw ApiException('No active $department location exists. Add the location first.');
    }
    await _send('POST', '/inventory/adjust/', body: {
      'location_id': locationId,
      'product_id': productId,
      'quantity_delta': quantityDelta,
      'reason': reason,
    });
    if (refresh) await _refreshCatalog();
  }

  Future<void> deleteCashier(String id) async {
    await _send('DELETE', '/users/$id/');
    await _refreshSessionsAndCashiers();
  }

  Future<String> deleteProduct(String id) async {
    final response = await _send('DELETE', '/products/$id/');
    await _refreshCatalog();
    return response is Map && response['detail'] != null
        ? response['detail'].toString()
        : 'Product deleted.';
  }

  Future<void> changeAdminPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _send('POST', '/auth/change-password/', body: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }

  Future<void> voidSale({required String saleId, required String reason}) async {
    final trimmedReason = reason.trim();
    await _send('POST', '/sales/$saleId/void/', body: {
      'reason': trimmedReason,
    });

    final index = DummyData.sales.indexWhere((sale) => sale.id == saleId);
    if (index >= 0) {
      final voidedSale = DummyData.sales[index];
      DummyData.sales[index] = voidedSale.withVoidReason(trimmedReason);
      for (final item in voidedSale.items) {
        final productIndex = DummyData.products.indexWhere(
          (product) => product.id == item.productId,
        );
        if (productIndex >= 0) {
          final product = DummyData.products[productIndex];
          DummyData.products[productIndex] = product.withStock(
            product.stock + item.quantity,
          );
        }
      }
    }
    unawaited(_refreshAfterVoid());
  }

  Future<void> _refreshAfterVoid() async {
    try {
      await Future.wait([_refreshSales(), _refreshCatalog()]);
    } catch (_) {
      // Local state already reflects the successful server operation.
    }
    try {
      await refreshAuditLogs();
    } catch (_) {
      // Audit refresh can retry when the screen is next opened.
    }
  }

  Future<Uint8List> downloadReceiptPdf(String receiptNumber) =>
      _download('/exports/receipts/${Uri.encodeComponent(receiptNumber)}/pdf/');

  Future<Uint8List> downloadSalesExcel() => _download('/exports/sales/excel/');

  Future<Uint8List> downloadInventoryExcel() => _download('/exports/inventory/excel/');

  Future<Uint8List> downloadGrossProfitExcel({
    required String start,
    required String end,
    required String department,
  }) {
    final query = Uri(queryParameters: {
      'start': start,
      'end': end,
      if (department != 'All') 'department': department,
    }).query;
    return _download('/exports/gross-profit/excel/?$query');
  }

  Future<Uint8List> downloadManagementReportExcel({
    required String type,
    required String start,
    required String end,
    required String department,
  }) {
    final query = Uri(queryParameters: {
      'type': type,
      'start': start,
      'end': end,
      if (department != 'All') 'department': department,
    }).query;
    return _download('/exports/management/excel/?$query');
  }

  Future<Uint8List> _download(String path) async {
    final uri = Uri.parse('$baseUrl$path');
    try {
      final response = await http.get(uri, headers: {
        'Accept': '*/*',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      }).timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        var message = 'Download failed (${response.statusCode}).';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['detail'] != null) message = decoded['detail'].toString();
        } catch (_) {}
        throw ApiException(message, response.statusCode);
      }
      return response.bodyBytes;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException('Cannot reach the server to download this file.');
    }
  }

  Future<void> openCashSession({required String tillNumber, required CashierOperator cashier, required double openingFloat}) async {
    final locationId = DummyData.locationIds[cashier.department.toUpperCase()];
    if (locationId == null) throw ApiException('The cashier has no valid department location.');
    await _send('POST', '/cash-sessions/open/', body: {
      'location_id': locationId, 'till_number': tillNumber, 'opening_float': openingFloat,
      'operator_id': cashier.id,
    });
    await _refreshSessionsAndCashiers();
  }

  Future<void> closeCashSession(CashSession session, double closingCash, String notes) async {
    await _send('POST', '/cash-sessions/close/', body: {
      'session_id': session.id, 'closing_cash': closingCash, 'notes': notes,
    });
    await _refreshSessionsAndCashiers();
  }

  Future<Map<String, dynamic>> syncNow() async {
    final result = await syncPendingSales();
    if (result['pending'] == 0) {
      await refreshOfflineCache();
      await OfflineStore.instance.loadProducts();
    }
    return result;
  }

  Future<Map<String, dynamic>> syncPendingSales() async {
    final pending = await OfflineStore.instance.pendingSales();
    if (pending.isEmpty) {
      return {'detail': 'Till is up to date.', 'synced': 0, 'pending': 0};
    }
    final result = await _send(
      'POST', '/offline/sales-sync/', body: {'sales': pending},
    ) as Map<String, dynamic>;
    final accepted = (result['accepted'] as List? ?? const [])
        .map((id) => id.toString()).toList();
    await OfflineStore.instance.markSynced(accepted);
    final rejected = result['rejected'] as List? ?? const [];
    return {
      'detail': rejected.isEmpty
          ? 'Offline sales synchronized.'
          : '${rejected.length} sale(s) need review.',
      'synced': accepted.length,
      'pending': rejected.length,
      'rejected': rejected,
    };
  }

  Future<String> checkout({
    required String department, required String saleType,
    required List<Map<String, dynamic>> items, required String paymentMethod,
    required double amount, required double discount, String? customerId,
    String customerName = '',
  }) async {
    final method = switch (paymentMethod) {
      'Cash ZWG' => 'CASH_ZWG', 'EcoCash' => 'ECOCASH',
      'Card/Swipe' => 'CARD', 'Credit' || 'Store Credit' => 'STORE_CREDIT',
      _ => 'CASH_USD',
    };
    final isZwg = method == 'CASH_ZWG';
    final saleUuid = '${DateTime.now().microsecondsSinceEpoch}-${DummyData.currentUser.id}';
    final body = <String, dynamic>{
      'idempotency_key': saleUuid,
      'location_id': DummyData.locationIds[department.toUpperCase()] ?? DummyData.currentUser.locationId,
      'customer_id': customerId, 'customer_name': customerName,
      'sale_type': saleType.toUpperCase(), 'discount_amount': discount,
      'items': items,
      'payments': [{
        'method': method, 'amount': amount,
        'currency': isZwg ? 'ZWG' : 'USD',
      }],
    };
    try {
      final data = await _send('POST', '/sales/checkout/', body: body)
          as Map<String, dynamic>;
      _applyCheckoutResponse(data, department, items);
      if (method == 'STORE_CREDIT') await _refreshCustomers();
      try {
        final sync = await syncPendingSales();
        if ((sync['synced'] as int? ?? 0) > 0) {
          await Future.wait([_refreshSales(), _refreshCatalog()]);
        }
        if (DummyData.currentUser.isCashier) {
          unawaited(_refreshOfflineCacheIfStale());
        }
      } catch (_) {}
      return '${data['id']}';
    } on ApiException catch (error) {
      if (error.statusCode != 0) rethrow;
      if (method == 'STORE_CREDIT') {
        throw const ApiException('Credit sales require an internet connection so the customer balance can be verified.');
      }
      final user = DummyData.currentUser;
      if (!user.isCashier || user.locationId == null) {
        throw const ApiException('Only a cached cashier assigned to this till can complete an offline sale.');
      }
      final queued = <String, dynamic>{
        'cashier_id': user.id,
        'location_id': user.locationId,
        'till_id': department.toLowerCase(),
        'customer_name': customerName,
        'sale_type': saleType.toUpperCase(),
        'discount_amount': discount,
        'items': items,
        'payments': body['payments'],
      };
      String id;
      try {
        id = await OfflineStore.instance.queueSale(queued);
      } catch (queueError) {
        throw ApiException(queueError.toString().replaceFirst('Bad state: ', ''));
      }
      final localItems = items.map((item) {
        final product = DummyData.products.firstWhere((p) => p.id == item['product_id']);
        final quantity = _number(item['quantity']);
        final price = saleType.toUpperCase() == 'WHOLESALE'
            ? product.wholesalePrice : product.retailPrice;
        return SaleItem(
          productId: product.id, productName: product.name,
          quantity: quantity, unit: product.unit,
          unitPrice: price, unitCostPrice: product.costPrice,
          lineTotal: price * quantity,
        );
      }).toList();
      final subtotal = localItems.fold<double>(0, (sum, item) => sum + item.lineTotal);
      DummyData.sales.insert(0, Sale(
        id: id,
        receiptNumber: 'OFF-${id.substring(0, 8).toUpperCase()}',
        dateTime: DateTime.now(),
        customerName: customerName.isEmpty ? 'Walk-in' : customerName,
        cashierName: user.fullName.trim().isEmpty ? user.username : user.fullName.trim(),
        tillNumber: department,
        saleType: saleType,
        paymentMethod: paymentMethod,
        subtotal: subtotal,
        discount: discount,
        total: subtotal - discount,
        department: department,
        items: localItems,
        tenderedAmount: amount,
      ));
      return id;
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool authenticated = true,
    bool absolute = false,
    Duration timeout = const Duration(seconds: 25),
  }) async {
    final uri = Uri.parse(absolute ? path : '$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (authenticated && _accessToken != null) 'Authorization': 'Bearer $_accessToken',
    };
    http.Response response;
    try {
      final encoded = jsonEncode(body ?? const {});
      response = switch (method) {
        'GET' => await http.get(uri, headers: headers).timeout(timeout),
        'PATCH' => await http.patch(uri, headers: headers, body: encoded).timeout(timeout),
        'DELETE' => await http.delete(uri, headers: headers).timeout(timeout),
        _ => await http.post(uri, headers: headers, body: encoded).timeout(timeout),
      };
    } catch (_) {
      throw const ApiException('Cannot reach the Prime Choice server. Check your internet connection.');
    }
    dynamic decoded;
    try { decoded = response.body.isEmpty ? null : jsonDecode(response.body); } catch (_) { decoded = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'Request failed (${response.statusCode}).';
      if (decoded is Map && decoded['detail'] != null) {
        message = decoded['detail'].toString();
      } else if (decoded is Map) {
        message = decoded.entries
            .map((entry) => '${entry.key}: ${entry.value is List ? (entry.value as List).join(', ') : entry.value}')
            .join('\n');
      } else if (response.statusCode == 400 && response.body.toLowerCase().contains('<html')) {
        message = 'The server rejected its configured hostname. Deploy the latest backend update and try again.';
      }
      throw ApiException(message, response.statusCode);
    }
    return decoded;
  }
}
