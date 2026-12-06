import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../providers/app_providers.dart';

/// A card's bank logo. Renders nothing when the bank is unset or unknown
/// (e.g. a backup from a newer build), so callers keep their existing look.
class BankLogo extends ConsumerWidget {
  const BankLogo({
    super.key,
    required this.bankCode,
    this.size = 28,
    this.full = false,
  });

  final String? bankCode;

  /// Height of the logo; width for the square symbol.
  final double size;

  /// Full wordmark instead of the square symbol.
  final bool full;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (bankCode == null) return const SizedBox.shrink();
    final bank = ref.watch(bankRegistryProvider).valueOrNull?.byCode(bankCode);
    if (bank == null) return const SizedBox.shrink();
    return Semantics(
      label: bank.name,
      child: SvgPicture.asset(
        full ? bank.logoAsset : bank.symbolAsset,
        height: size,
        width: full ? null : size,
        fit: BoxFit.contain,
      ),
    );
  }
}
