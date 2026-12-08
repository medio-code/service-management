const _bulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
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

String formatMonthYear(DateTime d) => '${_bulan[d.month - 1]} ${d.year}';

String formatDecimal(double v, [int digits = 2]) =>
    v.toStringAsFixed(digits).replaceAll('.', ',');
