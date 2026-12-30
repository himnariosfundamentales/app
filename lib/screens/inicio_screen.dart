import 'dart:async';

import 'package:flutter/material.dart';
import '../data/catalogo.dart';
import '../models/himnario.dart';
import '../models/himno.dart';
import '../services/actualizacion_service.dart';
import '../services/afinacion_service.dart';
import '../services/download_service.dart';
import '../services/instalacion_web.dart';
import '../services/red_web.dart';
import '../services/terminos_service.dart';
import '../services/version_app_service.dart';
import 'ayuda_screen.dart';
import 'barra_ancho.dart';
import 'boton_reproducir.dart';
import 'descarga_ui.dart';
import 'himnario_screen.dart';
import 'progreso_ui.dart';
import 'resultado_busqueda.dart';
import 'visor_screen.dart';

/// Si un himnario se puede usar en este dispositivo y si ya funciona sin
/// internet.
class _Estado {
  final bool aceptado;
  final bool descargado;

  const _Estado(this.aceptado, this.descargado);
}

/// Pantalla principal: los himnarios de la afinación elegida (Do, Si♭...), el
/// buscador en todos ellos y el menú general (descargas, instalación y
/// ayuda).
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  final TextEditingController _busqueda = TextEditingController();
  List<HimnoEncontrado> _resultados = const [];
  Map<Himnario, _Estado> _estados = {};
  Map<Himnario, ActualizacionPendiente> _actualizaciones = {};

  // Hasta leer la guardada no se muestran los himnarios: quien usa Si♭ vería
  // pasar los de Do al abrir la app.
  Afinacion? _afinacion;

  // La última elegida en cada pestaña con varias afinaciones (la de Fa): al
  // volver a esa pestaña se abre la misma.
  Map<Afinacion, Afinacion> _ultimas = {};

  // 1 si la afinación nueva está a la derecha de la anterior en el selector,
  // -1 si está a la izquierda: de ese lado entran los himnarios al cambiar.
  int _direccion = 1;

  @override
  void initState() {
    super.initState();
    _cargarAfinacion();
    // Con unos segundos de espera ya se cargó todo lo que la app usa al abrir
    // (la lista de assets se pide al mostrar las portadas).
    unawaited(
      Future<void>.delayed(
        const Duration(seconds: 5),
        RedWeb.guardarArchivosDeLaApp,
      ),
    );
    _cargarEstados();
    _revisarActualizaciones();
  }

  // Lo que se revisa por su cuenta (al abrir la app, o tras "Verificar
  // descargas") no abre su aviso encima de otro diálogo o pantalla: queda en
  // el botón de actualización.
  bool get _sinNadaEncima => ModalRoute.of(context)?.isCurrent ?? false;

  @override
  void dispose() {
    _busqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarEstados() async {
    final Map<Himnario, _Estado> estados = {
      for (final Himnario himnario in Catalogo.todos)
        himnario: _Estado(
          await TerminosService.aceptados(himnario),
          await DownloadService.estaDescargado(himnario),
        ),
    };
    if (mounted) setState(() => _estados = estados);
  }

  static Map<Himnario, ActualizacionPendiente> _pendientes(
    Map<Himnario, Revision> revisiones,
  ) => {
    for (final MapEntry<Himnario, Revision> revision in revisiones.entries)
      if (revision.value.pendiente != null)
        revision.key: revision.value.pendiente!,
  };

  Future<void> _revisarActualizaciones() async {
    final Map<Himnario, Revision> revisiones =
        await ActualizacionService.revisarTodos();
    if (!mounted) return;
    setState(() => _actualizaciones = _pendientes(revisiones));
    if (_actualizaciones.isEmpty) return;
    // Con versión nueva de la app, su aviso ("Actualizar") baja también estas
    // hojas: no se ofrecen aparte, para que no salgan dos avisos juntos. Si se
    // elige "Después", quedan en el botón de actualización de arriba.
    if (await VersionAppService.hayVersionNueva() || !mounted) return;
    if (_sinNadaEncima) await _ofrecerActualizacion();
  }

  Future<void> _cargarAfinacion() async {
    final Afinacion afinacion = await AfinacionService.elegida();
    final Map<Afinacion, Afinacion> ultimas = await AfinacionService.ultimas();
    if (!mounted) return;
    _ultimas = ultimas;
    _cambiarAfinacion(afinacion);
  }

  void _elegirAfinacion(Afinacion afinacion) {
    final Afinacion? anterior = _afinacion;
    if (anterior != null) {
      _direccion =
          Catalogo.afinaciones.indexOf(afinacion) >=
              Catalogo.afinaciones.indexOf(anterior)
          ? 1
          : -1;
    }
    _ultimas[afinacion.pestana] = afinacion;
    unawaited(AfinacionService.elegir(afinacion));
    _cambiarAfinacion(afinacion);
  }

  // Al tocar una pestaña, o llegar a ella deslizando, se abre la afinación que
  // se eligió la última vez en ella; si no hay, la primera ("Fa").
  void _elegirPestana(Afinacion pestana) {
    final List<Afinacion> variantes = Catalogo.variantes(pestana);
    final Afinacion? ultima = _ultimas[pestana];
    _elegirAfinacion(
      ultima != null && variantes.contains(ultima) ? ultima : variantes.first,
    );
  }

  // Como al pasar páginas: deslizar el dedo hacia la izquierda trae la
  // pestaña de la derecha (Do, Si♭, Fa...) y hacia la derecha regresa. En la
  // primera y en la última solo se puede ir hacia el otro lado.
  void _deslizar(DragEndDetails detalles) {
    final Afinacion? actual = _afinacion;
    final double velocidad = detalles.primaryVelocity ?? 0;
    if (actual == null || velocidad.abs() < 300) return;
    final List<Afinacion> pestanas = Catalogo.pestanas;
    final int siguiente =
        pestanas.indexOf(actual.pestana) + (velocidad < 0 ? 1 : -1);
    if (siguiente < 0 || siguiente >= pestanas.length) return;
    _elegirPestana(pestanas[siguiente]);
  }

  // Si ya hay algo escrito, se busca de nuevo en los de la nueva afinación.
  void _cambiarAfinacion(Afinacion afinacion) {
    _afinacion = afinacion;
    _buscar(_busqueda.text);
  }

  void _buscar(String texto) {
    final Afinacion? afinacion = _afinacion;
    setState(
      () => _resultados = afinacion == null
          ? const []
          : Catalogo.buscar(texto, afinacion: afinacion),
    );
  }

  /// Abre el himnario, o directo el himno. Si el himnario pide términos y
  /// todavía no se aceptaron, primero se ofrece descargarlo.
  Future<void> _abrir(Himnario himnario, [Himno? himno]) async {
    if (!await TerminosService.aceptados(himnario)) {
      if (!mounted) return;
      final bool aceptado = await DescargaUi.descargar(context, himnario);
      await _cargarEstados();
      if (!aceptado) return;
    }
    if (!mounted) return;
    BarraAncho.anchoHoja = null;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => himno == null
            ? HimnarioScreen(himnario: himnario)
            : VisorScreen(himnario: himnario, himnoActual: himno),
      ),
    );
    // Adentro se pudo descargar otro himnario desde su buscador.
    await _cargarEstados();
  }

  Future<void> _descargar(Himnario himnario) async {
    await DescargaUi.descargar(context, himnario);
    await _cargarEstados();
  }

  PopupMenuItem<String> _opcion(String valor, IconData icono, String texto) {
    return PopupMenuItem<String>(
      value: valor,
      child: Row(
        children: [
          Icon(icono, size: 22),
          const SizedBox(width: 12),
          Text(texto),
        ],
      ),
    );
  }

  Future<void> _verificarDescargas() async {
    await _cargarEstados();
    final List<Himnario> sinDescargar = [
      for (final MapEntry<Himnario, _Estado> estado in _estados.entries)
        if (estado.value.aceptado && !estado.value.descargado) estado.key,
    ];
    if (sinDescargar.isNotEmpty && mounted) {
      final String nombres = sinDescargar
          .map((h) => h.nombreConAfinacion)
          .join(', ');
      final bool? descargar = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Verificar descargas'),
          content: Text(
            'Todavía no se ha descargado para usar sin internet: $nombres. ¿Descargar ahora?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Ahora no'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Descargar'),
            ),
          ],
        ),
      );
      if (descargar == true) {
        for (final Himnario himnario in sinDescargar) {
          if (!mounted) return;
          await DescargaUi.descargar(context, himnario);
        }
        await _cargarEstados();
      }
    }

    if (!mounted) return;
    final ScaffoldMessengerState mensajes = ScaffoldMessenger.of(context);
    mensajes.showSnackBar(
      const SnackBar(content: Text('Verificando las descargas...')),
    );
    final Map<Himnario, Revision> revisiones =
        await ActualizacionService.revisarTodos();
    if (!mounted) return;
    mensajes.hideCurrentSnackBar();
    setState(() => _actualizaciones = _pendientes(revisiones));
    if (revisiones.values.any(
      (revision) => revision.estado == EstadoRevision.sinConexion,
    )) {
      mensajes.showSnackBar(
        const SnackBar(
          content: Text(
            'Sin conexión. Conéctate a internet para verificar las descargas.',
          ),
        ),
      );
    } else if (_actualizaciones.isEmpty) {
      mensajes.showSnackBar(
        const SnackBar(
          content: Text('Los himnarios descargados están completos y al día.'),
        ),
      );
    } else if (_sinNadaEncima) {
      await _ofrecerActualizacion();
    }
  }

  Future<void> _instalarApp() async {
    final ResultadoInstalacion resultado = await InstalacionWeb.instalar();
    if (!mounted) return;
    switch (resultado) {
      case ResultadoInstalacion.aceptada:
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Instalando la app...')));
      case ResultadoInstalacion.rechazada:
        break;
      case ResultadoInstalacion.noDisponible:
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Instalar APP'),
            content: const Text(
              'Este navegador no permite instalarla desde aquí, pero puedes hacerlo desde su menú:\n\n'
              '• Android (Chrome): menú ⋮ → "Instalar aplicación" o "Agregar a la pantalla principal". '
              'Si dice "Abrir en la app", ya está instalada.\n\n'
              '• iPhone o iPad (Safari): botón Compartir → "Agregar a pantalla de inicio".',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Entendido'),
              ),
            ],
          ),
        );
    }
  }

  String _describir(ActualizacionPendiente pendiente) {
    final int mejoradas = pendiente.mejoradas;
    final int faltantes = pendiente.faltantes;
    final int paraEscuchar = pendiente.paraEscuchar;
    final List<String> partes = [
      if (mejoradas > 0)
        mejoradas == 1
            ? '1 hoja nueva o mejorada'
            : '$mejoradas hojas nuevas o mejoradas',
      if (faltantes > 0)
        faltantes == 1
            ? '1 hoja que falta en este dispositivo'
            : '$faltantes hojas que faltan en este dispositivo',
      if (paraEscuchar > 0)
        paraEscuchar == 1
            ? '1 archivo para escuchar los himnos'
            : '$paraEscuchar archivos para escuchar los himnos',
    ];
    final String lista = partes.length < 3
        ? partes.join(' y ')
        : '${partes[0]}, ${partes[1]} y ${partes[2]}';
    final double mb = pendiente.bytes / 1e6;
    final String tamano = mb < 0.1
        ? 'menos de 0.1 MB'
        : '≈${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
    return '${pendiente.himnario.nombreConAfinacion}: $lista ($tamano).';
  }

  Future<void> _ofrecerActualizacion() async {
    final List<ActualizacionPendiente> pendientes = _actualizaciones.values
        .toList();
    if (pendientes.isEmpty) return;
    final bool? aceptar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Actualización de himnarios'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final ActualizacionPendiente pendiente in pendientes)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(_describir(pendiente)),
              ),
            const Text('¿Descargar ahora?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Más tarde'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Descargar'),
          ),
        ],
      ),
    );
    if (aceptar == true && mounted) await _aplicarActualizaciones(pendientes);
  }

  Future<void> _aplicarActualizaciones(
    List<ActualizacionPendiente> pendientes,
  ) async {
    final ValueNotifier<int> hechas = ValueNotifier(0);
    final int total = pendientes.fold(
      0,
      (suma, pendiente) => suma + pendiente.hojas.length,
    );
    final DialogoProgreso progreso = DialogoProgreso.abrir(
      context,
      (context) => AlertDialog(
        title: const Text('Actualizando himnarios'),
        content: ValueListenableBuilder<int>(
          valueListenable: hechas,
          builder: (context, valor, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(value: valor / total),
              const SizedBox(height: 12),
              Text('$valor de $total archivos'),
            ],
          ),
        ),
      ),
    );

    int fallidas = 0;
    int anteriores = 0;
    for (final ActualizacionPendiente pendiente in pendientes) {
      final int base = anteriores;
      fallidas += await ActualizacionService.aplicar(
        pendiente,
        onProgreso: (valor, _) => hechas.value = base + valor,
      );
      anteriores += pendiente.hojas.length;
    }
    progreso.cerrar();
    hechas.dispose();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fallidas == 0
              ? 'Himnarios actualizados.'
              : 'No se pudieron descargar $fallidas archivos. Revisa tu conexión e inténtalo de nuevo.',
        ),
      ),
    );

    // Si algo falló, se vuelve a revisar para dejar pendiente solo lo que faltó.
    final Map<Himnario, ActualizacionPendiente> restantes = fallidas == 0
        ? {}
        : _pendientes(await ActualizacionService.revisarTodos());
    if (mounted) setState(() => _actualizaciones = restantes);
  }

  @override
  Widget build(BuildContext context) {
    final int hojasPendientes = _actualizaciones.values.fold(
      0,
      (suma, pendiente) => suma + pendiente.hojas.length,
    );
    final Afinacion? afinacion = _afinacion;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Himnarios',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: [
          // Con versión nueva de la app no sale: su "Actualizar" ya baja estas
          // hojas. Queda solo para lo que falte cuando la app está al día.
          ValueListenableBuilder<bool>(
            valueListenable: VersionAppService.versionNueva,
            builder: (context, hayVersionNueva, _) =>
                hojasPendientes > 0 && !hayVersionNueva
                ? IconButton(
                    tooltip: 'Descargar actualización',
                    onPressed: _ofrecerActualizacion,
                    icon: Badge(
                      label: Text('$hojasPendientes'),
                      child: const Icon(Icons.system_update_alt),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (opcion) => switch (opcion) {
              'actualizar_app' => VersionAppService.actualizar(
                ScaffoldMessenger.maybeOf(context),
              ),
              'instalar' => _instalarApp(),
              'ayuda' => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AyudaScreen()),
              ),
              _ => _verificarDescargas(),
            },
            itemBuilder: (context) => [
              if (VersionAppService.versionNuevaDisponible)
                _opcion(
                  'actualizar_app',
                  Icons.system_update,
                  'Actualizar APP',
                ),
              if (!InstalacionWeb.estaInstalada)
                _opcion('instalar', Icons.install_mobile, 'Instalar APP'),
              _opcion('verificar', Icons.download_done, 'Verificar descargas'),
              _opcion('ayuda', Icons.help_outline, 'Ayuda'),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _busqueda,
              onChanged: _buscar,
              decoration: InputDecoration(
                labelText: 'Buscar en todos los himnarios',
                hintText: afinacion == null
                    ? null
                    : 'Título o número: ${_ejemplos(afinacion)}',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10.0),
                ),
                suffixIcon: _busqueda.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _busqueda.clear();
                          _buscar('');
                        },
                      )
                    : null,
              ),
            ),
          ),
          if (afinacion != null) ...[
            if (Catalogo.pestanas.length > 1) _construirSelector(afinacion),
            if (Catalogo.variantes(afinacion.pestana).length > 1)
              _construirVariantes(afinacion),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragEnd: Catalogo.pestanas.length > 1
                    ? _deslizar
                    : null,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  // La que entra llega desde el lado de su afinación y la que
                  // sale se va hacia el otro.
                  transitionBuilder: (child, animacion) {
                    final bool entra = child.key == ValueKey(afinacion);
                    return FadeTransition(
                      opacity: animacion,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset((entra ? 0.25 : -0.25) * _direccion, 0),
                          end: Offset.zero,
                        ).animate(animacion),
                        child: child,
                      ),
                    );
                  },
                  child: KeyedSubtree(
                    key: ValueKey(afinacion),
                    child: _busqueda.text.trim().isEmpty
                        ? _construirHimnarios(afinacion)
                        : _construirResultados(afinacion),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // "11, N11, M11": el número solo y con la letra de los primeros himnarios.
  static String _ejemplos(Afinacion afinacion) => [
    '11',
    ...Catalogo.de(afinacion)
        .where((himnario) => himnario.prefijo.isNotEmpty)
        .take(2)
        .map((himnario) => himnario.etiqueta(11)),
  ].join(', ');

  // Sale solo con dos o más pestañas con himnarios: la de Fa se agrega al
  // catálogo con su primer himnario. "Fa" y "Fa 8va↓" van en la misma pestaña.
  Widget _construirSelector(Afinacion elegida) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    child: SegmentedButton<Afinacion>(
      // Sin palomita y achicando la letra si no cabe: en un teléfono de 360 px
      // "Clave de Do" se partía en tres renglones al elegirlo.
      showSelectedIcon: false,
      segments: [
        for (final Afinacion pestana in Catalogo.pestanas)
          ButtonSegment(
            value: pestana,
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(pestana.nombre, maxLines: 1),
            ),
            tooltip: pestana.descripcion,
          ),
      ],
      selected: {elegida.pestana},
      onSelectionChanged: (seleccion) => _elegirPestana(seleccion.first),
    ),
  );

  // Debajo de una pestaña con varias afinaciones (la de Fa: "Fa" y "Fa 8va↓"),
  // otro selector más chico para elegir entre ellas.
  Widget _construirVariantes(Afinacion elegida) => Padding(
    padding: const EdgeInsets.fromLTRB(48, 0, 48, 12),
    child: SegmentedButton<Afinacion>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        for (final Afinacion afinacion in Catalogo.variantes(elegida.pestana))
          ButtonSegment(
            value: afinacion,
            label: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(afinacion.nombre, maxLines: 1),
            ),
            tooltip: afinacion.descripcion,
          ),
      ],
      selected: {elegida},
      onSelectionChanged: (seleccion) => _elegirAfinacion(seleccion.first),
    ),
  );

  // "Un número solo busca en todos los himnarios; con N solo en el Himnario
  // Navideño Bautista, con M en el Himnario Majestuoso... y con P en el
  // Himnario Popular."
  static String _sinResultados(Afinacion afinacion) {
    final List<Himnario> conLetra = [
      for (final Himnario himnario in Catalogo.de(afinacion))
        if (himnario.prefijo.isNotEmpty) himnario,
    ];
    final List<String> letras = [
      for (final (int i, Himnario himnario) in conLetra.indexed)
        'con ${himnario.prefijo}${i == 0 ? ' solo' : ''} en ${_conArticulo(himnario.nombre)}',
    ];
    final String lista = letras.length < 2
        ? letras.join()
        : '${letras.sublist(0, letras.length - 1).join(', ')} y ${letras.last}';
    final String donde = afinacion == Afinacion.enDo
        ? 'todos los himnarios'
        : 'todos los himnarios en ${afinacion.nombre}';
    return 'No se encontró ningún himno.\nUn número solo busca en $donde${lista.isEmpty ? '' : '; $lista'}.';
  }

  // "el Himnario Bautista"; un nombre que no empiece con "Himnario" va sin
  // artículo.
  static String _conArticulo(String nombre) =>
      nombre.startsWith('Himnario ') ? 'el $nombre' : nombre;

  Widget _construirResultados(Afinacion afinacion) {
    if (_resultados.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _sinResultados(afinacion),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: _resultados.length,
      itemBuilder: (context, index) {
        final HimnoEncontrado encontrado = _resultados[index];
        return ResultadoBusqueda(
          encontrado: encontrado,
          aceptado: _estados[encontrado.himnario]?.aceptado ?? false,
          onTap: () => _abrir(encontrado.himnario, encontrado.himno),
        );
      },
    );
  }

  Widget _construirHimnarios(Afinacion afinacion) {
    final List<Himnario> himnarios = Catalogo.de(afinacion);
    return LayoutBuilder(
      builder: (context, restricciones) {
        final int columnas = (restricciones.maxWidth / 220).floor().clamp(2, 6);
        final double ancho =
            (restricciones.maxWidth - 12 * (columnas + 1)) / columnas;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columnas,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
            // La portada tiene la proporción de una hoja carta; abajo van el
            // nombre y los botones.
            mainAxisExtent: ancho * 11 / 8.5 + 150,
          ),
          itemCount: himnarios.length,
          itemBuilder: (context, index) => _construirTarjeta(himnarios[index]),
        );
      },
    );
  }

  Widget _construirTarjeta(Himnario himnario) {
    final _Estado? estado = _estados[himnario];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 8.5 / 11,
          child: Material(
            elevation: 2,
            borderRadius: BorderRadius.circular(6),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _abrir(himnario),
              child: Ink.image(
                image: AssetImage(himnario.portada),
                fit: BoxFit.cover,
                child: himnario.reproducible
                    ? _InsigniaReproducir(
                        himnario.fondoPortada ?? himnario.color,
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          himnario.nombre,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        const Spacer(),
        // Alto fijo: el botón principal queda a la misma altura en todas las
        // tarjetas, tengan uno o dos botones. En celulares y tablets cada
        // botón ocupa 48 de alto (lo mínimo para tocarlo con el dedo).
        SizedBox(
          height: 96,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (estado == null)
                const SizedBox.shrink()
              else if (!estado.aceptado)
                FilledButton.icon(
                  onPressed: () => _descargar(himnario),
                  icon: const Icon(Icons.download),
                  label: const Text('Descargar'),
                )
              else ...[
                FilledButton(
                  onPressed: () => _abrir(himnario),
                  child: const Text('Abrir'),
                ),
                if (estado.descargado)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.offline_pin, size: 18, color: Colors.green),
                        SizedBox(width: 4),
                        Text('Sin internet', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () => _descargar(himnario),
                    icon: const Icon(Icons.download, size: 18),
                    label: const Text('Descargar'),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Botón de reproducir en la esquina superior derecha de la portada: indica
/// que los himnos de ese himnario se pueden escuchar. Va encima de la imagen,
/// en proporción a su ancho.
class _InsigniaReproducir extends StatelessWidget {
  /// El de la portada, para el triángulo.
  final Color color;

  const _InsigniaReproducir(this.color);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, restricciones) {
        final double lado = restricciones.maxWidth * 0.19;
        return Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: EdgeInsets.all(lado * 0.16),
            child: BotonReproducir(
              lado: lado,
              colores: BotonReproducir.gris,
              colorTriangulo: color,
              sombra: 0.45,
            ),
          ),
        );
      },
    );
  }
}
