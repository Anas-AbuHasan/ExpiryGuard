import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_exception.dart';
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../providers/supplier_provider.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/store_repository.dart';
import '../../widgets/common.dart';

class MyStoresScreen extends StatelessWidget {
  const MyStoresScreen({super.key});

  Future<void> _connect(BuildContext context) async {
    final provider = context.read<SupplierProvider>();
    final repo = context.read<StoreRepository>();
    final connected = await showDialog<bool>(
      context: context,
      builder: (_) => _ConnectDialog(provider: provider, repo: repo),
    );
    if (connected == true && context.mounted) {
      showMessage(context, S.storeConnected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<SupplierProvider>();
    final stores = p.connectedStores;

    return Scaffold(
      appBar: AppBar(
        title: const Text(S.myStores),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _connect(context),
              icon: const Icon(Icons.add_link),
              label: const Text(S.connectStore),
              style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
            ),
          ),
        ],
      ),
      body: p.loading
          ? const LoadingView()
          : PageList(
              onRefresh: p.refresh,
              children: [
                if (p.error != null) ...[
                  ErrorBanner(message: p.error!, onRetry: p.refresh),
                  const SizedBox(height: 12),
                ],
                if (stores.isEmpty)
                  Card(
                    child: EmptyState(
                      icon: Icons.storefront_outlined,
                      title: S.noStoresYet,
                      message: S.connectStoreFirstHint,
                      action: FilledButton.icon(
                        onPressed: () => _connect(context),
                        icon: const Icon(Icons.add_link),
                        label: const Text(S.connectStore),
                      ),
                    ),
                  )
                else
                  for (final s in stores) ...[
                    Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.brand.withValues(
                            alpha: 0.12,
                          ),
                          child: const Icon(
                            Icons.storefront_outlined,
                            color: AppColors.brand,
                          ),
                        ),
                        title: Text(
                          s.storeName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${S.linkedOn}: ${S.formatDateTime(s.linkedAt)}',
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.valid.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            S.connected,
                            style: TextStyle(
                              color: AppColors.valid,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }
}

class _ConnectDialog extends StatefulWidget {
  const _ConnectDialog({required this.provider, required this.repo});

  final SupplierProvider provider;
  final StoreRepository repo;

  @override
  State<_ConnectDialog> createState() => _ConnectDialogState();
}

class _ConnectDialogState extends State<_ConnectDialog> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (InviteCode.normalize(_controller.text).isEmpty) {
      setState(() => _error = S.requiredField);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repo.connectToStore(
        supplier: widget.provider.user,
        rawCode: _controller.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(S.connectStore),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(S.invitationCodeHint),
            const SizedBox(height: 14),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, letterSpacing: 3),
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: S.invitationCode,
                hintText: 'XXXX-XXXX',
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text(S.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text(S.connect),
        ),
      ],
    );
  }
}
