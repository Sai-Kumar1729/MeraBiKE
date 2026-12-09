import 'package:mera_bike/data/phone_notifier.dart';

/// Stands in for flutter_local_notifications: remembers what is scheduled
/// and plays Android's permission dialog.
class FakeNotifier implements PhoneNotifier {
  FakeNotifier({this.grants = true});

  /// What the rider answers when Android asks.
  bool grants;

  bool _allowed = false;
  int asked = 0;
  List<ScheduledNotice> scheduled = const [];

  @override
  bool get available => true;

  @override
  Future<void> replaceAll(List<ScheduledNotice> notices) async =>
      scheduled = List.of(notices);

  @override
  Future<bool> askPermission() async {
    asked++;
    _allowed = grants;
    return _allowed;
  }

  @override
  Future<bool> allowed() async => _allowed;

  int settingsOpened = 0;

  @override
  Future<void> openPhoneSettings() async => settingsOpened++;
}
