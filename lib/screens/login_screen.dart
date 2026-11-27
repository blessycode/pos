import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../widgets/shared.dart';
import 'admin_shell.dart';
import 'pos_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  bool get _isOperatorId {
    final v = _identifier.text.trim();
    return RegExp(r'^[A-Za-z0-9]+-[A-Za-z0-9]+').hasMatch(v);
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    final id = _identifier.text.trim();
    final pass = _password.text;

    if (_isOperatorId) {
      if (id.toUpperCase() == 'CASH-001' && pass == '1234') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const PosScreen(department: 'GROCERY')),
        );
        return;
      }
      if (id.toUpperCase() == 'CASH-002' && pass == '1234') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const PosScreen(department: 'BUTCHERY')),
        );
        return;
      }
      setState(() {
        _loading = false;
        _error = 'Invalid operator ID or PIN. Please check your credentials.';
      });
      return;
    }

    if ((id == 'admin@primechoice.co.zw' || id == 'admin') && pass == 'password') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const AdminShell()),
      );
      return;
    }

    setState(() {
      _loading = false;
      _error = 'Invalid username or password. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 860;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Row(
          children: [
            // ─── Left Brand Hero (Tablet/Desktop) ────────────
            if (desktop)
              Expanded(
                flex: 11,
                child: Container(
                  margin: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        AppColors.darkForest,
                        Color(0xFF0A261B),
                        Color(0xFF061B13),
                      ],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -80,
                        right: -80,
                        child: Container(
                          width: 300,
                          height: 300,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                Colors.white.withValues(alpha: 0.04),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -60,
                        left: -60,
                        child: Container(
                          width: 260,
                          height: 260,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.primary.withValues(alpha: 0.14),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(48),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const BrandLogo(height: 58),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'GROCERY · BUTCHERY · RETAIL',
                                style: TextStyle(
                                  color: Color(0xFF82D5A9),
                                  fontSize: 10,
                                  letterSpacing: 1.1,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Everything you need\nto run the floor.',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 38,
                                height: 1.12,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Point of sale, live inventory, supplier payables and cash reconciliation in one unified workspace.',
                              style: TextStyle(
                                color: AppColors.sidebarMuted,
                                fontSize: 14,
                                height: 1.5,
                              ),
                            ),
                            const Spacer(),
                            const Wrap(
                              spacing: 24,
                              runSpacing: 12,
                              children: [
                                _BrandFeature(Icons.bolt_rounded, 'Fast checkout'),
                                _BrandFeature(Icons.inventory_2_outlined, 'Live stock'),
                                _BrandFeature(Icons.insights_rounded, 'Executive reports'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // ─── Right Form Panel ────────────────────────────
            Expanded(
              flex: 10,
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: desktop ? 40 : 24,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!desktop) ...[
                            const Center(child: BrandLogo(height: 60)),
                            const SizedBox(height: 24),
                          ],
                          const Text(
                            'Welcome back',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Sign in to your Prime Choice workspace.',
                            style: TextStyle(
                              color: AppColors.muted,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Error banner
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.error.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppColors.error.withValues(alpha: 0.25),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline, color: AppColors.error, size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: const TextStyle(
                                        color: AppColors.error,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Username / Operator ID
                          const Text(
                            'Username or Operator ID',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            key: const Key('emailField'),
                            controller: _identifier,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              prefixIcon: Icon(
                                _isOperatorId ? Icons.badge_outlined : Icons.person_outline,
                                size: 20,
                                color: AppColors.muted,
                              ),
                              hintText: 'Username or operator ID',
                            ),
                            onChanged: (_) => setState(() {}),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your username or operator ID'
                                : null,
                          ),
                          const SizedBox(height: 16),

                          // Password / PIN
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _isOperatorId ? 'Operator PIN' : 'Password',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.ink,
                                ),
                              ),
                              if (!_isOperatorId)
                                TextButton(
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    minimumSize: const Size(0, 28),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Contact your store administrator to reset your password.'),
                                      ),
                                    );
                                  },
                                  child: const Text('Forgot password?', style: TextStyle(fontSize: 12)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            key: const Key('passwordField'),
                            controller: _password,
                            obscureText: _obscure,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _login(),
                            keyboardType: _isOperatorId ? TextInputType.number : TextInputType.text,
                            decoration: InputDecoration(
                              prefixIcon: Icon(
                                _isOperatorId ? Icons.pin_outlined : Icons.lock_outline,
                                size: 20,
                                color: AppColors.muted,
                              ),
                              hintText: _isOperatorId ? 'Enter 4–8 digit PIN' : 'Enter your password',
                              suffixIcon: IconButton(
                                onPressed: () => setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  size: 20,
                                  color: AppColors.muted,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) {
                                return _isOperatorId ? 'Enter your PIN' : 'Enter your password';
                              }
                              if (!_isOperatorId && v.length < 6) {
                                return 'Password must be at least 6 characters';
                              }
                              if (_isOperatorId && v.length < 4) {
                                return 'PIN must be at least 4 digits';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 22),

                          SizedBox(
                            height: 48,
                            child: ElevatedButton(
                              key: const Key('signInButton'),
                              onPressed: _loading ? null : _login,
                              child: _loading
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Sign in', style: TextStyle(fontSize: 14)),
                            ),
                          ),

                          const SizedBox(height: 18),
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.verified_user_outlined, size: 14, color: AppColors.muted),
                              SizedBox(width: 6),
                              Text(
                                'Protected retail access · Harare, Zimbabwe',
                                style: TextStyle(color: AppColors.muted, fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrandFeature extends StatelessWidget {
  const _BrandFeature(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFF67C993), size: 18),
          const SizedBox(width: 7),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      );
}
