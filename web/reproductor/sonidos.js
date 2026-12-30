// Los sonidos: piano, cuerdas, alientos, coro y el clic del metrónomo.
import { estado, mensajeActual, opciones, trabajo } from "./estado.js";
import { tituloActual } from "./partitura.js";

// Vienen dentro de la app (assets/sonidos), que los guarda al descargar un himnario: así suena sin internet.
const SONIDOS = new URL("../assets/assets/sonidos/", import.meta.url).href;

// Una muestra cada 3 semitonos; el Sampler afina las notas de en medio.
function mapaDeMuestras(desdeOctava, hastaOctava, archivos) {
  const mapa = {};
  for (let octava = desdeOctava; octava <= hastaOctava; octava++) {
    ["C", "D#", "F#", "A"].forEach((nota, i) => { mapa[nota + octava] = archivos[i] + octava + ".mp3"; });
  }
  return mapa;
}

// Piano de Salamander (las muestras de los ejemplos de Tone.js); si no cargan, un sintetizador.
let piano = new Tone.Sampler({
  urls: mapaDeMuestras(1, 7, ["C", "Ds", "Fs", "A"]),
  baseUrl: SONIDOS + "piano/",
  release: 1,
  onerror: () => {
    if (!(piano instanceof Tone.Sampler)) return;
    const sintetizador = new Tone.PolySynth(Tone.Synth).toDestination();
    sintetizador.volume.value = -8;
    if (instrumento === piano) instrumento = sintetizador;
    piano = sintetizador;
  },
}).toDestination();
export let instrumento = piano; // el que suena

// Cuerdas y alientos (soundfont FluidR3). Cada muestra dura 3 segundos: su parte sostenida se repite para que las notas largas no se corten.
class InstrumentoSostenido {
  constructor(nombre, volumen) {
    this.salida = new Tone.Volume(volumen).toDestination();
    this.muestras = [];
    this.sonando = new Set();
    const urls = mapaDeMuestras(2, 5, ["C", "Eb", "Gb", "A"]);
    this.listo = Promise.all(Object.entries(urls).map(async ([nota, archivo]) => {
      const sonido = await Tone.ToneAudioBuffer.fromUrl(SONIDOS + nombre + "/" + archivo);
      this.muestras.push({ midi: Tone.Frequency(nota).toMidi(), ...prepararRepeticion(sonido) });
    }));
  }
  triggerAttackRelease(nota, segundos, hora, fuerza) {
    const midi = Tone.Frequency(nota).toMidi();
    const muestra = this.muestras.reduce((a, b) => (Math.abs(b.midi - midi) < Math.abs(a.midi - midi) ? b : a));
    const fuente = new Tone.ToneBufferSource({
      url: muestra.sonido, loop: true, loopStart: muestra.desde, loopEnd: muestra.hasta,
      playbackRate: 2 ** ((midi - muestra.midi) / 12), fadeOut: 0.18, curve: "exponential",
      onended: () => this.sonando.delete(fuente),
    }).connect(this.salida);
    this.sonando.add(fuente);
    fuente.start(hora, 0, undefined, fuerza);
    fuente.stop(hora + segundos);
  }
  releaseAll() {
    for (const fuente of this.sonando) fuente.stop(Tone.now());
  }
}

