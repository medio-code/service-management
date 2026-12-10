const _bulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String _group(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return n < 0 ? '-$b' : b.toString();
}

String formatRupiah(int value) => 'Rp ${_group(value)}';
String formatKm(int value) => '${_group(value)} km';
String formatNumber(int value) => _group(value);

String formatDate(DateTime d) =>
    '${d.day} ${_bulan[d.month - 1].substring(0, 3)} ${d.year}';

/// 12 -> '1 tahun', 18 -> '1 tahun 6 bulan', 6 -> '6 bulan'.
String formatPeriod(int months) {
  final y = months ~/ 12, m = months % 12;
  return [if (y > 0) '$y tahun', if (m > 0) '$m bulan'].join(' ');
}

String formatMonthYear(DateTime d) => '${_bulan[d.month - 1]} ${d.year}';

String formatDecimal(double v, [int digits = 2]) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');
