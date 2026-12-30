// Lee de la partitura lo que hay que tocar: notas, compases, estrofas e introducción.
import { osmd } from "./partitura.js";
import { claveDeNota, partituraPorVoces, vocesPorPentagrama, vozActiva } from "./voces.js";

// Los tiempos van en redondas.
export const himno = {
  compases: [], // [{ inicio, duracion, entra: en qué punto del compás empieza, compas: compás completo, pulso }]
  pasos: [], // [{ t, notas: [{ nota, duracion, porVoz: { S: duracion, ... } }] }]
  fin: 0, // donde termina la última nota
  intro: [], // sus tramos: [{ desde, hasta }]; vacío si el himno no marca la introducción
  canta: 0, // donde empieza la letra
  introPropia: false, // si la introducción son compases sin letra al principio, que no son parte de las estrofas
  estrofas: 1,
};
export function leerHimno() {
  const { pasos, compases, estrofas, canta } = leerPartitura();
  Object.assign(himno, { pasos, compases, estrofas, canta });
  himno.fin = Math.max(0, ...pasos.map((p) => p.t + Math.max(0, ...p.notas.map((n) => n.duracion))));
  himno.intro = leerIntroduccion();
  const primera = himno.intro[0];
  himno.introPropia = Boolean(primera) && primera.desde < himno.canta - 1e-9 && primera.cierre <= himno.canta + 1e-9;
  if (himno.introPropia) primera.hasta = himno.canta;
}

// Un primer compás incompleto es anacrusa: ocupa el final del compás. Más adelante, un compás partido en dos sigue donde quedó.
function anotarCompas(compases, it) {
  const inicio = it.CurrentEnrolledTimestamp.RealValue - it.CurrentRelativeInMeasureTimestamp.RealValue;
  const anterior = compases.at(-1);
  if (anterior && Math.abs(anterior.inicio - inicio) < 1e-9) return;
  const signo = it.CurrentMeasure.ActiveTimeSignature;
  const compas = signo.Numerator / signo.Denominator;
  const duracion = it.CurrentMeasure.Duration.RealValue;
  let entra = 0;
  if (duracion < compas - 1e-9) {
    if (!anterior) entra = compas - duracion;
    else if (Math.abs(anterior.compas - compas) < 1e-9) {
      const quedo = anterior.entra + anterior.duracion;
      if (quedo < compas - 1e-9 && quedo + duracion <= compas + 1e-9) entra = quedo;
    }
  }
  compases.push({ inicio, duracion, entra, compas, pulso: 1 / signo.Denominator });
}

// Los pulsos entre dos puntos del compás: [{ en, tipo }]
export function pulsosDelCompas({ compas, pulso }, desde, hasta) {
  const cuantos = Math.round(compas / pulso);
  const compuesto = cuantos > 3 && cuantos % 3 === 0 && pulso <= 1 / 8;
  return Array.from({ length: cuantos }, (_, i) => ({
    en: i * pulso,
    numero: i + 1,
    cuantos,
    pulso,
    tipo: i === 0 ? "fuerte" : compuesto && i % 3 === 0 ? "medio" : "debil",
  })).filter((p) => p.en >= desde - 1e-9 && p.en < hasta - 1e-9);
}

// Lo que falta para que la parte siguiente entre en su lugar del compás, cuando la anterior termina en un compás incompleto.
export function pulsosDeEnlace(hasta, desdeSiguiente) {
  const ultimo = himno.compases.findLast((c) => c.inicio < hasta - 1e-9);
  const siguiente = himno.compases.findLast((c) => c.inicio <= desdeSiguiente + 1e-9);
  const { compas } = ultimo;
  const termina = (ultimo.entra + hasta - ultimo.inicio) % compas;
  const entra = siguiente.entra + desdeSiguiente - siguiente.inicio;
  const falta = (((entra - termina) % compas) + compas) % compas;
  if (falta < 1e-6 || compas - falta < 1e-6) return { duracion: 0, pulsos: [] };
  const pulsos = [0, compas].flatMap((vuelta) => pulsosDelCompas(ultimo, 0, compas).map((p) => ({ ...p, en: p.en + vuelta - termina })));
  return { duracion: falta, pulsos: pulsos.filter((p) => p.en >= -1e-9 && p.en < falta - 1e-9) };
}

// Un compás completo y, si la música entra a medio compás (anacrusa), el segundo hasta donde entra.
export function cuentaDeEntrada(desde) {
  const primero = himno.compases.findLast((c) => c.inicio <= desde + 1e-9);
  const entra = primero.entra + desde - primero.inicio;
  const segundo = entra > 1e-9 ? pulsosDelCompas(primero, 0, entra).map((p) => ({ ...p, en: p.en + primero.compas })) : [];
  const soloCuenta = pulsosDelCompas(primero, 0, primero.compas);
  return { duracion: primero.compas + entra, pulsos: [...soloCuenta, ...segundo] }; // en el segundo ya entra la música
}

