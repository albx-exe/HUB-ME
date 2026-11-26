import 'package:latlong2/latlong.dart';

/// Costanti condivise da tutta l'app.
abstract final class AppConstants {
  static const appName = 'Hub-ME';

  /// Deve coincidere con `applicationId` in android/app/build.gradle.kts:
  /// OpenStreetMap chiede alle app di identificarsi.
  static const packageName = 'it.hubme.hub_me';

  static const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Attribuzione obbligatoria, da mostrare su ogni mappa.
  static const osmAttribution = '© OpenStreetMap contributors';

  /// Piazza Duomo: centro predefinito quando il GPS non è disponibile.
  static const messinaCenter = LatLng(38.1923, 15.5540);

  /// Anticipo del promemoria rispetto all'inizio dell'itinerario.
  static const itineraryReminderAdvanceDays = 2;

  /// Ora locale a cui mostrare il promemoria.
  static const itineraryReminderHour = 10;

  /// Cambiando questo numero il consenso privacy viene richiesto di nuovo.
  static const privacyPolicyVersion = 3;
}
