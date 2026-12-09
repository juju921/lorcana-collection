String euros(double? value) {
  if (value == null) return '—';
  return '${value.toStringAsFixed(2).replaceAll('.', ',')} €';
}
