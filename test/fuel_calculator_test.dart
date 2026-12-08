import 'package:flutter_test/flutter_test.dart';
import 'package:service_management/core/utils/fuel_calculator.dart';

FuelLogEntry e(int id, int odo, double l, {bool full = true, int cost = 0}) =>
    FuelLogEntry(
      id: id,
      refuelDate: DateTime(2026, 1, id),
      odometer: odo,
      liters: l,
      totalCost: cost,
      isFullTank: full,
    );

void main() {
  test('kurang dari 2 log -> kosong', () {
    expect(FuelCalculator.calculateFullToFull([e(1, 100, 5)]), isEmpty);
  });

  test('full -> full: 100 km, 5 L = 20 km/L', () {
    final r = FuelCalculator.calculateFullToFull(
        [e(1, 1000, 30), e(2, 1100, 5, cost: 50000)]);
    expect(r, hasLength(1));
    expect(r.first.kmPerLiter, 20);
    expect(r.first.costPerKm, 500);
  });

  test('full -> parsial -> full mengakumulasi liter', () {
    final r = FuelCalculator.calculateFullToFull([
      e(1, 1000, 30),
      e(2, 1050, 2, full: false),
      e(3, 1100, 3),
    ]);
    expect(r, hasLength(1));
    expect(r.first.totalLitersConsumed, 5);
    expect(r.first.kmPerLiter, 20);
  });

  test('parsial sebelum full pertama diabaikan', () {
    final r = FuelCalculator.calculateFullToFull([
      e(1, 900, 3, full: false),
      e(2, 1000, 30),
      e(3, 1100, 5),
    ]);
    expect(r, hasLength(1));
    expect(r.first.distanceKm, 100);
  });

  test('dua full dengan odometer sama tidak menghasilkan hasil', () {
    final r = FuelCalculator.calculateFullToFull(
        [e(1, 1000, 30), e(2, 1000, 5)]);
    expect(r, isEmpty);
  });

  test('input tidak berurutan sama dengan berurutan', () {
    final a = [e(1, 1000, 30), e(2, 1100, 5), e(3, 1250, 6)];
    final b = [a[2], a[0], a[1]];
    final ra = FuelCalculator.calculateFullToFull(a);
    final rb = FuelCalculator.calculateFullToFull(b);
    expect(rb.map((x) => x.kmPerLiter), ra.map((x) => x.kmPerLiter));
    expect(FuelCalculator.calculateAverageKmPerLiter(ra), 22.73);
  });
}
