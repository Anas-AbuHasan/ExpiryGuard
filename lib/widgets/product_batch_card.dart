import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../models/models.dart';
import '../services/expiry_service.dart';
import 'product_image.dart';
import 'status_chip.dart';

/// One product batch. Used on every list so batches look identical
/// everywhere. [showSupplier] is for store owners, [showStore] for suppliers.
class ProductBatchCard extends StatelessWidget {
  const ProductBatchCard({
    super.key,
    required this.batch,
    required this.expiry,
    this.showSupplier = false,
    this.showStore = false,
    this.onTap,
    this.trailing,
  });

  final ProductBatch batch;
  final ExpiryService expiry;
  final bool showSupplier;
  final bool showStore;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final days = expiry.remainingDays(batch.expiryDate);
    final status = ExpiryService.statusForDays(days);
    final color = AppColors.of(status);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 6, color: color),
              SizedBox(
                width: 72,
                height: 118,
                child: batch.hasImage
                    ? ProductImage(
                        batchId: batch.batchId,
                        location: batch.imageLocation!,
                        width: 72,
                        height: 118,
                        fit: BoxFit.contain,
                        fallback: _NoProductImage(muted: muted),
                      )
                    : _NoProductImage(muted: muted),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              batch.productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusChip(status),
                          ?trailing,
                        ],
                      ),
                      if (showSupplier || showStore) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              showSupplier
                                  ? Icons.local_shipping_outlined
                                  : Icons.storefront_outlined,
                              size: 16,
                              color: muted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                showSupplier
                                    ? batch.supplierName
                                    : batch.storeName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 18,
                        runSpacing: 6,
                        children: [
                          if (batch.batchNumber != null)
                            _Fact(
                              icon: Icons.tag_outlined,
                              label: S.batchNumber,
                              value: '${batch.batchNumber}',
                            ),
                          _Fact(
                            icon: Icons.factory_outlined,
                            label: S.productionDate,
                            value: S.formatIsoDate(batch.productionDate),
                          ),
                          _Fact(
                            icon: Icons.event_busy_outlined,
                            label: S.expiryDate,
                            value: S.formatIsoDate(batch.expiryDate),
                          ),
                          _Fact(
                            icon: Icons.inventory_2_outlined,
                            label: S.quantity,
                            value: '${batch.quantity}',
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        S.remainingLabel(days),
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoProductImage extends StatelessWidget {
  const _NoProductImage({required this.muted});

  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 118,
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(Icons.image_not_supported_outlined, color: muted, size: 26),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: muted),
        const SizedBox(width: 5),
        Text('$label: ', style: TextStyle(color: muted, fontSize: 13)),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }
}
