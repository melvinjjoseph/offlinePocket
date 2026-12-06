import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_pocket/core/config/app_config.dart';
import 'package:offline_pocket/presentation/providers/app_providers.dart';
import 'package:offline_pocket/presentation/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProviderContainer makeContainer() => ProviderContainer(overrides: [
      appConfigProvider.overrideWith((ref) async => AppConfig.fallback),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('storePins defaults to false', () async {
    SharedPreferences.setMockInitialValues({});
    final c = makeContainer();
    c.listen(settingsProvider, (_, _) {});
    await Future<void>.delayed(Duration.zero);
    expect(c.read(settingsProvider).storePins, isFalse);
  });

  test('storePins persists across containers', () async {
    SharedPreferences.setMockInitialValues({});
    final c1 = makeContainer();
    c1.read(settingsProvider);
    await c1.read(settingsProvider.notifier).setStorePins(true);

    final c2 = makeContainer();
    c2.listen(settingsProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(c2.read(settingsProvider).storePins, isTrue);
  });
}
