import 'package:flutter/material.dart';

/// Barra lateral para ajustar el ancho de la hoja en horizontal: una línea
/// fina con una agarradera en el centro, y una zona de toque más ancha.
class BarraAncho extends StatelessWidget {
  /// Ancho de la zona de toque.
  static const double anchoToque = 36;

  /// Donde se guarda qué parte del ancho de la pantalla ocupa la hoja: es la
  /// misma en el visor y en el reproductor.
  static const String keyAnchoHoja = 'ancho_hoja_horizontal';

  final void Function(double dx) onArrastre;
  final VoidCallback onFin;

  /// Si lo que queda debajo también recibe los toques. En el visor del celular
  /// acostado la hoja es angosta y la barra cubre el botón de reproducir.
  final bool dejaPasar;

  const BarraAncho({
    super.key,
    required this.onArrastre,
    required this.onFin,
    this.dejaPasar = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).colorScheme.outline;
    final HitTestBehavior toques = dejaPasar
        ? HitTestBehavior.translucent
        : HitTestBehavior.opaque;
    return MouseRegion(
      hitTestBehavior: toques,
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: toques,
        onHorizontalDragUpdate: (detalles) => onArrastre(detalles.delta.dx),
        onHorizontalDragEnd: (_) => onFin(),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(width: 1.5, color: color.withValues(alpha: 0.35)),
            Container(
              width: 8,
              height: 64,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
