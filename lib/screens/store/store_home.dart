import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/store_provider.dart';
import '../../repositories/product_repository.dart';
import '../../repositories/store_repository.dart';
import '../../services/expiry_service.dart';
import '../../widgets/app_shell.dart';
import '../profile_screen.dart';
import 'all_products_screen.dart';
import 'cashier_screen.dart';
import 'connected_suppliers_screen.dart';
import 'expiry_alerts_screen.dart';
import 'product_details_screen.dart';
import 'store_dashboard_screen.dart';

/// Store-owner area: owns the live data provider and the navigation.
class StoreHome extends StatefulWidget {
  const StoreHome({super.key, required this.user});

  final AppUser user;

  @override
  State<StoreHome> createState() => _StoreHomeState();
}

class _StoreHomeState extends State<StoreHome> {
  final _workspaceKey = GlobalKey<ScaffoldMessengerState>();

  void _showNewBatch(ProductBatch batch) {
    if (!mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final workspaceContext = _workspaceKey.currentContext;
    final messenger = _workspaceKey.currentState;
    if (workspaceContext == null || messenger == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          S.newProductNotification(batch.productName, batch.supplierName),
        ),
        action: SnackBarAction(
          label: S.viewProductNotification,
          onPressed: () {
            if (workspaceContext.mounted) {
              openProductDetails(workspaceContext, batch.batchId);
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    return ChangeNotifierProvider(
      key: ValueKey(user.uid),
      create: (ctx) => StoreProvider(
        // storeId == owner uid (one store per owner).
        storeId: user.uid,
        products: ctx.read<ProductRepository>(),
        stores: ctx.read<StoreRepository>(),
        expiry: ctx.read<ExpiryService>(),
        onNewBatch: _showNewBatch,
      ),
      child: ScaffoldMessenger(
        key: _workspaceKey,
        child: AppShell(
          workspace: S.storeOwner,
          destinations: [
            const ShellDestination(
              label: S.dashboard,
              icon: Icons.dashboard_outlined,
              selectedIcon: Icons.dashboard,
              page: StoreDashboardScreen(),
            ),
            const ShellDestination(
              label: S.allProducts,
              mobileLabel: 'المنتجات',
              icon: Icons.inventory_2_outlined,
              selectedIcon: Icons.inventory_2,
              page: AllProductsScreen(),
            ),
            const ShellDestination(
              label: S.cashier,
              icon: Icons.point_of_sale_outlined,
              selectedIcon: Icons.point_of_sale,
              page: CashierScreen(),
            ),
            ShellDestination(
              label: S.expiryAlerts,
              mobileLabel: 'التنبيهات',
              icon: Icons.notifications_none,
              selectedIcon: Icons.notifications_active,
              page: const ExpiryAlertsScreen(),
            ),
            const ShellDestination(
              label: S.suppliers,
              icon: Icons.local_shipping_outlined,
              selectedIcon: Icons.local_shipping,
              page: ConnectedSuppliersScreen(),
            ),
            ShellDestination(
              label: S.profile,
              mobileLabel: 'الحساب',
              icon: Icons.person_outline,
              selectedIcon: Icons.person,
              page: Builder(
                builder: (context) => ProfileScreen(
                  user: user,
                  storeName: context.watch<StoreProvider>().store?.storeName,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
