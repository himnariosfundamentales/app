// Separa las voces de la partitura (soprano, contralto, tenor, bajo...) y arma una copia con solo las elegidas.
import { opciones } from "./estado.js";

// Cada pentagrama lleva dos voces, casi siempre escritas como un solo acorde: la nota de arriba es soprano (o tenor),
// la de abajo contralto (o bajo) y una nota sola es de las dos. El archivo original no se toca: se arma una copia en memoria.
// Con tres pentagramas, el de arriba es una melodía aparte: el contracanto.
// Con uno solo (discante coral), la nota más baja es la melodía del himno y lo de arriba lo cantan las sopranos.
const SATB = [["S", "A"], ["T", "B"]];
const DISCANTE = [["S", "M"]];
export const TODAS = [...SATB.flat(), "C", "M"];
export let vocesPorPentagrama = SATB; // las de la partitura abierta
const SEMITONOS = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
export const vozActiva = (voz) => opciones.voces[voz];
export const vocesDeLaPartitura = () => vocesPorPentagrama.flat();
export const todasLasVoces = () => vocesDeLaPartitura().every(vozActiva);

export let partituraPorVoces = null; // { doc, compases, vocesDeNota } o null si no hay voces que separar

export async function leerXml(contenido) {
  const bytes = new Uint8Array(await contenido.arrayBuffer());
  if (bytes[0] === 0x50 && bytes[1] === 0x4b) return opensheetmusicdisplay.MXLHelper.MXLtoXMLstring(contenido);
  const esUtf16 = (bytes[0] === 0xff && bytes[1] === 0xfe) || (bytes[0] === 0xfe && bytes[1] === 0xff);
  return new TextDecoder(esUtf16 ? (bytes[0] === 0xff ? "utf-16le" : "utf-16be") : "utf-8").decode(bytes);
}

const hijo = (el, nombre) => [...el.children].find((h) => h.tagName === nombre);
const texto = (el, nombre) => hijo(el, nombre)?.textContent.trim();
export const claveDeNota = (compas, pentagrama, inicio, midi) => [compas, pentagrama, Math.round(inicio * 10000), midi].join("|");

