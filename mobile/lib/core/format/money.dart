String formatCost(int rupiah) {
  if (rupiah == 0) return 'Gratis';
  final digits = rupiah.toString();
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('.');
    grouped.write(digits[i]);
  }
  return 'Rp$grouped';
}
