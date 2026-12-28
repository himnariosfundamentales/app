// Lo único que carga la app (ver lib/services/reproductor_service.dart): trae las bibliotecas y los estilos, y después el resto.
const aqui = (archivo) => new URL(archivo, import.meta.url).href;
function traerScript(archivo) {
  return new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = aqui(archivo);
    script.onload = resolve;
    script.onerror = () => { script.remove(); reject(new Error("No se pudo cargar " + archivo)); };
    document.head.append(script);
  });
}
function traerEstilos() {
  return new Promise((resolve, reject) => {
    const estilos = document.createElement("link");
    estilos.rel = "stylesheet";
    estilos.href = aqui("reproductor.css");
    estilos.onload = resolve;
    estilos.onerror = () => { estilos.remove(); reject(new Error("No se pudieron cargar los estilos")); };
    document.head.append(estilos);
  });
}

let preparado = null;
export function preparar() {
  preparado ??= Promise.all([
    traerScript("lib/opensheetmusicdisplay.min.js"),
    traerScript("lib/Tone.js"),
    traerEstilos(),
  ]).then(() => import("./control.js")).catch((error) => {
    preparado = null; // para poder reintentar
    throw error;
  });
  return preparado;
}
