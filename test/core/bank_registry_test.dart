import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/banks/bank_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final small = BankRegistry(
    const [Bank(code: 'x', name: 'Bank X'), Bank(code: 'y', name: 'Bank Y'), Bank(code: 'amex', name: 'American Express')],
    const {'4': 'x', '411111': 'y', '34': 'amex', '37': 'amex'},
  );

  test('detects amex from 34/37', () {
    expect(small.detect('3782 822463 10005')?.code, 'amex');
    expect(small.detect('3400-000000-00009')?.code, 'amex');
  });

  test('longest prefix wins', () {
    expect(small.detect('4111 1111 1111 1111')?.code, 'y');
    expect(small.detect('4222 2222 2222 2222')?.code, 'x');
  });

  test('short or junk input returns null', () {
    expect(small.detect(''), isNull);
    expect(small.detect('41'), isNull);
    expect(small.detect('abcd'), isNull);
    expect(small.detect('41111'), isNull);
  });

  test('byCode handles null and unknown', () {
    expect(small.byCode(null), isNull);
    expect(small.byCode('zzzz'), isNull);
    expect(small.byCode('y')?.name, 'Bank Y');
  });

  test('all is sorted by name', () {
    expect(small.all.map((b) => b.name), ['American Express', 'Bank X', 'Bank Y']);
  });

  group('bundled assets', () {
    late BankRegistry real;
    setUpAll(() async => real = await BankRegistry.load(rootBundle));

    test('includes Amex and the major Indian banks', () {
      for (final c in ['amex', 'sbin', 'hdfc', 'icic', 'utib', 'kkbk', 'indb', 'yesb', 'idfb', 'ratn', 'fdrl', 'aubl', 'barb', 'punb', 'cnrb', 'ubin', 'bkid', 'ibkl', 'hsbc', 'citi', 'scbl', 'dbss']) {
        expect(real.byCode(c), isNotNull, reason: c);
      }
    });

    test('covers post-2020 cards: HDFC, SBI and IDFC First have broad coverage', () {
      int count(String code) => real.prefixes.values.where((c) => c == code).length;
      expect(count('hdfc'), greaterThan(400));
      expect(count('sbin'), greaterThan(400));
      expect(count('idfb'), greaterThan(30));
    });

    test('includes RuPay ranges (prefixes starting 6 or 8)', () {
      // RuPay cards start with 60, 65, 81, 82 or 508.
      expect(real.prefixes.keys.where((k) => k.startsWith('6') || k.startsWith('8')).length, greaterThan(1000));
    });

    test('Citibank India cards map to Axis Bank (consumer business moved in 2023)', () {
      expect(real.prefixes.values.where((c) => c == 'citi'), isEmpty);
    });

    test('South Indian Bank is not swallowed by the Indian Bank rule', () {
      expect(real.prefixes.values.where((c) => c == 'sibl'), isNotEmpty);
    });

    test('every prefix points at a known bank', () {
      for (final code in real.prefixes.values) {
        expect(real.byCode(code), isNotNull, reason: code);
      }
    });

    test('every bank has both SVGs on disk', () {
      for (final b in real.all) {
        expect(File(b.symbolAsset).existsSync(), isTrue, reason: b.symbolAsset);
        expect(File(b.logoAsset).existsSync(), isTrue, reason: b.logoAsset);
      }
    });
  });
}
