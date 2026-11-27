import 'package:flutter/material.dart';
import 'core/theme.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PrimeChoiceApp());
}

class PrimeChoiceApp extends StatelessWidget {
  const PrimeChoiceApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Prime Choice — Grocery & Butchery',
        theme: AppTheme.light,
        home: const LoginScreen(),
      );
}
