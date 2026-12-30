import 'dart:ui' show Color;

import 'himno.dart';

/// En qué afinación o clave están escritas las partituras de un himnario: en
/// Do, la de siempre, transportadas para los instrumentos en Si♭, en Fa o en Mi♭, o en
/// clave de Do para viola. En Fa hay dos: [enFa] como se escribe el corno (una 5a
/// arriba de lo que suena) y [enFaOctavaAbajo] una octava más abajo, como se hizo
/// primero el Navideño. En Mi♭ también hay dos: [enMiBemol] y [enMiBemolOctavaArriba],
/// una octava más arriba.
enum Afinacion {
  enDo('Do', 'Partituras en Do: voz, piano, guitarra'),
  enSiBemol('Si♭', 'Partituras para instrumentos en Si♭: trompeta, clarinete'),
  enFa('Fa', 'Partituras para instrumentos en Fa: corno francés'),
  enFaOctavaAbajo(
    'Fa 8va↓',
    'Partituras en Fa una octava abajo: corno francés',
  ),
  enMiBemol('Mi♭', 'Partituras para instrumentos en Mi♭: clarinete contrabajo'),
  enMiBemolOctavaArriba('Mi♭ 8va↑', 'Partituras en Mi♭ una octava arriba'),
  claveDeDo('Clave de Do', 'Partituras en clave de Do: viola');

  final String nombre;
  final String descripcion;

  const Afinacion(this.nombre, this.descripcion);

  /// La pestaña del selector de la pantalla principal donde va. Las dos de Fa
  /// comparten la de [enFa] y las dos de Mi♭ la de [enMiBemol]; debajo de ella
  /// se elige entre las dos.
  Afinacion get pestana => switch (this) {
    enFaOctavaAbajo => enFa,
    enMiBemolOctavaArriba => enMiBemol,
    _ => this,
  };
}

/// Un himnario de la app. Sus hojas están en `assets/himnarios/<id>/`.
class Himnario {
  final String id;

  /// El que dice su portada. Los Navideños de todas las afinaciones se llaman
  /// igual; donde se juntan himnarios de varias, ver [nombreConAfinacion].
  final String nombre;

  /// Letra que va antes del número en el buscador general ("M11"). Vacía en
  /// el himnario principal: "11" es su himno 11. Solo se busca entre los de
  /// la misma afinación, así que basta con que no se repita dentro de una.
  final String prefijo;

  /// El principal viene incluido; los demás piden aceptar los términos antes
  /// de descargarlos.
  final bool incluido;

  /// Color de su portada: lo llevan sus números en las listas.
  final Color color;

  /// El fondo exacto de la imagen de su portada, si [color] no es igual.
  final Color? fondoPortada;

  final List<Himno> himnos;

  /// En modo libro, las hojas (por su clave, como "2-1") que llevan antes una
  /// página en blanco, para que cada una quede del lado que tiene en el libro
  /// impreso. Normalmente solo la primera, que va a la derecha como la
  /// primera página de un libro; también donde se quitó una página suelta.
  final Set<String> blancosAntes;

  /// En el inicio se ven y se buscan solo los de la afinación elegida; dentro
  /// de un himnario, los de la suya.
  final Afinacion afinacion;

  /// Si sus himnos se pueden escuchar: llevan el botón de reproducir su portada
  /// y la primera hoja de cada himno.
  final bool reproducible;

  /// El último que se puede escuchar, si a los siguientes todavía les falta su
  /// partitura.
  final int? ultimoReproducible;

  /// A qué altura empieza, en anchos de hoja, cada himno que no empieza arriba
  /// de su hoja porque la comparte con el anterior.
  final Map<int, double> inicios;

  /// Los que por su título largo llevan el botón más cerca de la orilla.
  final Set<int> titulosLargos;

  Himnario({
    required this.id,
    required this.nombre,
    required this.prefijo,
    required this.incluido,
    required this.color,
    required this.himnos,
    this.blancosAntes = const {'1-1'},
    this.afinacion = Afinacion.enDo,
    this.fondoPortada,
    this.reproducible = false,
    this.ultimoReproducible,
    this.inicios = const {},
    this.titulosLargos = const {},
  });

  String get carpeta => 'assets/himnarios/$id/';

  /// Las partituras encriptadas para el reproductor. Son las mismas para todas las
  /// afinaciones: el reproductor las transporta.
  String get carpetaPartituras =>
      'assets/himnarios/${id.split('_').first}/mya/';

  String rutaPartitura(int numero) => '$carpetaPartituras$numero.mya';

  bool sePuedeEscuchar(int numero) =>
      reproducible && numero <= (ultimoReproducible ?? numero);

  String get portada => '${carpeta}portada.webp';

  /// "Himnario Navideño Bautista (Si♭)"; en Do, solo el nombre.
  String get nombreConAfinacion =>
      afinacion == Afinacion.enDo ? nombre : '$nombre (${afinacion.nombre})';

  /// "M11" en los himnarios con letra, "11" en el principal.
  String etiqueta(int numero) => '$prefijo$numero';

  /// Dentro del himnario, "M11" busca lo mismo que "11".
  String quitarPrefijo(String texto) {
    final String limpio = texto.trim();
    if (prefijo.isEmpty ||
        !RegExp('^$prefijo\\s*\\d+\$', caseSensitive: false).hasMatch(limpio)) {
      return texto;
    }
    return limpio.substring(prefijo.length).trim();
  }

  late final List<Himno> himnosPorNumero = [...himnos]
    ..sort((a, b) => a.numero.compareTo(b.numero));

  late final List<Himno> himnosReproducibles = [
    for (final Himno himno in himnosPorNumero)
      if (sePuedeEscuchar(himno.numero)) himno,
  ];

  late final List<Himno> himnosPorNombre = [...himnos]
    ..sort((a, b) => a.claveOrden.compareTo(b.claveOrden));
}
