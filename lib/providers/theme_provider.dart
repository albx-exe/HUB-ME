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
    final saved = ThemeMode.values.asNameMap()[preferences.getString(_key)];
    if (saved == null || saved == _mode) return;
    _mode = saved;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_key, mode.name);
  }
}
