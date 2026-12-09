import 'dart:async';

import 'package:mera_bike/data/cloud_account.dart';

/// A phone-number account held in memory. The code is always [validCode].
class FakeCloud implements CloudAccount {
  FakeCloud({this.copy, String? signedInAs}) : _number = signedInAs;

  static const validCode = '123456';

  /// The account's saved copy.
  CloudCopy? copy;

  /// Every upload, newest last.
  final List<String> uploads = [];

  /// Makes fetch() and store() fail like a phone without internet.
  bool offline = false;

  /// sendCode() signs in by itself, like Android reading the SMS.
  bool autoVerify = false;

  String? sentTo;
  String? _number;
  final _changes = StreamController<String?>.broadcast();

  static const _offline = AccountException(
    'No internet connection. Your data is safe on this phone.',
  );

  @override
  bool get isAvailable => true;

  @override
  String? get phoneNumber => _number;

  @override
  Stream<String?> get phoneNumberChanges => _changes.stream;

  @override
  Future<SendCodeResult> sendCode(
    String phoneNumber, {
    int? resendToken,
  }) async {
    sentTo = phoneNumber;
    if (autoVerify) {
      _signIn(phoneNumber);
      return const AutoVerified();
    }
    return const CodeSent('verification-1', 7);
  }

  @override
  Future<void> confirmCode(String verificationId, String code) async {
    if (code != validCode) {
      throw const AccountException(
        'That code is not right. Check the SMS and try again.',
      );
    }
    _signIn(sentTo!);
  }

  void _signIn(String number) {
    _number = number;
    _changes.add(number);
  }

  @override
  Future<void> signOut() async {
    _number = null;
    _changes.add(null);
  }

  @override
  Future<CloudCopy?> fetch() async {
    if (offline) throw _offline;
    return copy;
  }

  @override
  Future<void> store(String backupJson, {required int refuels}) async {
    if (offline) throw _offline;
    uploads.add(backupJson);
    copy = CloudCopy(
      backupJson: backupJson,
      refuels: refuels,
      savedAt: DateTime(2026, 11, 24, 10, 30),
    );
  }
}
