import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../providers/store_provider.dart';
import '../../services/expiry_service.dart';
import '../../widgets/common.dart';
import '../../widgets/product_image.dart';
import '../../widgets/status_chip.dart';

/// Opens the read-only details page for a batch.
Future<void> openProductDetails(BuildContext context, String batchId) {
  final provider = context.read<StoreProvider>();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: ProductDetailsScreen(batchId: batchId),
      ),
    ),
  );
}

/// Read-only: store owners can never edit supplier data.
class ProductDetailsScreen extends StatelessWidget {
  const ProductDetailsScreen({super.key, required this.batchId});

  final String batchId;

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StoreProvider>();
    final batch = p.batchById(batchId);

    return Scaffold(
      appBar: AppBar(title: const Text(S.productDetails)),
      body: batch == null
          ? const EmptyState(
              icon: Icons.inventory_2_outlined,
              title: S.noResults,
            )
          : Builder(
              builder: (context) {
                final days = p.expiry.remainingDays(batch.expiryDate);
                final status = ExpiryService.statusForDays(days);
                final color = AppColors.of(status);
                return PageList(
                  children: [
                    Card(
                      color: color.withValues(alpha: 0.08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: color.withValues(alpha: 0.4)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            Icon(
                              AppColors.icon(status),
                              size: 44,
                              color: color,
                            ),
                            const SizedBox(height: 10),

                            // ── Product image (if available) ──
                            if (batch.hasImage) ...[
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 200,
                                  ),
                                  child: ProductImage(
                                    batchId: batch.batchId,
                                    location: batch.imageLocation!,
                                    fit: BoxFit.contain,
                                    fallback: Container(
                                      height: 100,
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade200,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          size: 40,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            Text(
                              batch.productName,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            StatusChip(status),
                            const SizedBox(height: 8),
                            Text(
                              S.remainingLabel(days),
                              style: TextStyle(
                                color: color,
                                fontWeight: FontWeight.w700,
                                fontSize: 17,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: Column(
                        children: [
                          if (batch.batchNumber != null)
                            _Row(
                              S.batchNumber,
                              '${batch.batchNumber}',
                              Icons.tag_outlined,
                            ),
                          _Row(
                            S.supplierName,
                            batch.supplierName,
                            Icons.local_shipping_outlined,
                          ),
                          _Row(
                            S.productionDate,
                            S.formatIsoDate(batch.productionDate),
                            Icons.factory_outlined,
                          ),
                          _Row(
                            S.expiryDate,
                            S.formatIsoDate(batch.expiryDate),
                            Icons.event_busy_outlined,
                          ),
                          _Row(
                            S.quantity,
                            '${batch.quantity}',
                            Icons.inventory_2_outlined,
                          ),
                          if (batch.barcode?.isNotEmpty == true)
                            _Row(S.barcode, batch.barcode!, Icons.qr_code_2),
                          _Row(
                            S.remainingDays,
                            days > 0 ? S.daysCount(days) : S.statusExpired,
                            Icons.timelapse,
                          ),
                          _Row(
                            S.status,
                            AppColors.label(status),
                            AppColors.icon(status),
                          ),
                          _Row(
                            S.registeredAt,
                            S.formatDateTime(batch.createdAt),
                            Icons.history,
                            last: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            S.readOnlyNote,
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, this.icon, {this.last = false});

  final String label;
  final String value;
  final IconData icon;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 20, color: muted),
              const SizedBox(width: 12),
              Text(label, style: TextStyle(color: muted)),
              const Spacer(),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
        if (!last) const Divider(height: 1),
      ],
    );
  }
}
