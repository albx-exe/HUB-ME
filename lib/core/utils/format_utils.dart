/// Es. "350 m" oppure "2,4 km".
String formatDistance(double meters) => meters < 1000
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

/// Es. "5 min", "3 h", "2 g", poi la data.
String formatAge(DateTime date, DateTime now) {
  final age = now.difference(date);
  if (age.inMinutes < 1) return 'ora';
  if (age.inHours < 1) return '${age.inMinutes} min';
  if (age.inDays < 1) return '${age.inHours} h';
  if (age.inDays < 7) return '${age.inDays} g';
  return '${date.day}/${date.month}/${date.year}';
}

/// Punto cardinale di una direzione, es. 100 -> "E".
String cardinal(double degrees) =>
    const ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'][
        ((degrees % 360) / 45).round() % 8];
