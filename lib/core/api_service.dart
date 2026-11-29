import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dummy_data.dart';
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

  final String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://primechoice-api-gamma.vercel.app/api/v1',
  );
  String? _accessToken;
  String? _refreshToken;

  Future<AppUser> login(String identifier, String secret) async {
    // Admin passwords are at least 10 characters; a 4-8 digit secret is a
    // cashier PIN. Operator IDs do not need a hyphen.
    final operator = RegExp(r'^\d{4,8}$').hasMatch(secret);
    final endpoint = operator ? '/auth/pin-login/' : '/auth/token/';
    final payload = operator
        ? {'operator_id': identifier, 'pin': secret}
        : {'username': identifier, 'password': secret};
    if (operator) {
      final connections = await Connectivity().checkConnectivity();
      if (connections.contains(ConnectivityResult.none)) {
        return _loginCachedCashier(identifier, secret);
      }
    }
    Map<String, dynamic> data;
    try {
      data = await _send(
        'POST',
        endpoint,
        body: payload,
        authenticated: false,
        timeout: const Duration(seconds: 4),
      ) as Map<String, dynamic>;
    } on ApiException catch (error) {
      if (error.statusCode == 0 && operator) {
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
    final user = await loadCurrentUser();
    // Cache authentication data first. A failure in reports, customers, or any
    // other dashboard request must not prevent future offline sign-in.
    await refreshOfflineCache();
    await OfflineStore.instance.loadProducts();
    try {
      await refreshBusinessData();
      final sync = await syncPendingSales();
      if (sync['pending'] == 0) {
        await refreshOfflineCache();
        await OfflineStore.instance.loadProducts();
      }
    } catch (_) {}
    return user;
  }

  Future<AppUser> _loginCachedCashier(String identifier, String pin) async {
    final cached = await OfflineStore.instance.authenticate(identifier, pin);
    if (cached == null) {
      final hasCache = await OfflineStore.instance.hasCashierCache();
      throw ApiException(
        hasCache
            ? 'Offline login failed. The Operator ID or PIN does not match the cached cashier account.'
            : 'This till has no offline cashier cache yet. Connect to the internet and complete one successful cashier login.',
      );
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
      try {
        await refreshOfflineCache();
        await OfflineStore.instance.loadProducts();
      } catch (_) {}
      try { await refreshBusinessData(); } catch (_) {}
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 0) {
        final cached = await _loadCachedUser();
        if (cached != null) {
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
    final location = data['default_location'] as Map<String, dynamic>?;
    final roleName = data['role']?.toString() ?? 'CASHIER';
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
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
    await _storage.delete(key: _userKey);
    DummyData.clearAll();
  }

  double _number(dynamic value) => double.tryParse(value?.toString() ?? '') ?? 0;

  Future<List<dynamic>> _all(String path) async {
    final rows = <dynamic>[];
    String? next = path;
    while (next != null) {
      final data = await _send('GET', next, absolute: next.startsWith('http'));
      if (data is List) { rows.addAll(data); break; }
      if (data is! Map) break;
      rows.addAll((data['results'] as List?) ?? const []);
      next = data['next']?.toString();
    }
    return rows;
  }

  Future<void> refreshBusinessData() async {
    final results = await Future.wait([
      _all('/products/'), _all('/inventory/'), _all('/categories/'),
      _all('/customers/'), _all('/sales/'), _all('/cash-sessions/'),
      _all('/locations/'), _send('GET', '/settings/exchange-rate/'),
    ]);
    final inventory = results[1] as List;
    final stock = <String, double>{};
    for (final row in inventory) {
      if (DummyData.currentUser?.isCashier == true &&
          DummyData.currentUser?.locationId != null &&
          '${row['location']}' != DummyData.currentUser!.locationId) {
        continue;
      }
      stock.update('${row['product']}', (value) => value + _number(row['quantity_on_hand']), ifAbsent: () => _number(row['quantity_on_hand']));
    }
    final locations = results[6] as List;
    final locationById = {for (final row in locations) '${row['id']}': row};
    DummyData.locationIds = {for (final row in locations) if (row['is_active'] != false) '${row['department']}': '${row['id']}'};
    DummyData.products = (results[0] as List).map((row) => Product(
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
        items: ((row['items'] as List?) ?? const []).map((item) => SaleItem(
          productId: '${item['product']}', productName: '${item['product_name']}',
          quantity: _number(item['quantity']), unit: '${item['product_unit'] ?? ''}',
          unitPrice: _number(item['unit_sale_price']), lineTotal: _number(item['line_total']),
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
    DummyData.exchangeRate = rate['usd_to_zwg'] == null ? null : _number(rate['usd_to_zwg']);
    if (DummyData.currentUser?.role != UserRole.cashier) {
      final users = await _all('/users/?role=CASHIER&is_active=true');
      DummyData.cashiers = users.map((row) {
        final locationId = row['default_location']?.toString();
        final location = locationById[locationId];
        final name = '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
        final sessions = DummyData.cashSessions.where((s) => s.operatorId == '${row['id']}');
        final open = sessions.where((s) => s.isOpen);
        return CashierOperator(
          id: '${row['id']}', code: '${row['operator_id'] ?? ''}',
          name: name.isEmpty ? '${row['username']}' : name,
          phone: '${row['phone'] ?? ''}',
          department: '${location?['department'] ?? ''}',
          currentAssignment: open.isEmpty ? null : open.first.tillNumber,
          totalShifts: sessions.length, onDuty: open.isNotEmpty,
        );
      }).toList();
    }
  }

  Future<void> refreshOfflineCache() async {
    final data = await _send('GET', '/offline/bootstrap/') as Map<String, dynamic>;
    await OfflineStore.instance.replaceBootstrap(data);
  }

  Future<void> createCashier({
    required String fullName, required String phone, required String department,
    required String operatorId, required String username, required String password,
    required String pin,
  }) async {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    final departmentCode = department.trim().toUpperCase();
    var locationId = DummyData.locationIds[departmentCode];
    if (locationId == null) {
      final locations = await _all(
        '/locations/?department=${Uri.encodeQueryComponent(departmentCode)}&is_active=true',
      );
      for (final row in locations) {
        if (row['is_active'] != false) {
          final code = row['department']?.toString().toUpperCase() ?? '';
          final id = row['id']?.toString();
          if (code.isNotEmpty && id != null && id.isNotEmpty) {
            DummyData.locationIds[code] = id;
          }
        }
      }
      locationId = DummyData.locationIds[departmentCode];
    }
    if (locationId == null) throw ApiException('No active $department location exists. Add the location first.');
    await _send('POST', '/users/', body: {
      'username': username.trim(), 'first_name': parts.first,
      'last_name': parts.length > 1 ? parts.sublist(1).join(' ') : '',
      'phone': phone.trim(), 'role': 'CASHIER', 'operator_id': operatorId.trim(),
      'password': password, 'pin': pin, 'default_location': locationId, 'is_active': true,
    });
    try { await refreshTillData(); } catch (_) {}
  }

  Future<void> deleteCashier(String id) async {
    // Preserve historical sales and shifts while removing sign-in access.
    await _send('PATCH', '/users/$id/', body: {'is_active': false});
    DummyData.cashiers.removeWhere((cashier) => cashier.id == id);
    try { await refreshTillData(); } catch (_) {}
    try { await refreshOfflineCache(); } catch (_) {}
  }

  Future<void> changeCashierCredentials({
    required String id,
    String? password,
    String? pin,
  }) async {
    final body = <String, dynamic>{};
    if (password != null && password.isNotEmpty) body['password'] = password;
    if (pin != null && pin.isNotEmpty) body['pin'] = pin;
    if (body.isEmpty) throw const ApiException('Enter a new password or POS PIN.');
    await _send('PATCH', '/users/$id/', body: body);
    try { await refreshTillData(); } catch (_) {}
    try { await refreshOfflineCache(); } catch (_) {}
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

  Future<Uint8List> downloadReceiptPdf(String receiptNumber) =>
      _download('/exports/receipts/${Uri.encodeComponent(receiptNumber)}/pdf/');

  Future<Uint8List> downloadSalesExcel() => _download('/exports/sales/excel/');

  Future<Uint8List> downloadInventoryExcel() => _download('/exports/inventory/excel/');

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
    try { await refreshTillData(); } catch (_) {}
  }

  Future<void> closeCashSession(CashSession session, double closingCash, String notes) async {
    await _send('POST', '/cash-sessions/close/', body: {
      'session_id': session.id, 'closing_cash': closingCash, 'notes': notes,
    });
    DummyData.cashSessions.removeWhere((item) => item.id == session.id);
    try { await refreshTillData(); } catch (_) {}
  }

  Future<void> refreshTillData() async {
    final results = await Future.wait([
      _all('/locations/?is_active=true'),
      _all('/cash-sessions/'),
      if (DummyData.currentUser?.role != UserRole.cashier)
        _all('/users/?role=CASHIER&is_active=true'),
    ]);
    final locations = results[0] as List;
    final locationById = {for (final row in locations) '${row['id']}': row};
    DummyData.locationIds = {
      for (final row in locations)
        if (row['is_active'] != false)
          '${row['department']}'.toUpperCase(): '${row['id']}',
    };
    DummyData.cashSessions = (results[1] as List).map((row) {
      final location = locationById['${row['location']}'];
      return CashSession(
        id: '${row['id']}', tillNumber: '${row['till_number']}',
        locationName: '${row['location_name']}',
        department: '${location?['department'] ?? ''}',
        operatorName: '${row['operator_name']}', operatorId: '${row['operator']}',
        openedAt: DateTime.tryParse('${row['opened_at']}') ?? DateTime.now(),
        closedAt: DateTime.tryParse('${row['closed_at']}'),
        openingFloat: _number(row['opening_float']),
        cashSales: _number(row['cash_sales']), expectedCash: _number(row['expected_cash']),
        actualCash: row['closing_cash'] == null ? null : _number(row['closing_cash']),
        variance: row['variance'] == null ? null : _number(row['variance']),
        status: '${row['status']}',
      );
    }).toList();
    if (DummyData.currentUser?.role != UserRole.cashier) {
      final users = results[2] as List;
      DummyData.cashiers = users.map((row) {
        final location = locationById[row['default_location']?.toString()];
        final name = '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'.trim();
        final sessions = DummyData.cashSessions.where((s) => s.operatorId == '${row['id']}');
        final open = sessions.where((s) => s.isOpen);
        return CashierOperator(
          id: '${row['id']}', code: '${row['operator_id'] ?? ''}',
          name: name.isEmpty ? '${row['username']}' : name,
          phone: '${row['phone'] ?? ''}', department: '${location?['department'] ?? ''}',
          currentAssignment: open.isEmpty ? null : open.first.tillNumber,
          totalShifts: sessions.length, onDuty: open.isNotEmpty,
        );
      }).toList();
    }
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
    final result = await _send('POST', '/offline/sales-sync/', body: {'sales': pending}) as Map<String, dynamic>;
    final accepted = (result['accepted'] as List? ?? const []).map((id) => id.toString()).toList();
    await OfflineStore.instance.markSynced(accepted);
    final rejected = result['rejected'] as List? ?? const [];
    return {
      'detail': rejected.isEmpty ? 'Offline sales synchronized.' : '${rejected.length} sale(s) need review.',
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
      'Card/Swipe' => 'CARD', 'Store Credit' => 'STORE_CREDIT',
      _ => 'CASH_USD',
    };
    final isZwg = method == 'CASH_ZWG';
    final saleUuid = '${DateTime.now().microsecondsSinceEpoch}-${DummyData.currentUser?.id}';
    final body = <String, dynamic>{
      'idempotency_key': saleUuid,
      'location_id': DummyData.locationIds[department.toUpperCase()] ?? DummyData.currentUser?.locationId,
      'customer_id': customerId, 'customer_name': customerName,
      'sale_type': saleType.toUpperCase(), 'discount_amount': discount,
      'items': items,
      'payments': [{
        'method': method, 'amount': amount,
        'currency': isZwg ? 'ZWG' : 'USD',
      }],
    };
    try {
      final data = await _send('POST', '/sales/checkout/', body: body) as Map<String, dynamic>;
      Map<String, dynamic>? sync;
      try { sync = await syncPendingSales(); } catch (_) {}
      await refreshBusinessData();
      if (sync?['pending'] == 0) {
        try { await refreshOfflineCache(); } catch (_) {}
      }
      return '${data['id']}';
    } on ApiException catch (error) {
      if (error.statusCode != 0) rethrow;
      final user = DummyData.currentUser;
      if (user == null || !user.isCashier || user.locationId == null) {
        throw const ApiException('Only a cached cashier assigned to this till can complete an offline sale.');
      }
      final queued = <String, dynamic>{
        'cashier_id': user.id, 'location_id': user.locationId,
        'till_id': department.toLowerCase(), 'customer_name': customerName,
        'sale_type': saleType.toUpperCase(), 'discount_amount': discount,
        'items': items, 'payments': body['payments'],
      };
      String id;
      try {
        id = await OfflineStore.instance.queueSale(queued);
      } catch (error) {
        throw ApiException(error.toString().replaceFirst('Bad state: ', ''));
      }
      final localItems = items.map((item) {
        final product = DummyData.products.firstWhere((p) => p.id == item['product_id']);
        final quantity = _number(item['quantity']);
        final price = saleType.toUpperCase() == 'WHOLESALE' ? product.wholesalePrice : product.retailPrice;
        return SaleItem(productId: product.id, productName: product.name, quantity: quantity, unit: product.unit, unitPrice: price, lineTotal: price * quantity);
      }).toList();
      final subtotal = localItems.fold<double>(0, (sum, item) => sum + item.lineTotal);
      DummyData.sales.insert(0, Sale(
        id: id, receiptNumber: 'OFF-${id.substring(0, 8).toUpperCase()}',
        dateTime: DateTime.now(), customerName: customerName.isEmpty ? 'Walk-in' : customerName,
        cashierName: user.fullName.trim().isEmpty ? user.username : user.fullName.trim(),
        tillNumber: department, saleType: saleType, paymentMethod: paymentMethod,
        subtotal: subtotal, discount: discount, total: subtotal - discount,
        department: department, items: localItems, tenderedAmount: amount,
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
