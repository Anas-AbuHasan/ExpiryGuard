import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../providers/store_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/invite_code_card.dart';
import '../../widgets/product_batch_card.dart';
import 'product_details_screen.dart';

/// Confirms, then regenerates the invitation code. Shared by two screens.
Future<void> confirmRegenerateCode(BuildContext context) async {
  final provider = context.read<StoreProvider>();
  final ok = await confirmDialog(
    context,
    title: S.regenerateTitle,
    body: S.regenerateBody,
    confirmLabel: S.confirm,
  );
  if (!ok || !context.mounted) return;
  try {
    await provider.regenerateInviteCode();
    if (context.mounted) showMessage(context, S.codeRegenerated);
  } catch (e) {
    if (context.mounted) showMessage(context, errorText(e), error: true);
  }
}

class StoreDashboardScreen extends StatelessWidget {
  const StoreDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StoreProvider>();
    final nav = context.read<NavController>();
    final counts = p.counts;
    final alerts = p.alerts;

    return Scaffold(
      appBar: AppBar(title: const Text(S.dashboard)),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                WorkspaceHeader(
                  title: p.store?.storeName ?? S.storeDashboard,
                  icon: Icons.storefront_outlined,
                ),
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                SummaryRow(
                  cards: [
                    SummaryCard(
                      label: S.totalProductBatches,
                      value: counts.total,
                      icon: Icons.inventory_2_outlined,
                      color: AppColors.brand,
                      onTap: () => nav.go(1),
                    ),
                    SummaryCard(
                      label: S.expiringSoonBatches,
                      value: counts.expiringSoon + counts.urgent,
                      icon: Icons.hourglass_bottom,
                      color: AppColors.expiringSoon,
                      onTap: () => nav.go(2),
                    ),
                    SummaryCard(
                      label: S.expiredBatches,
                      value: counts.expired,
                      icon: Icons.block,
                      color: AppColors.expired,
                      onTap: () => nav.go(2),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                InviteCodeCard(
                  code: p.store?.invitationCode ?? '',
                  onRegenerate: () => confirmRegenerateCode(context),
                ),
                SectionHeader(
                  S.urgentProducts,
                  actionLabel: alerts.isNotEmpty ? S.viewAll : null,
                  onAction: () => nav.go(2),
                ),
                if (alerts.isEmpty)
                  Card(
                    child: EmptyState(
                      icon: Icons.verified_outlined,
                      title: counts.total == 0 ? S.noProductsStore : S.allClear,
                      message: counts.total == 0 ? S.noProductsStoreHint : null,
                    ),
                  )
                else
                  for (final b in alerts.take(5)) ...[
                    ProductBatchCard(
                      batch: b,
                      expiry: p.expiry,
                      showSupplier: true,
                      onTap: () => openProductDetails(context, b.batchId),
                    ),
                    const SizedBox(height: 10),
                  ],
                SectionHeader(
                  S.latestBatches,
                  actionLabel: counts.total > 0 ? S.viewAll : null,
                  onAction: () => nav.go(1),
                ),
                if (counts.total == 0)
                  const SizedBox.shrink()
                else
                  for (final b in p.recent()) ...[
                    ProductBatchCard(
                      batch: b,
                      expiry: p.expiry,
                      showSupplier: true,
                      onTap: () => openProductDetails(context, b.batchId),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SectionHeader(S.connectedSuppliers),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(
                      '${S.connectedSuppliers}: ${p.suppliers.length}',
                    ),
                    trailing: const Icon(Icons.chevron_left),
                    onTap: () => nav.go(3),
                  ),
                ),
              ],
            ),
    );
  }
}
