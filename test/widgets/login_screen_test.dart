import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/core/providers.dart';
import 'package:nexora/core/theme/app_theme.dart';
import 'package:nexora/features/auth/data/auth_repository.dart';
import 'package:nexora/features/auth/presentation/login_screen.dart';

import '../helpers.dart';

void main() {
  testWidgets('sign-in validates before calling the server', (tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(testApi()),
        secureStoreProvider.overrideWithValue(MemoryStore()),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsWidgets);
    expect(find.text('Keep me signed in'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);
  });

  test('password rules mirror the backend policy', () {
    expect(PasswordRules.strong('Nexora@2026'), isTrue);
    expect(PasswordRules.strong('nexora2026'), isFalse);
    expect(PasswordRules.strong('NEXORA@2026'), isFalse);
    expect(PasswordRules.strong('Nx@1'), isFalse);
  });
}
