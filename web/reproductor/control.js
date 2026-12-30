// Junta las piezas: abre himnos, atiende lo que se elige en la app y toca.
import { avisar, deFabrica, escuchar, estado, opciones, trabajo } from "./estado.js";
import {
  abrirVoces, conClaveDeDo, enClaveDeDo, leerXml, partituraPorVoces, TODAS, todasLasVoces,
  vocesDeLaPartitura, vozActiva, xmlDeVocesActivas,
} from "./voces.js";
import {
  dibujar, dibujarTransportada, leerNumero, olvidarAncho, osmd, prepararHoja, quitarCreditos, soltarHoja, tituloActual,
  acomodarMarcas,
} from "./partitura.js";
import { COLOR_DE_INTRODUCCION, colorDeEstrofa, moverCursor, olvidarPosicion, pintarCursor, reponerCursor } from "./cursor.js";
import { cuentaDeEntrada, duracionActiva, himno, leerHimno, pulsosDeEnlace, pulsosDelCompas } from "./lectura.js";
import { cambiarInstrumento, clic, CLICS, coro, instrumento, prepararCoro, ponerVolumen } from "./sonidos.js";
import {
  acomodarCuadro, descansarMetronomo, mostrarCuadro, mostrarPulso, pintarCuadro, ponerMetronomo, quitarArranque, quitarMetronomo,
} from "./metronomo.js";
import { aTicks, dibujo, transporte } from "./tiempo.js";
import { descifrar } from "./cifrado.js";
import { ponerFoto, quitarFoto } from "./foto.js";
import { leerMarcas, tramosDeEstrofa } from "./recorrido.js";

let raiz = null; // lo que ocupa el reproductor en la pantalla: la hoja, que se desplaza
let hoja = null;
let vigia = null;
let partituraXml = ""; // el himno abierto, completo

export async function montar(elemento, alAvisar) {
  desmontar();
  await alVerse(elemento);
  escuchar(alAvisar);
  raiz = elemento;
  raiz.classList.add("reproductor");
  const mesa = document.createElement("div");
  mesa.className = "mesa";
  hoja = document.createElement("div");
  hoja.className = "hoja";
  mesa.append(hoja);
  raiz.append(mesa);
  // Flutter detiene la rueda del ratón en toda la página; aquí mueve la hoja.
  mesa.addEventListener("wheel", (e) => e.stopPropagation(), { passive: true });
  prepararHoja(hoja);
  ponerMetronomo(raiz, () => elegir("metronomoVisible", false));
  if (opciones.canto) prepararCoro();
  vigia = new ResizeObserver(alCambiarTamano);
  vigia.observe(raiz);
  vigia.observe(hoja);
}
// Flutter crea el elemento antes de ponerlo en la página.
function alVerse(elemento) {
  return new Promise((resolve) => {
    const observador = new ResizeObserver(() => {
      if (!elemento.clientWidth) return;
      observador.disconnect();
      resolve();
    });
    observador.observe(elemento);
  });
}
export function desmontar() {
  if (!raiz) return;
  escuchar(null);
  dibujoActual++; // lo que se esté abriendo ya no importa
  transporte.stop();
  transporte.cancel();
  instrumento.releaseAll();
  coro?.releaseAll();
  trabajo.reproduciendo = "detenido";
  trabajo.redibujando = trabajo.cargando = false;
  clearTimeout(esperaRedibujo);
  vigia.disconnect();
  soltarHoja();
  quitarMetronomo();
  raiz.replaceChildren();
  partituraXml = "";
  raiz = hoja = vigia = null;
  ensanchando = false;
  quitarFoto();
}

