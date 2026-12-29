import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/store_provider.dart';
import '../../repositories/product_repository.dart';
import '../../services/expiry_service.dart';
import '../../services/image_upload_service.dart';
import '../../widgets/common.dart';
import '../../widgets/product_batch_card.dart';
import 'product_details_screen.dart';

class AllProductsScreen extends StatefulWidget {
  const AllProductsScreen({super.key});

  @override
  State<AllProductsScreen> createState() => _AllProductsScreenState();
}

class _AllProductsScreenState extends State<AllProductsScreen> {
  String _query = '';
  String? _supplierId; // null = ALL suppliers (default)
  ExpiryStatus? _status; // null = all statuses

  Future<void> _deleteBatch(BuildContext context, ProductBatch batch) async {
    final confirmed = await confirmDialog(
      context,
      title: S.deleteProductTitle,
      body: S.confirmDeleteNamed(batch.productName),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    try {
      final productRepo = context.read<ProductRepository>();
      final imageService = context.read<ImageUploadService>();
      await productRepo.beginDelete(batch.batchId);
      await imageService.deleteBatchImages(batch.batchId);
      await productRepo.delete(batch.batchId);
      if (context.mounted) {
        context.read<StoreProvider>().removeBatch(batch.batchId);
        showMessage(context, S.productDeleted);
      }
    } catch (error) {
      if (context.mounted) {
        showMessage(context, errorText(error), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<StoreProvider>();
    final q = _query.trim().toLowerCase();

    // Suppliers for the filter: connected ones plus any that own a batch.
    final suppliers = <String, String>{
      for (final s in p.suppliers) s.supplierId: s.supplierName,
      for (final b in p.batches) b.supplierId: b.supplierName,
    };
    final selectedSupplier = suppliers.containsKey(_supplierId)
        ? _supplierId
        : null;

    final items = p.batches.where((b) {
      if (selectedSupplier != null && b.supplierId != selectedSupplier) {
        return false;
      }
      if (_status != null && p.expiry.statusOf(b) != _status) return false;
      return q.isEmpty || b.productName.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text(S.allProducts)),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: 320,
                      child: TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: const InputDecoration(
                          hintText: S.searchProduct,
                          prefixIcon: Icon(Icons.search),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<String?>(
                        key: ValueKey('supplier-$selectedSupplier'),
                        initialValue: selectedSupplier,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: S.filterBySupplier,
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: null,
                            child: Text(S.all),
                          ),
                          for (final e in suppliers.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(e.value),
                            ),
                        ],
                        onChanged: (v) => setState(() => _supplierId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: const Text(S.all),
                          selected: _status == null,
                          onSelected: (_) => setState(() => _status = null),
                        ),
                      ),
                      for (final s in ExpiryStatus.values)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            avatar: Icon(
                              AppColors.icon(s),
                              size: 16,
                              color: AppColors.of(s),
                            ),
                            label: Text(AppColors.label(s)),
                            selected: _status == s,
                            onSelected: (_) => setState(
                              () => _status = _status == s ? null : s,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '${items.length} / ${p.batches.length} · ${S.sortNearestExpiry}',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 10),
                if (p.batches.isEmpty)
                  const Card(
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: S.noProductsStore,
                      message: S.noProductsStoreHint,
                    ),
                  )
                else if (items.isEmpty)
                  const EmptyState(icon: Icons.search_off, title: S.noResults)
                else
                  for (final b in items) ...[
                    ProductBatchCard(
                      batch: b,
                      expiry: p.expiry,
                      showSupplier: true,
                      onTap: () => openProductDetails(context, b.batchId),
                      trailing: IconButton(
                        tooltip: S.delete,
                        onPressed: () => _deleteBatch(context, b),
                        icon: const Icon(Icons.delete_outline),
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}
