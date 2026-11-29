import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tema scelto: come il telefono, chiaro o scuro.
class ThemeProvider extends ChangeNotifier {
  ThemeProvider() {
    _load();
  }

  static const _key = 'theme_mode';

  /// Scuro di partenza, come lo stile grafico scelto per l'app.
  ThemeMode _mode = ThemeMode.dark;
  ThemeMode get mode => _mode;

  Future<void> _load() async {
    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_lowVisionKey) ?? false) {
      _lowVision = true;
      notifyListeners();
    }
    final saved = ThemeMode.values.asNameMap()[preferences.getString(_key)];
    if (saved == null || saved == _mode) return;
    _mode = saved;
    notifyListeners();
  }

  static const _lowVisionKey = 'low_vision';

  /// Modalità ipovedenti: contrasto massimo e testi più grandi.
  bool _lowVision = false;
  bool get lowVision => _lowVision;

  Future<void> setLowVision(bool value) async {
    _lowVision = value;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_lowVisionKey, value);
  }

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_key, mode.name);
  }
}
