import 'package:local_auth/local_auth.dart';

/// A fresh biometric / device-credential check before a PIN is revealed or
/// copied — required even while the vault is unlocked, because a card PIN
/// is worth more than a CVV (it works at an ATM).
class PinAuth {
  PinAuth._();

  static final _auth = LocalAuthentication();

  static Future<bool> confirm() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Confirm to view PIN',
        options: const AuthenticationOptions(biometricOnly: false),
      );
    } catch (_) {
      return false;
    }
  }
}
