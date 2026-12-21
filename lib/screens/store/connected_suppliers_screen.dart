import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../providers/store_provider.dart';
import '../../widgets/common.dart';
import '../../widgets/invite_code_card.dart';
import 'store_dashboard_screen.dart' show confirmRegenerateCode;

class ConnectedSuppliersScreen extends StatelessWidget {
  const ConnectedSuppliersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StoreProvider>();
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text(S.connectedSuppliers)),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                InviteCodeCard(
                  code: p.store?.invitationCode ?? '',
                  onRegenerate: () => confirmRegenerateCode(context),
                ),
                const SizedBox(height: 16),
                if (p.suppliers.isEmpty)
                  const Card(
                    child: EmptyState(
                      icon: Icons.local_shipping_outlined,
                      title: S.noSuppliersYet,
                      message: S.noSuppliersHint,
                    ),
                  )
                else
                  for (final s in p.suppliers) ...[
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.brand.withValues(
                            alpha: 0.12,
                          ),
                          child: const Icon(
                            Icons.local_shipping_outlined,
                            color: AppColors.brand,
                          ),
                        ),
                        title: Text(
                          s.supplierName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (s.supplierEmail.isNotEmpty)
                              Text(
                                s.supplierEmail,
                                textDirection: TextDirection.ltr,
                                style: TextStyle(color: muted),
                              ),
                            Text(
                              '${S.linkedOn}: ${S.formatDateTime(s.linkedAt)}',
                              style: TextStyle(color: muted),
                            ),
                          ],
                        ),
                        isThreeLine: s.supplierEmail.isNotEmpty,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}
