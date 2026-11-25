import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dummy_data.dart';

class ApiException implements Exception {
  final int statusCode; final String message;
  const ApiException(this.statusCode,this.message);
  @override String toString()=>message;
}

class ApiService {
  ApiService._(); static final instance=ApiService._();
  static const storage=FlutterSecureStorage();
  final String baseUrl=const String.fromEnvironment('API_BASE_URL',defaultValue:'http://localhost:8000/api/v1');
  String? _access; String? _refresh;

  Future<bool> restore() async {
    _access=await storage.read(key:'access_token'); _refresh=await storage.read(key:'refresh_token');
    if(_access==null)return false;
    try { await loadBusinessData(); return true; } catch(_){ await logout(); return false; }
  }
  Future<AppUser> login(String identifier,String secret) async {
    final operator=RegExp(r'^[A-Za-z0-9]+(?:-[A-Za-z0-9]+)+$').hasMatch(identifier);
    final body=operator?{'operator_id':identifier,'pin':secret}:{'username':identifier,'password':secret};
    final data=await _request('POST',operator?'/auth/pin-login/':'/auth/token/',body:body,authenticate:false) as Map<String,dynamic>;
    _access=data['access']?.toString(); _refresh=data['refresh']?.toString();
    await storage.write(key:'access_token',value:_access); await storage.write(key:'refresh_token',value:_refresh);
    await loadBusinessData(); return DummyData.currentUser;
  }
  Future<void> logout() async { _access=null; _refresh=null; await storage.deleteAll(); DummyData.clearAll(); }
  Future<dynamic> _request(String method,String path,{Map<String,dynamic>? body,bool authenticate=true}) async {
    final uri=Uri.parse(path.startsWith('http')?path:'$baseUrl$path');
    final headers={'Content-Type':'application/json','Accept':'application/json',if(authenticate&&_access!=null)'Authorization':'Bearer $_access'};
    http.Response response;
    try { response=await (method=='GET'?http.get(uri,headers:headers):method=='POST'?http.post(uri,headers:headers,body:jsonEncode(body)):method=='PATCH'?http.patch(uri,headers:headers,body:jsonEncode(body)):http.delete(uri,headers:headers)); }
    catch(_){ throw const ApiException(0,'Cannot reach the server. Check the API address and network connection.'); }
    if(response.statusCode==401&&authenticate&&_refresh!=null){
      final refresh=await http.post(Uri.parse('$baseUrl/auth/token/refresh/'),headers:{'Content-Type':'application/json'},body:jsonEncode({'refresh':_refresh}));
      if(refresh.statusCode==200){ _access=(jsonDecode(refresh.body) as Map)['access']; await storage.write(key:'access_token',value:_access); return _request(method,path,body:body,authenticate:authenticate); }
    }
    final decoded=response.body.isEmpty?null:jsonDecode(response.body);
    if(response.statusCode<200||response.statusCode>=300){
      String message='Request failed (${response.statusCode}).';
      if(decoded is Map){ message=decoded['detail']?.toString() ?? decoded.entries.map((e)=>'${e.key}: ${e.value is List?(e.value as List).join(', '):e.value}').join('\n'); }
      throw ApiException(response.statusCode,message);
    }
    return decoded;
  }
  Future<List<dynamic>> all(String path) async {
    final out=<dynamic>[]; String? next=path;
    while(next!=null){ final data=await _request('GET',next); if(data is List){out.addAll(data);break;} out.addAll((data['results'] as List?)??[]); next=data['next']?.toString(); }
    return out;
  }
  double _n(dynamic v)=>double.tryParse(v?.toString()??'')??0;
  Future<void> loadBusinessData() async {
    final me=await _request('GET','/auth/me/') as Map<String,dynamic>;
    final loc=me['default_location'] as Map<String,dynamic>?; final role=me['role']?.toString()??'CASHIER';
    DummyData.currentUser=AppUser(id:'${me['id']}',username:'${me['username']}',firstName:'${me['first_name']??''}',lastName:'${me['last_name']??''}',role:switch(role){'ADMINISTRATOR'=>UserRole.administrator,'MANAGER'||'MANAGEMENT'=>UserRole.manager,'WAREHOUSE_OFFICER'=>UserRole.warehouseOfficer,_=>UserRole.cashier},operatorId:me['operator_id']?.toString(),phone:me['phone']?.toString(),locationId:loc?['id']?.toString(),locationName:loc?['name']?.toString(),department:loc?['department']?.toString());
    final results=await Future.wait([all('/products/'),all('/inventory/'),all('/categories/'),all('/customers/'),all('/sales/'),all('/cash-sessions/'),_request('GET','/settings/exchange-rate/'),all('/locations/')]);
    final inventory=results[1] as List; final stock=<String,double>{};
    final locations=results[7] as List;
    final locationById={for(final x in locations) '${x['id']}':x};
    for(final row in inventory){if(row is Map)stock.update('${row['product']}',(v)=>v+_n(row['quantity_on_hand']),ifAbsent:()=>_n(row['quantity_on_hand']));}
    DummyData.products=(results[0] as List).map((x){final m=x as Map<String,dynamic>;return Product(id:'${m['id']}',name:'${m['name']}',sku:'${m['sku']}',barcode:m['barcode']?.toString(),plu:m['plu']?.toString(),category:'${m['category_name']??''}',department:'${m['department']}',unit:'${m['unit_code']??m['unit_name']??''}',costPrice:_n(m['cost_price']),retailPrice:_n(m['retail_price']),wholesalePrice:_n(m['wholesale_price']),stock:stock['${m['id']}']??0,reorderLevel:_n(m['reorder_threshold']??m['reorder_level']),isWeighed:m['is_weighed']==true,isActive:m['is_active']!=false,taxRate:_n(m['tax_rate']));}).toList();
    DummyData.categories=(results[2] as List).map((x)=>Category(id:'${x['id']}',name:'${x['name']}',department:'${x['department']}')).toList();
    DummyData.customers=(results[3] as List).map((x)=>Customer(id:'${x['id']}',name:'${x['name']}',phone:x['phone']?.toString(),email:x['email']?.toString(),address:x['address']?.toString(),type:'${x['customer_type']??'retail'}',creditLimit:_n(x['credit_limit']),outstandingBalance:_n(x['current_balance']??x['outstanding_balance']),isActive:x['is_active']!=false)).toList();
    DummyData.sales=(results[4] as List).map((x){final location=locationById['${x['location']}'];return Sale(id:'${x['id']}',receiptNumber:'${x['receipt_number']}',dateTime:DateTime.tryParse('${x['created_at']}')??DateTime.now(),customerName:'${x['customer_name']}'.isEmpty?'Walk-in':'${x['customer_name']}',cashierName:'${x['cashier_name']}',tillNumber:'${x['till_number']??'TILL-01'}',saleType:'${x['sale_type']}',paymentMethod:(x['payments'] as List?)?.firstOrNull?['method']?.toString()??'',subtotal:_n(x['subtotal_amount']??x['subtotal']),discount:_n(x['discount_amount']),tax:_n(x['tax_amount']),total:_n(x['total_amount']??x['total']),status:'${x['status']}'.toLowerCase(),department:'${x['department']??location?['department']??''}',items:((x['items'] as List?)??[]).map((i)=>SaleItem(productId:'${i['product_id']??i['product']}',productName:'${i['product_name']}',quantity:_n(i['quantity']),unit:'${i['product_unit']??i['unit']??''}',unitPrice:_n(i['unit_sale_price']??i['unit_price']),lineTotal:_n(i['line_total']))).toList());}).toList();
    DummyData.cashSessions=(results[5] as List).map((x){final location=locationById['${x['location']}'];return CashSession(id:'${x['id']}',tillNumber:'${x['till_number']}',locationName:'${x['location_name']}',department:'${x['department']??location?['department']??''}',operatorName:'${x['operator_name']}',operatorId:'${x['operator']}',openedAt:DateTime.tryParse('${x['opened_at']}')??DateTime.now(),openingFloat:_n(x['opening_float']),cashSales:_n(x['cash_sales']),expectedCash:_n(x['expected_cash']),actualCash:x['closing_cash']==null?null:_n(x['closing_cash']),variance:x['variance']==null?null:_n(x['variance']),status:'${x['status']}');}).toList();
    DummyData.exchangeRate=_n((results[6] as Map)['usd_to_zwg']); if(DummyData.exchangeRate==0)DummyData.exchangeRate=null;
    DummyData.locationIds={for(final x in locations) if(x['is_active']!=false) '${x['department']}':'${x['id']}'};
  }
  Future<Map<String,dynamic>> checkout(Map<String,dynamic> payload) async =>(await _request('POST','/sales/checkout/',body:payload)) as Map<String,dynamic>;
  Future<Map<String,dynamic>> syncNow() async =>(await _request('POST','/sync/',body:const {})) as Map<String,dynamic>;
  Future<void> setExchangeRate(double value) async {
    await _request('POST','/settings/exchange-rate/',body:{'usd_to_zwg':value});
    await loadBusinessData();
  }
}
