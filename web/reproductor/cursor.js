// La barra de color que sigue la música.
import { avisar, trabajo } from "./estado.js";
import { osmd } from "./partitura.js";

let ultimoT = 0; // tiempo al que se movió el cursor por última vez
export function olvidarPosicion() { ultimoT = 0; }

// cursor.next() salta las posiciones sin notas visibles, así que se avanza por tiempo.
// Con pocas voces no hay nota en cada tiempo: el cursor espera en la última que ya empezó.
let tiemposDelCursor = [];
export function moverCursor(t) {
  const anterior = ultimoT;
  ultimoT = t;
  if (trabajo.redibujando) return; // reponerCursor lo pondrá en su lugar
  const c = osmd.cursor;
  if (t < anterior) c.reset();
  const destino = tiemposDelCursor.findLast((x) => x <= t + 1e-9) ?? 0;
  while (!c.iterator.EndReached && c.iterator.CurrentEnrolledTimestamp.RealValue < destino - 1e-9) c.next();
}
// Un color por estrofa; después de la séptima se repiten. La introducción va en amarillo.
const COLORES_DE_ESTROFA = ["#33e02f", "#2f8fff", "#9a5cff", "#ff8c1a", "#12cfd0", "#ff4fa3", "#ff2020"]; // verde, azul, morado, naranja, turquesa, rosa, rojo
export const COLOR_DE_INTRODUCCION = "#f2d600"; // amarillo
export const colorDeEstrofa = (numero) => COLORES_DE_ESTROFA[(numero - 1) % COLORES_DE_ESTROFA.length];
let colorDelCursor = colorDeEstrofa(1);
export function aplicarColorDelCursor() {
  osmd.cursor.CursorOptions = { ...osmd.cursor.CursorOptions, color: colorDelCursor };
  osmd.cursor.update();
}
export function pintarCursor(color) {
  colorDelCursor = color;
  avisar({ color });
  if (!trabajo.redibujando) aplicarColorDelCursor(); // si no, se pinta al terminar de dibujar
}
export function reponerCursor() {
  const c = osmd.cursor;
  c.hide();
  c.reset();
  tiemposDelCursor = [];
  while (!c.iterator.EndReached) {
    tiemposDelCursor.push(c.iterator.CurrentEnrolledTimestamp.RealValue);
    c.next();
  }
  c.reset();
  moverCursor(ultimoT);
  c.show();
}
