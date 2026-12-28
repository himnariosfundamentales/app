// El cuadro flotante del metrónomo: se arrastra a donde se quiera, se agranda de la esquina y se oculta con la ✕, sin que deje de sonar.
import { opciones, trabajo } from "./estado.js";
import { himno } from "./lectura.js";
import { aTicks } from "./tiempo.js";

const CONTENIDO = `
  <svg viewBox="0 0 120 104" aria-hidden="true">
    <path d="M46 6h28l22 92H24z" fill="#a8693a" stroke="#6d4021" stroke-width="2.5" stroke-linejoin="round"/>
    <path d="M51 14h18l14 62H37z" fill="#f7efe2"/>
    <path d="M60 18v54" stroke="#cdbfa8" stroke-width="1.5" stroke-dasharray="2 4"/>
    <g class="pendulo">
      <path d="M60 92V10" stroke="#333" stroke-width="3" stroke-linecap="round"/>
      <path d="M53 26h14l-3 13h-8z" fill="#d90000"/>
    </g>
    <path d="M32.5 78h55l5 20h-65z" fill="#8a5229"/>
    <circle cx="60" cy="92" r="3.5" fill="#f2d600"/>
  </svg>
  <div class="numeroDePulso"></div>
  <div class="puntosDePulso"></div>
  <div class="tamanoDelCuadro" title="Arrastra para cambiar el tamaño"></div>
  <button class="cerrarCuadro" type="button" title="Ocultar el metrónomo" aria-label="Ocultar el metrónomo">
    <svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"/></svg>
  </button>
`;
let cuadro = null;
const parte = (nombre) => cuadro.querySelector("." + nombre);

export function ponerMetronomo(raiz, alCerrar) {
  cuadro = document.createElement("div");
  cuadro.className = "cuadroMetronomo";
  cuadro.title = "Arrástralo a donde quieras";
  cuadro.innerHTML = CONTENIDO;
  raiz.append(cuadro);
  tamano = 1;
  // A un lado de la hoja; en pantallas angostas, abajo, para no tapar el principio.
  if (raiz.clientWidth < 700) cuadro.style.top = raiz.clientHeight - 200 + "px";
  hacerMovible();
  parte("cerrarCuadro").addEventListener("click", alCerrar);
  mostrarCuadro();
}
export function pintarCuadro(clase) { cuadro.classList.add(clase); }
export function acomodarCuadro() {
  if (cuadro && !cuadro.hidden) ponerCuadro(cuadro.offsetLeft, cuadro.offsetTop);
}

let ladoDelPendulo = 1;
function moverPendulo(grados, segundos) {
  parte("pendulo").style.transition = `transform ${segundos}s ease-in-out`;
  parte("pendulo").style.transform = `rotate(${grados}deg)`;
}
function dibujarPuntos(cuantos) {
  if (parte("puntosDePulso").childElementCount === cuantos) return;
  parte("puntosDePulso").replaceChildren(...Array.from({ length: cuantos }, () => document.createElement("i")));
}
// En cada pulso el péndulo cruza al otro lado y llega justo al siguiente.
export function mostrarPulso({ numero, cuantos, pulso, tipo, entrada = false }) {
  cuadro.classList.toggle("entrada", entrada);
  dibujarPuntos(cuantos);
  [...parte("puntosDePulso").children].forEach((punto, i) => punto.classList.toggle("activo", i === numero - 1));
  parte("numeroDePulso").textContent = numero;
  parte("numeroDePulso").classList.toggle("fuerte", tipo === "fuerte");
  ladoDelPendulo = -ladoDelPendulo;
  moverPendulo(ladoDelPendulo * 24, Tone.Ticks(aTicks(pulso)).toSeconds());
}
export function quitarArranque() {
  cuadro.classList.remove("entrada", "arranque", "arranqueDeIntroduccion");
}

