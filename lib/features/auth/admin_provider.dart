import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import 'auth_service.dart';

/// True only when a user is signed in and their UID matches [AppConstants.adminUid].
final isAdminProvider = Provider<bool>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.maybeWhen(
    data: (user) => user != null && user.uid == AppConstants.adminUid,
    orElse: () => false,
  );
});

