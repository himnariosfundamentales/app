import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/himnario.dart';
import 'red_web.dart';

/// Hojas de un himnario: la ruta de cada página de cada himno, y todas las
/// hojas sin repetir (una hoja puede tener el final de un himno y el inicio
/// del siguiente).
class _Hojas {
  final Map<int, List<String>> porHimno;
  final List<String> todas;

  const _Hojas(this.porHimno, this.todas);
}

/// Cada hoja es una imagen WebP dentro de la app:
/// `assets/himnarios/<himnario>/<numero>-<pagina>.webp`, o
/// `2-2_3-1.webp` si trae la página 2 del himno 2 y la 1 del himno 3. En web,
/// `rootBundle.load` hace una petición que intercepta `web/sw.js` y guarda en
/// la caché del navegador, así que "descargar" es pedir todas las hojas una
/// vez para que queden disponibles sin conexión.
class DownloadService {
  // Con 8 a la vez la descarga fue ~55% más rápida que con 4 (medido contra
  // GitHub Pages): el límite era la espera de cada petición, no la conexión.
  static const int descargasSimultaneas = 8;
  static final RegExp _parte = RegExp(r'^(\d+)-(\d+)$');

  static final Map<String, Future<_Hojas>> _hojas = {};

  static String _keyDescargaCompleta(Himnario himnario) =>
      'descarga_${himnario.id}';

  static const String _prefijoPartitura = 'mya/';
  static const String _prefijoSonido = 'sonidos/';

  /// Si la clave es de algo del reproductor (una partitura, "mya/34", o un
  /// sonido, "sonidos/piano/C4") y no de una hoja.
  static bool esParaEscuchar(String clave) =>
      clave.startsWith(_prefijoPartitura) || clave.startsWith(_prefijoSonido);

  /// Ruta del asset de una hoja ("34-1" es el himno 34, página 1), de una
  /// partitura ("mya/34") o de un sonido ("sonidos/piano/C4").
  static String rutaDe(Himnario himnario, String clave) {
    if (clave.startsWith(_prefijoSonido)) return 'assets/$clave.mp3';
    if (clave.startsWith(_prefijoPartitura)) {
      return '${himnario.carpetaPartituras}${clave.substring(_prefijoPartitura.length)}.mya';
    }
    return '${himnario.carpeta}$clave.webp';
  }

  /// Lo contrario de [rutaDe]: la clave a partir de la ruta del asset.
  static String claveDe(Himnario himnario, String ruta) {
    final String sinExtension = ruta.substring(0, ruta.lastIndexOf('.'));
    if (ruta.endsWith('.mp3')) return sinExtension.substring('assets/'.length);
    if (ruta.endsWith('.mya')) {
      return '$_prefijoPartitura${sinExtension.substring(himnario.carpetaPartituras.length)}';
    }
    return sinExtension.substring(himnario.carpeta.length);
  }

  /// Manifiesto del himnario, generado por `tool/generar_versiones.py`.
  static String rutaManifiesto(Himnario himnario) =>
      '${himnario.carpeta}versiones.json';