// La hoja mide al menos el alto de una página del himnario.
export function ponerAncho(pixeles, aspecto) {
  if (!hoja) return;
  hoja.style.width = pixeles + "px";
  hoja.style.minHeight = pixeles / aspecto + "px";
}
// Recorre la hoja casi una pantalla. Devuelve si había hacia dónde.
export function recorrer(direccion) {
  const mesa = hoja?.parentElement;
  if (!mesa) return false;
  const antes = mesa.scrollTop;
  mesa.scrollTop += direccion * mesa.clientHeight * 0.9;
  return Math.abs(mesa.scrollTop - antes) > 1;
}
// El ancho que tapan los ajustes de la app.
export { apartarCuadro as ponerAjustes } from "./metronomo.js";
// Con un menú de la app encima, los toques son para él.
export function dejarTocar(si) { raiz?.style.setProperty("pointer-events", si ? "" : "none"); }

// Mientras se ensancha, el dibujo del libro se estira como si fuera una imagen y el otro se queda al centro; al soltar la barra
// se dibuja otra vez, a su tamaño o con los compases que ya quepan.
let anchoDibujado = 0;
let ensanchando = false;
export function ensanchar(si) {
  ensanchando = si;
  if (!hoja) return;
  hoja.classList.toggle("ensanchando", si);
  const dibujado = hoja.firstElementChild;
  if (dibujado) dibujado.style.width = si && anchoDibujado ? anchoDibujado + "px" : ""; // que no se acomode en cada paso
  clearTimeout(esperaRedibujo);
  if (si) {
    if (opciones.libro) ponerFoto(dibujado?.querySelector("svg"));
  } else {
    quitarFoto();
    esperaRedibujo = setTimeout(redibujarAlAncho, 50);
  }
}
let esperaRedibujo;
function alCambiarTamano() {
  acomodarCuadro();
  const dibujado = hoja.firstElementChild;
  if (!dibujado || !anchoDibujado || hoja.clientWidth === anchoDibujado) return;
  dibujado.style.transform = opciones.libro
    ? `scale(${hoja.clientWidth / anchoDibujado})` : `translateX(${(hoja.clientWidth - anchoDibujado) / 2}px)`;
  dibujado.style.transformOrigin = "0 0";
  clearTimeout(esperaRedibujo);
  if (!ensanchando) esperaRedibujo = setTimeout(redibujarAlAncho, 200);
}
function redibujarAlAncho() {
  if (!hoja || hoja.clientWidth === anchoDibujado || trabajo.redibujando || !osmd?.IsReadyToRender()) return;
  if (opciones.libro) {
    dibujar();
    alTerminarDeDibujar();
    return;
  }
  const mesa = hoja.parentElement;
  const altura = mesa.scrollTop / mesa.scrollHeight;
  dibujarTodo();
  reponerCursor();
  if (trabajo.reproduciendo === "detenido") mesa.scrollTop = altura * mesa.scrollHeight;
}
function alTerminarDeDibujar() {
  quitarFoto();
  anchoDibujado = hoja.clientWidth;
  if (hoja.firstElementChild) hoja.firstElementChild.style.transform = "";
}

function dibujarTodo() {
  dibujarTransportada();
  alTerminarDeDibujar();
}
function cambiarTransporte() {
  if (partituraXml && enClaveDeDo() !== claveDeDoDibujada) {
    mostrarVoces();
    return;
  }
  if (!partituraXml || trabajo.redibujando || !osmd?.IsReadyToRender()) return; // si se está redibujando, ya saldrá con lo elegido
  dibujarTodo();
  reponerCursor();
}
function xmlParaDibujar() {
  const xml = partituraPorVoces && !todasLasVoces() ? xmlDeVocesActivas() : partituraXml;
  return enClaveDeDo() ? conClaveDeDo(xml) : xml;
}

// Vuelve a dibujar con las voces activas; el sonido cambia al instante porque cada nota pregunta por sus voces al sonar.
let dibujoActual = 0;
let claveDeDoDibujada = false;
async function mostrarVoces() {
  if (trabajo.cargando) return;
  claveDeDoDibujada = enClaveDeDo();
  const este = ++dibujoActual;
  trabajo.redibujando = true;
  try {
    await osmd.load(xmlParaDibujar());
    acomodarMarcas();
  } catch (error) {
    if (este === dibujoActual) {
      trabajo.redibujando = false;
      estado("No se pudo dibujar la partitura: " + error.message);
    }
    return;
  }
  if (este !== dibujoActual) return;
  quitarCreditos();
  dibujarTodo();
  trabajo.redibujando = false;
  reponerCursor();
}

