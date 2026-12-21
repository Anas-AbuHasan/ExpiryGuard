import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/supplier_provider.dart';
import '../../repositories/product_repository.dart';
import '../../services/image_upload_service.dart';
import '../../widgets/common.dart';
import '../../widgets/product_batch_card.dart';
import 'add_product_screen.dart';

class MyProductsScreen extends StatefulWidget {
  const MyProductsScreen({super.key});

  @override
  State<MyProductsScreen> createState() => _MyProductsScreenState();
}

class _MyProductsScreenState extends State<MyProductsScreen> {
  String _query = '';
  String? _storeId; // null = all stores

  Future<void> _delete(ProductBatch b) async {
    final ok = await confirmDialog(
      context,
      title: S.deleteProductTitle,
      body: S.confirmDeleteNamed(b.productName),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      final imgService = context.read<ImageUploadService>();
      final productRepo = context.read<ProductRepository>();
      await productRepo.beginDelete(b.batchId);
      await imgService.deleteBatchImages(b.batchId);
      await productRepo.delete(b.batchId);
      if (mounted) {
        context.read<SupplierProvider>().removeBatch(b.batchId);
      }
      if (mounted) showMessage(context, S.productDeleted);
    } catch (e) {
      if (mounted) showMessage(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SupplierProvider>();
    final q = _query.trim().toLowerCase();
    final items = p.batches
        .where(
          (b) =>
              (_storeId == null || b.storeId == _storeId) &&
              (q.isEmpty || b.productName.toLowerCase().contains(q)),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text(S.myProducts)),
      floatingActionButton: p.storeCount == 0
          ? null
          : FloatingActionButton.extended(
              onPressed: () => openProductForm(context),
              icon: const Icon(Icons.add),
              label: const Text(S.quickAddProduct),
            ),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              bottomPadding: 90,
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
                    if (p.connectedStores.length > 1)
                      SizedBox(
                        width: 220,
                        child: DropdownButtonFormField<String?>(
                          initialValue: _storeId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: S.filterByStore,
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: null,
                              child: Text(S.all),
                            ),
                            for (final s in p.connectedStores)
                              DropdownMenuItem(
                                value: s.storeId,
                                child: Text(s.storeName),
                              ),
                          ],
                          onChanged: (v) => setState(() => _storeId = v),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (p.totalBatches == 0)
                  const Card(
                    child: EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: S.noProductsSupplier,
                      message: S.noProductsSupplierHint,
                    ),
                  )
                else if (items.isEmpty)
                  const EmptyState(icon: Icons.search_off, title: S.noResults)
                else
                  for (final b in items) ...[
                    ProductBatchCard(
                      batch: b,
                      expiry: p.expiry,
                      showStore: true,
                      onTap: () => openProductForm(context, batch: b),
                      trailing: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        onSelected: (v) {
                          if (v == 'edit') {
                            openProductForm(context, batch: b);
                          } else {
                            _delete(b);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: ListTile(
                              leading: Icon(Icons.edit_outlined),
                              title: Text(S.edit),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: ListTile(
                              leading: Icon(Icons.delete_outline),
                              title: Text(S.delete),
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}
