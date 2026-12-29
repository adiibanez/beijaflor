// La transcripción en vivo de lo que alguien graba en el buzón.
//
// Mientras la persona habla, se va escuchando el mismo micrófono, y cada pocos segundos se le
// pasa el trozo a Whisper (ver transcribir-worker.js), que corre dentro del navegador. La voz no
// sale del ordenador. El texto aparece mientras se habla y viaja con el mensaje, para poder
// traducirlo después.
//
// Whisper trabaja por ventanas: aquí, de unos 24 segundos. Dentro de la ventana el texto se va
// rehaciendo según llega más voz; al cerrarla queda fijo y empieza la siguiente.

// El idioma en que se le dice a Whisper que escuche: el de la página. Los dialectos suizos se
// escuchan como alemán. Tigriña y dhivehi no los sabe: ahí no se ofrece.
const IDIOMAS = {
  es: "es", ca: "ca", de: "de", en: "en", fr: "fr", it: "it", pt: "pt", ru: "ru", uk: "uk", pl: "pl", mk: "mk", ro: "ro",
  ja: "ja", ko: "ko", zh: "zh", ar: "ar", hi: "hi", ta: "ta", ur: "ur", fa: "fa", prs: "fa", ps: "ps", am: "am", gsw: "de", wae: "de",
};
const HZ = 16000;
const VENTANA = 24 * HZ; // muestras por ventana
const PASO = 2 * HZ; // cada cuánta voz nueva se vuelve a escuchar
const SILENCIO = 0.004; // por debajo de esto no hay nadie hablando: Whisper se inventaría algo

export function puedeTranscribir(lang) {
  return Boolean(IDIOMAS[lang] && window.Worker && window.WebAssembly && (window.AudioContext || window.webkitAudioContext));
}

// alCambiar({ texto, estado }): estado es "cargando 37", "oyendo", "terminando", "listo" o "error".
export function crearTranscriptor(lang, alCambiar, rutaObrero = "/js/transcribir-worker.js") {
  let obrero = null, cargado = false, ocupado = false, roto = false;
  let contexto = null, nodo = null, fuente = null, vigia = null;
  let trozos = [], largo = 0, oido = 0; // la ventana en curso
  let firme = "", vivo = "", turno = 0, cierre = null, parando = false;

  const texto = () => [firme, vivo].filter(Boolean).join(" ").trim();
  const avisa = (estado) => alCambiar({ texto: texto(), estado });

  function arrancarObrero() {
    if (obrero) return;
    obrero = new Worker(rutaObrero, { type: "module" });
    obrero.addEventListener("error", () => { roto = true; avisa("error"); terminar(); });
    obrero.addEventListener("message", ({ data }) => {
      if (data.tipo === "progreso" && !cargado) avisa("cargando " + data.pct);
      if (data.tipo === "listo") { cargado = true; avisa(contexto ? "oyendo" : "listo"); mirar(); }
      if (data.tipo === "error") { roto = true; ocupado = false; avisa("error"); terminar(); }
      if (data.tipo === "texto") {
        ocupado = false;
        if (data.id.fijo) { firme = [firme, data.texto].filter(Boolean).join(" "); vivo = ""; }
        else if (data.id.turno === turno) vivo = data.texto;
        avisa(parando ? "terminando" : "oyendo");
        mirar();
      }
    });
    avisa("cargando 0");
    obrero.postMessage({ tipo: "cargar" });
  }

  function juntar() {
    const todo = new Float32Array(largo);
    let i = 0;
    for (const t of trozos) { todo.set(t, i); i += t.length; }
    return todo;
  }
  const fuerte = (audio) => {
    let suma = 0;
    for (let i = 0; i < audio.length; i += 8) suma += audio[i] * audio[i];
    return Math.sqrt(suma / (audio.length / 8)) > SILENCIO;
  };

  // ¿Toca mandarle algo a Whisper?
  function mirar() {
    if (roto || !cargado || ocupado) return;
    const llena = largo >= VENTANA;
    if (llena || (parando && largo > HZ / 2)) {
      // Se cierra la ventana: lo que salga queda fijo, y lo que siga hablando va a la siguiente.
      const audio = juntar();
      trozos = []; largo = 0; oido = 0; turno++;
      if (fuerte(audio)) { ocupado = true; obrero.postMessage({ tipo: "oir", id: { fijo: true }, audio, lang: IDIOMAS[lang] }, [audio.buffer]); }
      else { vivo = ""; mirar(); }
    } else if (!parando && largo - oido >= PASO) {
      const audio = juntar();
      oido = largo;
      if (fuerte(audio)) { ocupado = true; obrero.postMessage({ tipo: "oir", id: { turno }, audio, lang: IDIOMAS[lang] }, [audio.buffer]); }
    } else if (parando) {
      terminar();
    }
  }

  function terminar() {
    if (!cierre) return;
    clearInterval(vigia);
    const listo = cierre;
    cierre = null; parando = false;
    if (!roto) avisa("listo");
    listo(texto());
  }

  return {
    // Empieza a escuchar el micrófono que ya está grabando.
    empezar(toma) {
      if (roto) return;
      firme = ""; vivo = ""; trozos = []; largo = 0; oido = 0; parando = false; turno++;
      arrancarObrero();
      const Contexto = window.AudioContext || window.webkitAudioContext;
      contexto = new Contexto({ sampleRate: HZ });
      fuente = contexto.createMediaStreamSource(new MediaStream(toma.getAudioTracks()));
      nodo = contexto.createScriptProcessor(4096, 1, 1);
      nodo.onaudioprocess = (e) => {
        const t = new Float32Array(e.inputBuffer.getChannelData(0));
        trozos.push(t); largo += t.length;
      };
      const mudo = contexto.createGain();
      mudo.gain.value = 0; // hace falta llegar a la salida para que el nodo trabaje; en silencio
      fuente.connect(nodo); nodo.connect(mudo); mudo.connect(contexto.destination);
      vigia = setInterval(mirar, 700);
      if (cargado) avisa("oyendo");
    },
    // Deja de escuchar y devuelve (cuando acaba) el texto entero.
    parar() {
      if (!contexto) return Promise.resolve(texto());
      try { nodo.disconnect(); fuente.disconnect(); contexto.close(); } catch { /* ya estaba cerrado */ }
      contexto = null;
      if (roto) return Promise.resolve(texto());
      parando = true;
      avisa("terminando");
      return new Promise((hecho) => {
        cierre = hecho;
        // Si el modelo aún se está descargando o el ordenador no puede, no se espera para siempre.
        setTimeout(() => { if (cierre === hecho) { clearInterval(vigia); cierre = null; parando = false; avisa("listo"); hecho(texto()); } }, 45000);
        mirar();
      });
    },
    texto,
  };
}
