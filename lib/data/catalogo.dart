import 'dart:ui' show Color;

import '../models/himnario.dart';
import '../models/himno.dart';
import 'busqueda.dart';
import 'himnos_bautista.dart';
import 'himnos_celebremos.dart';
import 'himnos_gracia.dart';
import 'himnos_majestuoso.dart';
import 'himnos_majestuoso_clave_do.dart';
import 'himnos_majestuoso_fa.dart';
import 'himnos_majestuoso_fa_quinta.dart';
import 'himnos_majestuoso_mib.dart';
import 'himnos_majestuoso_mib_8va.dart';
import 'himnos_majestuoso_sib.dart';
import 'himnos_ministerio.dart';
import 'himnos_navidenno.dart';
import 'himnos_navidenno_sib.dart';
import 'himnos_navidenno_clave_do.dart';
import 'himnos_navidenno_fa.dart';
import 'himnos_navidenno_fa_quinta.dart';
import 'himnos_navidenno_mib.dart';
import 'himnos_navidenno_mib_8va.dart';
import 'himnos_popular.dart';
import 'himnos_selectas.dart';
import 'inicios_majestuoso.dart';

/// Un himno junto con el himnario al que pertenece.
class HimnoEncontrado {
  final Himnario himnario;
  final Himno himno;

  const HimnoEncontrado(this.himnario, this.himno);
}

class Catalogo {
  static const Color _fondoNavidenno = Color(0xFF0C2F0E);
  static const Color _fondoMajestuoso = Color(0xFF521318);

  static final Himnario ministerio = Himnario(
    id: 'ministerio',
    nombre: 'Himnario Ministerio Musical',
    prefijo: '',
    incluido: true,
    color: const Color(0xFF0175C2),
    himnos: himnosMinisterio,
  );

  static final Himnario navidenno = Himnario(
    id: 'navidenno',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidenno,
    reproducible: true,
  );

  /// Himnos sueltos para la orquesta, en el formato del Navideño; no piden
  /// términos de uso.
  static final Himnario selectas = Himnario(
    id: 'selectas',
    nombre: 'Himnario Partituras Selectas',
    prefijo: 'S',
    incluido: true,
    color: const Color(0xFF310E62),
    himnos: himnosSelectas,
  );

  /// El Navideño transportado para trompeta en Si♭.
  static final Himnario navidennoSib = Himnario(
    id: 'navidenno_sib',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoSib,
    afinacion: Afinacion.enSiBemol,
    reproducible: true,
  );

  /// El Navideño para corno en Fa como se escribe el corno, una 5a arriba de
  /// lo que suena.
  static final Himnario navidennoFaQuinta = Himnario(
    id: 'navidenno_fa_quinta',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoFaQuinta,
    afinacion: Afinacion.enFa,
    reproducible: true,
  );

  /// El Navideño para corno en Fa una octava abajo: una 4a abajo de lo que
  /// suena.
  static final Himnario navidennoFa = Himnario(
    id: 'navidenno_fa',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoFa,
    afinacion: Afinacion.enFaOctavaAbajo,
    reproducible: true,
  );

  /// El Navideño transportado para clarinete contrabajo en Mi♭.
  static final Himnario navidennoMib = Himnario(
    id: 'navidenno_mib',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoMib,
    afinacion: Afinacion.enMiBemol,
    reproducible: true,
  );

  /// El Navideño en Mi♭ una octava arriba.
  static final Himnario navidennoMib8va = Himnario(
    id: 'navidenno_mib_8va',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoMib8va,
    afinacion: Afinacion.enMiBemolOctavaArriba,
    reproducible: true,
  );

  /// El Navideño en clave de Do (las 4 voces, sin transportar), para viola.
  static final Himnario navidennoClaveDo = Himnario(
    id: 'navidenno_clave_do',
    nombre: 'Himnario Navideño Bautista',
    prefijo: 'N',
    incluido: true,
    color: const Color(0xFF16471B),
    fondoPortada: _fondoNavidenno,
    himnos: himnosNavidennoClaveDo,
    afinacion: Afinacion.claveDeDo,
    reproducible: true,
  );