export function descansarMetronomo() {
  const enEspera = trabajo.reproduciendo === "detenido" || cuadro.classList.contains("entrada");
  quitarArranque();
  cuadro.classList.toggle("entrada", enEspera);
  const primero = himno.compases[0];
  if (primero) dibujarPuntos(Math.round(primero.compas / primero.pulso));
  for (const punto of parte("puntosDePulso").children) punto.classList.remove("activo");
  parte("numeroDePulso").textContent = "";
  ladoDelPendulo = 1;
  moverPendulo(0, 0.3);
}

const TAMANO_MINIMO = 0.8, TAMANO_MAXIMO = 1.3;
let tamano = 1;
function ponerCuadro(x, y) { // siempre completo dentro de la ventana
  cuadro.style.left = Math.max(0, Math.min(x, cuadro.parentElement.clientWidth - cuadro.offsetWidth * tamano)) + "px";
  cuadro.style.top = Math.max(0, Math.min(y, cuadro.parentElement.clientHeight - cuadro.offsetHeight * tamano)) + "px";
}
function cambiarTamano(nuevo) {
  tamano = Math.max(TAMANO_MINIMO, Math.min(nuevo, TAMANO_MAXIMO));
  cuadro.style.transform = `scale(${tamano})`;
  ponerCuadro(cuadro.offsetLeft, cuadro.offsetTop);
}
export function mostrarCuadro() {
  cuadro.hidden = !(opciones.metronomo && opciones.metronomoVisible);
  if (cuadro.hidden) return;
  if (trabajo.reproduciendo !== "sonando") descansarMetronomo();
  ponerCuadro(cuadro.offsetLeft, cuadro.offsetTop);
}
function hacerMovible() {
  let agarre = null; // dónde se tomó el cuadro
  cuadro.addEventListener("pointerdown", (e) => {
    if (agarre || e.button !== 0) return;
    agarre = { id: e.pointerId, x: e.clientX - cuadro.offsetLeft, y: e.clientY - cuadro.offsetTop };
    cuadro.setPointerCapture(e.pointerId);
    cuadro.classList.add("moviendo");
  });
  cuadro.addEventListener("pointermove", (e) => {
    if (agarre?.id === e.pointerId) ponerCuadro(e.clientX - agarre.x, e.clientY - agarre.y);
  });
  for (const fin of ["pointerup", "pointercancel"]) {
    cuadro.addEventListener(fin, (e) => {
      if (agarre?.id !== e.pointerId) return;
      agarre = null;
      cuadro.classList.remove("moviendo");
    });
  }
  // Moverlo no cuenta como deslizar a otro himno.
  for (const tipo of ["pointerdown", "pointermove", "pointerup", "pointercancel"]) {
    cuadro.addEventListener(tipo, (e) => e.stopPropagation());
  }
  parte("cerrarCuadro").addEventListener("pointerdown", (e) => e.stopPropagation()); // cerrar no mueve el cuadro
  const esquina = parte("tamanoDelCuadro");
  let estiron = null; // dónde se tomó la esquina y qué tamaño tenía el cuadro
  esquina.addEventListener("pointerdown", (e) => {
    e.stopPropagation(); // la esquina cambia el tamaño, no mueve el cuadro
    if (agarre || estiron || e.button !== 0) return;
    estiron = { id: e.pointerId, x: e.clientX, y: e.clientY, tamano };
    esquina.setPointerCapture(e.pointerId);
  });
  esquina.addEventListener("pointermove", (e) => {
    if (estiron?.id !== e.pointerId) return;
    cambiarTamano(estiron.tamano + ((e.clientX - estiron.x) / cuadro.offsetWidth + (e.clientY - estiron.y) / cuadro.offsetHeight) / 2);
  });
  for (const fin of ["pointerup", "pointercancel"]) {
    esquina.addEventListener(fin, (e) => { if (estiron?.id === e.pointerId) estiron = null; });
  }
}
