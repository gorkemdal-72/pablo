import 'package:flutter_test/flutter_test.dart';
import 'package:pablo_app/core/services/health_service.dart';

void main() {
  DateTime at(int h, int m) => DateTime(2026, 11, 23, h, m);

  test('çakışan antrenmanlar bir kez sayılır', () {
    expect(HealthService.mergedMinutes([]), 0);
    expect(HealthService.mergedMinutes([(at(10, 0), at(10, 30)), (at(18, 0), at(18, 20))]), 50);
    // Saat 10:00-11:00, telefon 10:15-10:45 ve 10:30-11:10 yazmış
    expect(HealthService.mergedMinutes([(at(10, 15), at(10, 45)), (at(10, 0), at(11, 0)), (at(10, 30), at(11, 10))]), 70);
  });
}
