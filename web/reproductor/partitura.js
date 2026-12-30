// Dibuja la partitura con OpenSheetMusicDisplay, como en la hoja impresa o acomodada al ancho de la pantalla.
import { opciones } from "./estado.js";
import { vocesDeLaPartitura, vozActiva } from "./voces.js";
import { aplicarColorDelCursor } from "./cursor.js";
import { ponerCortesDelLibro, repartirCompases } from "./sistemas.js";

// Sin la llave que agrupa los dos pentagramas del piano.
opensheetmusicdisplay.VexFlowMusicSystem.prototype.createInstrumentBracket = () => {};

// Solo la barra de inicio de cada sistema une los pentagramas, y más gruesa; las demás quedan en cada pentagrama.
const BARRA_INICIO_DE_SISTEMA = 1; // StaveConnector.type.SINGLE_LEFT de VexFlow
const GROSOR_BARRA_INICIAL = 3;
const unirPentagramas = opensheetmusicdisplay.VexFlowMeasure.prototype.lineTo;
opensheetmusicdisplay.VexFlowMeasure.prototype.lineTo = function (medidaDeArriba, tipo, ...resto) {
  if (tipo !== BARRA_INICIO_DE_SISTEMA) return;
  unirPentagramas.call(this, medidaDeArriba, tipo, ...resto);
  this.connectors[this.connectors.length - 1].draw = dibujarBarraInicial;
};
function dibujarBarraInicial() {
  const ctx = this.checkContext();
  this.setRendered();
  const arriba = this.top_stave.getYForLine(0);
  const abajo = this.bottom_stave.getYForLine(this.bottom_stave.getNumLines() - 1) + this.thickness;
  ctx.fillRect(this.top_stave.getX(), arriba, GROSOR_BARRA_INICIAL, abajo - arriba);
}

// La barra que partía un compás entre dos sistemas del libro sobra cuando sus mitades van juntas (ver sistemas.js).
const SIN_BARRA = 7; // Barline.type.NONE de VexFlow
const dibujarCompas = opensheetmusicdisplay.VexFlowMeasure.prototype.draw;
opensheetmusicdisplay.VexFlowMeasure.prototype.draw = function (...resto) {
  const compas = this.parentSourceMeasure;
  const esUltimo = this.ParentStaffLine?.Measures.at(-1) === this;
  if (compas?.sigueEnElOtro && !compas.endingBarStyleXml && !esUltimo) this.stave.setEndBarType(SIN_BARRA);
  return dibujarCompas.apply(this, resto);
};

// Al quitar voces, las notas invisibles que llevan la letra no deben empujar los silencios fuera de su lugar.
const hacerNota = opensheetmusicdisplay.VexFlowConverter.StaveNote;
opensheetmusicdisplay.VexFlowConverter.StaveNote = function (entrada) {
  const nota = hacerNota.call(this, entrada);
  if (nota.isRest?.() && !vocesDeLaPartitura().every(vozActiva)) nota.shiftRestVerticalDisabled = true;
  return nota;
};

// Sin la letra, OSMD deja el hueco entre los pentagramas; aquí no se le aparta lugar.
const acomodarLetra = opensheetmusicdisplay.MusicSheetCalculator.prototype.calculateLyricsPosition;
opensheetmusicdisplay.MusicSheetCalculator.prototype.calculateLyricsPosition = function () {
  if (this.rules.RenderLyrics) acomodarLetra.call(this);
};

// Cuando dos voces de un pentagrama cantan a la vez sílabas distintas, OSMD las encima: la letra de la voz de arriba se pasa arriba del pentagrama.
const acomodarLetraDeLinea = opensheetmusicdisplay.MusicSheetCalculator.prototype.calculateSingleStaffLineLyricsPosition;
opensheetmusicdisplay.MusicSheetCalculator.prototype.calculateSingleStaffLineLyricsPosition = function (linea, versos) {
  const entradas = acomodarLetraDeLinea.call(this, linea, versos);
  const letras = entradas.flatMap((entrada) => entrada.LyricsEntries.map((letra) => {
    const caja = letra.GraphicalLabel.PositionAndShape;
    const x = entrada.parentMeasure.PositionAndShape.RelativePosition.x + entrada.PositionAndShape.RelativePosition.x + caja.RelativePosition.x;
    return {
      caja, desde: x + caja.BorderLeft, hasta: x + caja.BorderRight, y: caja.RelativePosition.y,
      texto: letra.LyricsEntry.Text.trim(), voz: letra.LyricsEntry.Parent.ParentVoice.VoiceId,
    };
  }));
  const choque = letras.find((a) => letras.some((b) => a.voz < b.voz && a.texto !== b.texto && a.y === b.y && a.desde < b.hasta && b.desde < a.hasta));
  if (!choque) return entradas;
  const deArriba = letras.filter((letra) => letra.voz === choque.voz);
  const contorno = linea.SkyBottomLineCalculator;
  const base = Math.min(0, ...deArriba.map((letra) => contorno.getSkyLineMinInRange(letra.desde, letra.hasta))) - 0.5;
  for (const { caja, desde, hasta } of deArriba) {
    const y = base - caja.BorderBottom;
    caja.RelativePosition = new opensheetmusicdisplay.PointF2D(caja.RelativePosition.x, y);
    contorno.updateSkyLineInRange(desde, hasta, y + caja.BorderTop);
  }
  return entradas;
};

