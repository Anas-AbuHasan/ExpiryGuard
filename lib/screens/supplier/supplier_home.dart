import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../models/models.dart';
import '../../providers/supplier_provider.dart';
import '../../repositories/product_repository.dart';
import '../../repositories/store_repository.dart';
import '../../services/expiry_service.dart';
import '../../widgets/app_shell.dart';
import '../profile_screen.dart';
import 'my_products_screen.dart';
import 'my_stores_screen.dart';
import 'supplier_dashboard_screen.dart';

/// Supplier area: owns the live data provider and the navigation.
class SupplierHome extends StatelessWidget {
  const SupplierHome({super.key, required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      // Re-created if a different user signs in.
      key: ValueKey('${user.uid}:${user.fullName}:${user.supplierName}'),
      create: (ctx) => SupplierProvider(
        user: user,
        products: ctx.read<ProductRepository>(),
        stores: ctx.read<StoreRepository>(),
        expiry: ctx.read<ExpiryService>(),
      ),
      child: AppShell(
        workspace: S.supplier,
        destinations: [
          const ShellDestination(
            label: S.dashboard,
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            page: SupplierDashboardScreen(),
          ),
          const ShellDestination(
            label: S.myProducts,
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2,
            page: MyProductsScreen(),
          ),
          const ShellDestination(
            label: S.myStores,
            icon: Icons.storefront_outlined,
            selectedIcon: Icons.storefront,
            page: MyStoresScreen(),
          ),
          ShellDestination(
            label: S.profile,
            icon: Icons.person_outline,
            selectedIcon: Icons.person,
            page: ProfileScreen(user: user),
          ),
        ],
      ),
    );
  }
}
