// Abre las partituras (.mya) solo en memoria: 12 bytes de vector y después el .mxl en AES-256-GCM. Cada himno tiene su llave.
const DISFRAZ = "Cantad alegres a Dios, habitantes de toda la tierra";
const enBytes = (texto) => new TextEncoder().encode(texto);

async function llaveDe(nombre, llave) {
  const mascara = new Uint8Array(await crypto.subtle.digest("SHA-256", enBytes(DISFRAZ)));
  const bytes = Uint8Array.from(atob(llave), (letra, i) => letra.charCodeAt(0) ^ mascara[i]);
  const base = await crypto.subtle.importKey("raw", bytes, "HKDF", false, ["deriveKey"]);
  return crypto.subtle.deriveKey(
    { name: "HKDF", hash: "SHA-256", salt: new Uint8Array(), info: enBytes(nombre) },
    base, { name: "AES-GCM", length: 256 }, false, ["decrypt"],
  );
}

// [direccion] termina en "majestuoso/mya/100.mya".
export async function descifrar(datos, direccion, llave) {
  const [, himnario, numero] = direccion.match(/([^/]+)\/mya\/(\d+)\.mya$/);
  const clave = await llaveDe(`${himnario}/${numero}`, llave);
  return new Blob([await crypto.subtle.decrypt({ name: "AES-GCM", iv: datos.slice(0, 12) }, clave, datos.slice(12))]);
}
