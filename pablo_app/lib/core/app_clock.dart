// "Gün Atlat" sadece debug sürümünde var, release'de offset hep 0
class AppClock {
  static int offsetDays = 0;

  static DateTime get now => DateTime.now().add(Duration(days: offsetDays));

  // Sunucu takvim gününü YYYY-MM-DD olarak bekliyor
  static String dayStr(DateTime day) => day.toIso8601String().substring(0, 10);
  static String get today => dayStr(now);

  // Gün atlatılmadıysa sunucu kendi saatini kullansın
  static Map<String, dynamic> get query => offsetDays == 0 ? {} : {'date': today};
}
