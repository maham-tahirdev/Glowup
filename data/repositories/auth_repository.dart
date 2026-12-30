import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/staff_invite_model.dart';
import '../models/user_model.dart';
import '../models/user_role.dart';

/// User-friendly authentication / repository error.
class AppAuthException implements Exception {
  const AppAuthException(this.message, {this.isOffline = false});

  final String message;
  final bool isOffline;

  @override
  String toString() => message;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    firebaseAuth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

/// Repository for Firebase Email/Password Auth, role-enforced signup, and password reset.
class AuthRepository {
  AuthRepository({
    required FirebaseAuth firebaseAuth,
    required FirebaseFirestore firestore,
  }) : _auth = firebaseAuth,
       _firestore = firestore;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    } on FirebaseException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  Future<void> signUpCustomer({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    await _createAccountWithRole(
      role: UserRole.customer,
      name: name,
      phone: phone,
      email: email,
      password: password,
    );
  }

  Future<void> signUpOwner({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    await _createAccountWithRole(
      role: UserRole.owner,
      name: name,
      phone: phone,
      email: email,
      password: password,
    );
  }

  /// Staff accounts require a valid pending invite matching their email
  /// (either looked up by email automatically or by the entered 6-char code).
  /// Never deletes or signs out the account if linking fails so the user can retry.
  Future<void> signUpStaff({
    required String name,
    required String phone,
    required String email,
    required String password,
    String inviteCode = '',
  }) async {
    final normalizedCode = inviteCode.trim().toUpperCase();
    final normalizedEmail = email.trim().toLowerCase();

    User? authUser = _auth.currentUser;
    if (authUser == null ||
        (authUser.email?.trim().toLowerCase() != normalizedEmail)) {
      try {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        authUser = cred.user;
        debugPrint('[staffSignup] createUser succeeded: uid=${authUser?.uid}');
      } on FirebaseAuthException catch (e) {
        debugPrint('[staffSignup] createUser failed [${e.code}]: ${e.message}');
        throw _mapAuthException(e);
      } on FirebaseException catch (e) {
        debugPrint('[staffSignup] createUser failed [${e.code}]: ${e.message}');
        throw _mapFirebaseException(e);
      }
    }

    if (authUser == null) {
      throw const AppAuthException('Could not create user account.');
    }
    final uid = authUser.uid;

    DocumentSnapshot<Map<String, dynamic>>? inviteSnap;
    final lookupPath = normalizedCode.isNotEmpty
        ? 'staffInvites/$normalizedCode'
        : 'staffInvites?email=$normalizedEmail';
    try {
      if (normalizedCode.isNotEmpty) {
        inviteSnap = await _firestore
            .collection('staffInvites')
            .doc(normalizedCode)
            .get();
      } else {
        final query = await _firestore
            .collection('staffInvites')
            .where('email', isEqualTo: normalizedEmail)
            .get();
        for (final doc in query.docs) {
          final st = (doc.data()['status'] as String?) ?? 'pending';
          final used = (doc.data()['used'] as bool?) ?? false;
          if (st == 'pending' && !used) {
            inviteSnap = doc;
            break;
          }
        }
      }
    } on FirebaseException catch (e) {
      debugPrint(
        '[staffSignup] invite lookup failed [${e.code}] at $lookupPath: ${e.message}',
      );
      throw _mapFirebaseException(e);
    }

    final inviteData = inviteSnap?.data();
    if (inviteSnap == null || !inviteSnap.exists || inviteData == null) {
      debugPrint('[staffSignup] no pending invite at $lookupPath');
      throw const AppAuthException(
        'No pending staff invitation found for this email or code. '
        'Enter your 6-character invite code and tap Create Account again.',
      );
    }

    final invite = StaffInviteModel.fromMap(inviteSnap.id, inviteData);
    if (!invite.isPending) {
      debugPrint('[staffSignup] invite ${invite.code} already accepted');
      throw const AppAuthException(
        'This staff invite has already been accepted. Try another invite code.',
      );
    }

    if (invite.email.trim().toLowerCase() != normalizedEmail) {
      debugPrint(
        '[staffSignup] invite ${invite.code} email mismatch '
        '(invite=${invite.email}, user=$normalizedEmail)',
      );
      throw const AppAuthException(
        'This invite code is issued for a different email address.',
      );
    }

    final userModel = UserModel(
      uid: uid,
      role: UserRole.staff,
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      bizId: invite.bizId,
      inviteCode: invite.code,
    );

    final prelinkedStaffId = invite.staffId;
    final staffDocId = (prelinkedStaffId != null && prelinkedStaffId.isNotEmpty)
        ? prelinkedStaffId
        : uid;

    final userPath = 'users/$uid';
    final invitePath = 'staffInvites/${invite.code}';
    final staffPath = 'businesses/${invite.bizId}/staff/$staffDocId';

    try {
      final batch = _firestore.batch();
      batch.set(_firestore.doc(userPath), {
        ...userModel.toCreateMap(),
        'businessId': invite.bizId,
      });
      batch.update(_firestore.doc(invitePath), {
        'status': 'accepted',
        'used': true,
        'usedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.set(
        _firestore.doc(staffPath),
        {
          'userId': uid,
          'name': name.trim(),
          'email': normalizedEmail,
          'phone': phone.trim(),
          'status': 'active',
          'updatedAt': FieldValue.serverTimestamp(),
          if (staffDocId == uid) 'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      await batch.commit();
      await authUser.updateDisplayName(name.trim());
      debugPrint(
        '[staffSignup] linked uid=$uid -> $userPath, $invitePath, $staffPath',
      );
    } on FirebaseException catch (e) {
      debugPrint(
        '[staffSignup] linking batch failed [${e.code}]: ${e.message} '
        '(paths: $userPath, $invitePath, $staffPath)',
      );
      throw _mapFirebaseException(e);
    }
  }

  Future<void> _createAccountWithRole({
    required UserRole role,
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    assert(role == UserRole.customer || role == UserRole.owner);
    UserCredential? cred;
    try {
      cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final uid = cred.user!.uid;
      final userModel = UserModel(
        uid: uid,
        role: role,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
      );
      await _firestore
          .collection('users')
          .doc(uid)
          .set(userModel.toCreateMap());
      await cred.user?.updateDisplayName(name.trim());
      if (role == UserRole.customer) {
        try {
          await cred.user?.sendEmailVerification();
        } catch (e) {
          debugPrint('sendEmailVerification skipped: $e');
        }
      }
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    } on FirebaseException catch (e) {
      await _rollbackAuthUser(cred?.user);
      throw _mapFirebaseException(e);
    }
  }

  Future<void> _rollbackAuthUser(User? user) async {
    try {
      await user?.delete();
    } catch (_) {
      await _auth.signOut();
    }
  }

  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AppAuthException('Please sign in first.');
    }
    try {
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  /// Reloads the Firebase Auth user and refreshes the ID token so Firestore rules
  /// immediately see `request.auth.token.email_verified == true`.
  Future<bool> reloadAndRefreshToken() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
      final refreshed = _auth.currentUser;
      if (refreshed == null) return false;
      await refreshed.getIdToken(true);
      return refreshed.emailVerified;
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    }
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapAuthException(e);
    } on FirebaseException catch (e) {
      throw _mapFirebaseException(e);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  AppAuthException _mapAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return const AppAuthException('Please enter a valid email address.');
      case 'user-disabled':
        return const AppAuthException(
          'This account has been disabled. Contact support.',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return const AppAuthException('Incorrect email or password.');
      case 'email-already-in-use':
        return const AppAuthException(
          'An account already exists with this email.',
        );
      case 'weak-password':
        return const AppAuthException(
          'Password is too weak. Use at least 6 characters.',
        );
      case 'too-many-requests':
        return const AppAuthException(
          'Too many attempts. Please wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AppAuthException(
          'No internet connection. Please check your network and try again.',
          isOffline: true,
        );
      default:
        return AppAuthException(
          e.message ?? 'Authentication failed. Please try again.',
        );
    }
  }

  AppAuthException _mapFirebaseException(FirebaseException e) {
    if (e.code == 'unavailable') {
      return const AppAuthException(
        'You appear to be offline. Please check your internet connection.',
        isOffline: true,
      );
    }
    if (e.code == 'permission-denied') {
      return const AppAuthException(
        'Permission denied. Please verify your role or invite details.',
      );
    }
    return AppAuthException(
      e.message ?? 'Could not complete request. Please try again.',
    );
  }
}