export let osmd = null;
let hoja = null; // el elemento donde se dibuja
export function prepararHoja(elemento) {
  hoja = elemento;
  osmd = new opensheetmusicdisplay.OpenSheetMusicDisplay(hoja, {
    backend: "svg",
    autoResize: false,
    followCursor: true,
    drawMeasureNumbers: false,
    drawSubtitle: false,
    drawLyricist: false,
    newSystemFromXML: true,
    newSystemFromNewPageInXML: true,
    stretchLastSystemLine: true,
  });

  // Se ven los acordes del piano (F, C7). Los de guitarra con capo (Mi, Si 7) vienen en el archivo como digitación.
  osmd.EngravingRules.RenderFingerings = false;
  osmd.EngravingRules.CursorIgnoreRepetitions = true; // las vueltas las arma recorrido.js
  osmd.TransposeCalculator = new opensheetmusicdisplay.IntervalTransposeCalculator();
}
export function soltarHoja() {
  osmd = null;
  hoja = null;
}

// Como en el libro, la partitura se diseña a un ancho fijo y se escala a la ventana, así OSMD corta las líneas igual en cualquier pantalla.
let anchoDeDiseno = 1000;
const zoomDeDiseno = () => hoja.clientWidth / anchoDeDiseno;
export function dibujar() {
  osmd.Zoom = zoomDeDiseno();
  osmd.render();
  subirNumero();
  resaltarIntroduccion();
  aplicarColorDelCursor(); // OSMD crea un cursor nuevo, verde, cada vez que dibuja
}

// Una marca escrita después de la última nota de su compás se iba al principio del sistema: se queda en su compás.
export function acomodarMarcas() {
  for (const compas of osmd.Sheet.SourceMeasures) {
    for (const expresion of compas.StaffLinkedExpressions.flat()) {
      if (!expresion || expresion.Timestamp.RealValue < compas.Duration.RealValue) continue;
      expresion.Timestamp = opensheetmusicdisplay.Fraction.minus(compas.Duration, new opensheetmusicdisplay.Fraction(1, 8));
    }
  }
}

// Las marcas ┌ ┐ de la introducción, en anaranjado, más gruesas y arriba del acorde si lo tocan.
function resaltarIntroduccion() {
  for (const escrito of hoja.querySelectorAll("svg text")) {
    if (!/[┌┐]/.test(escrito.textContent)) continue;
    const trozos = escrito.textContent.split(/([┌┐])/).filter(Boolean).map((trozo) => {
      const tspan = document.createElementNS("http://www.w3.org/2000/svg", "tspan");
      tspan.textContent = trozo;
      if (/[┌┐]/.test(trozo)) tspan.setAttribute("class", "marca-introduccion");
      return tspan;
    });
    escrito.replaceChildren(...trozos);
    const marca = escrito.getBBox();
    for (const acorde of hoja.querySelectorAll(".osmd-chord-symbol")) {
      const caja = acorde.getBBox();
      const seTocan = caja.x < marca.x + marca.width && caja.x + caja.width > marca.x && caja.y < marca.y + marca.height && caja.y + caja.height > marca.y;
      if (seTocan) escrito.setAttribute("y", Number(escrito.getAttribute("y")) - (marca.y + marca.height - caja.y));
    }
  }
}

