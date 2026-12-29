import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/app_exception.dart';
import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../repositories/household_repository.dart';
import '../../services/expiry_service.dart';
import '../../services/product_validator.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/status_chip.dart';
import 'barcode_scanner_screen.dart';

class HouseholdScreen extends StatefulWidget {
  const HouseholdScreen({super.key, required this.user});

  final AppUser user;

  @override
  State<HouseholdScreen> createState() => _HouseholdScreenState();
}

class _HouseholdScreenState extends State<HouseholdScreen> {
  late final _repository = HouseholdRepository(widget.user.uid);
  late final _membership = _repository.watchMembership();
  bool _busy = false;
  int _householdItemsRevision = 0;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final form = GlobalKey<FormState>();
    var code = '';
    final invitation = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('الانضمام لقائمة العائلة'),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'رمز الدعوة'),
            onChanged: (value) => code = value
                .trim()
                .replaceAll('-', '')
                .replaceAll(' ', '')
                .toUpperCase(),
            validator: (_) => RegExp(r'^[A-Za-z0-9]{8}$').hasMatch(code)
                ? null
                : 'أدخل رمز الدعوة كما وصلك.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, code);
              }
            },
            child: const Text('انضمام'),
          ),
        ],
      ),
    );
    if (invitation == null || !mounted) return;
    await _run(() async {
      try {
        await _repository.join(invitation);
      } on PostgrestException catch (error) {
        if (error.code != 'permission-denied') rethrow;
        throw AppException(
          'تعذّر الانضمام. تحقّق من الرمز ومن عضويتك الحالية.',
        );
      }
    });
  }

  Future<void> _scan(String code) async {
    final barcode = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const BarcodeScannerScreen()),
    );
    if (barcode == null || !mounted) return;
    await _edit(code, scannedBarcode: barcode);
  }

  Future<void> _edit(
    String code, {
    HouseholdItem? item,
    String? scannedBarcode,
  }) async {
    final form = GlobalKey<FormState>();
    var name = item?.name ?? '';
    var quantity = item?.quantity ?? 1;
    var production = item?.productionDate;
    var expiry = item?.expiryDate;
    final barcode = scannedBarcode ?? item?.barcode;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item == null ? S.addProduct : S.editProduct),
        content: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (barcode != null)
                  InputDecorator(
                    decoration: const InputDecoration(labelText: 'الباركود'),
                    child: Text(barcode, textDirection: TextDirection.ltr),
                  ),
                TextFormField(
                  initialValue: item?.name,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: S.productName),
                  onChanged: (value) => name = value.trim(),
                  validator: (_) => name.isEmpty ? S.requiredField : null,
                ),
                TextFormField(
                  initialValue: '$quantity',
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: S.quantity),
                  onChanged: (value) =>
                      quantity = int.tryParse(value.trim()) ?? 0,
                  validator: (_) => quantity < 1 || quantity > 999999
                      ? 'أدخل كمية من 1 إلى 999999.'
                      : null,
                ),
                const SizedBox(height: 12),
                DateField(
                  label: S.productionDate,
                  icon: Icons.factory_outlined,
                  initialIso: production,
                  onChanged: (value) => production = value,
                  validator: (value) =>
                      value == null ? S.selectProductionDate : null,
                ),
                const SizedBox(height: 12),
                DateField(
                  label: S.expiryDate,
                  icon: Icons.event_outlined,
                  initialIso: expiry,
                  onChanged: (value) => expiry = value,
                  validator: (value) =>
                      ProductValidator.dates(production, value),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text(S.save),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(
      () => _repository.saveItem(
        code,
        id: item?.id,
        name: name,
        productionDate: production!,
        expiryDate: expiry!,
        quantity: quantity,
        barcode: barcode,
      ),
    );
    if (mounted) setState(() => _householdItemsRevision++);
  }

  Future<void> _remove(String code, HouseholdItem item) async {
    final confirmed = await confirmDialog(
      context,
      title: S.deleteProductTitle,
      body: S.confirmDeleteNamed(item.name),
      confirmLabel: S.delete,
      destructive: true,
    );
    if (confirmed && mounted) {
      await _run(() => _repository.deleteItem(code, item.id));
      if (mounted) setState(() => _householdItemsRevision++);
    }
  }

  Future<void> _consume(HouseholdItem item) async {
    final form = GlobalKey<FormState>();
    var quantity = 1;
    final amount = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${S.householdConsumption}: ${item.name}'),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            initialValue: '1',
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: S.consumptionQuantity,
              helperText: '${S.quantity}: ${item.quantity}',
            ),
            onChanged: (value) => quantity = int.tryParse(value) ?? 0,
            validator: (_) => quantity < 1 || quantity > item.quantity
                ? S.insufficientStock
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(dialogContext, quantity);
              }
            },
            child: const Text(S.confirm),
          ),
        ],
      ),
    );
    if (amount == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final remaining = await _repository.consumeItem(item.id, amount);
      if (!mounted) return;
      setState(() => _householdItemsRevision++);
      showMessage(
        context,
        remaining == 0
            ? S.itemFullyConsumed
            : S.quantityRemainingMessage(remaining),
      );
    } catch (error) {
      if (mounted) showMessage(context, errorText(error), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    final confirmed = await confirmDialog(
      context,
      title: 'مغادرة قائمة العائلة',
      body: 'ستحتاج إلى رمز الدعوة للانضمام مرة أخرى.',
      confirmLabel: 'مغادرة',
    );
    if (confirmed && mounted) await _run(_repository.leave);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _membership,
      builder: (context, membership) {
        final code = membership.data;
        return Scaffold(
          appBar: AppBar(title: const Text(S.household)),
          floatingActionButton: code == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton(
                      heroTag: 'householdManualAdd',
                      tooltip: 'إضافة منتج يدويًا',
                      onPressed: _busy ? null : () => _edit(code),
                      child: const Icon(Icons.add),
                    ),
                    const SizedBox(width: 8),
                    FloatingActionButton.extended(
                      heroTag: 'householdBarcodeScan',
                      onPressed: _busy ? null : () => _scan(code),
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text('مسح الباركود'),
                    ),
                  ],
                ),
          body: Builder(
            builder: (context) {
              if (membership.hasError) {
                return Center(child: Text(errorText(membership.error!)));
              }
              if (membership.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (code == null) {
                return PageList(
                  children: [
                    const WorkspaceHeader(
                      title: 'قائمة العائلة',
                      icon: Icons.home_outlined,
                    ),
                    const SizedBox(height: 4),
                    FilledButton(
                      onPressed: _busy
                          ? null
                          : () => _run(_repository.createHousehold),
                      child: const Text('إنشاء قائمة للعائلة'),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: _busy ? null : _join,
                      child: const Text('الانضمام برمز دعوة'),
                    ),
                  ],
                );
              }
              return _HouseholdItems(
                key: ValueKey('$code-$_householdItemsRevision'),
                code: code,
                repository: _repository,
                busy: _busy,
                onEdit: (item) => _edit(code, item: item),
                onDelete: (item) => _remove(code, item),
                onConsume: _consume,
                onLeave: _leave,
              );
            },
          ),
        );
      },
    );
  }
}