export function abrirVoces(xml) { partituraPorVoces = separarVoces(xml); }
function separarVoces(xml) {
  const doc = new DOMParser().parseFromString(xml, "text/xml");
  const partes = doc.querySelectorAll("score-partwise > part");
  const pentagramas = partes.length === 1 ? Number(partes[0].querySelector("attributes > staves")?.textContent ?? 1) : 0;
  const esDiscante = pentagramas === 1 &&
    (partes[0].querySelector("note > chord") !== null || new Set([...partes[0].querySelectorAll("note > voice")].map((v) => v.textContent.trim())).size > 1);
  vocesPorPentagrama = esDiscante ? DISCANTE : pentagramas === 3 ? [["C"], ...SATB] : SATB;
  if (!esDiscante && pentagramas !== 2 && pentagramas !== 3) return null;
  const pentagramaDeLetra = Math.max(0, pentagramas - 2); // el de la soprano

  const compases = [];
  const vocesDeNota = new Map();
  let divisiones = 1;
  [...partes[0].children].filter((el) => el.tagName === "measure").forEach((el, numero) => {
    const compas = { notas: [], silencios: [], otros: [], fin: 0 };
    let t = 0;
    let base = null; // primera nota del acorde
    let adornos = [];
    for (const e of el.children) {
      const duracion = Number(texto(e, "duration") ?? 0);
      if (e.tagName === "attributes" && hijo(e, "divisions")) divisiones = Number(texto(e, "divisions"));
      if (e.tagName === "backup") t -= duracion;
      else if (e.tagName === "forward") t += duracion;
      else if (e.tagName !== "note") compas.otros.push({ el: e, t });
      else if (hijo(e, "grace")) adornos.push(e);
      else {
        const enAcorde = Boolean(hijo(e, "chord"));
        const nota = { el: e, pentagrama: Number(texto(e, "staff") ?? 1) - 1, voz: Number(texto(e, "voice") ?? 1), adornos: [] };
        nota.inicio = enAcorde ? base.inicio : t;
        nota.fin = nota.inicio + duracion;
        nota.base = enAcorde ? base : nota;
        if (!enAcorde) {
          base = nota;
          t += duracion;
          nota.adornos = adornos;
          adornos = [];
        }
        const altura = hijo(e, "pitch");
        if (altura) {
          nota.midi = 12 * (Number(texto(altura, "octave")) + 1) + SEMITONOS[texto(altura, "step")] + Number(texto(altura, "alter") ?? 0);
          compas.notas.push(nota);
        } else compas.silencios.push(nota);
      }
      compas.fin = Math.max(compas.fin, t);
    }
    for (const nota of compas.notas) {
      nota.voces = vocesDe(nota, compas);
      const clave = claveDeNota(numero, nota.pentagrama, nota.inicio / divisiones / 4, nota.midi);
      vocesDeNota.set(clave, new Set([...(vocesDeNota.get(clave) ?? []), ...nota.voces]));
    }
    compases.push(compas);
  });
  // La letra principal es la de la voz de escritura con más sílabas en el pentagrama de soprano y contralto; las demás son letras propias de una voz.
  const silabas = new Map();
  for (const nota of compases.flatMap((compas) => compas.notas)) {
    if (nota.pentagrama === pentagramaDeLetra && hijo(nota.el, "lyric")) silabas.set(nota.voz, (silabas.get(nota.voz) ?? 0) + 1);
  }
  const vozDeLetra = [...silabas].sort((a, b) => b[1] - a[1])[0]?.[0];
  return { doc, compases, vocesDeNota, vozDeLetra, pentagramaDeLetra, vozDeRenglon: esDiscante ? renglonesPorVoz(compases) : null };
}

const letrasDe = (el) => [...el.children].filter((h) => h.tagName === "lyric");
const renglonDe = (letra) => letra.getAttribute("number") ?? "1";

// En un discante, dos renglones de letra pueden ser de dos voces que cantan a la vez y no dos estrofas: dice de qué voz es cada uno.
function renglonesPorVoz(compases) {
  const cuentas = new Map(); // de cada renglón, cuántas sílabas caen en notas de una sola voz
  for (const compas of compases) {
    for (const nota of compas.notas) {
      const suyas = new Set(compas.notas.filter((otra) => otra.base === nota.base).flatMap((otra) => otra.voces));
      if (suyas.size !== 1) continue;
      const [voz] = suyas;
      for (const letra of letrasDe(nota.el)) {
        const cuenta = cuentas.get(renglonDe(letra)) ?? { S: 0, M: 0 };
        cuenta[voz]++;
        cuentas.set(renglonDe(letra), cuenta);
      }
    }
  }
  const vozDeRenglon = new Map([...cuentas].map(([renglon, { S, M }]) => [renglon, S > M ? "S" : "M"]));
  return new Set(vozDeRenglon.values()).size > 1 ? vozDeRenglon : null;
}

// Letra de una sola voz del discante: su renglón y, donde calla, el de la otra si las dos cantan juntas.
function letrasDeRenglones(compas, voz) {
  const { vozDeRenglon } = partituraPorVoces;
  const conLetra = compas.notas.filter((nota) => hijo(nota.el, "lyric"));
  const propias = conLetra.filter((nota) => letrasDe(nota.el).some((letra) => vozDeRenglon.get(renglonDe(letra)) === voz));
  const ataca = (nota) => nota.voces.includes(voz) && ![...nota.el.children].some((h) => h.tagName === "tie" && h.getAttribute("type") === "stop");
  return [...propias, ...conLetra.filter((letra) => !propias.includes(letra) &&
    compas.notas.some((nota) => ataca(nota) && nota.inicio === letra.inicio) &&
    !propias.some((otra) => otra.inicio <= letra.inicio && letra.inicio < otra.fin))];
}
function dejarRenglon(copia, voz) {
  const letras = letrasDe(copia);
  const propia = letras.find((letra) => partituraPorVoces.vozDeRenglon.get(renglonDe(letra)) === voz) ?? letras[0];
  for (const letra of letras) {
    if (letra === propia) letra.setAttribute("number", "1");
    else letra.remove();
  }
}

