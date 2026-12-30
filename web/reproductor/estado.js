// Lo que se elige en la app y lo que el motor le cuenta a la app.
export const opciones = {
  tempo: 80, // el del himno, al abrirlo
  afinacion: "0", // semitonos que se transporta lo escrito, o "claveDeDo"
  octava: 0, // también en semitonos: 12, 0 o -12
  volumen: 100, // de todo lo que suena, de 0 a 100
  instrumento: "piano",
  voces: { S: true, A: true, T: true, B: true, C: true, M: true },
  introduccion: true,
  estrofas: 1,
  libro: false, // si los sistemas son los del himnario impreso
  tamano: 100, // de las notas, en %; en el libro lo da el ancho de la hoja
  letra: true,
  canto: true,
  metronomo: false, // si suena
  metronomoVisible: false, // si se ve su cuadro; solo cuando suena
};

// Lo que se puede restablecer en cada grupo de los ajustes, y a qué valor. Al abrir un himno se anotan los suyos, y la afinación, la del himnario.
export const deFabrica = {
  tempo: { tempo: 80, metronomo: opciones.metronomo, metronomoVisible: opciones.metronomoVisible },
  sonido: { volumen: opciones.volumen, voces: { ...opciones.voces }, instrumento: opciones.instrumento, canto: opciones.canto },
  queSeToca: { introduccion: true, estrofas: 1 },
  partitura: { libro: opciones.libro, tamano: opciones.tamano, letra: opciones.letra },
  transposicion: { afinacion: "0", octava: 0 },
};
const gruposCambiados = () => Object.keys(deFabrica).filter((grupo) =>
  Object.entries(deFabrica[grupo]).some(([nombre, valor]) => JSON.stringify(opciones[nombre]) !== JSON.stringify(valor)));

// reproduciendo: detenido | sonando | pausa. cargando: al abrir un himno; al terminar se dibuja con lo que esté elegido.
export const trabajo = { redibujando: false, cargando: false, reproduciendo: "detenido" };

const paraLaApp = { mensaje: "", color: "", error: "", listo: false, voces: [], separaVoces: false, tieneIntroduccion: false };
let avisarALaApp = null;
export function escuchar(funcion) { avisarALaApp = funcion; }
export function avisar(cambios = {}) {
  Object.assign(paraLaApp, cambios);
  avisarALaApp?.(JSON.stringify({ ...paraLaApp, estado: trabajo.reproduciendo, opciones, cambiados: gruposCambiados() }));
}
export const estado = (mensaje) => avisar({ mensaje });
export const mensajeActual = () => paraLaApp.mensaje;