// Título y número en negrita, en el mismo renglón y del mismo tamaño: el título centrado y el número al final de la línea.
function subirNumero() {
  const titulo = hoja.querySelector(".osmd-title");
  const numero = hoja.querySelector(".osmd-composer text");
  if (!titulo) return;
  const renglones = [...titulo.querySelectorAll("text")];
  let centro = 0;
  for (const renglon of renglones) { // OSMD lo centró con letra normal
    renglon.style.fontWeight = "400";
    const caja = renglon.getBBox();
    renglon.style.fontWeight = "";
    centro = caja.x + caja.width / 2;
    renglon.setAttribute("x", centro);
    renglon.setAttribute("text-anchor", "middle");
  }
  if (!numero) return;
  numero.style.fontWeight = "400";
  const caja = numero.getBBox();
  numero.style.fontWeight = "";
  const derecha = caja.x + caja.width;
  if (/^\d/.test(numero.textContent.trim())) numero.textContent = "#" + numero.textContent.trim();
  numero.setAttribute("x", derecha);
  numero.setAttribute("text-anchor", "end");
  numero.setAttribute("y", renglones[0].getAttribute("y"));
  numero.setAttribute("font-size", renglones[0].getAttribute("font-size"));

  // Si no caben juntos entre los márgenes se achican los dos; si se tocan, el título se corre a la izquierda.
  const SEPARACION = 20;
  const disponible = 2 * (derecha - centro);
  const ocupado = titulo.getBBox().width + SEPARACION + numero.getBBox().width;
  if (ocupado > disponible) {
    const tamano = parseFloat(renglones[0].getAttribute("font-size")) * (disponible - SEPARACION) / (ocupado - SEPARACION);
    for (const el of [...renglones, numero]) el.setAttribute("font-size", tamano + "px");
  }
  const cajaTitulo = titulo.getBBox();
  const encimado = cajaTitulo.x + cajaTitulo.width + SEPARACION - numero.getBBox().x;
  if (encimado > 0) titulo.setAttribute("transform", `translate(${-encimado} 0)`);
}

// OSMD espacia más que MuseScore y corta líneas donde MuseScore no las cortó. Para que quepan, primero se juntan las notas
// y, solo si así se tocan las sílabas, se diseña más ancho (se ve más chico). Ese ancho se busca una vez por himno, completo y con letra:
// al cambiar de voces, instrumento o letra el tamaño se queda igual y, si hace falta, se juntan más las notas.
let anchoDelHimno = null;
export function olvidarAncho() { anchoDelHimno = null; }
const ESPACIADOS = [[0.85, 1], [0.75, 1], [0.65, 1], [0.55, 1], [0.65, 0.8], [0.55, 0.6], [0.45, 0.5], [0.35, 0.4], [0.25, 0.3]]; // entre notas y entre sílabas largas; el primero es el normal
function ponerEspaciado([notas, silabas]) {
  osmd.EngravingRules.VoiceSpacingMultiplierVexflow = notas;
  osmd.EngravingRules.LyricsXPaddingFactorForLongLyrics = silabas;
  osmd.updateGraphic();
}
function sobranSistemas() {
  const deMuseScore = 1 + osmd.Sheet.SourceMeasures.slice(1).filter((m) => m.printNewSystemXml || m.printNewPageXml).length;
  const dibujados = osmd.GraphicSheet.MusicPages.reduce((n, p) => n + p.MusicSystems.length, 0);
  return deMuseScore > 1 && dibujados > deMuseScore;
}
const APRETADO = 6; // el último espaciado con el que se elige el tamaño; los que siguen son para cuando se quitan voces
const AIRE_ENTRE_SILABAS = 0.6; // en espacios del pentagrama
function seTocanSilabas() {
  for (const linea of osmd.GraphicSheet.MusicPages.flatMap((p) => p.MusicSystems.flatMap((s) => s.StaffLines))) {
    const finales = new Map(); // de cada renglón de letra, dónde termina la última sílaba
    const letras = linea.Measures.flatMap((m) => m.staffEntries.flatMap((e) => e.LyricsEntries)).map((l) => l.GraphicalLabel.PositionAndShape);
    for (const caja of letras.sort((a, b) => a.AbsolutePosition.x + a.BorderLeft - b.AbsolutePosition.x - b.BorderLeft)) {
      const renglon = Math.round(caja.AbsolutePosition.y * 2);
      if (caja.AbsolutePosition.x + caja.BorderLeft < (finales.get(renglon) ?? -Infinity) + AIRE_ENTRE_SILABAS) return true;
      finales.set(renglon, caja.AbsolutePosition.x + caja.BorderRight);
    }
  }
  return false;
}
// Acomoda la partitura sin dibujarla, que es lo tardado, y dice si cada sistema quedó como en MuseScore.
function cabeCon(espaciado) {
  ponerEspaciado(espaciado);
  osmd.Sheet.pageWidth = osmd.getContainerContentWidthWithoutPages() / zoomDeDiseno() / 10; // la misma cuenta que hace al dibujar
  osmd.GraphicSheet.reCalculate();
  return !sobranSistemas();
}
function buscarAncho() {
  for (anchoDeDiseno = 1000; anchoDeDiseno < 3000; anchoDeDiseno = Math.round(anchoDeDiseno * 1.1)) {
    if (cabeCon(ESPACIADOS[0])) return ESPACIADOS[0];
    if (!cabeCon(ESPACIADOS[APRETADO])) continue;
    let noCabe = 0;
    let cabe = APRETADO;
    while (cabe - noCabe > 1) { // el más holgado que quepa
      const medio = (cabe + noCabe) >> 1;
      if (cabeCon(ESPACIADOS[medio])) cabe = medio;
      else noCabe = medio;
    }
    cabeCon(ESPACIADOS[cabe]);
    if (!seTocanSilabas()) return ESPACIADOS[cabe];
  }
  return ESPACIADOS[0];
}
function ensancharHastaQueQuepa() {
  while (sobranSistemas() && anchoDeDiseno < 3000) {
    anchoDeDiseno = Math.round(anchoDeDiseno * 1.1);
    dibujar();
  }
}
function dibujarComoMuseScore() {
  if (anchoDelHimno === null) {
    osmd.EngravingRules.RenderLyrics = true;
    const espaciado = buscarAncho();
    anchoDelHimno = anchoDeDiseno;
    if (opciones.letra) {
      ponerEspaciado(espaciado);
      dibujar();
      return;
    }
  }
  osmd.EngravingRules.RenderLyrics = opciones.letra;
  anchoDeDiseno = anchoDelHimno;
  const espaciado = ESPACIADOS.find((e) => cabeCon(e) && !seTocanSilabas()) ?? ESPACIADOS.find(cabeCon);
  ponerEspaciado(espaciado ?? ESPACIADOS.at(-1));
  dibujar();
  ensancharHastaQueQuepa();
}

