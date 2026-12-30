import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/material.dart';

import '../services/reproductor_service.dart';

/// Todo lo que se puede elegir en el reproductor, por grupos: a qué velocidad
/// va, qué se oye, qué partes se tocan y cómo se escribe la partitura.
class ControlesReproductor extends StatelessWidget {
  static const Map<String, String> _afinaciones = {
    '0': 'Do',
    '2': 'Si♭',
    '7': 'Fa',
    '-3': 'Mi♭',
    'claveDeDo': 'Clave de Do',
  };
  static const Map<int, String> _octavas = {
    -12: 'Baja ↓',
    0: 'Normal',
    12: 'Alta ↑',
  };
  static const Map<String, String> _instrumentos = {
    'piano': 'Piano',
    'violin': 'Violín',
    'viola': 'Viola',
    'cello': 'Violonchelo',
    'flute': 'Flauta transversal',
    'clarinet': 'Clarinete',
    'trumpet': 'Trompeta',
    'french_horn': 'Corno',
  };
  static const Map<String, String> _voces = {
    'S': 'Soprano',
    'A': 'Contralto',
    'T': 'Tenor',
    'B': 'Bajo',
    'C': 'Contracanto',
    'M': 'Melodía',
  };
  static const int _tempoMinimo = 30;
  static const int _tempoMaximo = 300;
  static const int _maximoEstrofas = 20;
  static const int _tamanoMinimo = 60;
  static const int _tamanoMaximo = 200;

  final ReproductorService reproductor;
  final ValueChanged<bool> alAbrirMenu;

