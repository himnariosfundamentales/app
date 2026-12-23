import 'package:shared_preferences/shared_preferences.dart';
import '../data/catalogo.dart';
import '../models/himnario.dart';

/// La afinación elegida en la pantalla principal: se recuerda al volver a
/// abrir la app.
class AfinacionService {
  static const String _key = 'afinacion';

  /// Si la guardada ya no tiene himnarios, vuelve a Do.
  static Future<Afinacion> elegida() async {
    final prefs = await SharedPreferences.getInstance();
    final Afinacion? guardada = Afinacion.values
        .asNameMap()[prefs.getString(_key)];
    return guardada != null && Catalogo.afinaciones.contains(guardada)
        ? guardada
        : Afinacion.enDo;
  }

  static Future<void> elegir(Afinacion afinacion) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, afinacion.name);
    await prefs.setString(_keyPestana(afinacion.pestana), afinacion.name);
  }

  /// La última elegida en cada pestaña que tiene varias (la de Fa: "Fa" o
  /// "Fa 8va↓"): al volver a esa pestaña se abre la misma.
  static Future<Map<Afinacion, Afinacion>> ultimas() async {
    final prefs = await SharedPreferences.getInstance();
    final Map<String, Afinacion> porNombre = Afinacion.values.asNameMap();
    final Map<Afinacion, Afinacion> ultimas = {};
    for (final Afinacion pestana in Catalogo.pestanas) {
      final Afinacion? ultima = porNombre[prefs.getString(_keyPestana(pestana))];
      if (ultima != null && Catalogo.variantes(pestana).contains(ultima)) {
        ultimas[pestana] = ultima;
      }
    }
    return ultimas;
  }

  static String _keyPestana(Afinacion pestana) => '${_key}_${pestana.name}';
}
