import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'core/constants.dart';
import 'core/theme.dart';
import 'l10n/strings.dart';
import 'models/models.dart';
import 'providers/auth_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/product_repository.dart';
import 'repositories/store_repository.dart';
import 'screens/auth/auth_frame.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/home/household_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/store/store_home.dart';
import 'screens/supplier/supplier_home.dart';
import 'services/expiry_service.dart';
import 'services/image_upload_service.dart';
import 'services/notification_service.dart';
import 'widgets/app_shell.dart';

class ExpiryGuardApp extends StatelessWidget {
  const ExpiryGuardApp({super.key, this.storageEmulatorHost});

  final String? storageEmulatorHost;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>(create: (_) => AuthRepository()),
        Provider<StoreRepository>(create: (_) => StoreRepository()),
        Provider<ProductRepository>(create: (_) => ProductRepository()),
        Provider<ExpiryService>(create: (_) => ExpiryService()),
        Provider<NotificationService>(create: (_) => NotificationService()),
        Provider<ImageUploadService>(
          create: (_) => ImageUploadService(emulatorHost: storageEmulatorHost),
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (ctx) => AuthProvider(ctx.read<AuthRepository>()),
        ),
      ],
      child: MaterialApp(
        title: S.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        builder: (context, child) => DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.backdrop),
          child: child!,
        ),
        // Arabic only for now => RTL everywhere. To add English later,
        // add Locale('en') here and a second strings implementation.
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AuthGate(),
      ),
    );
  }
}

/// Decides what to show from the auth state and the user's role.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    switch (auth.status) {
      case AuthStatus.loading:
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      case AuthStatus.signedOut:
        return const _AuthFlow();
      case AuthStatus.profileMissing:
        return _ProfileMissing(message: auth.profileError);
      case AuthStatus.signedIn:
        final AppUser user = auth.user!;
        switch (user.role) {
          case Roles.supplier:
            return SupplierHome(user: user);
          case Roles.store:
            return StoreHome(
              user: user,
              householdPage: HouseholdScreen(user: user),
            );
          case Roles.household:
            return AppShell(
              key: ValueKey(user.uid),
              workspace: S.household,
              destinations: [
                ShellDestination(
                  label: S.household,
                  icon: Icons.home_outlined,
                  selectedIcon: Icons.home_rounded,
                  page: HouseholdScreen(user: user),
                ),
                ShellDestination(
                  label: S.profile,
                  icon: Icons.person_outline,
                  selectedIcon: Icons.person,
                  page: ProfileScreen(user: user),
                ),
              ],
            );
          default:
            return const _ProfileMissing();
        }
    }
  }
}

/// Switches between login and register without pushing routes, so the
/// gate can replace everything cleanly after sign-in.
class _AuthFlow extends StatefulWidget {
  const _AuthFlow();

  @override
  State<_AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<_AuthFlow> {
  bool _showLogin = true;

  @override
  Widget build(BuildContext context) {
    return _showLogin
        ? LoginScreen(onRegister: () => setState(() => _showLogin = false))
        : RegisterScreen(onLogin: () => setState(() => _showLogin = true));
  }
}

class _ProfileMissing extends StatelessWidget {
  const _ProfileMissing({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.person_off_outlined, size: 44),
          const SizedBox(height: 12),
          const Text(
            S.profileMissingTitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(message ?? S.profileMissingBody, textAlign: TextAlign.center),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: () => context.read<AuthProvider>().signOut(),
            child: const Text(S.logout),
          ),
        ],
      ),
    );
  }
}
