import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/user_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  final _auth = AuthService();

  @override
  void dispose() {
    _identifierCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final user = await _auth.signIn(
        identifier: _identifierCtrl.text.trim(),
        password: _passCtrl.text,
      );

      // If sign-in succeeded, update the UI username (UserState) so Home shows the correct name.
      if (user != null) {
        try {
          final profileResp =
          await _auth.supabase.from('profiles').select('username').eq('id', user.id).maybeSingle();
          if (profileResp != null && profileResp is Map && profileResp['username'] != null) {
            UserState.username.value = profileResp['username'] as String;
          } else {
            final meta = user.userMetadata;
            final name = (meta != null && meta['username'] != null) ? meta['username'] as String : (user.email ?? 'User');
            UserState.username.value = name;
          }
        } catch (_) {
          UserState.username.value = user.userMetadata?['username'] ?? (user.email ?? 'User');
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Welcome, ${user?.email ?? 'user'}!')));
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sign-in failed: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _guestLogin() async {
    setState(() => _loading = true);
    try {
      await _auth.signInGuest();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Continuing as Guest')));
      Navigator.pushReplacementNamed(context, '/home');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to continue as guest')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final id = _identifierCtrl.text.trim();
    if (!id.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter your email to reset password')));
      return;
    }
    try {
      await _auth.resetPassword(id);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password reset email sent')));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Unable to send reset email: $e')));
    }
  }

  String? _validateIdentifier(String? v) {
    if (v == null || v.trim().isEmpty) return 'Enter username or email';
    final t = v.trim();
    if (t.contains('@')) {
      if (!t.contains('.')) return 'Enter a valid email';
    } else {
      if (t.length < 3) return 'Enter a valid username (3+ chars)';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      'assets/images/logo.png',
      height: 84,
      errorBuilder: (context, _, __) => const Icon(Icons.adb_rounded, size: 84, color: Colors.white24),
    );

    // Make the screen scrollable so keyboard does not cause overflow.
    return Scaffold(
      // keep default resizeToAvoidBottomInset (true)
      body: Stack(
        children: [
          SafeArea(
            child: LayoutBuilder(builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight - 56),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(child: logo),
                        const SizedBox(height: 18),
                        Center(
                          child: Text(
                            'Welcome back',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Center(child: Text('Sign in with username or email to continue')),
                        const SizedBox(height: 22),
                        Form(
                          key: _formKey,
                          child: Column(
                            children: [
                              TextFormField(
                                controller: _identifierCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Username or email',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: _validateIdentifier,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _passCtrl,
                                obscureText: _obscurePassword,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                  ),
                                ),
                                validator: (v) {
                                  if (v == null || v.isEmpty) return 'Enter password';
                                  return null;
                                },
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(onPressed: _forgotPassword, child: const Text('Forgot password?')),
                              ),
                              const SizedBox(height: 6),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _loading ? null : _submit,
                                  child: _loading
                                      ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                      : const Text('Sign in'),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _loading ? null : _guestLogin,
                                  icon: const Icon(Icons.person_outline, size: 18),
                                  label: const Text('Continue as Guest'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(color: Colors.white.withOpacity(.12)),
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('Don\'t have an account?'),
                            TextButton(
                              onPressed: () => Navigator.pushNamed(context, '/signup'),
                              child: const Text('Sign up'),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Center(child: Text('© 2025 Zynk', style: TextStyle(color: Colors.white.withOpacity(.6)))),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),

          // Global loading overlay
          if (_loading)
            Positioned.fill(
              child: Container(
                color: Colors.black45,
                alignment: Alignment.center,
                child: const SizedBox(width: 56, height: 56, child: CircularProgressIndicator(strokeWidth: 3)),
              ),
            ),
        ],
      ),
    );
  }
}