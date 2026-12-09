import 'package:flutter/services.dart';

/// Everything the app asks of Android, implemented in MainActivity.kt with no
/// packages: the system Save as / Open dialogs, the share sheet (or WhatsApp),
/// the home-screen shortcut, and the home-screen widget.
class AndroidBridge {
  const AndroidBridge();

  static const _channel = MethodChannel('merabike/android');

  /// The "Log refuel" home-screen shortcut.
  static const logRefuelAction = 'logRefuel';

  /// Asks where to save [text]. False if the user cancelled.
  Future<bool> saveAs(String fileName, String text) async =>
      await _channel.invokeMethod<bool>('saveAs', {
        'fileName': fileName,
        'text': text,
      }) ??
      false;

  /// Asks for a file and returns its text, or null if the user cancelled.
  Future<String?> open() => _channel.invokeMethod<String>('open');

  /// WhatsApp's Android package.
  static const whatsApp = 'com.whatsapp';

  /// Shares a PNG and a caption: straight to [target] (an app package such
  /// as [whatsApp]) when it is installed, otherwise through the share sheet.
  Future<void> shareImage(Uint8List png, String text, {String? target}) =>
      _channel.invokeMethod('shareImage', {
        'png': png,
        'text': text,
        'package': target,
      });

  /// What the home-screen widget shows: a headline (tinted [color], an ARGB
  /// value, when given) and one line under it.
  Future<void> updateWidget({
    required String value,
    required String detail,
    int? color,
  }) => _channel.invokeMethod('updateWidget', {
    'value': value,
    'detail': detail,
    'color': color,
  });

  /// The shortcut the app was opened from ([logRefuelAction]), once; null
  /// for a normal launch.
  Future<String?> takeLaunchAction() =>
      _channel.invokeMethod<String>('takeLaunchAction');

  /// Calls [onAction] when a shortcut is used while the app is running.
  void onShortcut(void Function(String action) onAction) =>
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'shortcut') onAction(call.arguments as String);
      });
}
