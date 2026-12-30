// Mientras se arrastra la barra del ancho se estira una foto de la partitura: con el dibujo de verdad, el navegador vuelve
// a acomodar todas las sílabas en cada paso.
const SOLO_AQUI = ".reproductor .hoja "; // en la foto no existen la hoja ni lo que la rodea
let turno = 0;
let puesta = null; // { lienzo, svg }

export async function ponerFoto(svg) {
  quitarFoto();
  if (!svg) return;
  const este = turno;
  const { width, height } = svg.getBoundingClientRect();
  const copia = svg.cloneNode(true);
  copia.setAttribute("xmlns", "http://www.w3.org/2000/svg");
  copia.setAttribute("width", width);
  copia.setAttribute("height", height);
  copia.append(Object.assign(document.createElementNS("http://www.w3.org/2000/svg", "style"), { textContent: estilosDelDibujo() }));
  const direccion = URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(copia)], { type: "image/svg+xml" }));
  const imagen = new Image();
  imagen.src = direccion;
  try {
    await imagen.decode();
  } catch {
    return; // sin foto se estira el dibujo
  } finally {
    URL.revokeObjectURL(direccion);
  }
  if (este !== turno) return; // ya se soltó la barra
  const lienzo = document.createElement("canvas");
  lienzo.width = Math.round(width * devicePixelRatio);
  lienzo.height = Math.round(height * devicePixelRatio);
  lienzo.style.cssText = `display: block; width: ${width}px; height: ${height}px`;
  lienzo.getContext("2d").drawImage(imagen, 0, 0, lienzo.width, lienzo.height);
  svg.before(lienzo);
  svg.style.display = "none";
  puesta = { lienzo, svg };
}

export function quitarFoto() {
  turno++;
  puesta?.lienzo.remove();
  puesta?.svg.style.removeProperty("display");
  puesta = null;
}

function estilosDelDibujo() {
  const reglas = [...document.styleSheets].filter((hoja) => hoja.href?.includes("reproductor.css")).flatMap((hoja) => [...hoja.cssRules]);
  return reglas.map((regla) => regla.cssText).filter((texto) => texto.includes("osmd-") || texto.startsWith(".marca-"))
    .map((texto) => texto.replaceAll(SOLO_AQUI, "")).join("\n");
}
