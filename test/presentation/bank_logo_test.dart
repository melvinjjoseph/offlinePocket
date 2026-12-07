import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/banks/bank_registry.dart';
import 'package:offline_pocket/presentation/providers/app_providers.dart';
import 'package:offline_pocket/presentation/widgets/bank_logo.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final registry = BankRegistry(const [Bank(code: 'hdfc', name: 'HDFC Bank')], const {});

  Widget host(Widget child) => ProviderScope(
        overrides: [bankRegistryProvider.overrideWith((ref) async => registry)],
        child: MaterialApp(home: Scaffold(body: Center(child: child))),
      );

  testWidgets('unknown code renders nothing', (tester) async {
    await tester.pumpWidget(host(const BankLogo(bankCode: 'zzzz')));
    await tester.pump();
    expect(find.byType(SvgPicture), findsNothing);
  });

  testWidgets('null code renders nothing', (tester) async {
    await tester.pumpWidget(host(const BankLogo(bankCode: null)));
    await tester.pump();
    expect(find.byType(SvgPicture), findsNothing);
  });

  testWidgets('unknown code shows the fallback', (tester) async {
    await tester.pumpWidget(host(const BankLogo(bankCode: 'zzzz', fallback: Text('fb'))));
    await tester.pump();
    expect(find.text('fb'), findsOneWidget);
  });

  testWidgets('known code ignores the fallback', (tester) async {
    await tester.pumpWidget(host(const BankLogo(bankCode: 'hdfc', fallback: Text('fb'))));
    await tester.pump();
    expect(find.text('fb'), findsNothing);
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  testWidgets('known code renders an SVG', (tester) async {
    await tester.pumpWidget(host(const BankLogo(bankCode: 'hdfc')));
    await tester.pump();
    expect(find.byType(SvgPicture), findsOneWidget);
  });

  test('every bundled SVG parses with flutter_svg', () async {
    final real = await BankRegistry.load(rootBundle);
    final failures = <String>[];
    for (final b in real.all) {
      for (final path in [b.symbolAsset, b.logoAsset]) {
        try {
          final info = await vg.loadPicture(SvgAssetLoader(path), null);
          info.picture.dispose();
        } catch (e) {
          failures.add('$path: $e');
        }
      }
    }
    expect(failures, isEmpty);
  });
}
