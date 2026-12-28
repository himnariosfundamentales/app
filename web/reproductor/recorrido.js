// Por dónde va cada estrofa cuando la hoja repite, tiene finales distintos, "D.C. al Fine" o CODA.
// La partitura se lee de corrido, cada compás una vez, y aquí se dice en qué orden se tocan.
let marcas = [];
export function leerMarcas(xml) {
  const doc = new DOMParser().parseFromString(xml, "text/xml");
  let final = null; // los números de la casilla de final abierta, como "1, 2"
  marcas = [...doc.querySelectorAll("score-partwise > part:first-of-type > measure")].map((compas) => {
    const hay = (selector) => compas.querySelector(selector) !== null;
    final = compas.querySelector('ending[type="start"]')?.getAttribute("number") ?? final;
    const marca = {
      abre: hay('repeat[direction="forward"]'),
      cierra: hay('repeat[direction="backward"]'),
      final,
      fine: hay('sound[fine="yes"]'),
      alPrincipio: hay('sound[dacapo="yes"]'),
      coda: [...compas.querySelectorAll("words")].some((palabras) => /^\s*coda\b/i.test(palabras.textContent)),
      estrofas: new Set([...compas.querySelectorAll("lyric")].map((letra) => letra.getAttribute("number"))).size,
      empieza: [...compas.querySelectorAll("lyric > text")].some((texto) => /^\s*1\s*\./.test(texto.textContent)),
    };
    if (hay('ending[type="stop"], ending[type="discontinue"]')) final = null;
    return marca;
  });
}

// Los tramos de una estrofa: [[primer compás, último compás], ...]
export function tramosDeEstrofa(numero, cuantas) {
  const esUltima = numero === cuantas;
  const fin = marcas.length - 1;
  const alPrincipio = marcas.findIndex((m) => m.alPrincipio);
  if (alPrincipio >= 0) return conRegreso(alPrincipio, numero, cuantas);
  const cierra = marcas.findIndex((m) => m.cierra);
  if (cierra < 0) return [[0, fin]];
  const abre = marcas.findLastIndex((m, i) => m.abre && i <= cierra);
  const primerFinal = marcas.findIndex((m) => m.final);
  const segundaVuelta = (desde) => primerFinal < 0 ? [[desde, fin]] : [[desde, primerFinal - 1], [cierra + 1, fin]];
  if (abre >= 0) return [[0, cierra], ...segundaVuelta(abre)]; // solo se repite el coro, dentro de cada estrofa
  return esUltima ? segundaVuelta(0) : [[0, cierra]]; // cada vuelta es una estrofa
}

function conRegreso(alPrincipio, numero, cuantas) {
  const esUltima = numero === cuantas;
  const salida = marcas.findIndex((m) => m.fine); // el Fine, o de donde se va a la CODA
  const coda = marcas.findIndex((m, i) => m.coda && i > alPrincipio);
  if (coda >= 0) {
    if (esUltima) return [[0, salida], [coda, marcas.length - 1]];
    // Con dos finales, el primero regresa al principio y el segundo sigue al puente, antes de la última estrofa.
    const primero = marcas.findIndex((m) => m.final);
    const segundo = marcas.findIndex((m, i) => m.final && i > primero && m.final !== marcas[primero].final);
    if (primero < 0 || segundo < 0) return [[0, alPrincipio]];
    return numero < cuantas - 1 ? [[0, segundo - 1]] : [[0, primero - 1], [segundo, alPrincipio]];
  }
  const completa = [0, alPrincipio], hastaFine = [0, salida];
  // Antes del Fine va el coro: se canta antes de cada estrofa y una vez más al terminar.
  if (!marcas.slice(0, salida + 1).some((m) => m.empieza)) return esUltima ? [completa, hastaFine] : [completa];
  // La estrofa ocupa toda la hoja: el coro es el regreso, en cada una.
  if (marcas[alPrincipio].estrofas > 1) return [completa, hastaFine];
  // La estrofa va antes del Fine y el coro después: se termina con la última estrofa.
  return esUltima && cuantas > 1 ? [hastaFine] : esUltima ? [completa, hastaFine] : [completa];
}
