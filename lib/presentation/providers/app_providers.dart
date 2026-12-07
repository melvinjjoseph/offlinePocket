import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/banks/bank_registry.dart';
import '../../core/config/app_config.dart';
import '../screens/auth/auth_gate.dart';
import '../screens/home/main_shell.dart';
import '../screens/onboarding/onboarding_screen.dart';
import 'auth_provider.dart';

final appConfigProvider = FutureProvider<AppConfig>((ref) async {
  try {
    final raw = await rootBundle.loadString('assets/config.json');
    return AppConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  } catch (_) {
    return AppConfig.fallback;
  }
});

/// Bundled bank names, logos and card-number prefixes (offline).
final bankRegistryProvider = FutureProvider<BankRegistry>(
    (ref) => BankRegistry.load(rootBundle));

final onboardingSeenProvider = StateProvider<bool>((_) => false);

final pendingBackupProvider = StateProvider<List<int>?>((_) => null);

class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(Ref ref) {
    ref.listen(authStateProvider, (_, _) => notifyListeners());
    ref.listen(onboardingSeenProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);
  return GoRouter(
    initialLocation: '/auth',
    refreshListenable: notifier,
    redirect: (context, state) {
      final authed = ref.read(authStateProvider);
      final onboardingSeen = ref.read(onboardingSeenProvider);
      final loc = state.matchedLocation;

      if (!authed) return loc == '/auth' ? null : '/auth';
      if (loc == '/auth') return onboardingSeen ? '/home' : '/onboarding';
      if (loc == '/onboarding' && onboardingSeen) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (context, _) => const AuthGate()),
      GoRoute(path: '/onboarding', builder: (context, _) => const OnboardingScreen()),
      GoRoute(path: '/home', builder: (context, _) => const MainShell()),
    ],
  );
});