// Letra de un pentagrama con solo algunas voces: la propia de esas voces y, en el primero visible, la principal donde no se encime.
function letrasVisibles(compas, pentagrama, activas, tomaLaPrincipal) {
  const conLetra = compas.notas.filter((nota) => hijo(nota.el, "lyric"));
  const seVe = (nota) => nota.pentagrama === pentagrama && nota.voces.some((voz) => activas.includes(voz));
  const { vozDeLetra, pentagramaDeLetra } = partituraPorVoces;
  const esPrincipal = (nota) => nota.pentagrama === pentagramaDeLetra && nota.voz === vozDeLetra;
  const propias = conLetra.filter((letra) => compas.notas.some((nota) => nota.base === letra.base && seVe(nota)));
  if (!tomaLaPrincipal) return propias;
  const hayPrincipal = conLetra.some(esPrincipal);
  const prestadas = conLetra.filter((letra) => !propias.includes(letra) && (hayPrincipal ? esPrincipal(letra) : letra.pentagrama === pentagramaDeLetra));
  const deUnaVoz = propias.filter((letra) => !esPrincipal(letra));
  if (!deUnaVoz.length || !hayPrincipal) return [...propias, ...prestadas];
  return [...propias, ...prestadas.filter((letra) =>
    compas.notas.some((nota) => seVe(nota) && nota.inicio === letra.inicio) &&
    !deUnaVoz.some((otra) => otra.inicio <= letra.inicio && letra.inicio < otra.fin))];
}

function vocesDe(nota, compas) {
  const [arriba, abajo] = vocesPorPentagrama[nota.pentagrama];
  if (!abajo) return [arriba];
  const esDiscante = abajo === "M";
  const alMismoTiempo = (otra) => otra !== nota && otra.pentagrama === nota.pentagrama && otra.inicio < nota.fin && otra.fin > nota.inicio;
  const acorde = compas.notas.filter((otra) => otra.base === nota.base);
  const deOtraVoz = [...compas.notas, ...compas.silencios.filter((s) => s.el.getAttribute("print-object") !== "no")]
    .filter((otra) => otra.voz !== nota.voz && alMismoTiempo(otra));
  if (deOtraVoz.length && nota.voz > Math.min(...deOtraVoz.map((otra) => otra.voz))) {
    return [esDiscante && acorde.some((otra) => otra.midi < nota.midi) ? arriba : abajo];
  }
  if (esDiscante && acorde.length > 1) return [!deOtraVoz.length && acorde.every((otra) => otra.midi >= nota.midi) ? abajo : arriba];
  if (acorde.length > 1) return [nota.midi === Math.max(...acorde.map((otra) => otra.midi)) ? arriba : abajo];
  return deOtraVoz.length ? [arriba] : [arriba, abajo];
}

