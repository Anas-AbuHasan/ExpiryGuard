import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_exception.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';
import '../widgets/common.dart';

/// Shared account settings for all roles.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.user, this.storeName});

  final AppUser user;

  /// Shown for store owners.
  final String? storeName;

  @override
  Widget build(BuildContext context) {
    final isStore = user.role == Roles.store;
    final (roleLabel, roleIcon) = switch (user.role) {
      Roles.store => (S.storeOwner, Icons.storefront_outlined),
      Roles.household => (S.household, Icons.home_outlined),
      _ => (S.supplier, Icons.local_shipping_outlined),
    };
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(S.profile)),
      body: PageList(
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: AppColors.brand.withValues(alpha: 0.12),
                    child: Icon(roleIcon, size: 34, color: AppColors.brand),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    user.fullName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    user.email,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  Chip(
                    label: Text(roleLabel),
                    avatar: const Icon(Icons.badge_outlined, size: 18),
                  ),
                  if (isStore && storeName != null) ...[
                    const SizedBox(height: 6),
                    Text('${S.store}: $storeName'),
                  ],
                  if (user.role == Roles.supplier &&
                      user.supplierName.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text('${S.supplierBusinessName}: ${user.supplierName}'),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final saved = await showDialog<bool>(
                        context: context,
                        builder: (_) => _EditProfileDialog(
                          user: user,
                          storeName: storeName,
                        ),
                      );
                      if (saved == true && context.mounted) {
                        showMessage(context, S.profileSaved);
                      }
                    },
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text(S.editProfile),
                  ),
                ],
              ),
            ),
          ),
          if (isStore) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      S.pushNotifications,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      S.pushNote,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text(S.pushEnable),
                      onPressed: () async {
                        final result = await context
                            .read<NotificationService>()
                            .registerDevice(user.uid);
                        if (context.mounted) {
                          showMessage(
                            context,
                            NotificationService.messageFor(result),
                            error: result != PushResult.enabled,
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () async {
              final ok = await confirmDialog(
                context,
                title: S.logout,
                body: '${S.logout}؟',
                confirmLabel: S.logout,
              );
              if (ok && context.mounted) {
                await context.read<AuthProvider>().signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: const Text(S.logout),
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.user, this.storeName});

  final AppUser user;
  final String? storeName;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _fullName = TextEditingController(text: widget.user.fullName);
  late final _supplierName = TextEditingController(
    text: widget.user.supplierName,
  );
  late final _storeName = TextEditingController(text: widget.storeName ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _fullName.dispose();
    _supplierName.dispose();
    _storeName.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AuthProvider>().updateProfile(
        fullName: _fullName.text,
        supplierName: widget.user.role == Roles.supplier
            ? _supplierName.text
            : null,
        storeName: widget.user.role == Roles.store ? _storeName.text : null,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String? required(String? value) =>
        value == null || value.trim().isEmpty ? S.requiredField : null;

    return AlertDialog(
      title: const Text(S.editProfile),
      content: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _fullName,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: S.fullName),
                  validator: required,
                ),
                if (widget.user.role == Roles.supplier) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _supplierName,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: S.supplierBusinessName,
                    ),
                    validator: required,
                  ),
                ],
                if (widget.user.role == Roles.store) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _storeName,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(labelText: S.storeName),
                    validator: required,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  ErrorBanner(message: _error!),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text(S.cancel),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(S.save),
        ),
      ],
    );
  }
}
