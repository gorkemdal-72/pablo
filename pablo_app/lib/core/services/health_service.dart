import 'dart:math';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';

class HealthService {
  static final Health _health = Health();
  // Takip türü -> okunması gereken Health Connect verileri; sadece açık takiplerin izni istenir
  static const _typesByTracker = {
    'steps': [HealthDataType.STEPS],
    'sleep': [HealthDataType.SLEEP_SESSION],
    // Eklenti antrenmanı okurken mesafe, kalori ve adımı da sorguluyor; izinleri yoksa okuma hata verir
    'exercise': [
      HealthDataType.WORKOUT,
      HealthDataType.DISTANCE_DELTA,
      HealthDataType.TOTAL_CALORIES_BURNED,
      HealthDataType.STEPS,
    ],
    'water': [HealthDataType.WATER],
  };
  static const _glassLiters = 0.2;

  static bool _configured = false;
  static final Set<HealthDataType> _asked = {};

  // İzinlerden biri reddedilse bile diğeri okunabilsin diye sonuç döndürmüyor; okuyucular izin yoksa 0 döner
  static Future<void> requestPermissions(Iterable<String> trackers) async {
    try {
      if (!_configured) {
        await _health.configure();
        _configured = true;
      }
      final types = trackers.expand((t) => _typesByTracker[t] ?? const <HealthDataType>[]).toSet();
      if (types.isEmpty || await _health.hasPermissions(types.toList()) == true) return;

      // Her tür oturumda bir kez sorulur: izin ekranı kapanınca uygulama "resumed" olur, tekrar sormak döngüye girer
      if (_asked.containsAll(types)) return;
      _asked.addAll(types);

      if (Platform.isAndroid && types.contains(HealthDataType.STEPS)) {
        await Permission.activityRecognition.request();
      }
      await _health.requestAuthorization(types.toList());
    } catch (e) {
      print("Health izni alınamadı (Health Connect yüklü olmayabilir): $e");
    }
  }

  static DateTime _midnight(DateTime day) => DateTime(day.year, day.month, day.day);

  // Günün sonu; bugün için şu an
  static DateTime _end(DateTime day) {
    final end = DateTime(day.year, day.month, day.day + 1);
    final now = DateTime.now();
    return end.isAfter(now) ? now : end;
  }

  // Takibin o günkü değeri. Veri, izin ya da sensör yoksa 0.
  static Future<num> read(String tracker, DateTime day) async {
    try {
      switch (tracker) {
        case 'steps':
          return await _steps(day);
        case 'sleep':
          return await _sleepHours(day);
        case 'exercise':
          return await _exerciseMinutes(day);
        case 'water':
          return await _waterGlasses(day);
      }
    } catch (e) {
      print("$tracker verisi alınamadı (İzin verilmemiş olabilir): $e");
    }
    return 0;
  }

  static Future<int> _steps(DateTime day) async {
    // Birden çok kaynağı (telefon + saat) çift saymaz; Health Connect'e elle yazılan adımları almaz
    return await _health.getTotalStepsInInterval(_midnight(day), _end(day), includeManualEntry: false) ?? 0;
  }

  // Önceki akşam 18:00'den o gün 18:00'e kadar uyunan saat
  static Future<double> _sleepHours(DateTime day) async {
    final now = DateTime.now();
    final end = DateTime(day.year, day.month, day.day, 18);
    final points = await _health.getHealthDataFromTypes(
      startTime: DateTime(day.year, day.month, day.day - 1, 18),
      endTime: end.isAfter(now) ? now : end,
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
  }

  // Antrenman dakikası; elle yazılan antrenmanlar alınmaz
  static Future<int> _exerciseMinutes(DateTime day) async {
    final points = await _health.getHealthDataFromTypes(
      startTime: _midnight(day),
      endTime: _end(day),
      types: [HealthDataType.WORKOUT],
      recordingMethodsToFilter: [RecordingMethod.manual],
    );
    return mergedMinutes(points.map((p) => (p.dateFrom, p.dateTo)));
  }

  // Aynı antrenmanı iki uygulama yazmış olabilir: çakışan süreler bir kez sayılır
  static int mergedMinutes(Iterable<(DateTime, DateTime)> intervals) {
    final sorted = intervals.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    var total = Duration.zero;
    DateTime? coveredUntil;
    for (final (from, to) in sorted) {
      final start = coveredUntil != null && coveredUntil.isAfter(from) ? coveredUntil : from;
      if (!to.isAfter(start)) continue;
      total += to.difference(start);
      coveredUntil = to;
    }
    return total.inMinutes;
  }

  static Future<int> _waterGlasses(DateTime day) async {
    final points = await _health.getHealthDataFromTypes(
      startTime: _midnight(day),
      endTime: _end(day),
      types: [HealthDataType.WATER],
    );
    final liters = _health
        .removeDuplicates(points)
        .fold<double>(0, (sum, p) => sum + (p.value as NumericHealthValue).numericValue);
    return (liters / _glassLiters).round();
  }
}
