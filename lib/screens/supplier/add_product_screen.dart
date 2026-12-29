import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/supplier_provider.dart';
import '../../repositories/product_repository.dart';
import '../../services/image_upload_service.dart';
import '../../services/product_validator.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/product_image.dart';
import '../home/barcode_scanner_screen.dart';

/// Opens the add form (or the edit form when [batch] is given).
Future<void> openProductForm(BuildContext context, {ProductBatch? batch}) {
  final provider = context.read<SupplierProvider>();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: AddProductScreen(batch: batch),
      ),
    ),
  );
}

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, this.batch});

  /// When set, the screen edits this batch instead of creating a new one.
  final ProductBatch? batch;

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _quantity;
  late final TextEditingController _barcode;
  String? _productionDate;
  String? _expiryDate;
  String? _storeId;
  bool _busy = false;
  bool _picking = false;
  String? _error;

  /// The existing image location (when editing a batch that already has an image).
  String? _existingImageLocation;

  /// Newly picked image bytes (not yet uploaded).
  Uint8List? _pickedImageBytes;
  PickedImage? _pickedImage;

  /// True when the user removed the image but hasn't saved yet.
  bool _imageRemoved = false;

  bool get _editing => widget.batch != null;

  bool get _hasImage =>
      _pickedImageBytes != null ||
      (!_imageRemoved && _existingImageLocation != null);

  @override
  void initState() {
    super.initState();
    final b = widget.batch;
    _name = TextEditingController(text: b?.productName ?? '');
    _quantity = TextEditingController(text: b == null ? '' : '${b.quantity}');
    _barcode = TextEditingController(text: b?.barcode ?? '');
    _productionDate = b?.productionDate;
    _expiryDate = b?.expiryDate;
    _storeId = b?.storeId;
    _existingImageLocation = b?.imageLocation;
    if (b == null) {
      final stores = context.read<SupplierProvider>().connectedStores;
      if (stores.length == 1) _storeId = stores.first.storeId;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _barcode.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (barcode != null && mounted) {
      setState(() => _barcode.text = barcode);
    }
  }

  Future<void> _pickImage() async {
    final svc = context.read<ImageUploadService>();
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final picked = await svc.pickImage();
      if (picked == null || !mounted) return;
      setState(() {
        _pickedImage = picked;
        _pickedImageBytes = picked.bytes;
        _imageRemoved = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removeImage() {
    setState(() {
      _pickedImage = null;
      _pickedImageBytes = null;
      _imageRemoved = true;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<SupplierProvider>();
    final link = provider.connectedStores
        .where((s) => s.storeId == _storeId)
        .firstOrNull;
    if (link == null) {
      setState(() => _error = S.notConnectedToStore);
      return;
    }
    final input = ProductInput(
      productName: _name.text.trim(),
      productionDate: _productionDate!,
      expiryDate: _expiryDate!,
      quantity: int.parse(_quantity.text.trim()),
      barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
    );

    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final repo = context.read<ProductRepository>();
      final imgSvc = context.read<ImageUploadService>();
      final batch = widget.batch;
      final requestedBatchId = batch?.batchId ?? repo.newBatchId();
      final picked = _pickedImage;
      bool imageWarning = false;
      var quantityMerged = false;
      if (batch == null) {
        final savedBatch = await repo.add(
          supplier: provider.user,
          store: link,
          input: input,
          batchId: requestedBatchId,
        );
        quantityMerged = savedBatch.batchId != requestedBatchId;
        provider.upsertBatch(savedBatch);
        if (picked != null && !savedBatch.hasImage) {
          try {
            final path = await imgSvc.upload(
              batchId: savedBatch.batchId,
              image: picked,
            );
            await _commitImage(
              imgSvc,
              savedBatch.batchId,
              path,
              () => repo.attachImage(savedBatch.batchId, path),
            );
          } catch (e) {
            _error = 'تم حفظ المنتج، لكن تعذر رفع الصورة: ${errorText(e)}';
            imageWarning = true;
          }
        }
      } else {
        final batchId = batch.batchId;
        final path = picked == null
            ? null
            : await imgSvc.upload(batchId: batchId, image: picked);
        await _commitImage(
          imgSvc,
          batchId,
          path,
          () => repo.update(
            batch: batch,
            store: link,
            input: input,
            imagePath: path,
            clearImage: _imageRemoved,
          ),
        );
        provider.upsertBatch(
          ProductBatch(
            batchId: batch.batchId,
            productName: input.productName,
            productionDate: input.productionDate,
            expiryDate: input.expiryDate,
            quantity: input.quantity,
            supplierId: provider.user.uid,
            supplierName: provider.user.supplierName.isEmpty
                ? provider.user.fullName
                : provider.user.supplierName,
            storeId: link.storeId,
            storeName: link.storeName,
            batchNumber: batch.batchNumber,
            barcode: input.barcode,
            imageUrl: path ?? (_imageRemoved ? null : batch.imageUrl),
            imagePath: path ?? (_imageRemoved ? null : batch.imagePath),
            createdAt: batch.createdAt,
            updatedAt: DateTime.now(),
          ),
        );
        if (path != null || _imageRemoved) {
          try {
            await imgSvc.deleteImage(_existingImageLocation, batchId: batchId);
          } catch (_) {
            imageWarning = true;
          }
        }
      }
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            imageWarning
                ? (batch == null
                      ? S.productSavedWithoutImage
                      : S.oldImageCleanupFailed)
                : (_editing
                      ? S.productUpdated
                      : quantityMerged
                      ? S.productQuantityAddedToBatch
                      : S.productSaved),
          ),
        ),
      );
      navigator.pop();
      context.read<SupplierProvider>().refreshFromServer();
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _commitImage(
    ImageUploadService service,
    String batchId,
    String? path,
    Future<void> Function() commit,
  ) async {
    try {
      await commit();
    } catch (_) {
      try {
        await service.deleteImage(path, batchId: batchId);
      } catch (_) {
        // Batch deletion can clean up an upload left after a failed commit.
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stores = context.watch<SupplierProvider>().connectedStores;

    return Scaffold(
      appBar: AppBar(title: Text(_editing ? S.editProduct : S.addProduct)),
      body: ContentWidth(
        maxWidth: 560,
        child: stores.isEmpty
            ? EmptyState(
                icon: Icons.storefront_outlined,
                title: S.connectStoreFirst,
                message: S.connectStoreFirstHint,
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ─── Image picker ───
                        _ImagePickerBox(
                          batchId: widget.batch?.batchId,
                          existingLocation: _imageRemoved
                              ? null
                              : _existingImageLocation,
                          pickedBytes: _pickedImageBytes,
                          onPick: _busy || _picking ? null : _pickImage,
                          onRemove: !_busy && !_picking && _hasImage
                              ? _removeImage
                              : null,
                        ),
                        const SizedBox(height: 16),

                        TextFormField(
                          controller: _name,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: S.productName,
                            prefixIcon: Icon(Icons.shopping_basket_outlined),
                          ),
                          validator: ProductValidator.name,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _barcode,
                          textDirection: TextDirection.ltr,
                          keyboardType: TextInputType.url,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            labelText: S.barcode,
                            prefixIcon: const Icon(Icons.qr_code_2),
                            suffixIcon: IconButton(
                              tooltip: S.scanBarcode,
                              onPressed: _busy || _picking
                                  ? null
                                  : _scanBarcode,
                              icon: const Icon(Icons.qr_code_scanner),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          S.batchMergeHint,
                          style: TextStyle(
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        DateField(
                          label: S.productionDate,
                          icon: Icons.factory_outlined,
                          initialIso: _productionDate,
                          onChanged: (v) => _productionDate = v,
                          validator: (v) =>
                              v == null ? S.selectProductionDate : null,
                        ),
                        const SizedBox(height: 14),
                        DateField(
                          label: S.expiryDate,
                          icon: Icons.event_busy_outlined,
                          initialIso: _expiryDate,
                          onChanged: (v) => _expiryDate = v,
                          validator: (v) =>
                              ProductValidator.dates(_productionDate, v),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _quantity,
                          keyboardType: TextInputType.number,
                          textDirection: TextDirection.ltr,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: S.quantity,
                            prefixIcon: Icon(Icons.inventory_2_outlined),
                          ),
                          validator: ProductValidator.quantity,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          initialValue: stores.any((s) => s.storeId == _storeId)
                              ? _storeId
                              : null,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: S.destinationStore,
                            prefixIcon: Icon(Icons.storefront_outlined),
                          ),
                          items: [
                            for (final s in stores)
                              DropdownMenuItem(
                                value: s.storeId,
                                child: Text(s.storeName),
                              ),
                          ],
                          onChanged: (v) => setState(() => _storeId = v),
                          validator: (v) =>
                              v == null ? S.selectDestinationStore : null,
                        ),
                        const SizedBox(height: 22),
                        if (_error != null) ...[
                          ErrorBanner(message: _error!),
                          const SizedBox(height: 12),
                        ],
                        FilledButton.icon(
                          onPressed: _busy || _picking ? null : _save,
                          icon: _busy
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(_editing ? S.save : S.saveProduct),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// The image picker / preview area at the top of the form.
class _ImagePickerBox extends StatelessWidget {
  const _ImagePickerBox({
    this.batchId,
    this.existingLocation,
    this.pickedBytes,
    required this.onPick,
    this.onRemove,
  });

  final String? batchId;
  final String? existingLocation;
  final Uint8List? pickedBytes;
  final VoidCallback? onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasExisting = batchId != null && existingLocation?.isNotEmpty == true;
    final hasPicked = pickedBytes != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.image_outlined, size: 18, color: scheme.primary),
            const SizedBox(width: 6),
            const Text(
              S.productImage,
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(width: 6),
            Text(
              '(${S.imageOptional})',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (hasPicked || hasExisting)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: hasPicked
                    ? Image.memory(
                        pickedBytes!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                      )
                    : ProductImage(
                        batchId: batchId!,
                        location: existingLocation!,
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                        fallback: Container(
                          width: double.infinity,
                          height: 200,
                          color: scheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.broken_image_outlined,
                            size: 48,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
              ),
              Positioned(
                top: 8,
                left: 8,
                child: Row(
                  children: [
                    _MiniButton(
                      icon: Icons.edit,
                      label: S.changeImage,
                      onPressed: onPick,
                    ),
                    const SizedBox(width: 8),
                    if (onRemove != null)
                      _MiniButton(
                        icon: Icons.close,
                        label: S.removeImage,
                        onPressed: onRemove!,
                        isDestructive: true,
                      ),
                  ],
                ),
              ),
            ],
          )
        else
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onPick,
            child: Container(
              width: double.infinity,
              height: 120,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: scheme.outlineVariant,
                  width: 1.5,
                  strokeAlign: BorderSide.strokeAlignInside,
                ),
                color: scheme.surfaceContainerLowest,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 36,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    S.addImage,
                    style: TextStyle(
                      color: scheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MiniButton extends StatelessWidget {
  const _MiniButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
