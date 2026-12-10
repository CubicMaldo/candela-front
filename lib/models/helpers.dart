// Data models for the Candela API (MVP 1.0). Field names mirror the JSON
// response keys documented in CANDELA_API_CHANGELOG.md sections 4-6.

// ─── Relative time helpers ────────────────────────────────────────────────────
String timeAgo(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'justo ahora';
  if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
  if (d.inHours < 24) return 'hace ${d.inHours} h';
  if (d.inDays < 7) return 'hace ${d.inDays} d';
  return 'hace ${(d.inDays / 7).floor()} sem';
}

String countdownLabel(Duration d) {
  if (d.inSeconds <= 0) return 'expirado';
  if (d.inHours >= 24) return '${d.inDays}d ${d.inHours % 24}h restantes';
  if (d.inHours >= 1) return '${d.inHours}h ${d.inMinutes % 60}m restantes';
  return '${d.inMinutes}m restantes';
}

/// A place, and the photos taken there, stay lit for this long after a
/// verified check-in.
const liveWindow = Duration(hours: 4);

/// What is left of [liveWindow] since [since], never negative.
Duration liveLeftSince(DateTime since) {
  final left = liveWindow - DateTime.now().difference(since);
  return left.isNegative ? Duration.zero : left;
}

/// Time left in the mecha's voice: "2 h 40 min", "15 min".
String leftLabel(Duration d) {
  if (d.isNegative || d == Duration.zero) return '0 min';
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h > 0 ? '$h h ${m.toString().padLeft(2, '0')} min' : '$m min';
}

/// Human distance label: "240 m" under a km, "4.4 km" above.
String distanceLabel(double meters) {
  if (meters < 1000) return '${meters.round()} m';
  return '${(meters / 1000).toStringAsFixed(1)} km';
}

// ─── Place category display labels ────────────────────────────────────────────
/// Spanish display label for an API place category code. The raw codes
/// ('CAFE', 'NIGHTCLUB'…) must never reach the UI.
String categoryLabel(String category) {
  return switch (category.toUpperCase()) {
    'CAFE' => 'Café',
    'RESTAURANT' => 'Restaurante',
    'BAR' => 'Bar',
    'NIGHTCLUB' => 'Rumba',
    'PARK' => 'Parque',
    'UNIVERSITY' => 'Universidad',
    _ => category,
  };
}
