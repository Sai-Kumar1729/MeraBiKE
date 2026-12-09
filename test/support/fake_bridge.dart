import 'package:flutter/services.dart';
import 'package:mera_bike/data/android_bridge.dart';

/// Stands in for MainActivity.kt: Save as / Open and the share sheet, in
/// memory.
class FakeBridge extends AndroidBridge {
  FakeBridge();

  /// What "Save as" wrote, by file name.
  final Map<String, String> saved = {};

  /// What "Open" returns; null is like the rider pressing Back.
  String? fileToOpen;

  Uint8List? sharedImage;
  String? sharedText;
  String? sharedTo;

  /// What the home-screen widget shows: (value, detail).
  (String, String)? widget;

  /// The headline's tint (ARGB), or null for plain text.
  int? widgetColor;

  @override
  Future<bool> saveAs(String suggestedName, String text) async {
    saved[suggestedName] = text;
    return true;
  }

  @override
  Future<String?> open() async => fileToOpen;

  @override
  Future<void> shareImage(Uint8List png, String text, {String? target}) async {
    sharedImage = png;
    sharedText = text;
    sharedTo = target;
  }

  @override
  Future<void> updateWidget({
    required String value,
    required String detail,
    int? color,
  }) async {
    widget = (value, detail);
    widgetColor = color;
  }

  @override
  Future<String?> takeLaunchAction() async => null;

  @override
  void onShortcut(void Function(String action) onAction) {}
}