// Lo que MuseScore escribe y OSMD no entiende: negritas y cursivas dentro del texto ("<b>Fine</b>"), símbolos de su propia letra
// y silencios marcados a más de una octava de su pentagrama.
const sinFormato = (xml) => xml.replace(/&lt;\/?[biu]&gt;|[\uE000-\uF8FF]\s*/g, "")
  .replace(/<display-step>.<\/display-step>\s*<display-octave>[016-9]<\/display-octave>/g, "");

// Abre el himno de [direccion], que está encriptado (ver cifrado.js). Si no hay archivo, la app recibe el error "sinPartitura".
export async function abrir(direccion, llave, nombre) {
  if (trabajo.reproduciendo !== "detenido") detener(true);
  const este = ++dibujoActual;
  trabajo.redibujando = true;
  trabajo.cargando = true;
  raiz.style.visibility = "hidden"; // la app muestra que está cargando, o por qué no se pudo
  partituraXml = ""; // mientras no abra, los controles no tienen qué dibujar
  abrirVoces("");
  avisar({ listo: false, error: "", mensaje: "Cargando partitura…" });
  try {
    const respuesta = await fetch(direccion).catch(() => null);
    if (este !== dibujoActual) return;
    if (!respuesta?.ok) throw new Error(respuesta?.status === 404 ? "sinPartitura" : "sinConexion");
    const xml = sinFormato(await leerXml(await descifrar(await respuesta.arrayBuffer(), direccion, llave)));
    if (este !== dibujoActual) return;
    await osmd.load(xml, nombre);
    acomodarMarcas();
    if (este !== dibujoActual) return;
    partituraXml = xml;
    leerNumero(xml);
    leerMarcas(xml);
    abrirVoces(xml);
    olvidarAncho();
    quitarCreditos();
    dibujarTodo();
  } catch (error) {
    if (este !== dibujoActual) return;
    trabajo.redibujando = trabajo.cargando = false;
    if (!["sinPartitura", "sinConexion"].includes(error.message)) console.error("No se pudo abrir " + nombre, error);
    avisar({ error: ["sinPartitura", "sinConexion"].includes(error.message) ? error.message : "noSePudo", mensaje: "" });
    return;
  }
  trabajo.redibujando = false;
  const voces = vocesDeLaPartitura();
  if (!voces.some(vozActiva)) voces.forEach((voz) => { opciones.voces[voz] = true; }); // la única activa no está en este himno
  leerHimno();
  deFabrica.queSeToca = { introduccion: himno.intro.length > 0, estrofas: himno.estrofas };
  Object.assign(opciones, deFabrica.queSeToca);
  ponerEstado("detenido");
  deFabrica.tempo.tempo = osmd.Sheet.HasBPMInfo ? Math.round(osmd.Sheet.DefaultStartTempoInBpm) : 80;
  ponerTempo(deFabrica.tempo.tempo);
  olvidarPosicion();
  reponerCursor();
  pintarCursor(colorInicial());
  trabajo.cargando = false;
  claveDeDoDibujada = false;
  if (enClaveDeDo() || (partituraPorVoces && !todasLasVoces())) await mostrarVoces();
  if (!hoja || trabajo.cargando) return; // se salió o ya se está abriendo otro
  hoja.parentElement.scrollTop = 0;
  raiz.style.visibility = "";
  avisar({
    listo: true, mensaje: "", voces, separaVoces: Boolean(partituraPorVoces), tieneIntroduccion: himno.intro.length > 0,
  });
}