// La partitura con solo las voces activas. Un pentagrama sin voces activas desaparece y su letra pasa al otro.
export function xmlDeVocesActivas() {
  const doc = partituraPorVoces.doc.cloneNode(true);
  const nuevo = (nombre, valor) => {
    const el = doc.createElement(nombre);
    if (valor !== undefined) el.textContent = valor;
    return el;
  };
  const poner = (nota, nombre, valor) => {
    const viejo = hijo(nota, nombre);
    if (viejo) viejo.textContent = valor;
    else {
      const siguientes = { voice: ["type", "dot", "accidental", "time-modification", "stem", "notehead", "staff", "beam", "notations", "lyric"], staff: ["beam", "notations", "lyric"] }[nombre];
      nota.insertBefore(nuevo(nombre, valor), [...nota.children].find((h) => siguientes.includes(h.tagName)) ?? null);
    }
  };
  const quitar = (nota, ...nombres) => [...nota.children].filter((h) => nombres.includes(h.tagName)).forEach((h) => h.remove());
  const visibles = [...vocesPorPentagrama.keys()].filter((p) => vocesPorPentagrama[p].some(vozActiva));
  const quedanTodos = visibles.length === vocesPorPentagrama.length;
  const numeroNuevo = (numero) => visibles.indexOf(Number(numero) - 1) + 1; // 0 si ese pentagrama no se ve
  const porVoz = visibles.map(() => []); // notas ya escritas de cada pentagrama reducido a una voz, para revisar ligaduras y barras

  const elementos = [...doc.querySelectorAll("score-partwise > part > measure")];
  partituraPorVoces.compases.forEach((compas, numero) => {
    const el = elementos[numero];
    el.replaceChildren();
    const letrasPuestas = new Set();
    let cursor = 0;
    const irA = (t) => {
      if (t === cursor) return;
      const salto = nuevo(t < cursor ? "backup" : "forward");
      salto.append(nuevo("duration", Math.abs(t - cursor)));
      el.append(salto);
      cursor = t;
    };

    // Lo que no son notas (cambios de sistema, armadura, marcas, barras) va en su lugar dentro del primer pentagrama visible.
    const pendientes = [];
    const acordes = [];
    for (const { el: original, t } of compas.otros) {
      const copia = original.cloneNode(true);
      if (copia.tagName === "attributes" && !quedanTodos) {
        for (const h of [...copia.children]) {
          if (h.tagName === "staves") h.textContent = visibles.length;
          if (h.tagName === "part-symbol") h.remove();
          if (h.hasAttribute("number")) {
            const numero = numeroNuevo(h.getAttribute("number"));
            if (!numero) h.remove();
            else if (visibles.length === 1) h.removeAttribute("number");
            else h.setAttribute("number", numero);
          }
        }
      }
      if (hijo(copia, "staff")) hijo(copia, "staff").textContent = numeroNuevo(texto(copia, "staff")) || 1;
      (copia.tagName === "harmony" ? acordes : pendientes).push({ copia, t });
    }
    const ponerPendientes = (hasta) => {
      while (pendientes.length && pendientes[0].t <= hasta) el.append(pendientes.shift().copia);
    };
    const alFinal = pendientes.filter((p) => p.t >= compas.fin && p.t > 0);
    pendientes.splice(0, pendientes.length, ...pendientes.filter((p) => !alFinal.includes(p)).sort((a, b) => a.t - b.t));
    ponerPendientes(0);

    visibles.forEach((pentagrama, indice) => {
      const activas = vocesPorPentagrama[pentagrama].filter(vozActiva);
      const completo = activas.length === vocesPorPentagrama[pentagrama].length;
      const porRenglones = partituraPorVoces.vozDeRenglon !== null && activas.length === 1;
      const letras = porRenglones ? letrasDeRenglones(compas, activas[0]) : letrasVisibles(compas, pentagrama, activas, pentagrama === visibles.find((p) => p >= partituraPorVoces.pentagramaDeLetra));
      const vozBase = 4 * indice + 1;
      const suyas = compas.notas.filter((nota) => nota.pentagrama === pentagrama && nota.voces.some((v) => activas.includes(v)));
      const silencios = compas.silencios.filter((s) => s.pentagrama === pentagrama);

      // carriles: grupos de notas que no se enciman; con las dos voces activas se respetan las voces del archivo.
      const carriles = [];
      const agregar = (grupo, carril) => (carriles[carril] ??= []).push(grupo);
      if (completo) {
        const numeros = [...new Set([...suyas, ...silencios].map((nota) => nota.voz))].sort((a, b) => a - b);
        for (const nota of [...suyas, ...silencios].filter((n) => n.base === n)) {
          agregar([nota, ...suyas.filter((otra) => otra !== nota && otra.base === nota)], numeros.indexOf(nota.voz));
        }
      } else {
        const grupos = new Map();
        for (const nota of suyas) {
          const clave = nota.inicio + "|" + nota.fin;
          const grupo = grupos.get(clave) ?? [];
          if (!grupo.some((otra) => otra.midi === nota.midi)) grupo.push(nota);
          grupos.set(clave, grupo);
        }
        const finales = [];
        const ocupar = (grupo) => {
          let carril = finales.findIndex((fin) => fin <= grupo[0].inicio);
          if (carril < 0) carril = finales.length;
          finales[carril] = grupo[0].fin;
          agregar(grupo, carril);
        };
        [...grupos.values()].sort((a, b) => a[0].inicio - b[0].inicio).forEach(ocupar);
        const libres = silencios.filter((s, i) =>
          !suyas.some((n) => n.inicio < s.fin && n.fin > s.inicio) &&
          !silencios.slice(0, i).some((o) => o.inicio < s.fin && o.fin > s.inicio));
        for (const silencio of libres) agregar([silencio], 0);
      }

      carriles.forEach((grupos, carril) => {
        irA(0);
        for (const grupo of (grupos ?? []).sort((a, b) => a[0].inicio - b[0].inicio)) {
          const { inicio, fin } = grupo[0];
          irA(inicio);
          if (indice === 0 && carril === 0) ponerPendientes(inicio);
          const acorde = compas.notas.filter((otra) => otra.base === grupo[0].base);
          const esLaDeArriba = completo || !grupo[0].midi || grupo.some((n) => acorde.every((otra) => otra.midi <= n.midi));
          const ajustar = (copia) => {
            poner(copia, "voice", vozBase + carril);
            if (visibles.length === 1) quitar(copia, "staff");
            else poner(copia, "staff", indice + 1);
            if (!completo) quitar(copia, "stem");
            return copia;
          };
          if (esLaDeArriba) for (const adorno of grupo[0].base.adornos) el.append(ajustar(adorno.cloneNode(true)));
          grupo.forEach((nota, i) => {
            const copia = ajustar(nota.el.cloneNode(true));
            if (!completo) {
              quitar(copia, "chord", "beam");
              if (i > 0) copia.insertBefore(nuevo("chord"), copia.firstElementChild);
              else {
                // Las barras y ligaduras del acorde vienen en su primera nota.
                const despues = [...copia.children].find((h) => ["notations", "lyric"].includes(h.tagName)) ?? null;
                for (const barra of nota.base.el.children) if (barra.tagName === "beam") copia.insertBefore(barra.cloneNode(true), despues);
                const anotaciones = hijo(nota.base.el, "notations");
                if (nota.base !== nota && anotaciones) {
                  const propias = hijo(copia, "notations") ?? copia.insertBefore(nuevo("notations"), hijo(copia, "lyric") ?? null);
                  for (const a of anotaciones.children) {
                    if (a.tagName !== "tied" && a.tagName !== "technical" && !hijo(propias, a.tagName)) propias.append(a.cloneNode(true));
                  }
                }
              }
              if (i === 0 && carril === 0 && nota.midi) porVoz[indice].push(copia);
            }
            quitar(copia, "lyric");
            const alCentro = !nota.midi && inicio === 0 && fin === compas.fin && letras.length > 1; // el silencio de compás entero se llevaría la sílaba al centro
            if (i === 0 && !alCentro) { // también en un silencio: así no se corre de su lugar
              const letra = letras.find((l) => l.inicio === inicio && !letrasPuestas.has(l) && (!completo || l.voz === grupo[0].voz || !suyas.includes(l)));
              if (letra) {
                letrasPuestas.add(letra);
                copia.append(...letrasDe(letra.el).map((h) => h.cloneNode(true)));
                if (porRenglones) dejarRenglon(copia, activas[0]);
              }
            }
            el.append(copia);
          });
          cursor = fin;
        }
      });

      // Sílabas que caen donde la voz visible no ataca nota: van en notas invisibles.
      const sueltas = letras.filter((l) => !letrasPuestas.has(l));
      for (const letra of sueltas) {
        irA(letra.inicio);
        const copia = letra.el.cloneNode(true);
        quitar(copia, "chord", "beam", "stem", "notations", "tie", "staff");
        poner(copia, "voice", vozBase + 3);
        if (visibles.length > 1) poner(copia, "staff", indice + 1);
        copia.setAttribute("print-object", "no");
        if (porRenglones) dejarRenglon(copia, activas[0]);
        el.append(copia);
        cursor = letra.fin;
      }
    });
    ponerPendientes(Infinity);
    for (const { copia, t } of acordes) { // en su tiempo exacto, aunque la voz visible no ataque nota ahí
      irA(t);
      el.append(copia);
    }
    irA(compas.fin);
    el.append(...alFinal.map((p) => p.copia));
  });
  porVoz.forEach(quitarSinPareja);
  return new XMLSerializer().serializeToString(doc);
}

