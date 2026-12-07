import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/banks/bank_registry.dart';
import 'package:offline_pocket/presentation/providers/app_providers.dart';
import 'package:offline_pocket/presentation/widgets/bank_picker.dart';

void main() {
  final registry = BankRegistry(const [
    Bank(code: 'hdfc', name: 'HDFC Bank'),
    Bank(code: 'icic', name: 'ICICI Bank'),
    Bank(code: 'sbin', name: 'State Bank of India'),
  ], const {});

  Future<String?> open(WidgetTester tester, Future<void> Function() act) async {
    String? result = 'unset';
    await tester.pumpWidget(ProviderScope(
      overrides: [bankRegistryProvider.overrideWith((ref) async => registry)],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showBankPicker(context, registry),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await act();
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('lists every bank', (tester) async {
    await open(tester, () async {
      expect(find.text('HDFC Bank'), findsOneWidget);
      expect(find.text('ICICI Bank'), findsOneWidget);
      expect(find.text('State Bank of India'), findsOneWidget);
    });
  });

  testWidgets('search filters and tap returns the code', (tester) async {
    final r = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'hdf');
      await tester.pumpAndSettle();
      expect(find.text('ICICI Bank'), findsNothing);
      await tester.tap(find.text('HDFC Bank'));
    });
    expect(r, 'hdfc');
  });

  testWidgets('search also matches the code', (tester) async {
    final r = await open(tester, () async {
      await tester.enterText(find.byType(TextField), 'sbi');
      await tester.pumpAndSettle();
      await tester.tap(find.text('State Bank of India'));
    });
    expect(r, 'sbin');
  });

  testWidgets('Other / none returns empty string', (tester) async {
    final r = await open(tester, () async {
      await tester.tap(find.text('Other / none'));
    });
    expect(r, '');
  });
}
