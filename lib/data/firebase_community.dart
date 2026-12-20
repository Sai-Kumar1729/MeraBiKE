import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../engine/engine.dart' show ModelStats;
import 'community.dart';

/// [CommunityService] on Firestore: one document per sharing rider,
/// `community/{uid}`. A rider who hasn't signed in with their phone gets an
/// anonymous Firebase id, used only to own that document; it never starts
/// the account backup (which follows a phone number). Rules:
/// firebase/firestore.rules.
class FirebaseCommunity implements CommunityService {
  FirebaseCommunity()
    : _auth = FirebaseAuth.instance,
      _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _records =>
      _db.collection('community');

  @override
  bool get isAvailable => true;

  /// The signed-in id, or a new anonymous one.
  Future<String> _uid() async {
    final user = _auth.currentUser ?? (await _signInAnonymously());
    return user.uid;
  }

  Future<User> _signInAnonymously() async {
    try {
      return (await _auth.signInAnonymously()).user!;
    } on FirebaseAuthException catch (e) {
      throw CommunityException(
        e.code == 'network-request-failed'
            ? 'No internet connection. Your mileage will be shared later.'
            : 'Sharing is not switched on for this app yet.',
      );
    }
  }

  @override
  Future<void> share(Map<String, Object?> record) async {
    final uid = await _uid();
    try {
      // Firestore keeps the write and sends it when the phone is online.
      await _records.doc(uid).set({
        ...record,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  CollectionReference<Map<String, dynamic>> get _logs =>
      _db.collection('riderLogs');

  @override
  Future<void> shareLogs(Map<String, Object?> record) async {
    final uid = await _uid();
    try {
      await _logs.doc(uid).set({
        ...record,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  @override
  Future<void> withdrawLogs() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      await _logs.doc(user.uid).delete();
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  @override
  Future<void> sendFeedback(Map<String, Object?> feedback) async {
    final uid = await _uid();
    try {
      await _db.collection('feedback').add({
        ...feedback,
        'uid': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  @override
  Future<void> withdraw() async {
    final user = _auth.currentUser;
    if (user == null) return; // Nothing was ever shared from here.
    try {
      await _records.doc(user.uid).delete();
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  @override
  Future<List<ModelStats>> modelStats(List<String> models) async {
    await _uid(); // Reading the rankings needs an id too (rules).
    try {
      return [
        for (final model in models)
          _stats(
            model,
            await _records
                .where('model', isEqualTo: model)
                .where('ranks', isEqualTo: true)
                .aggregate(
                  count(),
                  average('low'),
                  average('high'),
                  average('kmpl'),
                )
                .get(),
          ),
      ];
    } on FirebaseException catch (e) {
      throw CommunityException(_message(e));
    }
  }

  ModelStats _stats(String model, AggregateQuerySnapshot snapshot) =>
      ModelStats(
        model: model,
        riders: snapshot.count ?? 0,
        averageLow: snapshot.getAverage('low'),
        averageHigh: snapshot.getAverage('high'),
        averageKmpl: snapshot.getAverage('kmpl'),
      );
}

String _message(FirebaseException e) => switch (e.code) {
  'unavailable' => 'No internet connection. Try again when you are online.',
  'permission-denied' => 'Sharing is not switched on for this app yet.',
  'failed-precondition' => 'The rankings are not set up yet.',
  _ => e.message ?? 'Could not reach the rankings.',
};

/// [UsageStats] on Google Analytics for Firebase. The Android manifest
/// keeps collection off until the rider agrees, with no advertising id
/// and no ad personalisation.
class FirebaseUsageStats implements UsageStats {
  FirebaseUsageStats() : _analytics = FirebaseAnalytics.instance;

  final FirebaseAnalytics _analytics;
  bool _enabled = false;

  @override
  bool get isAvailable => true;

  @override
  Future<void> setEnabled(bool enabled) async {
    _enabled = enabled;
    await _analytics.setAnalyticsCollectionEnabled(enabled);
    await _analytics.setConsent(
      analyticsStorageConsentGranted: enabled,
      adStorageConsentGranted: false,
      adUserDataConsentGranted: false,
      adPersonalizationSignalsConsentGranted: false,
    );
  }

  @override
  Future<void> log(String event, [Map<String, Object>? parameters]) async {
    if (!_enabled) return;
    await _analytics.logEvent(name: event, parameters: parameters);
  }

  @override
  Future<void> reset() => _analytics.resetAnalyticsData();
}