  static Future<bool> estaDescargado(Himnario himnario) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyDescargaCompleta(himnario)) ?? false;
  }

  static Future<void> marcarDescargaCompleta(Himnario himnario) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDescargaCompleta(himnario), true);
  }

  /// Baja todas las hojas del himnario y lo que usa el reproductor.
  /// Devuelve cuántos archivos no se pudieron descargar (0 = todo bien). Con
  /// [huellasPublicadas] ("34-1" → huella), los que ya están guardados e
  /// iguales a los publicados no se vuelven a bajar.
  static Future<int> descargar(
    Himnario himnario, {
    required void Function(int completadas, int total) onProgreso,
    Map<String, String>? huellasPublicadas,
  }) async {
    final List<String> rutas;
    try {
      rutas = await rutasPorDescargar(himnario);
    } catch (e) {
      debugPrint('No se pudo leer la lista de hojas de ${himnario.id}: $e');
      return 1;
    }
    int completadas = 0;
    int fallidas = 0;

    for (int i = 0; i < rutas.length; i += descargasSimultaneas) {
      await Future.wait(
        rutas.skip(i).take(descargasSimultaneas).map((ruta) async {
          final String url = RedWeb.urlDeAsset(ruta);
          final String? publicada = huellasPublicadas?[claveDe(himnario, ruta)];
          final bool alDia =
              publicada != null &&
              await RedWeb.huellaGuardada(url) == publicada;
          if (!alDia &&
              !await RedWeb.descargarVersionNueva(url, huella: publicada)) {
            fallidas++;
            debugPrint('No se pudo descargar $ruta');
          }
          completadas++;
          onProgreso(completadas, rutas.length);
        }),
      );
    }

    if (fallidas > 0) return fallidas;
    // Solo cuenta como descargado si todas las hojas quedaron guardadas en el
    // dispositivo (sin HTTPS, por ejemplo, el navegador no deja guardar nada).
    final Set<String> guardadas = await RedWeb.urlsGuardadas();
    final int sinGuardar = rutas
        .map((ruta) => RedWeb.urlDelSitio(RedWeb.urlDeAsset(ruta)))
        .where((url) => !guardadas.contains(url))
        .length;
    if (sinGuardar == 0) await marcarDescargaCompleta(himnario);
    return sinGuardar;
  }

  /// Rutas de todas las hojas del himnario, cada una una sola vez y en orden,
  /// como en el libro.
  static Future<List<String>> todasLasRutas(Himnario himnario) async =>
      (await _leer(himnario)).todas;

  /// Lo que se guarda al descargar el himnario: sus hojas y, si se puede
  /// escuchar, las partituras y los sonidos del reproductor.
  static Future<List<String>> rutasPorDescargar(Himnario himnario) async => [
    ...await todasLasRutas(himnario),
    if (himnario.reproducible)
      for (final String ruta in (await AssetManifest.loadFromAssetBundle(
        rootBundle,
      )).listAssets())
        if (ruta.startsWith(himnario.carpetaPartituras) ||
            ruta.startsWith('assets/$_prefijoSonido') && ruta.endsWith('.mp3'))
          ruta,
  ];

  /// Rutas de las páginas de cada himno, por número.
  static Future<Map<int, List<String>>> paginasPorHimno(
    Himnario himnario,
  ) async => (await _leer(himnario)).porHimno;

  /// Himno y página con que se nombra la hoja: "2-2_3-1" es la página 2 del
  /// himno 2 (y también la 1 del 3).
  static (int, int) lugarDe(Himnario himnario, String ruta) {
    final RegExpMatch parte = _parte.firstMatch(
      claveDe(himnario, ruta).split('_').first,
    )!;
    return (int.parse(parte[1]!), int.parse(parte[2]!));
  }

  static Future<_Hojas> _leer(Himnario himnario) async {
    final Future<_Hojas> lectura = _hojas[himnario.id] ??= _leerManifiesto(
      himnario,
    );
    try {
      return await lectura;
    } catch (_) {
      // Sin esto, un fallo (por ejemplo, sin internet la primera vez) quedaría
      // guardado y no se volvería a intentar.
      if (identical(_hojas[himnario.id], lectura)) _hojas.remove(himnario.id);
      rethrow;
    }
  }

  static Future<_Hojas> _leerManifiesto(Himnario himnario) async {
    final AssetManifest manifiesto = await AssetManifest.loadFromAssetBundle(
      rootBundle,
    );
    final Map<int, Map<int, String>> encontradas = {};
    final List<(int, int, String)> hojas = [];
    for (final String ruta in manifiesto.listAssets()) {
      if (!ruta.startsWith(himnario.carpeta) || !ruta.endsWith('.webp')) {
        continue;
      }
      final List<RegExpMatch?> partes = [
        for (final String parte in claveDe(himnario, ruta).split('_'))
          _parte.firstMatch(parte),
      ];
      if (partes.any((parte) => parte == null)) continue; // la portada
      for (final RegExpMatch? parte in partes) {
        encontradas.putIfAbsent(
          int.parse(parte![1]!),
          () => {},
        )[int.parse(parte[2]!)] = ruta;
      }
      hojas.add((
        int.parse(partes.first![1]!),
        int.parse(partes.first![2]!),
        ruta,
      ));
    }
    hojas.sort(
      (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
    );
    return _Hojas(
      encontradas.map((numero, paginas) {
        final List<int> orden = paginas.keys.toList()..sort();
        return MapEntry(numero, [for (final p in orden) paginas[p]!]);
      }),
      [for (final (_, _, String ruta) in hojas) ruta],
    );
  }

  static Future<Uint8List> obtenerPagina(String ruta) async {
    final ByteData datos = await rootBundle.load(ruta);
    return datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes);
  }
}
