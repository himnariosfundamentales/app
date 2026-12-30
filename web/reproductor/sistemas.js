// Reparte los compases en sistemas según el ancho de la hoja, sin seguir los cortes del libro.
const cortesDelLibro = new WeakMap(); // de cada compás, si en el libro empieza sistema o página

export function ponerCortesDelLibro(compases) {
  for (const compas of compases) {
    const corte = cortesDelLibro.get(compas);
    if (corte) Object.assign(compas, corte);
    compas.sigueEnElOtro = false;
  }
}

function ponerCortes(compases, primeros) {
  compases.forEach((compas, i) => {
    if (!cortesDelLibro.has(compas)) {
      cortesDelLibro.set(compas, { printNewSystemXml: compas.printNewSystemXml, printNewPageXml: compas.printNewPageXml });
    }
    compas.printNewSystemXml = primeros.has(i);
    compas.printNewPageXml = false;
  });
}

// El libro parte algunos compases en dos, entre un sistema y otro: aquí las dos mitades van juntas.
const esMitad = (compas) => compas.Duration.RealValue < compas.ActiveTimeSignature.RealValue - 1e-9;
function sigueEnElOtro(compases, i) {
  const [uno, otro] = [compases[i], compases[i + 1]];
  if (i === 0 || !otro || !esMitad(uno) || !esMitad(otro) || compases[i - 1].sigueEnElOtro) return false;
  return Math.abs(uno.Duration.RealValue + otro.Duration.RealValue - uno.ActiveTimeSignature.RealValue) < 1e-9;
}

const sistemasDibujados = (osmd) => osmd.GraphicSheet.MusicPages.flatMap((pagina) => pagina.MusicSystems);

// [acomodar] acomoda la partitura, sin dibujarla, con los cortes que tenga puestos.
export function repartirCompases(osmd, acomodar) {
  const compases = osmd.Sheet.SourceMeasures;
  compases.forEach((compas) => { compas.sigueEnElOtro = false; });
  compases.forEach((compas, i) => { compas.sigueEnElOtro = sigueEnElOtro(compases, i); });
  ponerCortes(compases, new Set());
  acomodar();
  const reglas = osmd.EngravingRules;
  let disponible = osmd.Sheet.pageWidth - reglas.PageLeftMargin - reglas.PageRightMargin - reglas.SystemLeftMargin - reglas.SystemRightMargin;
  const medidas = osmd.GraphicSheet.MeasureList.map((pentagramas) => {
    const vistos = pentagramas.filter(Boolean);
    const mayor = (dato) => Math.max(0, ...vistos.map((m) => m[dato] || 0));
    return { notas: mayor("minimumStaffEntriesWidth") + mayor("endInstructionsWidth"), inicio: mayor("beginInstructionsWidth") };
  });
  // Lo que ocupan la clave y la armadura al empezar un sistema.
  const iniciales = sistemasDibujados(osmd).slice(1).map((s) => medidas[s.StaffLines[0].Measures[0].parentSourceMeasure.measureListIndex].inicio);
  const clave = iniciales.length ? Math.max(...iniciales) : medidas[0].inicio;
  for (let intento = 0; intento < 6; intento++) {
    const primeros = mejorReparto(medidas, compases, clave, disponible);
    ponerCortes(compases, primeros);
    acomodar();
    if (sistemasDibujados(osmd).length <= primeros.size + 1) return;
    disponible *= 0.95; // alguno no cupo como se calculó
  }
}

// Los cortes que dejan los sistemas más parejos: los primeros compases de cada sistema, sin contar el del himno.
function mejorReparto(medidas, compases, clave, disponible) {
  const n = medidas.length;
  const costo = [0]; // el del mejor reparto de los primeros i compases
  const desde = [0]; // dónde empieza su último sistema
  for (let fin = 1; fin <= n; fin++) {
    costo[fin] = Infinity;
    let ancho = 0;
    for (let inicio = fin - 1; inicio >= 0; inicio--) {
      ancho += medidas[inicio].notas;
      const ocupado = ancho + (inicio === 0 ? medidas[0].inicio : clave);
      if (ocupado > disponible && inicio < fin - 1) break; // un compás solo se acepta aunque no quepa
      const hueco = Math.max(0, 1 - ocupado / disponible);
      const parte = (compases[fin - 1].sigueEnElOtro ? 10 : 0) + (inicio > 0 && compases[inicio - 1].sigueEnElOtro ? 10 : 0);
      const total = costo[inicio] + hueco ** 2 + 0.05 + parte;
      if (total < costo[fin]) [costo[fin], desde[fin]] = [total, inicio];
    }
  }
  const primeros = new Set();
  for (let i = desde[n]; i > 0; i = desde[i]) primeros.add(i);
  return primeros;
}
