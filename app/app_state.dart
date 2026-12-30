import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/business_model.dart';
import '../data/models/staff_model.dart';
import '../data/models/user_model.dart';
import '../data/models/user_role.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/business_repository.dart';
import '../data/repositories/staff_repository.dart';
import '../data/repositories/user_repository.dart';

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.light);

  void toggle() {
    state = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
  }
}

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

/// Live Firebase Auth user stream.
final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

/// Live Firestore `users/{uid}` profile stream for the signed-in user.
final currentUserProfileProvider = StreamProvider<UserModel?>((ref) {
  final authUser = ref.watch(authStateProvider).valueOrNull;
  if (authUser == null) return Stream.value(null);
  return ref.watch(userRepositoryProvider).watchUser(authUser.uid);
});

/// Live Firestore `businesses/{bizId}` stream when the signed-in user is an owner.
final ownerBusinessProvider = StreamProvider<BusinessModel?>((ref) {
  final profile = ref.watch(currentUserProfileProvider).valueOrNull;
  if (profile == null || profile.role != UserRole.owner) {
    return Stream.value(null);
  }
  return ref.watch(businessRepositoryProvider).watchOwnerBusiness(profile.uid);
});

/// Business details for the signed-in staff member (`users/{uid}.bizId`).
final staffBusinessProvider = FutureProvider<BusinessModel?>((ref) async {
  final profile = ref.watch(currentUserProfileProvider).valueOrNull;
  final bizId = profile?.bizId;
  if (profile == null ||
      profile.role != UserRole.staff ||
      bizId == null ||
      bizId.isEmpty) {
    return null;
  }
  return ref.read(businessRepositoryProvider).getBusinessById(bizId);
});

/// Staff profile document matching the signed-in staff user.
final currentStaffMemberProvider = Provider<StaffModel?>((ref) {
  final profile = ref.watch(currentUserProfileProvider).valueOrNull;
  final bizId = profile?.bizId;
  if (profile == null ||
      profile.role != UserRole.staff ||
      bizId == null ||
      bizId.isEmpty) {
    return null;
  }
  final list = ref.watch(ownerStaffListProvider(bizId)).valueOrNull ?? const [];
  return list.cast<StaffModel?>().firstWhere(
    (s) => s?.userId == profile.uid || s?.id == profile.uid,
    orElse: () => null,
  );
});
