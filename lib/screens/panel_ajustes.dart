import 'package:flutter/material.dart';

import '../services/reproductor_service.dart';
import 'controles_reproductor.dart';

/// La barra de la derecha con todos los ajustes del reproductor.
class PanelAjustes extends StatelessWidget {
  static const double ancho = 320;

  final ReproductorService reproductor;
  final ValueChanged<bool> alAbrirMenu;
  final VoidCallback alCerrar;

  const PanelAjustes({
    super.key,
    required this.reproductor,
    required this.alAbrirMenu,
    required this.alCerrar,
  });

  @override
  Widget build(BuildContext context) {
    final ColorScheme colores = Theme.of(context).colorScheme;
    return Stack(
      children: [
        // La partitura es un elemento de la página y recibiría los toques y la
        // rueda aunque el panel la tape: este otro elemento los detiene.
        Positioned.fill(
          child: HtmlElementView.fromTagName(
            tagName: 'div',
            onElementCreated: (_) {},
          ),
        ),
        Positioned.fill(
          child: Material(
            color: colores.surfaceContainerLow,
            elevation: 6,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ajustes',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Cerrar los ajustes',
                        onPressed: alCerrar,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                    child: ControlesReproductor(
                      reproductor: reproductor,
                      alAbrirMenu: alAbrirMenu,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