// El número del himno viene suelto entre los créditos, a la derecha o a la izquierda de la hoja.
let numero = "";
export function leerNumero(xml) { numero = xml.match(/<credit-words[^>]*>\s*(\d+)\s*<\/credit-words>/)?.[1] ?? ""; }

// Quita compositor, arreglista, traductor y las notas bajo el pentagrama. El número se dibuja siempre a la derecha.
export function quitarCreditos() {
  const obra = osmd.Sheet;
  obra.Composer = numero ? new opensheetmusicdisplay.Label(numero, opensheetmusicdisplay.TextAlignmentEnum.RightBottom) : undefined;

  const BAJO_EL_PENTAGRAMA = opensheetmusicdisplay.PlacementEnum.Below;
  const seQuita = (texto) => texto.Placement === BAJO_EL_PENTAGRAMA && !/[┌┐]/.test(texto.Label);
  const quitarDe = (lista, sobra) => lista.splice(0, lista.length, ...lista.filter((x) => !sobra(x)));
  for (const compas of obra.SourceMeasures) {
    for (const expresion of compas.StaffLinkedExpressions.flat()) {
      if (!expresion) continue;
      const quitados = expresion.UnknownList.filter(seQuita);
      quitarDe(expresion.UnknownList, (texto) => quitados.includes(texto));
      quitarDe(expresion.EntriesList, (entrada) => quitados.includes(entrada.expression));
    }
  }
}

// Las notas miden lo mismo sea cual sea el ancho de la hoja, y los compases se reparten en los sistemas que hagan falta.
const NOTAS_EN_CELULAR = 0.713, NOTAS_EN_PANTALLA_GRANDE = 0.8625;
const ESPACIADOS_LIBRES = [[0.65, 1], [0.75, 1], [0.85, 1.2]];
function dibujarAcomodada() {
  const esCelular = Math.min(innerWidth, innerHeight) < 600;
  anchoDeDiseno = hoja.clientWidth / ((esCelular ? NOTAS_EN_CELULAR : NOTAS_EN_PANTALLA_GRANDE) * opciones.tamano / 100);
  osmd.EngravingRules.RenderLyrics = opciones.letra;
  const seEncimaCon = (espaciado) => {
    repartirCompases(osmd, () => cabeCon(espaciado));
    return opciones.letra && seTocanSilabas();
  };
  // Si un compás no cabe ni solo en su sistema, las notas se achican un poco.
  for (let veces = 0; ESPACIADOS_LIBRES.every(seEncimaCon) && veces < 5; veces++) anchoDeDiseno *= 1.07;
  dibujar();
}

// Transporta solo lo escrito, para instrumentos en Si♭, Fa o Mi♭ y por octavas; el sonido sigue en el tono original.
export function dibujarTransportada() {
  osmd.Sheet.Transpose = (Number(opciones.afinacion) || 0) + opciones.octava;
  if (opciones.libro) {
    ponerCortesDelLibro(osmd.Sheet.SourceMeasures);
    dibujarComoMuseScore();
  } else dibujarAcomodada();
}
export const tituloActual = () => osmd?.Sheet?.TitleString || "";
