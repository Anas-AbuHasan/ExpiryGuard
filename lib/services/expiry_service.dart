import 'package:timezone/timezone.dart' as tz;

import '../core/constants.dart';
import '../models/models.dart';

/// Expiration state of a batch. Derived, never stored.
enum ExpiryStatus { valid, expiringSoon, urgent, expired }

/// Aggregated counts for dashboards.
class ExpiryCounts {
  const ExpiryCounts({
    this.total = 0,
    this.valid = 0,
    this.expiringSoon = 0,
    this.urgent = 0,
    this.expired = 0,
  });

  final int total;
  final int valid;
  final int expiringSoon;
  final int urgent;
  final int expired;

  /// Batches that need attention (anything that is not valid).
  int get needAttention => expiringSoon + urgent + expired;
}

/// Date helpers for ISO `YYYY-MM-DD` strings.
class IsoDate {
  IsoDate._();

  static final _pattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Formats a calendar date (ignoring any time-of-day) as `YYYY-MM-DD`.
  static String format(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  /// Parses `YYYY-MM-DD` to a UTC-midnight [DateTime]; null if invalid.
  static DateTime? parse(String? s) {
    if (s == null || !_pattern.hasMatch(s)) return null;
    final y = int.parse(s.substring(0, 4));
    if (y == 0) return null;
    final m = int.parse(s.substring(5, 7));
    final d = int.parse(s.substring(8, 10));
    final dt = DateTime.utc(y, m, d);
    // Reject overflow such as 2026-02-31.
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }
}

/// Reusable expiration-monitoring logic.
///
/// All calculations are calendar-day based: only the date part of "today"
/// (in the business time zone) is compared with the stored date-only
/// expiry string, so time of day and UTC offsets can never shift a result.
class ExpiryService {
  ExpiryService({DateTime Function()? todayProvider})
    : _todayProvider = todayProvider ?? businessToday;

  final DateTime Function() _todayProvider;

  // Thresholds (remaining days).
  static const int validAbove = 7; // > 7  => valid
  static const int expiringSoonFrom = 4; // 4..7 => expiring soon
  static const int urgentFrom = 1; // 1..3 => urgent; <= 0 => expired

  /// Today's calendar date in [businessTimeZone], as UTC midnight.
  /// `tz.initializeTimeZones()` must have been called (see `main.dart`);
  /// if it was not, the device's local date is used.
  static DateTime businessToday() {
    try {
      final now = tz.TZDateTime.now(tz.getLocation(businessTimeZone));
      return DateTime.utc(now.year, now.month, now.day);
    } catch (_) {
      final now = DateTime.now();
      return DateTime.utc(now.year, now.month, now.day);
    }
  }

  DateTime get today {
    final t = _todayProvider();
    return DateTime.utc(t.year, t.month, t.day);
  }

  /// Whole calendar days from today until [expiryIso]. Negative when past.
  /// Invalid dates are treated as already expired.
  int remainingDays(String expiryIso) {
    final expiry = IsoDate.parse(expiryIso);
    if (expiry == null) return -1;
    return expiry.difference(today).inDays;
  }

  static ExpiryStatus statusForDays(int days) {
    if (days > validAbove) return ExpiryStatus.valid;
    if (days >= expiringSoonFrom) return ExpiryStatus.expiringSoon;
    if (days >= urgentFrom) return ExpiryStatus.urgent;
    return ExpiryStatus.expired;
  }

  ExpiryStatus statusOf(ProductBatch b) =>
      statusForDays(remainingDays(b.expiryDate));

  ExpiryCounts counts(Iterable<ProductBatch> batches) {
    var total = 0, valid = 0, soon = 0, urgent = 0, expired = 0;
    for (final b in batches) {
      total++;
      switch (statusOf(b)) {
        case ExpiryStatus.valid:
          valid++;
        case ExpiryStatus.expiringSoon:
          soon++;
        case ExpiryStatus.urgent:
          urgent++;
        case ExpiryStatus.expired:
          expired++;
      }
    }
    return ExpiryCounts(
      total: total,
      valid: valid,
      expiringSoon: soon,
      urgent: urgent,
      expired: expired,
    );
  }

  /// Nearest expiry first (expired items naturally come first).
  List<ProductBatch> sortByExpiry(Iterable<ProductBatch> batches) {
    final list = batches.toList();
    list.sort((a, b) {
      final c = a.expiryDate.compareTo(b.expiryDate);
      return c != 0 ? c : a.productName.compareTo(b.productName);
    });
    return list;
  }

  /// Batches that are not valid, sorted by urgency then nearest expiry.
  List<ProductBatch> alerts(Iterable<ProductBatch> batches) {
    final list = batches
        .where((b) => statusOf(b) != ExpiryStatus.valid)
        .toList();
    list.sort((a, b) {
      final c = _urgencyRank(statusOf(a)).compareTo(_urgencyRank(statusOf(b)));
      return c != 0 ? c : a.expiryDate.compareTo(b.expiryDate);
    });
    return list;
  }

  static int _urgencyRank(ExpiryStatus s) => switch (s) {
    ExpiryStatus.expired => 0,
    ExpiryStatus.urgent => 1,
    ExpiryStatus.expiringSoon => 2,
    ExpiryStatus.valid => 3,
  };
}
