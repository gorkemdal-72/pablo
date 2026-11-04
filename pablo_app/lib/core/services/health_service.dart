import 'dart:math';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

class HealthService {
  static final Health _health = Health();
  static const _types = [HealthDataType.STEPS, HealthDataType.SLEEP_SESSION];

  static bool _configured = false;
  static bool _asked = false;

  // İzinlerden biri reddedilse bile diğeri okunabilsin diye sonuç döndürmüyor; okuyucular izin yoksa 0 döner
  static Future<void> requestPermissions() async {
    try {
      if (!_configured) {
        await _health.configure();
        _configured = true;
      }
      if (await _health.hasPermissions(_types) == true) return;

      // Oturumda tek soru: izin ekranı kapanınca uygulama "resumed" olur, tekrar sormak döngüye girer
      if (_asked) return;
      _asked = true;

      if (Platform.isAndroid) {
        await Permission.activityRecognition.request();
      }
      await _health.requestAuthorization(_types);
    } catch (e) {
      print("Health izni alınamadı (Health Connect yüklü olmayabilir): $e");
    }
  }

  static Future<int> getTodaySteps() async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day);

    try {
      // Birden çok kaynağı (telefon + saat) çift saymaz; Health Connect'e elle yazılan adımları almaz
      return await _health.getTotalStepsInInterval(midnight, now, includeManualEntry: false) ?? 0;
    } catch (e) {
      print("Adım verisi alınamadı (İzin verilmemiş olabilir): $e");
      return 0;
    }
  }

  // Dün akşamdan bu yana uyunan saat. Veri yoksa (saat/uyku uygulaması yoksa) 0 döner.
  static Future<double> getLastNightSleepHours() async {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day - 1, 18);

    try {
      final points = await _health.getHealthDataFromTypes(
        startTime: start,
        endTime: now,
        types: [HealthDataType.SLEEP_SESSION],
      );

      // Saat ve telefon aynı uykuyu ayrı yazabilir: toplamak yerine en uzun kaynağı al
      final minutesBySource = <String, double>{};
      for (final p in _health.removeDuplicates(points)) {
        final minutes = (p.value as NumericHealthValue).numericValue.toDouble();
        minutesBySource[p.sourceId] = (minutesBySource[p.sourceId] ?? 0) + minutes;
      }
      if (minutesBySource.isEmpty) return 0;
      return minutesBySource.values.reduce(max) / 60;
    } catch (e) {
      print("Uyku verisi alınamadı (İzin verilmemiş olabilir): $e");
      return 0;
    }
  }
}