  // Del 1 al 275 cada himno empieza en hoja nueva (el libro impreso comparte
  // hojas: el final de uno y el principio del siguiente). Para que en el modo
  // libro cada himno quede del mismo lado que en el libro y los de dos hojas
  // de frente, antes de estos va una página en blanco (usuario, 2026-12-25;
  // la regla y la lista salen de pagina.py del Majestuoso).
  // Las versiones de instrumentos tienen las mismas hojas que el piano (comprobado, 2026-12-27), así que llevan
  // las mismas.
  static const Set<String> _blancosMajestuoso = {
    '1-1', '3-1', '7-1', '16-1', '20-1', '25-1', '32-1', '34-1',
    '37-1', '41-1', '46-1', '49-1', '51-1', '57-1', '63-1', '69-1',
    '72-1', '74-1', '77-1', '81-1', '87-1', '89-1', '91-1', '95-1',
    '97-1', '101-1', '103-1', '108-1', '111-1', '113-1', '115-1',
    '117-1', '120-1', '128-1', '130-1', '132-1', '134-1', '138-1',
    '140-1', '143-1', '146-1', '156-1', '160-1', '170-1', '172-1',
    '175-1', '179-1', '182-1', '185-1', '204-1', '214-1', '216-1',
    '220-1', '222-1', '224-1', '226-1', '230-1', '232-1', '237-1',
    '242-1', '244-1', '251-1', '254-1', '263-1', '265-1',
  };

  static final Himnario majestuoso = Himnario(
    id: 'majestuoso',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuoso,
    blancosAntes: _blancosMajestuoso,
    reproducible: true,
    ultimoReproducible: 275,
    titulosLargos: titulosLargosMajestuoso,
    inicios: iniciosMajestuoso,
  );