function vocesDeNotaDibujada(nota) {
  if (!partituraPorVoces) return [];
  const pentagrama = nota.ParentStaff.idInMusicSheet;
  const clave = claveDeNota(nota.SourceMeasure.measureListIndex, pentagrama, nota.ParentVoiceEntry.Timestamp.RealValue, nota.Pitch.getHalfTone() + 12);
  return partituraPorVoces.vocesDeNota.get(clave) ?? vocesPorPentagrama[pentagrama];
}

// Cuánto suena una nota con las voces activas ahora mismo (0 si ninguna la canta).
export function duracionActiva(n) {
  if (!partituraPorVoces) return n.duracion;
  return Math.max(0, ...Object.keys(n.porVoz).filter(vozActiva).map((voz) => n.porVoz[voz]));
}

// Cada estrofa empieza con su número en la letra ("1. Con", "2. Tu"...): la mayor es el número de estrofas.
function leerPartitura() {
  osmd.cursor.reset();
  const it = osmd.cursor.iterator.clone();
  const resultado = [];
  const versos = new Set();
  const compases = [];
  const numerosDeEstrofa = new Set();
  let canta = null;
  while (!it.EndReached) {
    anotarCompas(compases, it);
    const notas = new Map(); // un unísono entre voces suena una sola vez
    for (const entrada of it.CurrentVoiceEntries) {
      for (const verso of entrada.LyricsEntries.keys()) {
        versos.add(verso);
        canta ??= it.CurrentEnrolledTimestamp.RealValue;
        const numero = /^\s*(\d+)\s*\./.exec(entrada.LyricsEntries.getValue(verso).Text);
        if (numero) numerosDeEstrofa.add(Number(numero[1]));
      }
      if (entrada.IsGrace) continue;
      for (const nota of entrada.Notes) {
        if (nota.isRest()) continue;
        const ligadura = nota.NoteTie;
        if (ligadura && ligadura.StartNote !== nota) continue;
        const nombre = Tone.Frequency(nota.Pitch.getHalfTone() + 12, "midi").toNote();
        const duracion = (ligadura ? ligadura.Duration : nota.Length).RealValue;
        const datos = notas.get(nombre) ?? { duracion: 0, porVoz: {} };
        datos.duracion = Math.max(duracion, datos.duracion);
        for (const voz of vocesDeNotaDibujada(nota)) datos.porVoz[voz] = Math.max(duracion, datos.porVoz[voz] ?? 0);
        notas.set(nombre, datos);
      }
    }
    resultado.push({
      t: it.CurrentEnrolledTimestamp.RealValue,
      notas: [...notas].map(([nota, datos]) => ({ nota, ...datos })),
    });
    it.moveToNext();
  }
  // Las estrofas que trae la hoja: si solo viene la 5, es una.
  const estrofas = partituraPorVoces?.vozDeRenglon ? 1 : numerosDeEstrofa.size || versos.size || 1;
  return { pasos: resultado, compases, estrofas, canta: canta ?? 0 };
}

// La introducción es lo que está entre las marcas ┌ y ┐ escritas sobre el pentagrama. Puede venir en varios tramos.
function leerIntroduccion() {
  const marcas = [];
  for (const compas of osmd.Sheet.SourceMeasures) {
    for (const expresiones of compas.StaffLinkedExpressions) {
      for (const expresion of expresiones ?? []) {
        const texto = expresion.EntriesList.map((e) => e.label).join("");
        marcas.push({ texto, t: expresion.AbsoluteTimestamp.RealValue });
      }
    }
  }
  const tramos = [];
  let apertura = null;
  for (const { texto, t } of marcas.filter((m) => /[┌┐]/.test(m.texto)).sort((a, b) => a.t - b.t)) {
    if (texto.includes("┌")) apertura ??= t;
    if (texto.includes("┐")) {
      tramos.push(tramoDeIntroduccion(apertura ?? 0, t));
      apertura = null;
    }
  }
  if (apertura !== null) tramos.push(tramoDeIntroduccion(apertura, himno.fin));
  return tramos.filter((tramo) => tramo.hasta > tramo.desde);
}

// Empieza en la primera nota desde la marca ┌, que a veces está escrita un poco antes, y termina cuando acaban las que ya sonaban en la marca ┐.
function tramoDeIntroduccion(apertura, cierre) {
  const desde = himno.pasos.find((paso) => paso.t >= apertura - 1e-9)?.t ?? apertura;
  let hasta = Math.min(cierre, himno.fin);
  for (const paso of himno.pasos) {
    if (paso.t > cierre + 1e-9) break;
    for (const n of paso.notas) hasta = Math.max(hasta, paso.t + n.duracion);
  }
  return { desde, hasta, cierre };
}
