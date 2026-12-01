import 'package:flutter/material.dart';
import 'package:flutter_lucide/flutter_lucide.dart';

import '../app_scope.dart';
import '../services/auth_controller.dart';
import '../services/picnic_api.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/flat_app_bar.dart';
import '../widgets/primary_button.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _username = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_formKey.currentState!.validate() || auth.busy) return;
    setState(() => _error = null);
    try {
      await auth.register(
        username: _username.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        displayName: _name.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not create your account. Try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthController auth = AppScope.of(context).auth;
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: flatAppBar(),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Join the picnic',
                      style: TextStyle(
                        fontSize: 30,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: kInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Create an account to scan your fridge, save the recipes you cook, and share them.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.45,
                        color: kMuted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Material(
                      color: kBg,
                      elevation: 4,
                      shadowColor: kAccent.withValues(alpha: 0.16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(kRadiusLg),
                        side: const BorderSide(color: kLine),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            children: <Widget>[
                              TextFormField(
                                controller: _name,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Display name',
                                  prefixIcon: Icon(LucideIcons.user, size: 18),
                                ),
                                validator: (String? value) =>
                                    value == null || value.trim().isEmpty
                                    ? 'Add your name'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const Key('register-username'),
                                controller: _username,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'Username',
                                  helperText:
                                      'Letters, numbers, dots and underscores',
                                  prefixIcon: Icon(
                                    LucideIcons.at_sign,
                                    size: 18,
                                  ),
                                ),
                                validator: (String? value) {
                                  final String username = (value ?? '')
                                      .trim()
                                      .replaceFirst('@', '');
                                  if (!RegExp(r'^[a-zA-Z0-9_.]{3,30}$')
                                      .hasMatch(username)) {
                                    return 'Use 3-30 letters, numbers, dots or underscores';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const Key('register-email'),
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(LucideIcons.mail, size: 18),
                                ),
                                validator: (String? value) {
                                  final String email = (value ?? '').trim();
                                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(email)) {
                                    return 'Enter a valid email address';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const Key('register-password'),
                                controller: _password,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.next,
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  helperText: 'At least 8 characters',
                                  prefixIcon: const Icon(
                                    LucideIcons.lock,
                                    size: 18,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscure
                                        ? 'Show password'
                                        : 'Hide password',
                                    icon: Icon(
                                      _obscure
                                          ? LucideIcons.eye
                                          : LucideIcons.eye_off,
                                      size: 18,
                                    ),
                                    onPressed: () =>
                                        setState(() => _obscure = !_obscure),
                                  ),
                                ),
                                validator: (String? value) =>
                                    value == null || value.length < 8
                                    ? 'Use at least 8 characters'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                key: const Key('register-confirm'),
                                controller: _confirm,
                                obscureText: _obscure,
                                textInputAction: TextInputAction.done,
                                onFieldSubmitted: (_) => _submit(auth),
                                decoration: const InputDecoration(
                                  labelText: 'Confirm password',
                                  prefixIcon: Icon(LucideIcons.lock, size: 18),
                                ),
                                validator: (String? value) =>
                                    value != _password.text
                                    ? 'Passwords do not match'
                                    : null,
                              ),
                              if (_error != null) ...<Widget>[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: kAlertBg,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: kBlush),
                                  ),
                                  child: Text(
                                    _error!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      height: 1.35,
                                      color: kAlert,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              SizedBox(
                                width: double.infinity,
                                child: PrimaryButton(
                                  label: auth.busy
                                      ? 'Creating account…'
                                      : 'Create account',
                                  height: 54,
                                  onTap: auth.busy ? null : () => _submit(auth),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
