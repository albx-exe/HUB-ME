import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/radar.dart';
import 'radar_math.dart';

/// Esito dell'avvio, da spiegare all'utente.
enum RadarStartResult {
  started,

  /// Richiesta annullata: la schermata è stata chiusa durante l'attesa.
  cancelled,
  privacyConsentMissing,
  locationServiceOff,
  permissionDenied,
  permissionDeniedForever,
}

/// Radar Bussola: unisce GPS, bussola e giroscopio in un solo [RadarState].
///
/// - GPS: dove si trova l'utente, quindi distanza e direzione dei luoghi.
/// - Bussola: dove punta il telefono, quindi quali luoghi ha davanti.
/// - Giroscopio (con accelerometro): inclinazione, quindi radar o mappa.
///
/// La posizione resta in memoria: il service non la salva e non la invia.
class SensorRadarService extends ChangeNotifier {
  static const defaultRangeMeters = 5000.0;

  /// Differenza tra Nord magnetico e geografico a Messina: circa 4° Est.
  /// La bussola indica il primo, le mappe usano il secondo.
  static const _magneticDeclination = 4.0;

  static const _refreshPeriod = Duration(milliseconds: 60);
  static const _gyroscopeSilenceMicros = 500000;

  RadarState _state = const RadarState();
  RadarState get state => _state;

  bool get isRunning => _refreshTimer != null;

  TiltFilter _tilt = TiltFilter();
  HeadingFilter _heading = HeadingFilter();
  RadarViewSelector _selector = RadarViewSelector();
  List<RadarTarget> _targets = const [];
  double _rangeMeters = defaultRangeMeters;
  LatLng? _position;
  final Stopwatch _clock = Stopwatch();
  int? _lastGyroscopeMicros;
  bool _hasChanged = false;

  /// Cambia a ogni avvio o arresto: smaschera gli avvii ormai superati.
  int _session = 0;

  Timer? _refreshTimer;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  /// Luoghi, eventi e fermate da cercare attorno all'utente.
  void setTargets(List<RadarTarget> targets, {double? rangeMeters}) {
    _targets = List.unmodifiable(targets);
    _rangeMeters = rangeMeters ?? _rangeMeters;
    _hasChanged = true;
  }

  /// Avvia i sensori. Senza consenso privacy non si attiva nulla.
  ///
  /// [demoPosition]: per le prove fuori Messina sostituisce il GPS, che in
  /// questo caso non viene acceso. Bussola e giroscopio restano reali.
  Future<RadarStartResult> start({
    required bool privacyConsent,
    LatLng? demoPosition,
  }) async {
    if (!privacyConsent) return RadarStartResult.privacyConsentMissing;
    if (isRunning) return RadarStartResult.started;
    final session = ++_session;

    if (demoPosition == null) {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return RadarStartResult.locationServiceOff;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (session != _session) return RadarStartResult.cancelled;
      if (permission == LocationPermission.deniedForever) {
        return RadarStartResult.permissionDeniedForever;
      }
      if (permission == LocationPermission.denied) {
        return RadarStartResult.permissionDenied;
      }
    }

    _clock
      ..reset()
      ..start();
    _position = demoPosition;
    _hasChanged = true;
    if (demoPosition == null) _listenToGps();
    _listenToCompass();
    _listenToTilt();
    // I sensori emettono molti valori: lo schermo si aggiorna a circa 16 Hz.
    _refreshTimer = Timer.periodic(_refreshPeriod, (_) => _refresh());
    return RadarStartResult.started;
  }

  /// Spegne i sensori: da chiamare uscendo dal radar o con l'app in pausa.
  void stop() {
    _session++;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    _clock.stop();
    _lastGyroscopeMicros = null;
    _tilt = TiltFilter();
    _heading = HeadingFilter();
    _selector = RadarViewSelector();
    _position = null;
    _state = const RadarState();
  }

  void _listenToGps() => _listen<Position>(
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 3,
          ),
        ),
        (fix) => _position = LatLng(fix.latitude, fix.longitude),
      );

  void _listenToCompass() {
    final events = FlutterCompass.events;
    if (events == null) return;
    _listen<CompassEvent>(events, (event) {
      // Su Android il plugin valorizza solo `heading`, che segue già il retro
      // del telefono quando è verticale. `headingForCameraMode` è sempre 0.
      final heading = event.heading;
      if (heading != null && heading.isFinite) {
        _heading.add(heading + _magneticDeclination);
      }
    });
  }

  void _listenToTilt() {
    _listen<AccelerometerEvent>(
      accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval),
      (event) {
        _tilt.addAccelerometer(event.y, event.z);
        // Se il giroscopio manca o tace si prosegue con l'accelerometro.
        final last = _lastGyroscopeMicros;
        if (last == null ||
            _clock.elapsedMicroseconds - last > _gyroscopeSilenceMicros) {
          _tilt.followAccelerometer();
        }
      },
    );
    _listen<GyroscopeEvent>(
      gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval),
      (event) {
        final now = _clock.elapsedMicroseconds;
        final last = _lastGyroscopeMicros;
        _lastGyroscopeMicros = now;
        if (last != null) _tilt.addGyroscope(event.x, (now - last) / 1e6);
      },
    );
  }

  /// Un sensore assente o in errore non deve fermare gli altri.
  void _listen<T>(Stream<T> stream, void Function(T) onData) {
    _subscriptions.add(stream.listen(
      (value) {
        onData(value);
        _hasChanged = true;
      },
      onError: (Object error) =>
          debugPrint('Sensore $T non disponibile: $error'),
    ));
  }

  void _refresh() {
    if (!_hasChanged) return;
    _hasChanged = false;
    final position = _position;
    final heading = _heading.heading;
    final pitch = _tilt.pitch;
    // Senza inclinazione o bussola si mostra la mappa, sempre utilizzabile.
    final canAim = pitch != null && heading != null;
    _state = RadarState(
      userPosition: position,
      heading: heading,
      pitch: pitch,
      view: canAim ? _selector.update(pitch) : RadarView.map,
      mapBlend: canAim ? RadarViewSelector.mapBlend(pitch) : 1,
      readings: position == null
          ? const []
          : computeReadings(
              targets: _targets,
              position: position,
              heading: heading ?? 0,
              maxMeters: _rangeMeters,
            ),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }
}
