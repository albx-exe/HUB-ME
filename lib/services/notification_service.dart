import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../core/utils/format_utils.dart';
import '../models/itinerary.dart';

enum ReminderResult {
  scheduled,

  /// Mancano meno di 2 giorni: il momento del promemoria è già passato.
  tooLate,
  permissionDenied,
  failed,
}

/// Promemoria locali degli itinerari, 2 giorni prima dell'inizio.
///
/// Sono creati sul telefono, senza server di notifiche. Qualsiasi errore del
/// plugin, anche interno, non deve bloccare il salvataggio dell'itinerario.
class NotificationService {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _initialization;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'itinerari',
      'Programma Avventura',
      channelDescription: 'Promemoria prima degli itinerari',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> _initialize() => _initialization ??= _setUp();

  Future<void> _setUp() async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Europe/Rome'));
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
      ),
    );
  }

  /// Con lo stesso ID sostituisce il promemoria precedente.
  ///
  /// [askPermission]: falso quando si ripristinano i promemoria in silenzio.
  Future<ReminderResult> schedule(
    Itinerary itinerary, {
    bool askPermission = true,
  }) async {
    try {
      await _initialize();
      if (!itinerary.canScheduleReminder(DateTime.now())) {
        await _plugin.cancel(id: itinerary.notificationId);
        return ReminderResult.tooLate;
      }
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      final allowed = askPermission
          ? await android?.requestNotificationsPermission()
          : await android?.areNotificationsEnabled();
      if (allowed != true) return ReminderResult.permissionDenied;

      final at = itinerary.reminderAt;
      await _plugin.zonedSchedule(
        id: itinerary.notificationId,
        title: 'Tra 2 giorni si parte!',
        body:
            '${itinerary.title} · '
            '${formatRange(itinerary.startDate, itinerary.endDate)}',
        scheduledDate: tz.TZDateTime(
          tz.local,
          at.year,
          at.month,
          at.day,
          at.hour,
        ),
        notificationDetails: _details,
        // Può arrivare con qualche minuto di scarto, ma non richiede il
        // permesso per gli allarmi esatti.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      return ReminderResult.scheduled;
    } catch (_) {
      return ReminderResult.failed;
    }
  }

  Future<void> cancel(Itinerary itinerary) async {
    try {
      await _initialize();
      await _plugin.cancel(id: itinerary.notificationId);
    } catch (_) {
      // Un promemoria in più non deve impedire l'eliminazione.
    }
  }

  /// Uscita dall'account: i promemoria non devono restare sul telefono.
  Future<void> cancelAll() async {
    try {
      await _initialize();
      await _plugin.cancelAll();
    } catch (_) {
      // Vedi sopra.
    }
  }

  /// Notifica immediata, per mostrare il promemoria alla giuria.
  Future<ReminderResult> showPreview(Itinerary itinerary) async {
    try {
      await _initialize();
      final allowed = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
      if (allowed != true) return ReminderResult.permissionDenied;
      await _plugin.show(
        // Diverso dall'ID vero: l'anteprima non tocca quello programmato.
        id: itinerary.notificationId ^ 0x40000000,
        title: 'Anteprima promemoria',
        body: itinerary.title,
        notificationDetails: _details,
      );
      return ReminderResult.scheduled;
    } catch (_) {
      return ReminderResult.failed;
    }
  }
}
