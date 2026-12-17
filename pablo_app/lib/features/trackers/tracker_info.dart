import 'package:flutter/material.dart';

// Takip türlerinin ekranda görünen bilgileri; hedef ve kurallar sunucuda (trackers.ts)
class TrackerInfo {
  final String label, unit, statType, statLabel;
  final IconData icon;
  final Color color;

  const TrackerInfo(this.label, this.unit, this.statType, this.statLabel, this.icon, this.color);
}

const trackerInfos = {
  'steps': TrackerInfo('Adım', 'adım', 'legs', 'Bacak', Icons.directions_walk, Colors.teal),
  'focus': TrackerInfo('Odak', 'dk', 'brain', 'Beyin', Icons.psychology, Colors.orange),
  'sleep': TrackerInfo('Uyku', 'saat', 'energy', 'Enerji', Icons.bedtime, Colors.blue),
  'screenTime': TrackerInfo('Ekran', 'saat', 'eyes', 'Göz', Icons.remove_red_eye, Colors.green),
  'exercise': TrackerInfo('Egzersiz', 'dk', 'strength', 'Güç', Icons.fitness_center, Colors.red),
  'water': TrackerInfo('Su', 'bardak', 'vitality', 'Zindelik', Icons.water_drop, Colors.lightBlue),
};

// 7.0 -> "7", 7.25 -> "7.25"
String formatAmount(num value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
