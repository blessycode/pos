import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'core/api_service.dart';
import 'core/dummy_data.dart';
import 'screens/login_screen.dart';
import 'screens/admin_shell.dart';
import 'screens/pos_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  DummyData.clearAll();
  runApp(const PrimeChoiceApp());
}

class PrimeChoiceApp extends StatelessWidget {
  const PrimeChoiceApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Prime Choice — Grocery & Butchery',
    theme: AppTheme.light,
    home: const _SessionGate(),
  );
}

class _SessionGate extends StatefulWidget { const _SessionGate(); @override State<_SessionGate> createState()=>_SessionGateState(); }
class _SessionGateState extends State<_SessionGate> {
  late final Future<bool> restored=ApiService.instance.restore();
  @override Widget build(BuildContext context)=>FutureBuilder<bool>(future:restored,builder:(context,snapshot){
    if(snapshot.connectionState!=ConnectionState.done)return const Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[CircularProgressIndicator(),SizedBox(height:16),Text('Checking your session…')])));
    if(snapshot.data!=true)return const LoginScreen();
    final user=DummyData.currentUser;
    return user.isCashier?PosScreen(department:user.department??'GROCERY'):const AdminShell();
  });
}
