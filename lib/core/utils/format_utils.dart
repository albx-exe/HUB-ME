const _months = [
  'gen', 'feb', 'mar', 'apr', 'mag', 'giu', //
  'lug', 'ago', 'set', 'ott', 'nov', 'dic',
];

/// Es. "350 m" oppure "2,4 km".
String formatDistance(double meters) => meters < 1000
    ? '${(meters / 10).round() * 10} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

/// Es. "8 dic 2026".
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// Es. "09:05".
String formatTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';

/// Un solo giorno oppure un intervallo.
String formatRange(DateTime start, DateTime end) {
  final sameDay =
      start.year == end.year &&
      start.month == end.month &&
      start.day == end.day;
  return sameDay
      ? formatDate(start)
      : '${formatDate(start)} – ${formatDate(end)}';
}

/// Es. "5 min", "3 h", "2 g", poi la data.
String formatAge(DateTime date, DateTime now) {
  final age = now.difference(date);
  if (age.inMinutes < 1) return 'ora';
  if (age.inHours < 1) return '${age.inMinutes} min';
  if (age.inDays < 1) return '${age.inHours} h';
  if (age.inDays < 7) return '${age.inDays} g';
  return formatDate(date);
}

/// Punto cardinale di una direzione, es. 100 -> "E".
String cardinal(double degrees) => const [
  'N',
  'NE',
  'E',
  'SE',
  'S',
  'SO',
  'O',
  'NO',
][((degrees % 360) / 45).round() % 8];
