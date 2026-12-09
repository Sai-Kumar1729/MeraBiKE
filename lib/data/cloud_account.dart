/// The rider's account: sign-in with a phone number and a one-time code, and
/// a cloud copy of their data, so it comes back on a new phone. The app uses
/// [CloudAccount] only, never Firebase directly, so the provider can change
/// (for example to a cheaper Indian SMS service) without touching screens.
library;

/// What the app needs from an account provider.
abstract interface class CloudAccount {
  /// False when this build has no cloud set up; sign-in is then hidden.
  bool get isAvailable;

  /// The signed-in number, like "+919876543210"; null when signed out.
  String? get phoneNumber;

  /// Emits [phoneNumber] whenever it changes, including when Android reads
  /// the SMS by itself and signs the rider in without them typing the code.
  Stream<String?> get phoneNumberChanges;

  /// Texts a one-time code to [phoneNumber] (with country code, like
  /// "+919876543210"). Throws [AccountException] with a message to show.
  Future<SendCodeResult> sendCode(String phoneNumber, {int? resendToken});

  /// Signs in with the code the rider typed.
  Future<void> confirmCode(String verificationId, String code);

  Future<void> signOut();

  /// The rider's saved copy, or null if there is none yet.
  Future<CloudCopy?> fetch();

  /// Replaces the rider's saved copy with [backupJson].
  Future<void> store(String backupJson, {required int refuels});
}

sealed class SendCodeResult {
  const SendCodeResult();
}

/// The SMS is on its way; the rider types the code.
final class CodeSent extends SendCodeResult {
  const CodeSent(this.verificationId, this.resendToken);

  final String verificationId;

  /// Lets "Send again" skip the robot check.
  final int? resendToken;
}

/// Android confirmed the number by itself: the rider is already signed in.
final class AutoVerified extends SendCodeResult {
  const AutoVerified();
}

/// The cloud copy of a rider's data, in the backup file format.
class CloudCopy {
  const CloudCopy({
    required this.backupJson,
    required this.refuels,
    required this.savedAt,
  });

  final String backupJson;
  final int refuels;
  final DateTime? savedAt;
}

/// A sign-in or sync failure, with a message fit to show the rider.
class AccountException implements Exception {
  const AccountException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// For builds without a cloud project: everything stays on the phone.
class NoCloud implements CloudAccount {
  const NoCloud();

  static const _message = 'Sign-in is not set up in this version of the app.';

  @override
  bool get isAvailable => false;

  @override
  String? get phoneNumber => null;

  @override
  Stream<String?> get phoneNumberChanges => const Stream.empty();

  @override
  Future<SendCodeResult> sendCode(String phoneNumber, {int? resendToken}) =>
      Future.error(const AccountException(_message));

  @override
  Future<void> confirmCode(String verificationId, String code) =>
      Future.error(const AccountException(_message));

  @override
  Future<void> signOut() async {}

  @override
  Future<CloudCopy?> fetch() async => null;

  @override
  Future<void> store(String backupJson, {required int refuels}) async {}
}
