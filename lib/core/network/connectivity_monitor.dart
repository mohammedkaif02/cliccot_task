import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

abstract interface class ConnectivityMonitor {
  Future<bool> get isOnline;
  Stream<bool> get onConnectivityChanged;
  bool? get simulatedOverride;
  void setSimulatedOffline(bool? isOffline);
  void dispose();
}

class AppConnectivityMonitor implements ConnectivityMonitor {
  AppConnectivityMonitor({Connectivity? connectivity})
    : _connectivity = connectivity ?? Connectivity() {
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _lastRealOnline = _hasConnection(results);
      _emitEffectiveStatus();
    });
  }

  final Connectivity _connectivity;
  late final StreamSubscription<List<ConnectivityResult>> _subscription;
  final StreamController<bool> _controller = StreamController<bool>.broadcast();

  bool _lastRealOnline = true;
  bool? _simulatedOnlineOverride;

  @override
  bool? get simulatedOverride => _simulatedOnlineOverride;

  @override
  void setSimulatedOffline(bool? isOffline) {
    _simulatedOnlineOverride = isOffline == null ? null : !isOffline;
    _emitEffectiveStatus();
  }

  void _emitEffectiveStatus() {
    if (!_controller.isClosed) {
      _controller.add(_simulatedOnlineOverride ?? _lastRealOnline);
    }
  }

  static bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  @override
  Future<bool> get isOnline async {
    if (_simulatedOnlineOverride != null) {
      return _simulatedOnlineOverride!;
    }
    final results = await _connectivity.checkConnectivity();
    _lastRealOnline = _hasConnection(results);
    return _lastRealOnline;
  }

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream.distinct();

  @override
  void dispose() {
    _subscription.cancel();
    _controller.close();
  }
}
