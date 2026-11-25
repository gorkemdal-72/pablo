import 'package:app_usage/app_usage.dart';
import 'dart:io';

class AppUsageService {
  // O günkü toplam ekran süresini saat cinsinden döndürür
  static Future<double> getScreenTime(DateTime day) async {
    // Sadece Android'de destekleniyor
    if (!Platform.isAndroid) return 0.0;

    try {
      final now = DateTime.now();
      DateTime startDate = DateTime(day.year, day.month, day.day);
      DateTime endDate = DateTime(day.year, day.month, day.day + 1);
      if (endDate.isAfter(now)) endDate = now;

      List<AppUsageInfo> infoList = await AppUsage().getAppUsage(startDate, endDate);
      
      double totalHours = 0;
      for (var info in infoList) {
        totalHours += (info.usage.inMinutes / 60.0);
      }
      
      return totalHours > 24 ? 24 : totalHours;
    } catch (exception) {
      print("Ekran süresi çekilemedi (İzin verilmemiş olabilir): $exception");
      return 0.0;
    }
  }
}
