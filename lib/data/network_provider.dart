import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Checks if internet is available by attempting a lightweight DNS lookup.
Future<bool> checkInternetConnection() async {
  try {
    final result = await InternetAddress.lookup('google.com')
        .timeout(const Duration(seconds: 3));
    if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
      return true;
    }
  } catch (_) {
    return false;
  }
  return false;
}

/// Stream of internet connectivity state (true = connected, false = offline).
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  // Yield initial connection check
  yield await checkInternetConnection();

  // Re-check connection every 5 seconds
  await for (final _ in Stream.periodic(const Duration(seconds: 5))) {
    yield await checkInternetConnection();
  }
});

/// Helper to check if currently online synchronously.
bool isDeviceOnline(WidgetRef ref) {
  final onlineAsync = ref.read(isOnlineProvider);
  return onlineAsync.valueOrNull ?? true;
}