// Lo que se cambia en los controles de la app.
export function elegir(nombre, valor) {
  if (TODAS.includes(nombre)) {
    opciones.voces[nombre] = valor;
    if (!vocesDeLaPartitura().some(vozActiva)) opciones.voces[nombre] = true; // siempre queda al menos una
    else if (partituraPorVoces) mostrarVoces();
  } else if (nombre === "tempo") ponerTempo(valor);
  else {
    opciones[nombre] = valor;
    if (["afinacion", "octava", "letra", "libro", "tamano"].includes(nombre)) cambiarTransporte();
    if (nombre === "volumen") ponerVolumen(valor);
    if (nombre === "instrumento") cambiarInstrumento().then(() => avisar());
    if (["metronomo", "metronomoVisible"].includes(nombre)) mostrarCuadro();
    if (nombre === "introduccion" && himno.pasos.length) pintarCursor(colorInicial());
    if (nombre === "canto") {
      if (valor) prepararCoro();
      else coro?.releaseAll();
    }
  }
  avisar();
}

// Cómo se escribe la partitura en el himnario abierto: en Si♭, en Fa...
export function ponerAfinacion(afinacion, octava) {
  Object.assign(deFabrica.transposicion, { afinacion, octava });
  Object.assign(opciones, { afinacion, octava });
  cambiarTransporte();
  avisar();
}

// Regresa un grupo de los ajustes a sus valores de siempre.
export function restablecer(grupo) {
  if (grupo === "queSeToca" && trabajo.reproduciendo !== "detenido") return;
  const faltanVoces = Object.values(opciones.voces).includes(false);
  Object.assign(opciones, structuredClone(deFabrica[grupo]));
  if (grupo === "tempo") {
    ponerTempo(opciones.tempo);
    mostrarCuadro();
  } else if (grupo === "sonido") {
    ponerVolumen(opciones.volumen);
    if (faltanVoces && partituraPorVoces) mostrarVoces();
    if (opciones.canto) prepararCoro();
    cambiarInstrumento().then(() => avisar());
  } else if (grupo === "partitura" || grupo === "transposicion") cambiarTransporte();
  else if (himno.pasos.length) pintarCursor(colorInicial());
  avisar();
}

const colorInicial = () => armarPrograma()[0].color; // detenido, el cursor ya tiene el color de lo primero que sonará
function armarPrograma() {
  const partes = [];
  if (opciones.introduccion) {
    for (const tramo of himno.intro) partes.push({ ...tramo, nombre: "Introducción", color: COLOR_DE_INTRODUCCION, conCanto: false });
  }
  const estrofas = Math.max(1, Math.round(opciones.estrofas) || 1);
  for (let i = 1; i <= estrofas; i++) {
    for (const [primero, ultimo] of tramosDeEstrofa(i, estrofas)) {
      const hasta = himno.compases[ultimo + 1]?.inicio ?? himno.fin;
      const inicio = himno.compases[primero].inicio;
      const desde = himno.introPropia ? Math.max(inicio, himno.canta) : inicio;
      partes.push({ desde, hasta, nombre: `Estrofa ${i} de ${estrofas}`, color: colorDeEstrofa(i), conCanto: true });
    }
  }
  return partes;
}

