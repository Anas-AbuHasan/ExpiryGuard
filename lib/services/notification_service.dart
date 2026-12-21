import '../l10n/strings.dart';

enum PushResult { enabled, denied, unsupported, failed }

class NotificationService {
  Future<PushResult> registerDevice(String uid) async =>
      PushResult.unsupported;

  static String messageFor(PushResult r) => switch (r) {
    PushResult.enabled => S.pushEnabled,
    PushResult.denied => S.pushDenied,
    PushResult.unsupported => S.pushUnsupportedWeb,
    PushResult.failed => S.pushFailed,
  };
}
