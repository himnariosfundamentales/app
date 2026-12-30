import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../data/catalogo.dart';
import '../models/himnario.dart';
import 'download_service.dart';
import 'red_web.dart';
import 'terminos_service.dart';

/// Huella y tamaño de una hoja, tal como los calcula
/// `tool/generar_versiones.py`.
class HojaVersion {
  final String hash;
  final int bytes;

  const HojaVersion(this.hash, this.bytes);
}

/// Contenido de `versiones.json` de un himnario: la versión general, la de
/// cada hoja ("34-1" es el himno 34, página 1) y la de lo que
/// usa el reproductor (partituras y sonidos, ver [DownloadService.rutaDe]). Eso
/// se publica aparte porque la app de antes de tenerlo lo buscaría como hojas.
class Manifiesto {
  final String version;
  final Map<String, HojaVersion> hojas;

  const Manifiesto(this.version, this.hojas);

  factory Manifiesto.desdeJson(String texto) {
    final Map<String, dynamic> datos =
        jsonDecode(texto) as Map<String, dynamic>;
    final Map<String, dynamic> archivos = {
      ...datos['archivos'] as Map<String, dynamic>,
      ...?datos['escuchar'] as Map<String, dynamic>?,
    };
    return Manifiesto(datos['version'] as String, {
      for (final MapEntry<String, dynamic> hoja in archivos.entries)
        hoja.key: HojaVersion(
          hoja.value['hash'] as String,
          hoja.value['bytes'] as int,
        ),
    });
  }

  String aJson() => jsonEncode({
    'version': version,
    'archivos': {
      for (final MapEntry<String, HojaVersion> hoja in hojas.entries)
        hoja.key: {'hash': hoja.value.hash, 'bytes': hoja.value.bytes},
    },
  });
}

class ActualizacionPendiente {
  final Himnario himnario;
  final Manifiesto remoto;
  final Manifiesto local;

  /// Hojas, partituras y sonidos por descargar: las nuevas o mejoradas y las que faltan
  /// en el dispositivo.
  final List<String> hojas;

  /// Cuántas hojas faltan en el dispositivo, sin contar lo del reproductor.
  final int faltantes;
  final List<String> eliminadas;

  const ActualizacionPendiente({
    required this.himnario,
    required this.remoto,
    required this.local,
    required this.hojas,
    required this.faltantes,
    required this.eliminadas,
  });

  int get paraEscuchar => hojas.where(DownloadService.esParaEscuchar).length;

  int get mejoradas => hojas.length - paraEscuchar - faltantes;

  int get bytes =>
      hojas.fold(0, (total, clave) => total + remoto.hojas[clave]!.bytes);
}

enum EstadoRevision { sinConexion, alDia, pendiente }

class Revision {
  final EstadoRevision estado;
  final ActualizacionPendiente? pendiente;

  const Revision(this.estado, [this.pendiente]);
}

/// Lo que hay en el dispositivo al revisar los himnarios. Se consulta una sola
/// vez para todos: son hasta veinte, con miles de archivos, y las afinaciones
/// comparten las partituras y los sonidos.
class _Guardado {
  final Set<String> _urls;
  final Map<String, Future<String?>> _huellas = {};

  _Guardado(this._urls);

  static Future<_Guardado> leer() async =>
      _Guardado(await RedWeb.urlsGuardadas());

  bool contiene(String url) => _urls.contains(RedWeb.urlDelSitio(url));

  Future<String?> huella(String url) => _huellas[url] ??= contiene(url)
      ? RedWeb.huellaGuardada(url)
      : Future.value(null);
}

class ActualizacionService {
  static String _keyManifiestoLocal(Himnario himnario) =>
      'manifiesto_hf_${himnario.id}';

  static Future<Manifiesto?> leerRemoto(Himnario himnario) async {
    final String? texto = await RedWeb.leerSinCache(
      RedWeb.urlDeAsset(DownloadService.rutaManifiesto(himnario)),
    );
    if (texto == null) return null;
    try {
      return Manifiesto.desdeJson(texto);
    } catch (_) {
      return null;
    }
  }

