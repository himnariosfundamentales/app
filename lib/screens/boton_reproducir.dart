import 'package:flutter/material.dart';

/// Círculo con el triángulo de reproducir: azul en las hojas, [gris] en
/// las portadas. No recibe toques: los atiende lo que tiene debajo o alrededor.
class BotonReproducir extends StatelessWidget {
  static const List<Color> azul = [Color(0xFFA3BCD6), Color(0xFF6D90B5)];
  static const List<Color> gris = [Color(0xFFEDEEF0), Color(0xFFCDD0D5)];

  final double lado;

  /// De la esquina superior izquierda a la inferior derecha.
  final List<Color> colores;

  final Color colorTriangulo;

  /// Qué tan oscura es la sombra: suave sobre el papel, para no distraer.
  final double sombra;

  const BotonReproducir({
    super.key,
    required this.lado,
    this.colores = azul,
    this.colorTriangulo = Colors.white,
    this.sombra = 0.22,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: lado,
        height: lado,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colores,
          ),
          border: Border.all(color: Colors.white, width: lado * 0.06),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: sombra),
              blurRadius: lado * 0.16,
              offset: Offset(0, lado * 0.05),
            ),
          ],
        ),
        child: Icon(
          Icons.play_arrow_rounded,
          size: lado * 0.68,
          color: colorTriangulo,
          semanticLabel: 'Se puede escuchar',
        ),
      ),
    );
  }
}
