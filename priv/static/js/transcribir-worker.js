// Pasa la voz a texto dentro del propio navegador, con Whisper (transformers.js).
//
// Vive en un hilo aparte para no congelar la página. El audio no sale de este ordenador: lo
// único que se descarga, la primera vez, es la biblioteca (de jsDelivr) y el modelo (de Hugging
// Face); el navegador los guarda para las siguientes.
//
// Entra:  { tipo: "cargar" }  y  { tipo: "oir", id, audio: Float32Array a 16 kHz, lang }
// Sale:   { tipo: "progreso", pct }, { tipo: "listo" }, { tipo: "texto", id, texto },
//         { tipo: "error", id?, motivo }
import { pipeline } from "https://cdn.jsdelivr.net/npm/@huggingface/transformers@4.3.2/dist/transformers.min.js";

const MODELO = "onnx-community/whisper-base";
let escriba = null;

async function cargar() {
  if (escriba) return escriba;
  // Con tarjeta gráfica (WebGPU) va mucho más rápido; sin ella, por WebAssembly.
  let gpu = false;
  try { gpu = Boolean(self.navigator.gpu && (await self.navigator.gpu.requestAdapter())); } catch { gpu = false; }
  const pesos = {};
  const progreso = (p) => {
    if (p.status !== "progress" || !p.total) return;
    pesos[p.file] = [p.loaded, p.total];
    const [hecho, total] = Object.values(pesos).reduce(([a, b], [c, d]) => [a + c, b + d], [0, 0]);
    self.postMessage({ tipo: "progreso", pct: Math.round((100 * hecho) / total) });
  };
  const intento = (device, dtype) =>
    pipeline("automatic-speech-recognition", MODELO, { device, dtype, progress_callback: progreso });
  escriba = gpu
    ? intento("webgpu", { encoder_model: "fp32", decoder_model_merged: "q4" }).catch(() => intento("wasm", "q8"))
    : intento("wasm", "q8");
  return escriba;
}

self.addEventListener("message", async ({ data }) => {
  try {
    const modelo = await cargar();
    if (data.tipo === "cargar") { self.postMessage({ tipo: "listo" }); return; }
    if (data.tipo === "oir") {
      const salida = await modelo(data.audio, { language: data.lang, task: "transcribe" });
      self.postMessage({ tipo: "texto", id: data.id, texto: String(salida.text || "").trim() });
    }
  } catch (e) {
    escriba = null;
    self.postMessage({ tipo: "error", id: data.id, motivo: String(e).slice(0, 200) });
  }
});