  static Future<void> guardarLocal(
    Himnario himnario,
    Manifiesto manifiesto,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyManifiestoLocal(himnario), manifiesto.aJson());
  }

  // Sin registro guardado (por ejemplo, quien descargó antes de que existiera
  // este sistema) se calcula la huella de las hojas que el dispositivo tiene
  // guardadas. Se guarda enseguida para no repetir el cálculo.
  static Future<Manifiesto> _leerLocal(
    Himnario himnario,
    Manifiesto remoto,
    _Guardado guardado,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final String? registro = prefs.getString(_keyManifiestoLocal(himnario));
    if (registro != null) return Manifiesto.desdeJson(registro);

    final Map<String, HojaVersion> hojas = {};
    final List<String> claves = remoto.hojas.keys.toList();
    const int tanda = DownloadService.descargasSimultaneas;
    for (int i = 0; i < claves.length; i += tanda) {
      final List<String> lote = claves.skip(i).take(tanda).toList();
      final List<String?> huellas = await Future.wait(
        lote.map((clave) => guardado.huella(_url(himnario, clave))),
      );
      for (int j = 0; j < lote.length; j++) {
        final String? huella = huellas[j];
        if (huella != null) hojas[lote[j]] = HojaVersion(huella, 0);
      }
    }
    final Manifiesto reconstruido = Manifiesto('', hojas);
    await guardarLocal(himnario, reconstruido);
    return reconstruido;
  }

  static String _url(Himnario himnario, String clave) =>
      RedWeb.urlDeAsset(DownloadService.rutaDe(himnario, clave));

  /// Revisa los himnarios que se pueden usar en este dispositivo: el
  /// principal y los que ya tienen los términos aceptados.
  static Future<Map<Himnario, Revision>> revisarTodos() async {
    final List<Himnario> himnarios = [
      for (final Himnario himnario in Catalogo.todos)
        if (await TerminosService.aceptados(himnario)) himnario,
    ];
    final List<Manifiesto?> remotos = await Future.wait(
      himnarios.map(leerRemoto),
    );
    if (remotos.every((remoto) => remoto == null)) {
      return {
        for (final Himnario himnario in himnarios)
          himnario: const Revision(EstadoRevision.sinConexion),
      };
    }
    final _Guardado guardado = await _Guardado.leer();
    final Set<String> yaPendientes = {};
    return {
      for (final (int i, Himnario himnario) in himnarios.indexed)
        himnario: await _revisar(himnario, remotos[i], guardado, yaPendientes),
    };
  }

  /// Compara las hojas del dispositivo con las publicadas y revisa que no
  /// falte ninguna de las descargadas. Las afinaciones de un himnario comparten
  /// sus partituras, y todos los sonidos: los que ya va a bajar otra ([yaPendientes]) no se repiten.
  static Future<Revision> _revisar(
    Himnario himnario,
    Manifiesto? remoto,
    _Guardado guardado,
    Set<String> yaPendientes,
  ) async {
    if (remoto == null) return const Revision(EstadoRevision.sinConexion);
    final Manifiesto local = await _leerLocal(himnario, remoto, guardado);

    final Set<String> cambiadas = {
      for (final MapEntry<String, HojaVersion> hoja in remoto.hojas.entries)
        if (local.hojas[hoja.key]?.hash != hoja.value.hash) hoja.key,
    };
    // Las que esta versión de la app todavía usa no se borran aunque ya no
    // estén publicadas: la app abierta puede ser anterior a la publicación.
    final Set<String> enUso = {
      for (final String ruta in await DownloadService.rutasPorDescargar(
        himnario,
      ))
        DownloadService.claveDe(himnario, ruta),
    };
    final List<String> eliminadas = [
      for (final String clave in local.hojas.keys)
        if (!remoto.hojas.containsKey(clave) && !enUso.contains(clave)) clave,
    ];

    if (!await DownloadService.estaDescargado(himnario)) {
      // Sin la descarga completa solo se borran las hojas viejas que se hayan
      // guardado al verlas; las nuevas bajan la próxima vez que se abran.
      // Lo del reproductor no: puede tenerlo descargado otra afinación, y el
      // service worker ya revisa las partituras cada vez que se abren.
      await _borrar(
        himnario,
        [
          ...cambiadas,
          ...eliminadas,
        ].where((clave) => !DownloadService.esParaEscuchar(clave)),
      );
      await guardarLocal(himnario, remoto);
      return const Revision(EstadoRevision.alDia);
    }

    // Lo del reproductor pudo llegar con otra afinación o al usarlo: lo que ya
    // está guardado e igual a lo publicado no se vuelve a bajar.
    final List<String> paraEscuchar = cambiadas
        .where(DownloadService.esParaEscuchar)
        .toList();
    const int tanda = DownloadService.descargasSimultaneas;
    for (int i = 0; i < paraEscuchar.length; i += tanda) {
      await Future.wait(
        paraEscuchar.skip(i).take(tanda).map((clave) async {
          final String? huella = await guardado.huella(_url(himnario, clave));
          if (huella == remoto.hojas[clave]!.hash) cambiadas.remove(clave);
        }),
      );
    }

    // El navegador puede borrar datos si el dispositivo se queda sin espacio.
    final List<String> faltantes = [
      for (final String clave in remoto.hojas.keys)
        if (!cambiadas.contains(clave) &&
            !guardado.contiene(_url(himnario, clave)))
          clave,
    ];

    final List<String> pendientes = [
      for (final String clave in [...cambiadas, ...faltantes])
        if (!DownloadService.esParaEscuchar(clave) ||
            yaPendientes.add(_url(himnario, clave)))
          clave,
    ];

    if (pendientes.isEmpty) {
      await _borrar(himnario, eliminadas);
      if (cambiadas.isEmpty && local.version != remoto.version) {
        await guardarLocal(himnario, remoto);
      }
      return const Revision(EstadoRevision.alDia);
    }
    return Revision(
      EstadoRevision.pendiente,
      ActualizacionPendiente(
        himnario: himnario,
        remoto: remoto,
        local: local,
        hojas: pendientes,
        faltantes: faltantes
            .where((clave) => !DownloadService.esParaEscuchar(clave))
            .length,
        eliminadas: eliminadas,
      ),
    );
  }

  /// Descarga las hojas pendientes. Devuelve cuántas fallaron (0 = todo bien).
  static Future<int> aplicar(
    ActualizacionPendiente pendiente, {
    required void Function(int hechas, int total) onProgreso,
  }) async {
    final Map<String, HojaVersion> descargadas = Map.of(pendiente.local.hojas);
    final List<String> hojas = pendiente.hojas;
    int hechas = 0;
    int fallidas = 0;

    const int tanda = DownloadService.descargasSimultaneas;
    for (int i = 0; i < hojas.length; i += tanda) {
      await Future.wait(
        hojas.skip(i).take(tanda).map((clave) async {
          if (await RedWeb.descargarVersionNueva(
            _url(pendiente.himnario, clave),
            huella: pendiente.remoto.hojas[clave]!.hash,
          )) {
            descargadas[clave] = pendiente.remoto.hojas[clave]!;
          } else {
            fallidas++;
          }
          hechas++;
          onProgreso(hechas, hojas.length);
        }),
      );
      // Se guarda el avance: si se corta, la próxima vez solo baja lo que faltó.
      await guardarLocal(
        pendiente.himnario,
        Manifiesto(pendiente.local.version, descargadas),
      );
    }

    if (fallidas > 0) return fallidas;
    await _borrar(pendiente.himnario, pendiente.eliminadas);
    await guardarLocal(pendiente.himnario, pendiente.remoto);
    return 0;
  }

  static Future<void> _borrar(Himnario himnario, Iterable<String> claves) =>
      RedWeb.borrarGuardados([
        for (final String clave in claves) _url(himnario, clave),
      ]);
}
