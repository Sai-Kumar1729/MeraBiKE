import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'backup.dart';
import 'cloud_account.dart';

/// [CloudAccount] on Firebase: phone sign-in (Firebase Auth) and one
/// Firestore document per rider, `users/{uid}`, holding their backup. The
/// security rules in firebase/firestore.rules let riders reach only their own
/// document.
class FirebaseCloudAccount implements CloudAccount {
  FirebaseCloudAccount()
    : _auth = FirebaseAuth.instance,
      _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  @override
  bool get isAvailable => true;

  // An anonymous id (from sharing, see FirebaseCommunity) has no number.
  @override
  String? get phoneNumber => _auth.currentUser?.phoneNumber;

  // userChanges, not authStateChanges: linking a phone number to the
  // anonymous id (see [_signIn]) keeps the same user, so only userChanges
  // reports it. An anonymous id has no number: still "signed out".
  @override
  Stream<String?> get phoneNumberChanges =>
      _auth.userChanges().map((user) => user?.phoneNumber).distinct();

  /// Signs in with the phone credential. A rider who shared their mileage
  /// before signing in has an anonymous id that owns their shared record:
  /// the number is linked to that id, so the record stays theirs. If the
  /// number already has an account, that account is used.
  Future<void> _signIn(PhoneAuthCredential credential) async {
    final user = _auth.currentUser;
    if (user != null && user.isAnonymous) {
      try {
        await user.linkWithCredential(credential);
        return;
      } on FirebaseAuthException catch (e) {
        if (e.code != 'credential-already-in-use') rethrow;
        await _auth.signInWithCredential(e.credential ?? credential);
        return;
      }
    }
    await _auth.signInWithCredential(credential);
  }

  @override
  Future<SendCodeResult> sendCode(String phoneNumber, {int? resendToken}) {
    final result = Completer<SendCodeResult>();
    void fail(Object error) {
      if (!result.isCompleted) result.completeError(error);
    }

    _auth
        .verifyPhoneNumber(
          phoneNumber: phoneNumber,
          forceResendingToken: resendToken,
          timeout: const Duration(seconds: 60),
          verificationCompleted: (credential) async {
            // Android read the SMS (or verified instantly): sign in now.
            try {
              await _signIn(credential);
              if (!result.isCompleted) result.complete(const AutoVerified());
            } on FirebaseAuthException catch (e) {
              fail(_friendly(e));
            }
          },
          verificationFailed: (e) => fail(_friendly(e)),
          codeSent: (verificationId, token) {
            if (!result.isCompleted) {
              result.complete(CodeSent(verificationId, token));
            }
          },
          codeAutoRetrievalTimeout: (_) {},
        )
        .catchError((Object e) {
          fail(e is FirebaseAuthException ? _friendly(e) : _offline);
        });
    return result.future;
  }

  @override
  Future<void> confirmCode(String verificationId, String code) async {
    try {
      await _signIn(
        PhoneAuthProvider.credential(
          verificationId: verificationId,
          smsCode: code,
        ),
      );
    } on FirebaseAuthException catch (e) {
      throw _friendly(e);
    }
  }

  @override
  Future<void> signOut() => _auth.signOut();

  DocumentReference<Map<String, dynamic>> get _doc {
    final user = _auth.currentUser;
    if (user == null) throw const AccountException('You are not signed in.');
    return _db.collection('users').doc(user.uid);
  }

  @override
  Future<CloudCopy?> fetch() async {
    try {
      final data = (await _doc.get()).data();
      final json = data?['backup'];
      if (json is! String) return null;
      return CloudCopy(
        backupJson: json,
        refuels: (data!['refuels'] as num?)?.toInt() ?? 0,
        savedAt: (data['savedAt'] as Timestamp?)?.toDate(),
      );
    } on FirebaseException catch (e) {
      throw AccountException(_storeMessage(e));
    }
  }

  @override
  Future<void> store(String backupJson, {required int refuels}) async {
    try {
      // Firestore keeps the write and sends it when the phone is online.
      await _doc.set({
        'backup': backupJson,
        'refuels': refuels,
        'format': backupVersion,
        'savedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw AccountException(_storeMessage(e));
    }
  }
}

const _offline = AccountException(
  'No internet connection. Connect and try again.',
);

AccountException _friendly(FirebaseAuthException e) => switch (e.code) {
  'invalid-phone-number' => const AccountException(
    "That phone number doesn't look right.",
  ),
  'invalid-verification-code' => const AccountException(
    'That code is not right. Check the SMS and try again.',
  ),
  'session-expired' ||
  'code-expired' => const AccountException('The code expired. Send a new one.'),
  'too-many-requests' => const AccountException(
    'Too many tries. Please wait a while and try again.',
  ),
  'quota-exceeded' => const AccountException(
    "We can't send more codes today. Please try again tomorrow.",
  ),
  'network-request-failed' => _offline,
  'operation-not-allowed' ||
  'billing-not-enabled' ||
  'app-not-authorized' ||
  'missing-client-identifier' => const AccountException(
    'Phone sign-in is not switched on for this app yet.',
  ),
  _ => AccountException(e.message ?? 'Sign-in failed. Please try again.'),
};

String _storeMessage(FirebaseException e) => switch (e.code) {
  'unavailable' => 'No internet connection. Your data is safe on this phone.',
  'permission-denied' => 'Your account could not be reached. Sign in again.',
  _ => e.message ?? 'Could not reach your account.',
};
