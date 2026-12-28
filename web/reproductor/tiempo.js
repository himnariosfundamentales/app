// De la duración escrita (en redondas) al reloj de Tone.js.
export const transporte = Tone.getTransport();
export const dibujo = Tone.getDraw();
export const aTicks = (redondas) => Math.round(redondas * 4 * transporte.PPQ);
