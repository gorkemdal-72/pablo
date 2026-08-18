import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

class HealthService {
  static final Health _health = Health();

  static Future<bool> requestPermissions() async {
    // Sadece adım verisini iste (Uyku artık manuel girilecek)
    final types = [HealthDataType.STEPS];
    
    if (Platform.isAndroid) {
      await Permission.activityRecognition.request();
    }

    bool requested = await _health.requestAuthorization(types);
    return requested;
  }

  static Future<int> getTodaySteps() async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);

    try {
      List<HealthDataPoint> healthData = await _health.getHealthDataFromTypes(startTime: midnight, endTime: now, types: [HealthDataType.STEPS]);
      int steps = 0;
      for (HealthDataPoint d in healthData) {
        steps += (d.value as num).toInt();
      }
      return steps;
    } catch (e) {
      print("Adım verisi alınamadı (İzin verilmemiş olabilir): $e");
      return 0;
    }
  }
}
