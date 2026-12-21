import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/store_provider.dart';
import '../../services/expiry_service.dart';
import '../../widgets/common.dart';
import 'product_details_screen.dart';

class ExpiryAlertsScreen extends StatelessWidget {
  const ExpiryAlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StoreProvider>();
    final alerts = p.alerts; // already sorted by urgency, then expiry date

    List<ProductBatch> of(ExpiryStatus s) =>
        alerts.where((b) => p.expiry.statusOf(b) == s).toList();

    // Most severe first.
    final sections = <(ExpiryStatus, List<ProductBatch>)>[
      (ExpiryStatus.expired, of(ExpiryStatus.expired)),
      (ExpiryStatus.urgent, of(ExpiryStatus.urgent)),
      (ExpiryStatus.expiringSoon, of(ExpiryStatus.expiringSoon)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text(S.expiryAlerts)),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                if (alerts.isEmpty)
                  const Card(
                    child: EmptyState(
                      icon: Icons.verified_outlined,
                      title: S.noAlerts,
                      message: S.noAlertsHint,
                    ),
                  )
                else
                  for (final (status, items) in sections)
                    if (items.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 14, bottom: 10),
                        child: Row(
                          children: [
                            Icon(
                              AppColors.icon(status),
                              color: AppColors.of(status),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${AppColors.label(status)} (${items.length})',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: AppColors.of(status),
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final b in items) ...[
                        _AlertTile(batch: b, expiry: p.expiry),
                        const SizedBox(height: 8),
                      ],
                    ],
              ],
            ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.batch, required this.expiry});

  final ProductBatch batch;
  final ExpiryService expiry;

  @override
  Widget build(BuildContext context) {
    final days = expiry.remainingDays(batch.expiryDate);
    final status = ExpiryService.statusForDays(days);
    final color = AppColors.of(status);
    final urgent =
        status == ExpiryStatus.urgent || status == ExpiryStatus.expired;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Card(
      color: urgent ? color.withValues(alpha: 0.06) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: urgent ? color.withValues(alpha: 0.5) : AppColors.line,
          width: urgent ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => openProductDetails(context, batch.batchId),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.14),
                child: Icon(AppColors.icon(status), color: color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      S.alertMessage(batch.productName, days),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: urgent ? color : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${S.supplierName}: ${batch.supplierName}',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                    Text(
                      '${S.expiryDate}: ${S.formatIsoDate(batch.expiryDate)}'
                      ' · ${S.quantity}: ${batch.quantity}',
                      style: TextStyle(color: muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left),
            ],
          ),
        ),
      ),
    );
  }
}
