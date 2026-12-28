// Lo que se elige en la app y lo que el motor le cuenta a la app.
export const opciones = {
  tempo: 80,
  afinacion: "0", // semitonos que se transporta lo escrito, o "claveDeDo"
  octava: 0, // también en semitonos: 12, 0 o -12
  instrumento: "piano",
  voces: { S: true, A: true, T: true, B: true, C: true, M: true },
  introduccion: true,
  estrofas: 1,
  letra: true,
  canto: true,
  metronomo: true, // si suena
  metronomoVisible: false, // si se ve su cuadro; solo cuando suena
};

// reproduciendo: detenido | sonando | pausa. cargando: al abrir un himno; al terminar se dibuja con lo que esté elegido.
export const trabajo = { redibujando: false, cargando: false, reproduciendo: "detenido" };

const paraLaApp = { mensaje: "", color: "", error: "", listo: false, voces: [], separaVoces: false, tieneIntroduccion: false };
let avisarALaApp = null;
export function escuchar(funcion) { avisarALaApp = funcion; }
export function avisar(cambios = {}) {
  Object.assign(paraLaApp, cambios);
  avisarALaApp?.(JSON.stringify({ ...paraLaApp, estado: trabajo.reproduciendo, opciones }));
}
export const estado = (mensaje) => avisar({ mensaje });
export const mensajeActual = () => paraLaApp.mensaje;
