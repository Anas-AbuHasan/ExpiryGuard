import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/app_exception.dart';

/// Base class for providers that mirror live Firestore queries.
///
/// * Re-notifies on app resume so statuses are recalculated when a new
///   day has started while the app was in the background.
/// * `refresh()` restarts the listeners (used by pull-to-refresh).
abstract class LiveProvider extends ChangeNotifier with WidgetsBindingObserver {
  LiveProvider() {
    WidgetsBinding.instance.addObserver(this);
  }

  final List<StreamSubscription<dynamic>> _subs = [];
  String? _error;
  bool _disposed = false;

  /// Last stream error as a user-facing message (null when healthy).
  String? get error => _error;

  /// Subclasses subscribe here using [listenTo].
  @protected
  void start();

  @protected
  void listenTo<T>(Stream<T> stream, void Function(T data) onData) {
    _subs.add(
      stream.listen(
        (data) {
          _error = null;
          onData(data);
          _notify();
        },
        onError: (Object e) {
          _error = errorText(e);
          _notify();
        },
      ),
    );
  }

  @protected
  void resetState();

  Future<void> refresh() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _error = null;
    resetState();
    _notify();
    start();
    await Future<void>.delayed(const Duration(milliseconds: 600));
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
