import 'package:expiry_guard/core/constants.dart';
import 'package:expiry_guard/l10n/strings.dart';
import 'package:expiry_guard/providers/auth_provider.dart';
import 'package:expiry_guard/repositories/auth_repository.dart';
import 'package:expiry_guard/screens/auth/register_screen.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _RegistrationRepository implements AuthRepository {
  String? registeredRole;
  String? registeredStore;

  @override
  Stream<User?> authStateChanges() => const Stream.empty();

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String role,
    String? storeName,
  }) async {
    registeredRole = role;
    registeredStore = storeName;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('unified registration submits the household role', (
    tester,
  ) async {
    final repository = _RegistrationRepository();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(repository),
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: RegisterScreen(onLogin: () {}),
          ),
        ),
      ),
    );

    expect(find.widgetWithText(ChoiceChip, S.supplier), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, S.storeOwner));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, S.storeName), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, S.household));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextFormField, S.storeName), findsNothing);

    final values = [
      'عضو العائلة',
      'family@example.com',
      'password',
      'password',
    ];
    for (final (index, value) in values.indexed) {
      final field = find.byType(TextFormField).at(index);
      await tester.ensureVisible(field);
      await tester.enterText(field, value);
    }
    final submit = find.widgetWithText(FilledButton, S.register);
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repository.registeredRole, Roles.household);
    expect(repository.registeredStore, isNull);
  });
}