class _HouseholdItems extends StatefulWidget {
  const _HouseholdItems({
    super.key,
    required this.code,
    required this.repository,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    required this.onConsume,
    required this.onLeave,
  });

  final String code;
  final HouseholdRepository repository;
  final bool busy;
  final Future<void> Function(HouseholdItem) onEdit;
  final Future<void> Function(HouseholdItem) onDelete;
  final Future<void> Function(HouseholdItem) onConsume;
  final VoidCallback onLeave;

  @override
  State<_HouseholdItems> createState() => _HouseholdItemsState();
}

class _HouseholdItemsState extends State<_HouseholdItems> {
  late Stream<List<HouseholdItem>> _items = widget.repository.watchItems(
    widget.code,
  );
  late final Future<String?> _inviteCode = widget.repository.getInviteCode(
    widget.code,
  );

  void _refreshItems() {
    if (!mounted) return;
    setState(() {
      _items = widget.repository.watchItems(widget.code);
    });
  }

  Future<void> _editAndRefresh(HouseholdItem item) async {
    await widget.onEdit(item);
    _refreshItems();
  }

  Future<void> _deleteAndRefresh(HouseholdItem item) async {
    await widget.onDelete(item);
    _refreshItems();
  }

  @override
  Widget build(BuildContext context) {
    final expiry = context.read<ExpiryService>();
    return StreamBuilder(
      stream: _items,
      builder: (context, snapshot) => PageList(
        children: [
          const WorkspaceHeader(
            title: 'قائمة العائلة',
            icon: Icons.home_outlined,
          ),
          Card(
            child: FutureBuilder<String?>(
              future: _inviteCode,
              builder: (context, inviteSnapshot) {
                final inviteCode = inviteSnapshot.data ?? '';
                return ListTile(
                  leading: const Icon(Icons.group_add_outlined),
                  title: const Text('رمز دعوة العائلة'),
                  subtitle: Text(
                    inviteCode.isEmpty ? 'جارٍ تحميل الرمز...' : inviteCode,
                    textDirection: TextDirection.ltr,
                  ),
                  trailing: IconButton(
                    tooltip: 'نسخ رمز الدعوة',
                    icon: const Icon(Icons.copy),
                    onPressed: () async {
                      if (inviteCode.isEmpty) return;
                      await Clipboard.setData(ClipboardData(text: inviteCode));
                      if (context.mounted) {
                        showMessage(context, 'تم نسخ الرمز.');
                      }
                    },
                  ),
                );
              },
            ),
          ),
          TextButton(
            onPressed: widget.busy ? null : widget.onLeave,
            child: const Text('مغادرة القائمة'),
          ),
          const SectionHeader('منتجات البيت'),
          if (snapshot.hasError)
            ErrorBanner(message: errorText(snapshot.error!))
          else if (!snapshot.hasData)
            const Center(child: CircularProgressIndicator())
          else if (snapshot.data!.isEmpty)
            const Card(
              child: EmptyState(
                icon: Icons.inventory_2_outlined,
                title: 'قائمة العائلة فارغة',
                message: 'أضف منتجًا يدويًا أو امسح الباركود.',
              ),
            )
          else
            for (final item in snapshot.data!)
              Card(
                child: ListTile(
                  title: Text(item.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${S.quantity}: ${item.quantity}'),
                      Text(
                        '${S.productionDate}: ${S.formatIsoDate(item.productionDate)}',
                      ),
                      Text(
                        '${S.expiryDate}: ${S.formatIsoDate(item.expiryDate)}',
                      ),
                      if (item.barcode case final barcode?)
                        Text(barcode, textDirection: TextDirection.ltr),
                      StatusChip(
                        ExpiryService.statusForDays(
                          expiry.remainingDays(item.expiryDate),
                        ),
                      ),
                    ],
                  ),
                  onTap: widget.busy ? null : () => _editAndRefresh(item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: S.householdConsumption,
                        onPressed: widget.busy
                            ? null
                            : () => widget.onConsume(item),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      IconButton(
                        tooltip: S.delete,
                        onPressed: widget.busy
                            ? null
                            : () => _deleteAndRefresh(item),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 72),
        ],
      ),
    );
  }
}
