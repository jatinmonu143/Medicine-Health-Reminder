import 'package:flutter/services.dart';

class StepSensorStatus {
  const StepSensorStatus({
    required this.supported,
    required this.permissionGranted,
    required this.permissionPermanentlyDenied,
  });

  final bool supported;
  final bool permissionGranted;
  final bool permissionPermanentlyDenied;
}

class StepCounterService {
  StepCounterService._();

  static const _methods = MethodChannel('app.medicinehealth/step_counter');
  static const _events = EventChannel('app.medicinehealth/step_counter_events');

  static Future<StepSensorStatus> status() async {
    final result = await _methods.invokeMapMethod<String, Object?>('status');
    return StepSensorStatus(
      supported: result?['supported'] == true,
      permissionGranted: result?['permissionGranted'] == true,
      permissionPermanentlyDenied:
          result?['permissionPermanentlyDenied'] == true,
    );
  }

  static Future<bool> requestPermission() async =>
      await _methods.invokeMethod<bool>('requestPermission') ?? false;

  static Future<bool> start() async =>
      await _methods.invokeMethod<bool>('start') ?? false;

  static Future<void> stop() => _methods.invokeMethod<void>('stop');

  static Future<void> openAppSettings() =>
      _methods.invokeMethod<void>('openSettings');

  static Stream<double> get totals => _events.receiveBroadcastStream().map(
    (value) => (value as num).toDouble(),
  );
}