  /// El Majestuoso transportado para trompeta en Si♭ (del 1 al 200).
  static final Himnario majestuosoSib = Himnario(
    id: 'majestuoso_sib',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoSib,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.enSiBemol,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  /// El Majestuoso transportado para corno en Fa como se escribe el corno, una
  /// 5a arriba de lo que suena (del 1 al 200).
  static final Himnario majestuosoFaQuinta = Himnario(
    id: 'majestuoso_fa_quinta',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoFaQuinta,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.enFa,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  /// El Majestuoso para corno en Fa una octava abajo, una 4a abajo de lo que
  /// suena, como el Navideño en Fa (del 1 al 200).
  static final Himnario majestuosoFa = Himnario(
    id: 'majestuoso_fa',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoFa,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.enFaOctavaAbajo,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  /// El Majestuoso transportado para clarinete contrabajo en Mi♭ (del 1 al
  /// 200).
  static final Himnario majestuosoMib = Himnario(
    id: 'majestuoso_mib',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoMib,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.enMiBemol,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  /// El Majestuoso en Mi♭ una octava arriba (del 1 al 200).
  static final Himnario majestuosoMib8va = Himnario(
    id: 'majestuoso_mib_8va',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoMib8va,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.enMiBemolOctavaArriba,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  /// El Majestuoso en clave de Do (las 4 voces, sin transportar), para viola
  /// (del 1 al 200).
  static final Himnario majestuosoClaveDo = Himnario(
    id: 'majestuoso_clave_do',
    nombre: 'Himnario Majestuoso',
    prefijo: 'M',
    incluido: false,
    color: const Color(0xFF501018),
    fondoPortada: _fondoMajestuoso,
    himnos: himnosMajestuosoClaveDo,
    blancosAntes: _blancosMajestuoso,
    afinacion: Afinacion.claveDeDo,
    reproducible: true,
    titulosLargos: titulosLargosMajestuoso,
  );

  static final Himnario gracia = Himnario(
    id: 'gracia',
    nombre: 'Himnario de Gracia',
    prefijo: 'G',
    incluido: false,
    color: const Color(0xFF1C242C),
    himnos: himnosGracia,
  );

  static final Himnario celebremos = Himnario(
    id: 'celebremos',
    nombre: 'Himnario Celebremos su Gloria',
    prefijo: 'C',
    incluido: false,
    color: const Color(0xFFB85C1E),
    himnos: himnosCelebremos,
    // La primera hoja va a la derecha, como en los otros himnarios (en el libro
    // impreso va a la izquierda, junto al 2-1, que queda donde estaba). Antes
    // de las demás había una portadilla de sección que no se incluyó.
    blancosAntes: const {
      '1-1',
      '110-1',
      '249-1',
      '268-1_269-1',
      '286-1',
      '351-1',
      '448-1',
      '543-1',
      '572-1',
      '624-1_625-1',
    },
  );

  static final Himnario bautista = Himnario(
    id: 'bautista',
    nombre: 'Himnario Bautista',
    prefijo: 'B',
    incluido: false,
    color: const Color(0xFFB2382D),
    himnos: himnosBautista,
  );

  static final Himnario popular = Himnario(
    id: 'popular',
    nombre: 'Himnario Popular',
    prefijo: 'P',
    incluido: false,
    color: const Color(0xFF358C4A),
    himnos: himnosPopular,
  );

  static final List<Himnario> todos = [
    ministerio,
    selectas,
    navidenno,
    majestuoso,
    gracia,
    celebremos,
    bautista,
    popular,
    navidennoSib,
    navidennoFaQuinta,
    navidennoFa,
    navidennoMib,
    navidennoMib8va,
    navidennoClaveDo,
    majestuosoSib,
    majestuosoFaQuinta,
    majestuosoFa,
    majestuosoMib,
    majestuosoMib8va,
    majestuosoClaveDo,
  ];

  /// Las afinaciones que tienen algún himnario, en el orden de [Afinacion].
  static final List<Afinacion> afinaciones = [
    for (final Afinacion afinacion in Afinacion.values)
      if (todos.any((himnario) => himnario.afinacion == afinacion)) afinacion,
  ];

  /// Las pestañas del selector, en el mismo orden: una por afinación, salvo las
  /// dos de Fa, que van juntas en la de Fa ([Afinacion.pestana]).
  static final List<Afinacion> pestanas = [
    ...{for (final Afinacion afinacion in afinaciones) afinacion.pestana},
  ];

  /// Las afinaciones con himnarios de una pestaña: en la de Fa, "Fa" y
  /// "Fa 8va↓"; en las demás, solo ella.
  static List<Afinacion> variantes(Afinacion pestana) => [
    for (final Afinacion afinacion in afinaciones)
      if (afinacion.pestana == pestana) afinacion,
  ];

  static List<Himnario> de(Afinacion afinacion) => [
    for (final Himnario himnario in todos)
      if (himnario.afinacion == afinacion) himnario,
  ];

  // Número solo ("11") o con la letra de un himnario ("M11", "g 11").
  static final RegExp _numeroConLetra = RegExp(r'^([a-zA-Z]?)\s*(\d+)$');

  /// Búsqueda en los himnarios de [afinacion]. Un número solo busca en todos
  /// ellos y con letra solo en ese himnario ("M11" es el 11 de Himnos
  /// Majestuosos); los exactos van primero (el 11, M11, G11... antes que el
  /// 110 o el 211). Un texto busca en los títulos de todos, ordenados por
  /// nombre o, con [porNumero], por número.
  ///
  /// Dentro de un himnario ([actual]) sus himnos van primero; con un número,
  /// primero entre los exactos y luego entre los demás.
  static List<HimnoEncontrado> buscar(
    String texto, {
    required Afinacion afinacion,
    Himnario? actual,
    bool porNumero = false,
  }) {
    final String consulta = texto.trim();
    if (consulta.isEmpty) return const [];

    final List<Himnario> himnarios = de(afinacion);
    final RegExpMatch? numero = _numeroConLetra.firstMatch(consulta);
    if (numero == null) {
      return _suyosPrimero([
        for (final Himnario himnario in himnarios)
          for (final Himno himno in buscarEn(
            consulta,
            porNumero ? himnario.himnosPorNumero : himnario.himnosPorNombre,
          ))
            HimnoEncontrado(himnario, himno),
      ], actual);
    }

    final String letra = numero[1]!.toUpperCase();
    // Una letra que no es de ningún himnario ("X11"): no hay resultados.
    final List<HimnoEncontrado> encontrados = [
      for (final Himnario himnario in himnarios)
        if (letra.isEmpty || himnario.prefijo == letra)
          ..._porNumero(himnario, numero[2]!),
    ];
    final int? exacto = int.tryParse(numero[2]!);
    return [
      ..._suyosPrimero(
        encontrados.where((encontrado) => encontrado.himno.numero == exacto),
        actual,
      ),
      ..._suyosPrimero(
        encontrados.where((encontrado) => encontrado.himno.numero != exacto),
        actual,
      ),
    ];
  }

  // Los de [actual] primero; sin él, en el orden en que vienen.
  static List<HimnoEncontrado> _suyosPrimero(
    Iterable<HimnoEncontrado> lista,
    Himnario? actual,
  ) => [
    ...lista.where((encontrado) => encontrado.himnario == actual),
    ...lista.where((encontrado) => encontrado.himnario != actual),
  ];

  // Los de [himnario] cuyo número contiene [digitos], el exacto primero.
  static List<HimnoEncontrado> _porNumero(Himnario himnario, String digitos) =>
      [
        for (final Himno himno in buscarEn(digitos, himnario.himnosPorNumero))
          if (himno.numero.toString().contains(digitos))
            HimnoEncontrado(himnario, himno),
      ];
}
