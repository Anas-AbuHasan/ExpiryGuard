import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../l10n/strings.dart';
import '../../models/cashier_cart_line.dart';
import '../../models/models.dart';
import '../../providers/store_provider.dart';
import '../../repositories/product_repository.dart';
import '../../widgets/common.dart';
import '../home/barcode_scanner_screen.dart';

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key});

  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  static const _maxQuantity = 999999;

  final _barcode = TextEditingController();
  final Map<String, CashierCartLine> _cart = {};
  final Map<String, TextEditingController> _quantityControllers = {};
  bool _busy = false;
  String? _error;

  int get _totalQuantity =>
      _cart.values.fold(0, (total, line) => total + line.quantity);

  @override
  void dispose() {
    _barcode.dispose();
    for (final controller in _quantityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _scan() async {
    if (_busy) return;
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (barcode == null || !mounted) return;
    await _stageBarcode(barcode);
  }

  Future<void> _stageBarcode([String? value]) async {
    final barcode = (value ?? _barcode.text).trim();
    if (barcode.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final provider = context.read<StoreProvider>();
      final name = await context
          .read<ProductRepository>()
          .findProductNameByBarcode(
            storeId: provider.storeId,
            barcode: barcode,
          );
      if (name == null || name.trim().isEmpty) {
        throw AppException(S.barcodeNotFound);
      }

      if (!mounted) return;
      final key = cashierProductKey(name);
      setState(() {
        final line = _cart.putIfAbsent(key, () => CashierCartLine(name.trim()));
        line.addScan(barcode);
        final controller = _quantityControllers.putIfAbsent(
          key,
          () => TextEditingController(),
        );
        controller.text = '${line.quantity}';
        _barcode.clear();
      });
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseExistingProduct() async {
    final provider = context.read<StoreProvider>();
    final batches = provider.batches
        .where((batch) => batch.quantity > 0)
        .toList();
    if (batches.isEmpty) {
      showMessage(context, S.noResults, error: true);
      return;
    }

    String query = '';
    final selected = await showDialog<ProductBatch>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final normalized = query.trim().toLowerCase();
          final filtered = batches
              .where(
                (batch) =>
                    normalized.isEmpty ||
                    batch.productName.toLowerCase().contains(normalized) ||
                    (batch.barcode ?? '').contains(normalized),
              )
              .toList();
          return AlertDialog(
            title: const Text('اختيار منتج موجود'),
            content: SizedBox(
              width: 520,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: true,
                    onChanged: (value) => setDialogState(() => query = value),
                    decoration: const InputDecoration(
                      hintText: S.searchProduct,
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: filtered.isEmpty
                        ? const EmptyState(
                            icon: Icons.search_off,
                            title: S.noResults,
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final batch = filtered[index];
                              return ListTile(
                                title: Text(batch.productName),
                                subtitle: Text(
                                  '${S.quantity}: ${batch.quantity}'
                                  '${batch.barcode == null || batch.barcode!.isEmpty ? '' : ' · ${S.barcode}: ${batch.barcode}'}'
                                  '${batch.batchNumber == null ? '' : ' · ${S.batchNumber}: ${batch.batchNumber}'}',
                                ),
                                trailing: const Icon(Icons.add_circle_outline),
                                onTap: () =>
                                    Navigator.pop(dialogContext, batch),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text(S.cancel),
              ),
            ],
          );
        },
      ),
    );
    if (selected == null || !mounted) return;

    final barcode = selected.barcode?.trim();
    if (barcode != null && barcode.isNotEmpty) {
      await _stageBarcode(barcode);
      return;
    }

    final key = cashierProductKey(selected.productName);
    setState(() {
      final line = _cart.putIfAbsent(
        key,
        () => CashierCartLine(selected.productName.trim()),
      );
      line.addBatch(selected.batchId);
      final controller = _quantityControllers.putIfAbsent(
        key,
        () => TextEditingController(),
      );
      controller.text = '${line.quantity}';
    });
  }

  void _changeQuantity(String key, String value) {
    final quantity = int.tryParse(value);
    final line = _cart[key];
    if (line == null ||
        quantity == null ||
        quantity < 1 ||
        quantity > _maxQuantity ||
        quantity == line.quantity) {
      return;
    }
    setState(() => line.setQuantity(quantity));
  }

  void _adjustQuantity(String key, int delta) {
    final line = _cart[key];
    if (line == null) return;
    final quantity = line.quantity + delta;
    if (quantity < 1 || quantity > _maxQuantity) return;
    setState(() {
      line.setQuantity(quantity);
      _quantityControllers[key]!.text = '$quantity';
    });
  }

  void _removeLine(String key) {
    setState(() {
      _cart.remove(key);
      _quantityControllers.remove(key)?.dispose();
    });
  }

  Future<void> _confirmDeduction() async {
    if (_cart.isEmpty || _busy) {
      if (_cart.isEmpty) {
        showMessage(context, S.cashierAddAtLeastOne, error: true);
      }
      return;
    }

    for (final entry in _cart.entries) {
      final value = int.tryParse(_quantityControllers[entry.key]!.text);
      if (value == null || value < 1 || value > _maxQuantity) {
        showMessage(context, S.invalidCashierCart, error: true);
        return;
      }
      if (value != entry.value.quantity) entry.value.setQuantity(value);
    }

    final approved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(S.cashierConfirmDeduction),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(S.cashierConfirmHint),
              const SizedBox(height: 12),
              for (final line in _cart.values)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text('${line.productName}  ×  ${line.quantity}'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(S.confirm),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final items = [
        for (final line in _cart.values) ...line.toConsumptionItems(),
      ];
      await context.read<ProductRepository>().consumeStoreCart(items);
      if (!mounted) return;
      setState(() {
        _cart.clear();
        for (final controller in _quantityControllers.values) {
          controller.dispose();
        }
        _quantityControllers.clear();
      });
      showMessage(context, S.cashierDeductionComplete);
    } catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text(S.cashier)),
    body: PageList(
      children: [
        const WorkspaceHeader(
          title: S.cashier,
          icon: Icons.point_of_sale_outlined,
        ),
        const Card(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'امسح المنتجات لإضافتها إلى القائمة. لن يُخصم أي مخزون حتى تراجع القائمة وتوافق.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _barcode,
          autofocus: true,
          textDirection: TextDirection.ltr,
          keyboardType: TextInputType.text,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _stageBarcode(),
          decoration: InputDecoration(
            labelText: S.barcode,
            prefixIcon: const Icon(Icons.qr_code_2),
            suffixIcon: IconButton(
              tooltip: S.scanBarcode,
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.qr_code_scanner),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _stageBarcode,
                icon: const Icon(Icons.playlist_add),
                label: const Text(S.deductStock),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : _chooseExistingProduct,
                icon: const Icon(Icons.inventory_2_outlined),
                label: const Text('اختيار منتج موجود'),
              ),
            ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: 20),
        if (_cart.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: Text(S.cashierCartEmpty)),
            ),
          )
        else ...[
          SectionHeader(S.cashierScannedItems),
          for (final entry in _cart.entries)
            _buildCartLine(entry.key, entry.value),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text('${S.quantity}: $_totalQuantity'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _busy ? null : _confirmDeduction,
            icon: _busy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check_circle_outline),
            label: Text(S.cashierConfirmDeduction),
          ),
        ],
      ],
    ),
  );

  Widget _buildCartLine(String key, CashierCartLine line) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  line.productName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: S.cashierRemoveItem,
                onPressed: _busy ? null : () => _removeLine(key),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          Row(
            children: [
              IconButton(
                tooltip: S.consumptionQuantity,
                onPressed: _busy || line.quantity <= 1
                    ? null
                    : () => _adjustQuantity(key, -1),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              SizedBox(
                width: 96,
                child: TextField(
                  controller: _quantityControllers[key],
                  enabled: !_busy,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.ltr,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: S.quantity),
                  onChanged: (value) => _changeQuantity(key, value),
                ),
              ),
              IconButton(
                tooltip: S.quantity,
                onPressed: _busy || line.quantity >= _maxQuantity
                    ? null
                    : () => _adjustQuantity(key, 1),
                icon: const Icon(Icons.add_circle_outline),
              ),
              const Spacer(),
              if (line.barcodeQuantities.length > 1)
                Text('${line.barcodeQuantities.length} باركودات'),
            ],
          ),
        ],
      ),
    ),
  );
}
