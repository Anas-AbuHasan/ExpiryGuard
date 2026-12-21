import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../widgets/brand_mark.dart';

/// Shared frame for login / register / setup screens.
class AuthFrame extends StatelessWidget {
  const AuthFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final form = Card(
      child: Padding(padding: const EdgeInsets.all(24), child: child),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 800;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 960 : 460),
                  child: wide
                      ? Row(
                          children: [
                            const Expanded(child: _BrandPanel()),
                            const SizedBox(width: 20),
                            Expanded(child: form),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const _BrandPanel(compact: true),
                            const SizedBox(height: 14),
                            form,
                          ],
                        ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(compact ? 22 : 36),
      decoration: BoxDecoration(
        gradient: AppColors.panel,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BrandMark(size: compact ? 48 : 68),
          const SizedBox(height: 12),
          BrandWordmark(size: compact ? 26 : 40),
          const SizedBox(height: 4),
          const Text(S.appTagline, style: TextStyle(color: AppColors.ivory)),
        ],
      ),
    );
  }
}

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return S.requiredField;
  if (!_emailPattern.hasMatch(value)) return S.invalidEmail;
  return null;
}
