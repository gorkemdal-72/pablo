import 'package:app_usage/app_usage.dart';
import 'dart:io';

class AppUsageService {
  // Bugünkü toplam ekran süresini saat cinsinden döndürür
  static Future<double> getTodayScreenTime() async {
    // Sadece Android'de destekleniyor
    if (!Platform.isAndroid) return 0.0; 
    
    try {
      DateTime endDate = DateTime.now();
      // Gece yarısından şu ana kadar olan kullanımı çekiyoruz
      DateTime startDate = DateTime(endDate.year, endDate.month, endDate.day); 
      
      List<AppUsageInfo> infoList = await AppUsage().getAppUsage(startDate, endDate);
      
      double totalHours = 0;
      for (var info in infoList) {
        totalHours += (info.usage.inMinutes / 60.0);
      }
      
      return totalHours;
    } catch (exception) {
      print("Ekran süresi çekilemedi (İzin verilmemiş olabilir): $exception");
      return 0.0;
    }
  }
}