// Al juntar notas de acordes y de voces sueltas puede quedar una barra o ligadura que empieza y no termina (o al revés).
function quitarSinPareja(notas) {
  let grupo = [];
  let compas = null;
  const soltar = () => { grupo.flat().forEach((barra) => barra.remove()); grupo = []; };
  for (const nota of notas) {
    const barras = [...nota.children].filter((h) => h.tagName === "beam");
    const tipo = barras.find((b) => (b.getAttribute("number") ?? "1") === "1")?.textContent.trim();
    if (grupo.length && (nota.parentElement !== compas || !tipo || tipo === "begin")) soltar();
    compas = nota.parentElement;
    if (!tipo) continue;
    if (!grupo.length && tipo !== "begin") { barras.forEach((b) => b.remove()); continue; }
    grupo.push(barras);
    if (tipo === "end") grupo = [];
  }
  soltar();

  const abiertas = new Map();
  for (const nota of notas) {
    const ligaduras = [...nota.querySelectorAll("notations > slur")];
    for (const l of ligaduras.filter((x) => x.getAttribute("type") === "stop")) {
      if (!abiertas.delete(l.getAttribute("number") ?? "1")) l.remove();
    }
    for (const l of ligaduras.filter((x) => x.getAttribute("type") === "start")) {
      const numero = l.getAttribute("number") ?? "1";
      abiertas.get(numero)?.remove();
      abiertas.set(numero, l);
    }
  }
  abiertas.forEach((l) => l.remove());
}

// Las mismas notas, con clave de Do en tercera línea en todos los pentagramas.
export const enClaveDeDo = () => opciones.afinacion === "claveDeDo";
export function conClaveDeDo(xml) {
  const doc = new DOMParser().parseFromString(xml, "text/xml");
  for (const parte of doc.querySelectorAll("score-partwise > part")) {
    const puestas = new Set(); // los cambios de clave a media partitura ya no hacen falta
    for (const clave of parte.querySelectorAll("attributes > clef")) {
      const pentagrama = clave.getAttribute("number") ?? "1";
      if (puestas.has(pentagrama)) {
        clave.remove();
        continue;
      }
      puestas.add(pentagrama);
      const signo = doc.createElement("sign");
      signo.textContent = "C";
      const linea = doc.createElement("line");
      linea.textContent = "3";
      clave.replaceChildren(signo, linea);
    }
  }
  return new XMLSerializer().serializeToString(doc);
}