// Busca dónde la onda vuelve a coincidir consigo misma y funde el final de la vuelta con su principio, para que no se oiga el brinco.
function prepararRepeticion(original) {
  const hz = original.sampleRate;
  const canales = Array.from({ length: original.numberOfChannels }, (_, c) => Float32Array.from(original.getChannelData(c)));
  const onda = canales[0];
  const principio = Math.round(hz * 1);
  const fundido = Math.round(hz * 0.25);
  const ventana = Math.min(4096, fundido);
  const mayor = onda.length - Math.round(hz * 0.1) - principio;
  let vuelta = mayor;
  let mejor = -Infinity;
  for (let largo = mayor - Math.round(hz * 0.03); largo <= mayor; largo++) {
    let parecido = 0;
    let energia = 1e-9;
    for (let i = principio - ventana; i < principio; i += 2) {
      parecido += onda[i] * onda[i + largo];
      energia += onda[i + largo] ** 2;
    }
    parecido /= Math.sqrt(energia);
    if (parecido > mejor) [mejor, vuelta] = [parecido, largo];
  }
  const final = principio + vuelta;
  for (const canal of canales) {
    for (let i = 0; i < fundido; i++) {
      const entra = (i + 1) / fundido;
      canal[final - fundido + i] = canal[final - fundido + i] * (1 - entra) + canal[principio - fundido + i] * entra;
    }
  }
  return {
    sonido: Tone.ToneAudioBuffer.fromArray(canales.map((canal) => canal.slice(0, final + 64))),
    desde: principio / hz,
    hasta: final / hz,
  };
}

const VOLUMENES = { violin: 1, viola: 2, cello: 3, flute: 0, clarinet: -2, trumpet: 0, french_horn: 0 }; // dB, para que suenen parejos con el piano
const sostenidos = {}; // los ya cargados
export async function cambiarInstrumento() {
  const nombre = opciones.instrumento;
  const mensaje = mensajeActual();
  if (nombre !== "piano") {
    sostenidos[nombre] ??= new InstrumentoSostenido(nombre, VOLUMENES[nombre]);
    try {
      if (trabajo.reproduciendo === "detenido") estado("Cargando el instrumento…");
      await sostenidos[nombre].listo;
    } catch {
      delete sostenidos[nombre];
      if (opciones.instrumento !== nombre) return;
      opciones.instrumento = Object.keys(sostenidos).find((n) => sostenidos[n] === instrumento) ?? "piano";
      estado("No se pudieron cargar los sonidos de ese instrumento");
      return;
    }
    if (mensajeActual() === "Cargando el instrumento…") estado(mensaje === "Cargando el instrumento…" ? tituloActual() : mensaje);
    if (opciones.instrumento !== nombre) return; // ya se eligió otro
  }
  const nuevo = nombre === "piano" ? piano : sostenidos[nombre];
  if (nuevo === instrumento) return;
  instrumento.releaseAll();
  instrumento = nuevo;
}

// Coro "aah" (Choir Aahs del soundfont MusyngKite) que canta las mismas voces que el piano; se carga al activarlo.
export let coro = null;
export let salidaDelCoro = null;
export function prepararCoro() {
  if (coro) return;
  // Con cuatro voces juntas el "aah" suena áspero y le compite al piano: se le quita brillo y un poco del centro.
  salidaDelCoro = new Tone.Filter({ type: "lowpass", frequency: 2400, rolloff: -12, Q: 0.5 }).toDestination();
  const centro = new Tone.Filter({ type: "peaking", frequency: 900, Q: 0.8, gain: -4 }).connect(salidaDelCoro);
  coro = new Tone.Sampler({
    urls: mapaDeMuestras(2, 6, ["C", "Eb", "Gb", "A"]),
    baseUrl: SONIDOS + "coro/",
    attack: 0.06,
    release: 0.5,
    volume: 1,
    onerror: () => {
      opciones.canto = false;
      estado("No se pudieron cargar los sonidos del coro");
    },
  }).connect(centro);
}

// Clic del metrónomo: más agudo y fuerte en el primer pulso; en 6/8, 9/8 y 12/8 también se marca un poco cada grupo de tres.
export const clic = new Tone.Synth({
  oscillator: { type: "triangle" },
  envelope: { attack: 0.001, decay: 0.06, sustain: 0, release: 0.02 },
}).toDestination();
export const CLICS = {
  fuerte: { nota: "A6", fuerza: 1 },
  medio: { nota: "E6", fuerza: 0.6 },
  debil: { nota: "A5", fuerza: 0.45 },
};

// El oído no percibe el volumen en línea recta: al cuadrado, la mitad de la barra se oye como la mitad.
export function ponerVolumen(volumen) {
  Tone.getDestination().volume.linearRampTo(Tone.gainToDb((volumen / 100) ** 2), 0.05);
}
