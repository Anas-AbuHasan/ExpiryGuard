import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../providers/supplier_provider.dart';
import '../../widgets/app_shell.dart';
import '../../widgets/common.dart';
import '../../widgets/product_batch_card.dart';
import 'add_product_screen.dart';

class SupplierDashboardScreen extends StatelessWidget {
  const SupplierDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SupplierProvider>();
    final nav = context.read<NavController>();

    return Scaffold(
      appBar: AppBar(title: const Text(S.dashboard)),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                WorkspaceHeader(
                  title: p.user.fullName,
                  icon: Icons.local_shipping_outlined,
                ),
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                SummaryRow(
                  cards: [
                    SummaryCard(
                      label: S.totalBatches,
                      value: p.totalBatches,
                      icon: Icons.inventory_2_outlined,
                      color: AppColors.brand,
                      onTap: () => nav.go(1),
                    ),
                    SummaryCard(
                      label: S.connectedStores,
                      value: p.storeCount,
                      icon: Icons.storefront_outlined,
                      color: AppColors.goldLight,
                      onTap: () => nav.go(2),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (p.storeCount == 0)
                  Card(
                    child: EmptyState(
                      icon: Icons.link,
                      title: S.connectStoreFirst,
                      message: S.connectStoreFirstHint,
                      action: FilledButton.icon(
                        onPressed: () => nav.go(2),
                        icon: const Icon(Icons.add_link),
                        label: const Text(S.connectStore),
                      ),
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: () => openProductForm(context),
                    icon: const Icon(Icons.add),
                    label: const Text(S.quickAddProduct),
                  ),
                SectionHeader(
                  S.recentBatches,
                  actionLabel: p.totalBatches > 0 ? S.viewAll : null,
                  onAction: () => nav.go(1),
                ),
                if (p.totalBatches == 0)
                  const Card(
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: S.noProductsSupplier,
                      message: S.noProductsSupplierHint,
                    ),
                  )
                else
                  for (final b in p.recent()) ...[
                    ProductBatchCard(
                      batch: b,
                      expiry: p.expiry,
                      showStore: true,
                      onTap: () => openProductForm(context, batch: b),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}
