import 'package:flutter/material.dart';

import '../services/reproductor_service.dart';

/// La barra de abajo del reproductor: como la del visor, dice qué himno es y
/// deja cambiarlo, con el botón grande de reproducir al centro.
class BarraReproduccion extends StatelessWidget {
  final String etiqueta;
  final EstadoReproductor estado;
  final bool preparando;
  final VoidCallback? alAnterior;
  final VoidCallback? alSiguiente;
  final VoidCallback alReproducir;
  final VoidCallback alDetener;

  const BarraReproduccion({
    super.key,
    required this.etiqueta,
    required this.estado,
    required this.preparando,
    required this.alAnterior,
    required this.alSiguiente,
    required this.alReproducir,
    required this.alDetener,
  });

  @override
  Widget build(BuildContext context) {
    final bool detenido = estado.reproduccion == Reproduccion.detenido;
    return Container(
      color: Theme.of(context).cardColor,
      padding: EdgeInsets.fromLTRB(
        0,
        8,
        0,
        8 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            onPressed: alAnterior,
            tooltip: 'Himno anterior',
          ),
          // Los dos lados miden igual para que el botón quede al centro.
          SizedBox(
            width: 76,
            child: Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          _BotonPrincipal(
            sonando: estado.reproduccion == Reproduccion.sonando,
            preparando: preparando,
            // Alrededor, el color de la parte que suena.
            aro: detenido ? null : estado.color,
            onTap: estado.listo ? alReproducir : null,
          ),
          SizedBox(
            width: 76,
            child: Center(
              heightFactor: 1,
              child: IconButton.filledTonal(
                icon: Icon(
                  Icons.stop_rounded,
                  color: detenido ? null : const Color(0xFFE5483A),
                ),
                onPressed: detenido ? null : alDetener,
                tooltip: 'Detener',
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios),
            onPressed: alSiguiente,
            tooltip: 'Himno siguiente',
          ),
        ],
      ),
    );
  }
}

class _BotonPrincipal extends StatefulWidget {
  final bool sonando;
  final bool preparando;
  final Color? aro;
  final VoidCallback? onTap;

  const _BotonPrincipal({
    required this.sonando,
    required this.preparando,
    required this.aro,
    required this.onTap,
  });

  @override
  State<_BotonPrincipal> createState() => _BotonPrincipalState();
}

class _BotonPrincipalState extends State<_BotonPrincipal>
    with SingleTickerProviderStateMixin {
  static const double _lado = 60;

  // De ▶ a ❚❚ y de regreso.
  late final AnimationController _icono = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.sonando ? 1 : 0,
  );

  @override
  void didUpdateWidget(_BotonPrincipal anterior) {
    super.didUpdateWidget(anterior);
    if (widget.sonando != anterior.sonando) {
      widget.sonando ? _icono.forward() : _icono.reverse();
    }
  }

  @override
  void dispose() {
    _icono.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool activo = widget.onTap != null;
    return Tooltip(
      message: widget.sonando ? 'Pausa' : 'Reproducir',
      child: Semantics(
        button: true,
        enabled: activo,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: _lado,
          height: _lado,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: widget.aro ?? Colors.transparent,
              width: 3,
            ),
          ),
          child: Opacity(
            opacity: activo ? 1 : 0.4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF2FCB6E), Color(0xFF0B9F4A)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0B9F4A).withValues(alpha: 0.45),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: widget.onTap,
                  child: Center(
                    child: widget.preparando
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 3,
                              color: Colors.white,
                            ),
                          )
                        : AnimatedIcon(
                            icon: AnimatedIcons.play_pause,
                            progress: _icono,
                            size: 32,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
