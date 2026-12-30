import 'dart:convert';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:web/web.dart' as web;

import '../models/himnario.dart';
import '../models/himno.dart';
import 'red_web.dart';

// El motor que dibuja la partitura y la toca está en web/reproductor/: usa
// OpenSheetMusicDisplay y Tone.js, que solo existen en JavaScript.
extension type _Cargador(JSObject _) implements JSObject {
  external JSPromise<_Motor> preparar();
}

extension type _Motor(JSObject _) implements JSObject {
  external JSPromise montar(web.HTMLElement elemento, JSFunction alAvisar);
  external void desmontar();
  external JSPromise abrir(String direccion, String llave, String nombre);
  external void elegir(String nombre, JSAny valor);
  external void restablecer(String grupo);
  external void ponerAfinacion(String afinacion, int octava);
  external void ponerAjustes(double pixeles);
  external JSPromise reproducirOPausar();
  external void detener(bool cortarSonido);
  external void ponerAncho(double pixeles, double aspecto);
  external void ensanchar(bool si);
  external bool recorrer(int direccion);
  external void dejarTocar(bool si);
}

enum Reproduccion { detenido, sonando, pausa }

/// Los grupos de los ajustes, con los nombres de `deFabrica` en
/// web/reproductor/estado.js.
enum GrupoAjustes { tempo, sonido, queSeToca, partitura, transposicion }

enum ErrorReproductor {
  sinPartitura('Este himno todavía no se puede escuchar'),
  sinConexion(
    'No se pudo descargar la partitura. Revisa tu conexión a internet.',
  ),
  noSePudo('No se pudo abrir la partitura');

  final String mensaje;
  const ErrorReproductor(this.mensaje);
}

/// Lo que cuenta el motor cada vez que algo cambia (ver `avisar` en
/// web/reproductor/estado.js).
class EstadoReproductor {
  final Reproduccion reproduccion;

  /// "Introducción", "Estrofa 2 de 3", "Cargando los sonidos…"
  final String mensaje;

  /// El color de la parte que suena, el mismo del cursor.
  final Color? color;

  final ErrorReproductor? error;

  /// Si ya se abrió el himno y se puede tocar.
  final bool listo;

  /// Las voces del himno, como "S" o "B".
  final List<String> voces;
  final bool separaVoces;
  final bool tieneIntroduccion;

  /// Los grupos de los ajustes que no están en sus valores de siempre.
  final Set<String> _cambiados;

  final Map<String, dynamic> _opciones;

  const EstadoReproductor({
    this.reproduccion = Reproduccion.detenido,
    this.mensaje = '',
    this.color,
    this.error,
    this.listo = false,
    this.voces = const ['S', 'A', 'T', 'B'],
    this.separaVoces = false,
    this.tieneIntroduccion = false,
    this._cambiados = const {},
    this._opciones = const {},
  });

  factory EstadoReproductor.deJson(String json) {
    final Map<String, dynamic> datos = jsonDecode(json);
    final String color = datos['color'];
    return EstadoReproductor(
      reproduccion: Reproduccion.values.byName(datos['estado']),
      mensaje: datos['mensaje'],
      color: color.isEmpty
          ? null
          : Color(0xFF000000 | int.parse(color.substring(1), radix: 16)),
      error: ErrorReproductor.values.asNameMap()[datos['error']],
      listo: datos['listo'],
      voces: (datos['voces'] as List).cast<String>(),
      separaVoces: datos['separaVoces'],
      tieneIntroduccion: datos['tieneIntroduccion'],
      cambiados: (datos['cambiados'] as List).cast<String>().toSet(),
      opciones: datos['opciones'],
    );
  }

  int get tempo => (_opciones['tempo'] as num?)?.round() ?? 80;
  int get estrofas => (_opciones['estrofas'] as num?)?.round() ?? 1;
  int get octava => (_opciones['octava'] as num?)?.round() ?? 0;
  String get afinacion => _opciones['afinacion'] ?? '0';
  String get instrumento => _opciones['instrumento'] ?? 'piano';
  bool get introduccion => _opciones['introduccion'] ?? false;
  bool get libro => _opciones['libro'] ?? false;
  int get tamano => (_opciones['tamano'] as num?)?.round() ?? 100;
  bool get letra => _opciones['letra'] ?? true;
  int get volumen => (_opciones['volumen'] as num?)?.round() ?? 100;
  bool get canto => _opciones['canto'] ?? true;
  bool get metronomo => _opciones['metronomo'] ?? false;
  bool get metronomoVisible => _opciones['metronomoVisible'] ?? false;