function programar() {
  transporte.cancel();
  transporte.position = 0;
  let inicio = 0; // dónde empieza cada parte dentro del programa, en redondas
  const clics = [];
  const programarClic = (t, p) => {
    clics.push(t);
    transporte.schedule((hora) => {
      if (!opciones.metronomo) return;
      clic.triggerAttackRelease(CLICS[p.tipo].nota, 0.05, hora, CLICS[p.tipo].fuerza);
      dibujo.schedule(() => { if (trabajo.reproduciendo === "sonando") mostrarPulso(p); }, hora);
    }, aTicks(t) + "i");
  };
  const partes = armarPrograma();
  moverCursor(partes[0].desde);
  pintarCursor(partes[0].color);
  if (opciones.metronomo) {
    const cuenta = cuentaDeEntrada(partes[0].desde);
    for (const p of cuenta.pulsos) programarClic(p.en, p);
    inicio = cuenta.duracion;
    estado("Compás de entrada");
  }
  const arranques = []; // dónde empiezan la introducción y la primera estrofa
  for (const parte of partes) {
    const clase = parte.conCanto ? "arranque" : "arranqueDeIntroduccion";
    if (!arranques.some((a) => a.clase === clase)) arranques.push({ t: inicio, clase });
    const desplazamiento = inicio - parte.desde;
    for (const c of himno.compases) {
      for (const p of pulsosDelCompas(c, c.entra, c.entra + c.duracion)) {
        const t = c.inicio + p.en - c.entra;
        if (t >= parte.desde - 1e-9 && t < parte.hasta - 1e-9) programarClic(t + desplazamiento, p);
      }
    }
    transporte.schedule((hora) => dibujo.schedule(() => {
      estado(parte.nombre);
      pintarCursor(parte.color);
    }, hora), aTicks(inicio) + "i");
    for (const paso of himno.pasos) {
      if (paso.t < parte.desde - 1e-9 || paso.t >= parte.hasta - 1e-9) continue;
      transporte.schedule((hora) => {
        const cantaElCoro = parte.conCanto && opciones.canto && coro?.loaded;
        for (const n of paso.notas) {
          const duracion = duracionActiva(n);
          if (!duracion) continue;
          const segundos = Tone.Ticks(aTicks(Math.min(duracion, parte.hasta - paso.t))).toSeconds();
          instrumento.triggerAttackRelease(n.nota, segundos, hora, 0.7);
          if (cantaElCoro) coro.triggerAttackRelease(n.nota, segundos, hora, 0.8);
        }
        dibujo.schedule(() => moverCursor(paso.t), hora);
      }, aTicks(paso.t + desplazamiento) + "i");
    }
    inicio += parte.hasta - parte.desde;
    const siguiente = partes[partes.indexOf(parte) + 1];
    if (siguiente && opciones.metronomo) {
      const enlace = pulsosDeEnlace(parte.hasta, siguiente.desde);
      for (const p of enlace.pulsos) programarClic(inicio + p.en, p);
      inicio += enlace.duracion;
    }
  }
  // El cuadro del metrónomo se pinta de amarillo al empezar la introducción y de verde al empezar la melodía; vuelve a blanco en el pulso siguiente.
  const pintarArranque = (t, clase) => transporte.schedule((hora) => dibujo.schedule(() => {
    quitarArranque();
    if (clase && trabajo.reproduciendo === "sonando") pintarCuadro(clase);
  }, hora), aTicks(t) + "i");
  for (const { t, clase } of arranques) {
    pintarArranque(t, clase);
    pintarArranque(Math.min(inicio, ...clics.filter((c) => c > t + 1e-9)), null);
  }
  transporte.schedule((hora) => dibujo.schedule(() => detener(false), hora), aTicks(inicio) + "i");
}


function ponerEstado(nuevo) {
  trabajo.reproduciendo = nuevo;
  if (nuevo !== "sonando") descansarMetronomo();
  avisar();
}

export async function reproducirOPausar() {
  if (!partituraXml || trabajo.cargando) return;
  const xml = partituraXml;
  await Tone.start();
  if (trabajo.reproduciendo === "sonando") {
    transporte.pause();
    ponerEstado("pausa");
    return;
  }
  if (trabajo.reproduciendo === "detenido") {
    if (opciones.instrumento !== "piano") await cambiarInstrumento();
    const faltaElPiano = instrumento instanceof Tone.Sampler && !instrumento.loaded;
    const faltaElCoro = opciones.canto && !coro.loaded;
    if (faltaElPiano || faltaElCoro) {
      estado("Cargando los sonidos…");
      await Tone.loaded().catch(() => {});
    }
    if (partituraXml !== xml || trabajo.cargando) return; // mientras se bajaban, se salió o se cambió de himno
    moverCursor(0);
    osmd.cursor.show();
    programar();
  }
  transporte.start("+0.05");
  ponerEstado("sonando");
}

export function detener(cortarSonido) {
  transporte.stop();
  transporte.cancel();
  if (cortarSonido) {
    instrumento.releaseAll();
    coro?.releaseAll();
  }
  moverCursor(0);
  pintarCursor(colorInicial());
  ponerEstado("detenido");
  estado(tituloActual());
}


function ponerTempo(bpm) {
  transporte.bpm.value = bpm;
  opciones.tempo = bpm;
}