  const ControlesReproductor({
    super.key,
    required this.reproductor,
    required this.alAbrirMenu,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: reproductor.estado,
      builder: (context, estado, _) {
        final bool detenido = estado.reproduccion == Reproduccion.detenido;
        void ponerTempo(int tempo) => reproductor.elegir('tempo', tempo.toJS);
        VoidCallback? restablecer(GrupoAjustes grupo) =>
            estado.sePuedeRestablecer(grupo)
            ? () => reproductor.restablecer(grupo)
            : null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            _Grupo(
              icono: Icons.speed,
              titulo: 'Tempo',
              alRestablecer: restablecer(GrupoAjustes.tempo),
              children: [
                _MenosMas(
                  valor: estado.tempo,
                  minimo: _tempoMinimo,
                  maximo: _tempoMaximo,
                  ayudaMenos: 'Más lento',
                  ayudaMas: 'Más rápido',
                  grande: true,
                  alCambiar: ponerTempo,
                ),
                _Deslizador(
                  valor: estado.tempo,
                  minimo: _tempoMinimo,
                  maximo: _tempoMaximo,
                  alCambiar: ponerTempo,
                ),
                _Interruptor(
                  nombre: 'Metrónomo',
                  activo: estado.metronomo,
                  alCambiar: (valor) =>
                      reproductor.elegir('metronomo', valor.toJS),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _Interruptor(
                    nombre: 'Visible',
                    activo: estado.metronomo && estado.metronomoVisible,
                    alCambiar: estado.metronomo
                        ? (valor) =>
                              reproductor.elegir('metronomoVisible', valor.toJS)
                        : null,
                  ),
                ),
              ],
            ),
            _Grupo(
              icono: Icons.volume_up_outlined,
              titulo: 'Sonido',
              alRestablecer: restablecer(GrupoAjustes.sonido),
              children: [
                Row(
                  children: [
                    const Text('Volumen'),
                    Expanded(
                      child: _Deslizador(
                        valor: estado.volumen,
                        minimo: 0,
                        maximo: 100,
                        alCambiar: (volumen) =>
                            reproductor.elegir('volumen', volumen.toJS),
                      ),
                    ),
                    SizedBox(
                      width: 30,
                      child: Text(
                        '${estado.volumen}',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                const _Nombre('Voces'),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final String voz in estado.voces)
                      FilterChip(
                        label: Text(_voces[voz]!),
                        selected: estado.vozActiva(voz),
                        onSelected: estado.separaVoces
                            ? (valor) => reproductor.elegir(voz, valor.toJS)
                            : null,
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                _Lista<String>(
                  nombre: 'Instrumento',
                  opciones: _instrumentos,
                  elegida: estado.instrumento,
                  alElegir: (valor) =>
                      reproductor.elegir('instrumento', valor.toJS),
                  alAbrirMenu: alAbrirMenu,
                ),
                _Interruptor(
                  nombre: 'Escuchar canto',
                  activo: estado.canto,
                  alCambiar: (valor) => reproductor.elegir('canto', valor.toJS),
                ),
              ],
            ),
            _Grupo(
              icono: Icons.repeat,
              titulo: 'Qué se toca',
              alRestablecer: restablecer(GrupoAjustes.queSeToca),
              children: [
                _Interruptor(
                  nombre: 'Introducción',
                  activo: estado.introduccion,
                  alCambiar: detenido && estado.tieneIntroduccion
                      ? (valor) =>
                            reproductor.elegir('introduccion', valor.toJS)
                      : null,
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Estrofas')),
                    _MenosMas(
                      valor: estado.estrofas,
                      minimo: 1,
                      maximo: _maximoEstrofas,
                      ayudaMenos: 'Una menos',
                      ayudaMas: 'Una más',
                      alCambiar: detenido
                          ? (cuantas) =>
                                reproductor.elegir('estrofas', cuantas.toJS)
                          : null,
                    ),
                  ],
                ),
                if (!detenido)
                  Text(
                    'Para cambiar esto, detén la música.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
            _Grupo(
              icono: Icons.music_note_outlined,
              titulo: 'Partitura',
              alRestablecer: restablecer(GrupoAjustes.partitura),
              children: [
                _Interruptor(
                  nombre: 'Ver como en el libro',
                  activo: estado.libro,
                  alCambiar: (valor) => reproductor.elegir('libro', valor.toJS),
                ),
                _Interruptor(
                  nombre: 'Ver letra',
                  activo: estado.letra,
                  alCambiar: (valor) => reproductor.elegir('letra', valor.toJS),
                ),
                // En el libro, las notas crecen con la hoja.
                if (!estado.libro)
                  Row(
                    children: [
                      const Expanded(child: Text('Tamaño de las notas')),
                      _MenosMas(
                        valor: estado.tamano,
                        minimo: _tamanoMinimo,
                        maximo: _tamanoMaximo,
                        paso: 10,
                        ayudaMenos: 'Más chicas',
                        ayudaMas: 'Más grandes',
                        alCambiar: (tamano) =>
                            reproductor.elegir('tamano', tamano.toJS),
                      ),
                    ],
                  ),
              ],
            ),
            _Grupo(
              icono: Icons.swap_vert,
              titulo: 'Transposición',
              alRestablecer: restablecer(GrupoAjustes.transposicion),
              children: [
                const _Nombre('Escrita en'),
                _Opciones<String>(
                  opciones: _afinaciones,
                  elegida: estado.afinacion,
                  alElegir: (valor) =>
                      reproductor.elegir('afinacion', valor.toJS),
                ),
                const SizedBox(height: 4),
                const _Nombre('Octava'),
                _Opciones<int>(
                  opciones: _octavas,
                  elegida: estado.octava,
                  alElegir: (valor) => reproductor.elegir('octava', valor.toJS),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _Grupo extends StatelessWidget {
  final IconData icono;
  final String titulo;

  /// Null si ya está todo en sus valores de siempre.
  final VoidCallback? alRestablecer;
  final List<Widget> children;

  const _Grupo({
    required this.icono,
    required this.titulo,
    required this.alRestablecer,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final ThemeData tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainerLowest,
        border: Border.all(color: tema.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Icon(icono, size: 20, color: tema.colorScheme.primary),
              Expanded(
                child: Text(
                  titulo,
                  style: tema.textTheme.titleSmall?.copyWith(
                    color: tema.colorScheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(8, 0),
                child: IconButton(
                  icon: const Icon(Icons.restart_alt),
                  iconSize: 20,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 36,
                    height: 36,
                  ),
                  style: const ButtonStyle(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.standard,
                  ),
                  color: tema.colorScheme.primary,
                  tooltip: 'Restablecer',
                  onPressed: alRestablecer,
                ),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

class _Nombre extends StatelessWidget {
  final String texto;

  const _Nombre(this.texto);

  @override
  Widget build(BuildContext context) =>
      Text(texto, style: Theme.of(context).textTheme.bodySmall);
}

class _Interruptor extends StatelessWidget {
  final String nombre;
  final bool activo;
  final ValueChanged<bool>? alCambiar;

  const _Interruptor({
    required this.nombre,
    required this.activo,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: alCambiar == null ? null : () => alCambiar!(!activo),
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  nombre,
                  style: alCambiar == null
                      ? TextStyle(color: Theme.of(context).disabledColor)
                      : null,
                ),
              ),
              // El foco lo lleva la fila completa.
              ExcludeFocus(
                child: Transform.scale(
                  scale: 0.8,
                  alignment: Alignment.centerRight,
                  child: Switch(value: activo, onChanged: alCambiar),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Opciones<T> extends StatelessWidget {
  final Map<T, String> opciones;
  final T elegida;
  final ValueChanged<T> alElegir;

  const _Opciones({
    required this.opciones,
    required this.elegida,
    required this.alElegir,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final MapEntry(key: valor, value: texto) in opciones.entries)
          ChoiceChip(
            label: Text(texto),
            selected: valor == elegida,
            showCheckmark: false,
            onSelected: (_) {
              if (valor != elegida) alElegir(valor);
            },
            visualDensity: VisualDensity.compact,
          ),
      ],
    );
  }
}

class _Deslizador extends StatelessWidget {
  final int valor;
  final int minimo;
  final int maximo;
  final ValueChanged<int> alCambiar;

  const _Deslizador({
    required this.valor,
    required this.minimo,
    required this.maximo,
    required this.alCambiar,
  });

  @override
  Widget build(BuildContext context) {
    // Sin foco: las flechas son para cambiar de himno.
    return ExcludeFocus(
      child: SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        ),
        child: Slider(
          min: minimo.toDouble(),
          max: maximo.toDouble(),
          value: valor.clamp(minimo, maximo).toDouble(),
          onChanged: (nuevo) {
            if (nuevo.round() != valor) alCambiar(nuevo.round());
          },
        ),
      ),
    );
  }
}

class _Lista<T> extends StatelessWidget {
  final String nombre;
  final Map<T, String> opciones;
  final T elegida;
  final ValueChanged<T> alElegir;
  final ValueChanged<bool> alAbrirMenu;

  const _Lista({
    required this.nombre,
    required this.opciones,
    required this.elegida,
    required this.alElegir,
    required this.alAbrirMenu,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: '',
      initialValue: elegida,
      position: PopupMenuPosition.under,
      onOpened: () => alAbrirMenu(true),
      onCanceled: () => alAbrirMenu(false),
      onSelected: (valor) {
        alAbrirMenu(false);
        alElegir(valor);
      },
      itemBuilder: (context) => [
        for (final MapEntry(key: valor, value: texto) in opciones.entries)
          PopupMenuItem(value: valor, height: 40, child: Text(texto)),
      ],
      child: Container(
        height: 40,
        padding: const EdgeInsets.only(left: 12, right: 6),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Text(nombre),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                opciones[elegida] ?? '',
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}

/// Un número entre − y +. Si se deja presionado, sigue cambiando.
class _MenosMas extends StatefulWidget {
  final int valor;
  final int minimo;
  final int maximo;
  final int paso;
  final String ayudaMenos;
  final String ayudaMas;
  final bool grande;
  final ValueChanged<int>? alCambiar;

  const _MenosMas({
    required this.valor,
    required this.minimo,
    required this.maximo,
    required this.ayudaMenos,
    required this.ayudaMas,
    required this.alCambiar,
    this.paso = 1,
    this.grande = false,
  });

  @override
  State<_MenosMas> createState() => _MenosMasState();
}

class _MenosMasState extends State<_MenosMas> {
  static const Duration _entreCambios = Duration(milliseconds: 80);

  Timer? _repeticion;

  @override
  void dispose() {
    _repeticion?.cancel();
    super.dispose();
  }

  bool _puede(int paso) {
    final int nuevo = widget.valor + paso;
    return widget.alCambiar != null &&
        nuevo >= widget.minimo &&
        nuevo <= widget.maximo;
  }

  void _cambiar(int paso) {
    if (_puede(paso)) {
      widget.alCambiar!(widget.valor + paso);
    } else {
      _soltar();
    }
  }

  void _dejarPresionado(int paso) {
    _soltar();
    _cambiar(paso);
    _repeticion = Timer.periodic(_entreCambios, (_) => _cambiar(paso));
  }

  void _soltar() {
    _repeticion?.cancel();
    _repeticion = null;
  }

  Widget _boton(IconData icono, String ayuda, int paso) {
    final double lado = widget.grande ? 44 : 36;
    return Listener(
      onPointerUp: (_) => _soltar(),
      onPointerCancel: (_) => _soltar(),
      child: IconButton.filledTonal(
        icon: Icon(icono, size: widget.grande ? 24 : 20, semanticLabel: ayuda),
        padding: EdgeInsets.zero,
        constraints: BoxConstraints.tightFor(width: lado, height: lado),
        style: const ButtonStyle(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.standard,
        ),
        onPressed: _puede(paso) ? () => _cambiar(paso) : null,
        onLongPress: _puede(paso) ? () => _dejarPresionado(paso) : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme letras = Theme.of(context).textTheme;
    final TextStyle? estilo = widget.grande
        ? letras.headlineMedium
        : letras.titleMedium;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: widget.grande ? MainAxisSize.max : MainAxisSize.min,
      children: [
        _boton(Icons.remove, widget.ayudaMenos, -widget.paso),
        SizedBox(
          width: widget.grande ? 96 : 40,
          child: Text(
            '${widget.valor}',
            textAlign: TextAlign.center,
            style: estilo?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        _boton(Icons.add, widget.ayudaMas, widget.paso),
      ],
    );
  }
}
