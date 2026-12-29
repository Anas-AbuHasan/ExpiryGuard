import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../core/constants.dart';
import '../../l10n/strings.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common.dart';
import 'auth_frame.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onLogin});

  final VoidCallback onLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _supplierName = TextEditingController();
  final _storeName = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _role = Roles.supplier;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _success;

  @override
  void dispose() {
    _name.dispose();
    _supplierName.dispose();
    _storeName.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      final needsConfirmation = await context.read<AuthProvider>().register(
        fullName: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
        supplierName: _role == Roles.supplier ? _supplierName.text : null,
        storeName: _role == Roles.store ? _storeName.text : null,
      );
      if (mounted && needsConfirmation) {
        setState(() {
          _success =
              'تم إنشاء الحساب. افحص بريدك الإلكتروني لتأكيد الحساب قبل تسجيل الدخول.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? v) =>
        (v == null || v.trim().isEmpty) ? S.requiredField : null;

    return AuthFrame(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              S.register,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 18),
            const Text(
              S.accountType,
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final (value, label, icon) in const [
                  (Roles.supplier, S.supplier, Icons.local_shipping_outlined),
                  (Roles.store, S.storeOwner, Icons.storefront_outlined),
                  (Roles.household, S.household, Icons.home_outlined),
                ])
                  ChoiceChip(
                    label: Text(label),
                    avatar: Icon(icon, size: 18),
                    selected: _role == value,
                    onSelected: _busy
                        ? null
                        : (_) => setState(() => _role = value),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: S.fullName,
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: required,
            ),
            if (_role == Roles.supplier) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _supplierName,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: S.supplierBusinessName,
                  prefixIcon: Icon(Icons.local_shipping_outlined),
                ),
                validator: required,
              ),
            ],
            if (_role == Roles.store) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _storeName,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: S.storeName,
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
                validator: required,
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textDirection: TextDirection.ltr,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: S.email,
                prefixIcon: Icon(Icons.email_outlined),
              ),
              validator: validateEmail,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _password,
              obscureText: _hidePassword,
              textDirection: TextDirection.ltr,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: S.password,
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(
                    _hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _hidePassword = !_hidePassword),
                ),
              ),
              validator: (v) =>
                  (v == null || v.length < 6) ? S.passwordTooShort : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirm,
              obscureText: _hidePassword,
              textDirection: TextDirection.ltr,
              onFieldSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: S.confirmPassword,
                prefixIcon: Icon(Icons.lock_outline),
              ),
              validator: (v) =>
                  v != _password.text ? S.passwordsDontMatch : null,
            ),
            const SizedBox(height: 18),
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            if (_success != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E4D36),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _success!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFF8EBDD),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Text(S.register),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(S.haveAccount),
                TextButton(
                  onPressed: _busy ? null : widget.onLogin,
                  child: const Text(S.login),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
