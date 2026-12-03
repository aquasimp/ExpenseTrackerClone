import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:local_auth/local_auth.dart';

abstract final class SecurityService {
  static const _salt = 'gist_money_pin_v1_salt';
  static final LocalAuthentication _auth = LocalAuthentication();

  static String hashPin(String pin) {
    final bytes = utf8.encode('$_salt:${pin.trim()}');
    return sha256.convert(bytes).toString();
  }

  static bool verifyPin(String pin, String storedHash) {
    return hashPin(pin) == storedHash;
  }

  static Future<bool> canUseBiometrics() async {
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      final available = await _auth.getAvailableBiometrics();
      return supported && canCheck && available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> authenticateBiometric() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock Gist Money to access your financial data',
        biometricOnly: false,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}