  /// Si hay algo que restablecer en ese grupo. Lo que se toca no se cambia
  /// mientras suena.
  bool sePuedeRestablecer(GrupoAjustes grupo) =>
      _cambiados.contains(grupo.name) &&
      (grupo != GrupoAjustes.queSeToca ||
          reproduccion == Reproduccion.detenido);
  bool vozActiva(String voz) => _opciones['voces']?[voz] ?? true;
}

class ReproductorService {
  /// Con la que se desencriptan las partituras. No está en el repositorio: se
  /// da al compilar, con --dart-define.
  static const String _llave = String.fromEnvironment('LLAVE_PARTITURAS');

  final ValueNotifier<EstadoReproductor> estado = ValueNotifier(
    const EstadoReproductor(),
  );
  _Motor? _motor;
  bool _cerrado = false;
  (double, double)? _ancho;

  /// Carga el motor y lo pone en [elemento]. False si no se pudo.
  Future<bool> montar(web.HTMLElement elemento) async {
    try {
      final _Cargador cargador = _Cargador(
        await importModule(
          RedWeb.urlDelSitio('reproductor/principal.js').toJS,
        ).toDart,
      );
      final _Motor motor = await cargador.preparar().toDart;
      if (_cerrado) return false;
      _motor = motor;
      await motor.montar(elemento, _alAvisar.toJS).toDart;
      if (_cerrado) return false;
      if (_ancho case (final double ancho, final double aspecto)) {
        motor.ponerAncho(ancho, aspecto);
      }
      return true;
    } catch (e) {
      debugPrint('No se pudo cargar el reproductor: $e');
      if (!_cerrado) {
        estado.value = const EstadoReproductor(
          error: ErrorReproductor.sinConexion,
        );
      }
      return false;
    }
  }

  void _alAvisar(String json) {
    if (!_cerrado) estado.value = EstadoReproductor.deJson(json);
  }

  /// La partitura se escribe como en ese himnario: en Si♭, en Fa...
  void ponerAfinacion(Afinacion afinacion) {
    final (String escrita, int octava) = switch (afinacion) {
      Afinacion.enDo => ('0', 0),
      Afinacion.enSiBemol => ('2', 0),
      Afinacion.enFa => ('7', 0),
      Afinacion.enFaOctavaAbajo => ('7', -12),
      Afinacion.enMiBemol => ('-3', 0),
      Afinacion.enMiBemolOctavaArriba => ('-3', 12),
      Afinacion.claveDeDo => ('claveDeDo', 0),
    };
    _motor?.ponerAfinacion(escrita, octava);
  }

  Future<void> abrir(Himnario himnario, Himno himno) async {
    await _motor
        ?.abrir(
          RedWeb.urlDeAsset(himnario.rutaPartitura(himno.numero)),
          _llave,
          himno.nombre,
        )
        .toDart;
  }

  /// [nombre] es el de la opción en web/reproductor/estado.js, o una voz.
  void elegir(String nombre, JSAny valor) => _motor?.elegir(nombre, valor);

  /// Regresa ese grupo de los ajustes a sus valores de siempre.
  void restablecer(GrupoAjustes grupo) => _motor?.restablecer(grupo.name);

  /// Lo que tapan los ajustes a la derecha: el metrónomo se hace a un lado.
  void ponerAjustes(double ancho) => _motor?.ponerAjustes(ancho);

  Future<void> reproducirOPausar() async => _motor?.reproducirOPausar().toDart;

  void detener() => _motor?.detener(true);

  void ponerAncho(double ancho, double aspecto) {
    if (_ancho == (ancho, aspecto)) return;
    _ancho = (ancho, aspecto);
    _motor?.ponerAncho(ancho, aspecto);
  }

  /// Mientras se arrastra la barra del ancho, la partitura solo se estira; al
  /// soltarla se dibuja a su tamaño.
  void ensanchar(bool si) => _motor?.ensanchar(si);

  bool recorrer(int direccion) => _motor?.recorrer(direccion) ?? false;

  /// Con un menú encima, la hoja no recibe los toques.
  void dejarTocar(bool si) => _motor?.dejarTocar(si);

  void cerrar() {
    _cerrado = true;
    _motor?.desmontar();
    estado.dispose();
  }
}
