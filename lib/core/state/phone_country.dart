import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/models.dart';

const phoneCountryChannel = MethodChannel('astrodaily/phone_country');

/// The country the phone is in now, as two capital letters: the network's, else (no signal) the SIM's. Needs no
/// permission. Null when neither is known (no signal and no SIM, or not Android). Never guessed from the language or region setting.
final phoneCountryProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb || !Platform.isAndroid) return null;
  return readPhoneCountry();
});

Future<String?> readPhoneCountry([MethodChannel channel = phoneCountryChannel]) async {
  try {
    final codes = await channel.invokeListMethod<String?>('get').timeout(const Duration(seconds: 2)); // network, SIM
    for (final code in codes ?? const <String?>[]) {
      if (code != null && RegExp(r'^[A-Za-z]{2}$').hasMatch(code)) return code.toUpperCase();
    }
    return null;
  } catch (_) {
    return null; // unknown: the app behaves as in India
  }
}

/// The phone is known to be outside India.
final abroadProvider = Provider<bool>((ref) {
  final country = ref.watch(phoneCountryProvider).value;
  return country != null && country != homeCountry;
});

/// Whose places a search shows first. India's while the phone's country is not known.
final searchCountryProvider = Provider<String>((ref) => ref.watch(phoneCountryProvider).value ?? homeCountry);
