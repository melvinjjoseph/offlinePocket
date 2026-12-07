import 'dart:convert';
import 'package:flutter/services.dart';

/// An issuing bank with bundled logo assets (see assets/banks/SOURCE.md).
class Bank {
  final String code;
  final String name;

  const Bank({required this.code, required this.name});

  /// Square mark — for list tiles and small badges.
  String get symbolAsset => 'assets/banks/$code/symbol.svg';

  /// Full wordmark — for wide surfaces such as the hero card.
  String get logoAsset => 'assets/banks/$code/logo.svg';
}

/// Offline bank lookup: names/logos from `banks.json`, card-number prefix →
/// bank from `bins.json`. Detection is best-effort; the bank picker is the
/// fallback when it returns null.
class BankRegistry {
  BankRegistry(List<Bank> banks, this.prefixes)
      : all = List.unmodifiable([...banks]..sort((a, b) => a.name.compareTo(b.name))),
        _byCode = {for (final b in banks) b.code: b},
        _prefixLengths = (prefixes.keys.map((k) => k.length).toSet().toList()
              ..sort((a, b) => b.compareTo(a)));

  final List<Bank> all;
  final Map<String, String> prefixes;
  final Map<String, Bank> _byCode;
  final List<int> _prefixLengths; // longest first

  static Future<BankRegistry> load(AssetBundle bundle) async {
    final names = jsonDecode(await bundle.loadString('assets/banks/banks.json'))
        as Map<String, dynamic>;
    final bins = jsonDecode(await bundle.loadString('assets/banks/bins.json'))
        as Map<String, dynamic>;
    return BankRegistry(
      [for (final e in names.entries) Bank(code: e.key, name: e.value as String)],
      bins.map((k, v) => MapEntry(k, v as String)),
    );
  }

  Bank? byCode(String? code) => code == null ? null : _byCode[code];

  /// Longest-prefix match on the card number's digits. Needs at least 6
  /// digits so a half-typed number never guesses.
  Bank? detect(String cardNumber) {
    final digits = cardNumber.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) return null;
    for (final len in _prefixLengths) {
      if (digits.length < len) continue;
      final code = prefixes[digits.substring(0, len)];
      if (code != null) return _byCode[code];
    }
    return null;
  }
}
