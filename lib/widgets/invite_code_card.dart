import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/strings.dart';
import '../repositories/auth_repository.dart';
import 'common.dart';

/// Shows the store invitation code with a copy button.
class InviteCodeCard extends StatelessWidget {
  const InviteCodeCard({super.key, required this.code, this.onRegenerate});

  final String code;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: scheme.primaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.vpn_key_outlined, color: scheme.primary),
                const SizedBox(width: 8),
                Text(
                  S.shareCodeTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              S.shareCodeHint,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    alignment: Alignment.center,
                    child: SelectableText(
                      code.isEmpty ? '--------' : InviteCode.pretty(code),
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontSize: 26,
                        letterSpacing: 4,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: S.copy,
                  onPressed: code.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: code));
                          if (context.mounted) {
                            showMessage(context, S.codeCopied);
                          }
                        },
                  icon: const Icon(Icons.copy_rounded),
                ),
              ],
            ),
            if (onRegenerate != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onRegenerate,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text(S.regenerateCode),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
