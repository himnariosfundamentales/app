import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;

import '../models/himnario.dart';
import '../models/himno.dart';
import '../services/reproductor_service.dart';
import 'barra_ancho.dart';
import 'barra_reproduccion.dart';
import 'icono_ajustes.dart';
import 'panel_ajustes.dart';

/// Toca un himno mientras se sigue en la partitura. Se abre con el botón azul
/// de las hojas; la hoja mide lo mismo que en el visor.
class ReproductorScreen extends StatefulWidget {
  final Himnario himnario;
  final Himno himnoInicial;
  final ValueChanged<Himno> alCambiarHimno;

  const ReproductorScreen({
    super.key,
    required this.himnario,
    required this.himnoInicial,
    required this.alCambiarHimno,
  });

  @override
  State<ReproductorScreen> createState() => _ReproductorScreenState();
}

class _ReproductorScreenState extends State<ReproductorScreen>
    with SingleTickerProviderStateMixin {
  // Las hojas del himnario miden 2400 x 3106.
  static const double _aspecto = 2400 / 3106;
  // Lo que ocupa la barra de abajo del visor en horizontal: un botón y sus
  // márgenes. En la PC los botones son más bajos.
  static const double _barraDelVisor = kMinInteractiveDimension + 16;
  static const Duration _esperaEntreTeclas = Duration(seconds: 2);

  final ReproductorService _reproductor = ReproductorService();
  late Himno _himno = widget.himnoInicial;
  web.HTMLElement? _elemento;
  bool _montado = false;
  bool _preparando = false; // se tocó reproducir y faltan los sonidos
  double? _fraccionAncho = BarraAncho.anchoHoja;

  // El panel de ajustes: 0 cerrado, 1 abierto.
  late final AnimationController _panel = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  int? _dedo;
  Offset? _inicioDeslizamiento;
  DateTime? _ultimaTecla;

  List<Himno> get _himnos => widget.himnario.himnosReproducibles;
  int get _indice => _himnos.indexOf(_himno);

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_alTecla);
  }

  // Al girar el celular cambia si el panel tapa la hoja.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool tapa = MediaQuery.sizeOf(context).width < 600;
    _panelTapaLaHoja = tapa;
    _dejarTocar();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_alTecla);
    _reproductor.cerrar();
    _panel.dispose();
    super.dispose();
  }

  void _alCrearElemento(Object elemento) {
    _elemento = elemento as web.HTMLElement
      ..style.width = '100%'
      ..style.height = '100%';
    _montar();
  }

  Future<void> _montar() async {
    if (!await _reproductor.montar(_elemento!) || !mounted) return;
    _montado = true;
    _dejarTocar();
    _reproductor.ponerAfinacion(widget.himnario.afinacion);
    await _reproductor.abrir(widget.himnario, _himno);
  }

  void _reintentar() {
    _reproductor.estado.value = const EstadoReproductor();
    if (_montado) {
      _reproductor.abrir(widget.himnario, _himno);
    } else {
      _montar();
    }
  }

  void _avanzar(int direccion) {
    final int nuevo = _indice + direccion;
    if (nuevo < 0 || nuevo >= _himnos.length) return;
    setState(() => _himno = _himnos[nuevo]);
    widget.alCambiarHimno(_himno);
    if (_montado) _reproductor.abrir(widget.himnario, _himno);
  }

  Future<void> _reproducirOPausar() async {
    if (_preparando || !_reproductor.estado.value.listo) return;
    setState(() => _preparando = true);
    try {
      await _reproductor.reproducirOPausar();
    } finally {
      if (mounted) setState(() => _preparando = false);
    }
  }

  // Las mismas teclas y pedales que en el visor, y la barra espaciadora para
  // reproducir. Con un botón enfocado, la barra espaciadora es para él.
  bool _alTecla(KeyEvent evento) {
    if (evento is! KeyDownEvent ||
        !mounted ||
        !(ModalRoute.isCurrentOf(context) ?? false)) {
      return false;
    }
    final LogicalKeyboardKey tecla = evento.logicalKey;
    if (tecla == LogicalKeyboardKey.escape && _panel.isForwardOrCompleted) {
      _alternarPanel();
      return true;
    }
    if (tecla == LogicalKeyboardKey.space) {
      if (FocusManager.instance.primaryFocus is! FocusScopeNode) return false;
      _reproducirOPausar();
      return true;
    }
    final bool recorre =
        tecla == LogicalKeyboardKey.pageDown ||
        tecla == LogicalKeyboardKey.pageUp;
    final int direccion = switch (tecla) {
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.pageDown => 1,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.pageUp => -1,
      _ => 0,
    };
    if (direccion == 0) return false;
    // Algunos pedales mandan la misma tecla dos veces muy seguido.
    final DateTime ahora = DateTime.now();
    final DateTime? ultima = _ultimaTecla;
    if (ultima != null && ahora.difference(ultima) < _esperaEntreTeclas) {
      return true;
    }
    _ultimaTecla = ahora;
    if (!recorre || !_reproductor.recorrer(direccion)) _avanzar(direccion);
    return true;
  }

  // Deslizar a los lados cambia de himno, como en el visor.
  void _alTocar(PointerDownEvent evento) {
    _inicioDeslizamiento = _dedo == null ? evento.position : null;
    _dedo = evento.pointer;
  }

  void _alSoltar(PointerEvent evento) {
    final Offset? inicio = _inicioDeslizamiento;
    _inicioDeslizamiento = null;
    _dedo = null;
    if (inicio == null || evento is! PointerUpEvent) return;
    final Offset recorrido = evento.position - inicio;
    final double ancho = MediaQuery.sizeOf(context).width;
    if (recorrido.dx.abs() >= math.max(60.0, ancho * 0.15) &&
        recorrido.dx.abs() > recorrido.dy.abs() * 2) {
      _avanzar(recorrido.dx < 0 ? 1 : -1);
    }
  }

  Widget _construirHoja() {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final Size vista = restricciones.biggest;
        final MediaQueryData pantalla = MediaQuery.of(context);
        final bool horizontal = pantalla.size.width > pantalla.size.height;
        // Las cuentas del visor, con el alto que la hoja tiene allá: la barra de
        // abajo de aquí es más alta y no la hace más chica.
        final double altoDelVisor =
            pantalla.size.height -
            pantalla.padding.vertical -
            kToolbarHeight -
            _barraDelVisor -
            Theme.of(context).visualDensity.baseSizeAdjustment.dy;
        final double completa = math.min(vista.width, altoDelVisor * _aspecto);
        final double minimo = math.min(
          vista.width * 0.3,
          altoDelVisor * _aspecto,
        );
        final double? fraccion = _fraccionAncho;
        final double ancho = !horizontal
            ? vista.width
            : (fraccion == null ? completa : fraccion * vista.width).clamp(
                minimo,
                vista.width,
              );
        _reproductor.ponerAncho(ancho, _aspecto);
        // Con el panel abierto, la hoja se recorre a la izquierda lo que quepa
        // para que no la tape, ni a su barra. Su ancho no cambia.
        final double libre = (vista.width - ancho) / 2;
        final double recorrida =
            (_anchoPanel(vista.width) + BarraAncho.anchoToque / 2 - libre)
                .clamp(0.0, libre) *
            Curves.easeOut.transform(_panel.value);
        final double margen = libre - recorrida;
        return Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: vista.width - recorrida * 2,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _alTocar,
                onPointerUp: _alSoltar,
                onPointerCancel: _alSoltar,
                child: HtmlElementView.fromTagName(
                  tagName: 'div',
                  onElementCreated: _alCrearElemento,
                ),
              ),
            ),
            if (horizontal)
              for (final (int lado, double borde) in [
                (-1, margen),
                (1, margen + ancho),
              ])
                Positioned(
                  left: (borde - BarraAncho.anchoToque / 2).clamp(
                    0.0,
                    vista.width - BarraAncho.anchoToque,
                  ),
                  top: 0,
                  bottom: 0,
                  width: BarraAncho.anchoToque,
                  child: BarraAncho(
                    // Desde el ancho de este momento y no el que se dibujó:
                    // entre un cuadro y otro llegan varios movimientos.
                    onArrastre: (dx) => setState(() {
                      final double actual =
                          (_fraccionAncho ?? ancho / vista.width) * vista.width;
                      _fraccionAncho =
                          (actual + lado * dx * 2).clamp(minimo, vista.width) /
                          vista.width;
                    }),
                    onInicio: () => _reproductor.ensanchar(true),
                    onFin: () {
                      _reproductor.ensanchar(false);
                      BarraAncho.anchoHoja = _fraccionAncho;
                    },
                  ),
                ),
            Positioned.fill(
              child: ValueListenableBuilder(
                valueListenable: _reproductor.estado,
                builder: (context, estado, _) => _construirAviso(estado),
              ),
            ),
          ],
        );
      },
    );
  }

  // Encima de la hoja mientras no se ve.
  Widget _construirAviso(EstadoReproductor estado) {
    if (estado.listo) return const SizedBox.shrink();
    final ErrorReproductor? error = estado.error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: error == null
              ? const [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Cargando himno...'),
                ]
              : [
                  Icon(
                    error == ErrorReproductor.sinPartitura
                        ? Icons.music_off
                        : Icons.error_outline,
                    size: 64,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    error.mensaje,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (error == ErrorReproductor.sinPartitura)
                    FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.menu_book),
                      label: const Text('Ver la hoja'),
                    )
                  else
                    FilledButton.icon(
                      onPressed: _reintentar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                ],
        ),
      ),
    );
  }

  double _anchoPanel(double disponible) =>
      math.min(PanelAjustes.ancho, disponible * 0.85);

  // En el celular parado el panel tapa casi toda la hoja, que se oscurece. En lo
  // demás la rueda la sigue moviendo con el panel abierto.
  bool _panelTapaLaHoja = false;

  void _alternarPanel() {
    _panel.isForwardOrCompleted ? _panel.reverse() : _panel.forward();
    _dejarTocar();
  }

  void _dejarTocar({bool menuAbierto = false}) {
    final bool abierto = _panel.isForwardOrCompleted;
    _reproductor.dejarTocar(!menuAbierto && !(_panelTapaLaHoja && abierto));
    _reproductor.ponerAjustes(
      abierto ? _anchoPanel(MediaQuery.sizeOf(context).width) : 0,
    );
  }

  // Con el panel abierto, tocar cualquier cosa fuera de él solo lo cierra.
  Widget _cierraElPanel(Widget barra) => AnimatedBuilder(
    animation: _panel,
    builder: (context, barra) {
      final bool abierto = _panel.isForwardOrCompleted;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: abierto ? _alternarPanel : null,
        child: AbsorbPointer(absorbing: abierto, child: barra),
      );
    },
    child: barra,
  );

  List<Widget> _construirPanel(double disponible) {
    if (_panel.isDismissed) return const [];
    final double abierto = Curves.easeOut.transform(_panel.value);
    final double ancho = _anchoPanel(disponible);
    return [
      if (_panel.isForwardOrCompleted || _panelTapaLaHoja)
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _panel.isForwardOrCompleted ? _alternarPanel : null,
            child: _panelTapaLaHoja
                ? ColoredBox(
                    color: Colors.black.withValues(alpha: 0.3 * abierto),
                  )
                : null,
          ),
        ),
      Positioned(
        top: 0,
        bottom: 0,
        right: -ancho * (1 - abierto),
        width: ancho,
        child: PanelAjustes(
          reproductor: _reproductor,
          alAbrirMenu: (abierto) => _dejarTocar(menuAbierto: abierto),
          alCerrar: _alternarPanel,
        ),
      ),
    ];
  }

  // Qué parte suena, con el color del cursor; detenido, el nombre del himno.
  Widget _construirEstado(EstadoReproductor estado) {
    final bool detenido = estado.reproduccion == Reproduccion.detenido;
    final bool avisa = _preparando && estado.mensaje.isNotEmpty;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!detenido && estado.color != null) ...[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: estado.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            detenido && !avisa ? _himno.nombre : estado.mensaje,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final String etiqueta = widget.himnario.etiqueta(_himno.numero);
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: _cierraElPanel(
          AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              tooltip: 'Volver a la hoja',
              onPressed: () => Navigator.pop(context),
            ),
            title: Column(
              children: [
                Text(
                  'Himno #$etiqueta',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                ),
                ValueListenableBuilder(
                  valueListenable: _reproductor.estado,
                  builder: (context, estado, _) => _construirEstado(estado),
                ),
              ],
            ),
            centerTitle: true,
            // Que no cambie de color al recorrer los ajustes.
            notificationPredicate: (_) => false,
            actions: [
              AnimatedBuilder(
                animation: _panel,
                builder: (context, icono) => IconButton(
                  icon: icono!,
                  isSelected: _panel.isForwardOrCompleted,
                  tooltip: 'Ajustes',
                  onPressed: _alternarPanel,
                ),
                child: const IconoAjustes(),
              ),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
      body: ClipRect(
        child: AnimatedBuilder(
          animation: _panel,
          builder: (context, _) => LayoutBuilder(
            builder: (context, restricciones) => Stack(
              children: [
                Positioned.fill(child: _construirHoja()),
                ..._construirPanel(restricciones.maxWidth),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _cierraElPanel(
        ValueListenableBuilder(
          valueListenable: _reproductor.estado,
          builder: (context, estado, _) => BarraReproduccion(
            etiqueta: etiqueta,
            estado: estado,
            preparando: _preparando,
            alAnterior: _indice > 0 ? () => _avanzar(-1) : null,
            alSiguiente: _indice < _himnos.length - 1
                ? () => _avanzar(1)
                : null,
            alReproducir: _reproducirOPausar,
            alDetener: _reproductor.detener,
          ),
        ),
      ),
    );
  }
}
