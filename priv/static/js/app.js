// Beija Flor — arranque de LiveView. Sin compilación: módulos ES servidos tal cual.
// phoenix.mjs y phoenix_live_view.esm.js se copian de deps/ con `mix assets.vendor`.
import { Socket } from "/vendor/phoenix.mjs";
import { LiveSocket } from "/vendor/phoenix_live_view.esm.js";
import { PulsoCaptura } from "/js/pulso-captura.js";
import { Bandada } from "/js/colibries.js";
import { crearTranscriptor, puedeTranscribir } from "/js/transcribir.js";

const csrf = document.querySelector("meta[name='csrf-token']").getAttribute("content");
const liveSocket = new LiveSocket("/live", Socket, {
  params: { _csrf_token: csrf },
  hooks: { PulsoCaptura, Bandada },
});
liveSocket.connect();
window.liveSocket = liveSocket;

// En el móvil el idioma y el tema van en listas desplegables: al elegir, se cambia.
["tema-elegir"].forEach((id) => {
  const lista = document.getElementById(id);
  if (lista) lista.addEventListener("change", () => lista.form.submit());
});

// ---------- El selector de idioma ----------
// Se abre y se cierra solo (es un <details>). Aquí va el buscador: se escribe «deu», «ale» o
// «ger» y queda Deutsch; Intro lleva al primero que queda. Escape o tocar fuera lo cierra.
const lenguas = document.getElementById("lenguas");
if (lenguas) {
  const busca = document.getElementById("lenguas-busca");
  const llano = (t) => t.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  const enlaces = [...lenguas.querySelectorAll(".lenguas-arbol a")];
  const filtrar = () => {
    const q = llano(busca.value.trim());
    // Primero por principio de palabra («ale» → alemán, no «valencià»); si así no sale nada,
    // por cualquier trozo («عرب» dentro de «العربية»).
    const textos = enlaces.map((a) => llano(a.textContent + " " + a.dataset.busca));
    const empieza = textos.map((t) => t.split(/[\s()]+/).some((palabra) => palabra.startsWith(q)));
    const vale = empieza.some(Boolean) ? empieza : textos.map((t) => t.includes(q));
    enlaces.forEach((a, i) => { a.hidden = q !== "" && !vale[i]; });
    lenguas.querySelectorAll(".lenguas-rama, .lenguas-familia").forEach((caja) => {
      caja.hidden = !caja.querySelector("a:not([hidden])");
    });
  };
  busca.addEventListener("input", filtrar);
  busca.addEventListener("keydown", (e) => {
    if (e.key !== "Enter") return;
    const primero = enlaces.find((a) => !a.hidden);
    if (primero && busca.value.trim() !== "") location.href = primero.href;
  });
  lenguas.addEventListener("toggle", () => {
    // En el móvil la hoja tapa la página: mientras está abierta, la página de debajo no se mueve.
    document.documentElement.classList.toggle("lenguas-abierta", lenguas.open);
    if (lenguas.open) { busca.value = ""; filtrar(); if (window.matchMedia("(hover: hover)").matches) busca.focus(); }
    // El globo (dónde se habla cada idioma) se carga la primera vez que se abre.
    if (lenguas.open) import("./globo.js").then((m) => m.abrir(lenguas)).catch(() => {});
  });
  lenguas.querySelector(".lenguas-cerrar").addEventListener("click", () => { lenguas.open = false; });
  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape" && lenguas.open) { lenguas.open = false; lenguas.querySelector("summary").focus(); }
  });
  // Tocar fuera cierra; en el móvil «fuera» es el velo oscuro, que es parte del propio selector.
  document.addEventListener("click", (e) => {
    if (lenguas.open && (!lenguas.contains(e.target) || e.target === lenguas)) lenguas.open = false;
  });
}

// ---------- Con móvil / sin móvil ----------
// Las dos maneras de dejar un mensaje comparten caja; se ve una cada vez.
(() => {
  const lista = document.querySelector(".contacto-pestanas");
  if (!lista) return;
  const pestanas = [...lista.querySelectorAll("[role=tab]")];
  const paneles = pestanas.map((p) => document.getElementById(p.getAttribute("aria-controls")));
  if (paneles.some((p) => !p)) return; // falta una de las dos (no hay canales): se queda como está
  const elegir = (cual, foco) => pestanas.forEach((p, i) => {
    const si = p === cual;
    p.setAttribute("aria-selected", String(si));
    p.tabIndex = si ? 0 : -1;
    paneles[i].hidden = !si;
    if (si && foco) p.focus();
  });
  pestanas.forEach((p, i) => {
    p.addEventListener("click", () => elegir(p));
    p.addEventListener("keydown", (e) => {
      if (e.key !== "ArrowRight" && e.key !== "ArrowLeft") return;
      e.preventDefault();
      elegir(pestanas[(i + (e.key === "ArrowRight" ? 1 : pestanas.length - 1)) % pestanas.length], true);
    });
  });
  lista.hidden = false;
  // Quien llega con un enlace a #dejar va directo a «sin móvil».
  elegir(location.hash === "#dejar" ? pestanas[1] : pestanas[0]);
})();

// ---------- El buzón ----------
// Los formularios con class="buzon" se mandan a /mensajes sin salir de la página: un idioma que
// falta (en el selector) o un mensaje escrito, de voz o de vídeo (en «Hablemos»). Se graba aquí
// mismo con el micrófono o la cámara del ordenador (diez minutos como mucho, con cuenta atrás)
// y viaja junto con el texto.
document.querySelectorAll("form.buzon").forEach((form) => {
  const estado = form.querySelector(".buzon-estado");
  const voz = form.querySelector(".dejar-voz");

  // Nada de lo que alguien escribe se corta. Los campos con data-max no llevan maxlength (el
  // navegador recortaría en silencio lo que se pega): lo escrito se cuenta a la vista y, si no
  // cabe, no se envía y se queda donde está, entero, para que la persona decida qué hacer.
  const medidos = [...form.querySelectorAll("[data-max]")];
  const miles = (n) => String(n).replace(/\B(?=(\d{3})+(?!\d))/g, "\u202f");
  const medir = (campo) => {
    const max = Number(campo.dataset.max), hay = campo.value.length, sobra = hay > max;
    if (sobra) campo.setAttribute("aria-invalid", "true"); else campo.removeAttribute("aria-invalid");
    const cuenta = document.getElementById(campo.getAttribute("aria-describedby") || "");
    if (cuenta) {
      cuenta.textContent = `${sobra ? "⚠ " : ""}${miles(hay)} / ${miles(max)}`;
      cuenta.classList.toggle("sobra", sobra);
    }
    return !sobra;
  };
  const cabeTodo = () => medidos.map(medir).every(Boolean);
  medidos.forEach((campo) => campo.addEventListener("input", () => {
    // Si el aviso era porque algo no cabía y ya cabe, se quita.
    if (cabeTodo() && estado.textContent === "✕") estado.textContent = "";
  }));
  // Al vaciarse el formulario tras enviar, y al volver atrás (el navegador repone lo escrito).
  form.addEventListener("reset", () => setTimeout(cabeTodo));
  window.addEventListener("pageshow", cabeTodo);
  cabeTodo();
  // Lo grabado: { blob, video } o nada. Una sola cosa por mensaje: o voz, o vídeo.
  let grabacion = null, grabadora = null, reloj = null, terminando = null;

  if (voz && navigator.mediaDevices && window.MediaRecorder) {
    voz.hidden = false;
    const oir = voz.querySelector(".dejar-oir");
    const ver = voz.querySelector(".dejar-ver");
    const quitar = voz.querySelector(".dejar-quitar");
    const botones = [...voz.querySelectorAll(".dejar-grabar")];
    const soltar = () => {
      grabacion = null;
      [oir, ver].forEach((m) => {
        if (m.src) URL.revokeObjectURL(m.src);
        m.srcObject = null; m.removeAttribute("src"); m.hidden = true; m.muted = false; m.controls = true;
      });
      quitar.hidden = true;
    };
    const detener = () => { if (grabadora && grabadora.state !== "inactive") grabadora.stop(); };

    // La transcripción en vivo: opcional, y solo donde se puede (ver transcribir.js).
    const trans = form.querySelector(".dejar-trans");
    const casilla = trans && trans.querySelector(".dejar-trans-casilla");
    const transEstado = trans && trans.querySelector(".dejar-trans-estado");
    const transTexto = trans && trans.querySelector(".dejar-trans-texto");
    const transCampo = trans && trans.querySelector("[name=transcripcion]");
    let escriba = null;
    if (trans && puedeTranscribir(trans.dataset.lang)) trans.hidden = false;
    const pintarTrans = ({ texto: dicho, estado: como }) => {
      transCampo.value = dicho;
      transTexto.textContent = dicho; transTexto.hidden = !dicho;
      const cargando = como.startsWith("cargando");
      transEstado.textContent = cargando ? `⬇ ${como.split(" ")[1]} %` : como === "error" ? "✕" : como === "listo" ? "" : "…";
      transEstado.hidden = !transEstado.textContent;
    };
    const borrarTrans = () => {
      if (!trans) return;
      transCampo.value = ""; transTexto.textContent = ""; transTexto.hidden = true; transEstado.hidden = true;
    };
    quitar.addEventListener("click", () => { soltar(); borrarTrans(); });

    botones.forEach((boton) => {
      const conVideo = boton.classList.contains("dejar-video");
      // El vídeo solo se ofrece si el ordenador tiene cámara.
      if (conVideo) {
        navigator.mediaDevices.enumerateDevices()
          .then((d) => { boton.hidden = !d.some((x) => x.kind === "videoinput"); })
          .catch(() => {});
      }
      const texto = boton.querySelector(".dejar-grabar-texto");
      const tiempo = boton.querySelector(".dejar-tiempo");
      const grabar = texto.textContent, parar = texto.dataset.parar;
      // Diez minutos como mucho, de voz o de vídeo. El vídeo va pequeño y a poca calidad para
      // que diez minutos quepan en el servidor (unos 10 MB).
      const tope = 600;
      boton.addEventListener("click", async () => {
        if (grabadora && grabadora.state !== "inactive") { detener(); return; }
        let toma;
        try {
          toma = await navigator.mediaDevices.getUserMedia(
            conVideo
              ? { audio: true, video: { width: { ideal: 320 }, height: { ideal: 240 }, frameRate: { ideal: 15, max: 20 } } }
              : { audio: true }
          );
        } catch { boton.hidden = true; return; }
        soltar();
        borrarTrans();
        const transcribe = Boolean(casilla && casilla.checked && !trans.hidden);
        if (transcribe) {
          escriba = escriba || crearTranscriptor(trans.dataset.lang, pintarTrans, trans.dataset.obrero);
          escriba.empezar(toma);
        }
        const trozos = [];
        grabadora = new MediaRecorder(
          toma,
          conVideo ? { audioBitsPerSecond: 16000, videoBitsPerSecond: 110000 } : { audioBitsPerSecond: 24000 }
        );
        if (conVideo) {
          // Mientras graba, la persona se ve (sin sonido, para que no se acople).
          ver.srcObject = toma; ver.muted = true; ver.controls = false; ver.hidden = false;
          ver.play().catch(() => {});
        }
        grabadora.addEventListener("dataavailable", (e) => { if (e.data.size) trozos.push(e.data); });
        grabadora.addEventListener("stop", () => {
          clearInterval(reloj);
          // Lo último que se dijo aún se está pasando a texto: el envío espera a que acabe.
          if (transcribe) { terminando = escriba.parar(); terminando.then(() => { terminando = null; }); }
          toma.getTracks().forEach((pista) => pista.stop());
          boton.setAttribute("aria-pressed", "false");
          botones.forEach((b) => { b.disabled = false; });
          texto.textContent = grabar; tiempo.textContent = "";
          const tipo = grabadora.mimeType || (conVideo ? "video/webm" : "audio/webm");
          grabacion = { blob: new Blob(trozos, { type: tipo }), video: conVideo };
          const medio = conVideo ? ver : oir;
          medio.srcObject = null; medio.muted = false; medio.controls = true;
          medio.src = URL.createObjectURL(grabacion.blob); medio.hidden = false; quitar.hidden = false;
        });
        const inicio = Date.now();
        reloj = setInterval(() => {
          // Cuenta atrás: lo que queda.
          const s = Math.max(0, tope - Math.floor((Date.now() - inicio) / 1000));
          tiempo.textContent = `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
          if (s <= 0) detener();
        }, 250);
        tiempo.textContent = `${Math.floor(tope / 60)}:00`;
        boton.setAttribute("aria-pressed", "true");
        botones.forEach((b) => { b.disabled = b !== boton; });
        texto.textContent = parar;
        grabadora.start();
      });
    });
  }

  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    if (grabadora && grabadora.state !== "inactive") return;
    // Algo no cabe: no se manda ni se toca. El contador dice cuánto sobra.
    if (!cabeTodo()) {
      estado.textContent = "✕";
      medidos.find((campo) => campo.hasAttribute("aria-invalid")).focus();
      return;
    }
    const enviar = form.querySelector("[type=submit]");
    if (terminando) { enviar.disabled = true; estado.textContent = "…"; await terminando; enviar.disabled = false; }
    const datos = new FormData(form);
    if (grabacion) datos.append("audio", grabacion.blob, grabacion.video ? "video" : "voz");
    if (!grabacion) datos.delete("transcripcion");
    if (!grabacion && !String(datos.get("texto") || "").trim()) { estado.textContent = ""; return; }
    enviar.disabled = true;
    estado.textContent = "…";
    try {
      const r = await fetch("/mensajes", { method: "POST", body: datos, headers: { accept: "application/json" } });
      if (!r.ok) throw new Error(String(r.status));
      form.reset();
      const marcada = form.querySelector(".dejar-trans-casilla")?.checked;
      form.querySelector(".dejar-quitar")?.click();
      if (marcada) form.querySelector(".dejar-trans-casilla").checked = true;
      estado.textContent = "✓ " + form.dataset.gracias;
    } catch {
      estado.textContent = "✕";
    }
    enviar.disabled = false;
  });
});

// ---------- La voz de Beija Flor ----------
// Un botón con data-voz="saludo" reproduce /audio/saludo.mp3 (en otro idioma, "de/como"). Solo suena un clip a la vez;
// tocar el mismo botón hace pausa y sigue. Se arranca dentro del propio clic, que es lo que
// exigen los móviles para dejar sonar algo.
let audio = null;
let boton = null;

function soltar() {
  callar();
  if (audio) audio.pause();
  if (boton) boton.setAttribute("aria-pressed", "false");
  audio = null;
  boton = null;
}

// Al cambiar de largo o de pestaña, o al cerrar «Quién está detrás», cambia el texto y su clip:
// lo que sonaba ya no es lo que se ve, y se calla.
document.addEventListener("click", (e) => {
  if (e.target.closest("[phx-click='largo'], [phx-click='panel'], [phx-click='quien']")) soltar();
});

document.addEventListener("click", (e) => {
  const b = e.target.closest("[data-voz]");
  if (!b) return;
  if (boton === b && audio) {
    if (audio.paused) {
      audio.play();
      b.setAttribute("aria-pressed", "true");
    } else {
      audio.pause();
      b.setAttribute("aria-pressed", "false");
    }
    return;
  }
  soltar();
  const a = new Audio(`/audio/${b.dataset.voz}.mp3`);
  audio = a;
  boton = b;
  b.setAttribute("aria-pressed", "true");
  const fin = () => { if (audio === a) soltar(); };
  a.addEventListener("ended", fin);
  a.addEventListener("error", fin);
  a.play().catch(fin);
});

// ---------- Leer en voz alta en los demás idiomas ----------
// Donde no hay grabación (un idioma o un trozo que aún no se ha grabado, o algo que cambia
// solo, como el pulso), un botón con data-leer="#parte" hace que el navegador lea el texto de
// esa parte con la voz del propio dispositivo.
let leyendo = null;

// Sin elegir voz, muchos navegadores leen cualquier idioma con la voz por defecto del aparato
// (casi siempre inglesa). Aquí se busca una voz del idioma de la página y, entre ellas, una de
// mujer y de las buenas; las de broma de Apple (Bad News, Bubbles…) no se cogen nunca.
const REGION = { de: "de-DE", en: "en-GB", fr: "fr-FR", it: "it-IT", pt: "pt-PT", ca: "ca-ES", ro: "ro-RO", ru: "ru-RU",
  ja: "ja-JP", ko: "ko-KR", zh: "zh-CN", ar: "ar-SA", hi: "hi-IN", ta: "ta-IN", uk: "uk-UA", mk: "mk-MK", ur: "ur-PK", tw: "ak-GH", fa: "fa-IR", prs: "fa-AF", ps: "ps-AF", ku: "ku-TR", ckb: "ckb-IQ", dv: "dv-MV", am: "am-ET", ti: "ti-ER", gsw: "de-CH", wae: "de-CH", es: "es-ES" };
// Los dialectos suizos los lee una voz alemana: del dialecto no hay.
const VOZ_DE = { gsw: "de", wae: "de" };
const DE_MUJER = /female|frau|mujer|anna|petra|helena|marlene|vicki|katja|hedda|amelie|am[eé]lie|audrey|marie|aurelie|aurélie|alice|federica|elsa|paola|joana|catarina|luciana|montserrat|montse|milena|katya|irina|kyoko|o-?ren|yuna|sora|tingting|ting-ting|meijia|mei-jia|laila|lekha|swara|kalpana|samantha|serena|kate|martha|karen|moira|tessa|fiona|victoria|google/i;
const DE_BROMA = /eddy|flo|grandma|grandpa|reed|rocko|sandy|shelley|albert|bad news|bahh|bells|boing|bubbles|cellos|good news|jester|organ|superstar|trinoids|whisper|wobble|zarvox|junior|ralph|fred/i;
let voces = [];
// Para el divehi, el amárico y el tigriña casi ningún aparato trae voz: sin una voz suya, el botón
// de escuchar no sale, porque otra voz leería la escritura thaana o la etíope mal, o no leería nada.
const SOLO_CON_VOZ = ["dv", "am", "ti", "ta", "fa", "ku", "ckb", "mk", "prs", "ps", "tw"];
function cargarVoces() {
  voces = window.speechSynthesis.getVoices() || [];
  const raiz = document.documentElement;
  if (SOLO_CON_VOZ.includes(raiz.lang)) raiz.classList.toggle("sin-voz", !vozPara(raiz.lang, true));
}
if ("speechSynthesis" in window) {
  cargarVoces();
  window.speechSynthesis.addEventListener?.("voiceschanged", cargarVoces);
}

function vozPara(lang, sinCargar) {
  if (!voces.length && !sinCargar) cargarVoces();
  const corta = VOZ_DE[lang] || (lang || "").slice(0, 2).toLowerCase();
  const suyas = voces.filter((v) => (v.lang || "").replace("_", "-").toLowerCase().startsWith(corta));
  if (!suyas.length) return null;
  const nota = (v) =>
    (DE_BROMA.test(v.name) ? -8 : 0) +
    (DE_MUJER.test(v.name) ? 4 : 0) +
    (/premium|enhanced|natural|neural|siri/i.test(v.name) ? 2 : 0) +
    ((v.lang || "").replace("_", "-").toLowerCase() === (REGION[corta] || "").toLowerCase() ? 1 : 0);
  return suyas.slice().sort((a, b) => nota(b) - nota(a))[0];
}

function callar() {
  if (!leyendo) return;
  const b = leyendo;
  leyendo = null;
  b.setAttribute("aria-pressed", "false");
  window.speechSynthesis.cancel();
}

function textos(parte) {
  const trozos = [];
  parte.querySelectorAll("h2, h3, p, li strong, li span").forEach((el) => {
    if (el.closest("button, .voz-caja, form, svg, [data-no-leer]")) return;
    const t = el.textContent.replace(/\s+/g, " ").trim();
    if (t) trozos.push(t);
  });
  return trozos;
}

if (!("speechSynthesis" in window)) {
  document.querySelectorAll("[data-leer]").forEach((b) => { b.closest(".voz-caja").hidden = true; });
}

document.addEventListener("click", (e) => {
  const b = e.target.closest("[data-leer]");
  if (!b || !("speechSynthesis" in window)) return;
  if (leyendo === b) { callar(); return; }
  soltar();
  const parte = document.querySelector(b.dataset.leer);
  const trozos = parte ? textos(parte) : [];
  if (!trozos.length) return;
  leyendo = b;
  b.setAttribute("aria-pressed", "true");
  // Un enunciado por párrafo: los muy largos se cortan solos en algunos navegadores.
  trozos.forEach((t, i) => {
    const u = new SpeechSynthesisUtterance(t);
    const voz = vozPara(b.dataset.lang);
    if (voz) u.voice = voz;
    u.lang = voz ? voz.lang.replace("_", "-") : REGION[b.dataset.lang] || b.dataset.lang;
    u.rate = 0.92;
    const fin = () => { if (leyendo === b) callar(); };
    if (i === trozos.length - 1) u.onend = fin;
    u.onerror = fin;
    window.speechSynthesis.speak(u);
  });
});
window.addEventListener("pagehide", () => window.speechSynthesis && window.speechSynthesis.cancel());

// Carrusel del colibrí. La pista se desliza sola (scroll-snap); aquí solo van las flechas,
// los nombres, y callar el vídeo que deja de verse.
const carrusel = document.getElementById("colibries");
if (carrusel) {
  const pista = carrusel.querySelector(".carrusel-pista");
  const hojas = [...pista.children];
  const puntos = [...carrusel.querySelectorAll(".carrusel-punto")];
  // En árabe la pista corre hacia el otro lado y scrollLeft es negativo.
  const actual = () => Math.round(Math.abs(pista.scrollLeft) / pista.clientWidth);
  const ir = (n) => {
    const i = (n + hojas.length) % hojas.length;
    pista.scrollTo({ left: hojas[i].offsetLeft - hojas[0].offsetLeft });
  };
  // Al reproductor de YouTube se le habla por mensajes; así se calla sin recargarlo.
  const pausar = (marco) =>
    marco.contentWindow.postMessage('{"event":"command","func":"pauseVideo","args":""}', "https://www.youtube-nocookie.com");
  let antes = 0;
  pista.addEventListener("scroll", () => {
    const i = actual();
    if (i === antes) return;
    antes = i;
    puntos.forEach((p, n) => (n === i ? p.setAttribute("aria-current", "true") : p.removeAttribute("aria-current")));
    // Un vídeo que ya no se ve se calla.
    hojas.forEach((h, n) => { const m = h.querySelector("iframe"); if (m && n !== i) pausar(m); });
  }, { passive: true });
  pista.addEventListener("keydown", (e) => {
    if (e.key !== "ArrowLeft" && e.key !== "ArrowRight") return;
    e.preventDefault();
    const paso = (e.key === "ArrowRight" ? 1 : -1) * (getComputedStyle(pista).direction === "rtl" ? -1 : 1);
    ir(actual() + paso);
  });
  carrusel.addEventListener("click", (e) => {
    const flecha = e.target.closest(".carrusel-flecha");
    if (flecha) { ir(actual() + Number(flecha.dataset.paso)); return; }
    const punto = e.target.closest(".carrusel-punto");
    if (punto) ir(Number(punto.dataset.hoja));
  });
}

// El colibrí que acompaña, y los de las demás personas que están en la página: /js/colibries.js

// Las imágenes de las pestañas se pueden ver a pantalla completa: se toca una y ocupa todo;
// flechas (o deslizar) para pasar a la de al lado, Escape, «Cerrar» o tocar la imagen para salir.
const visor = document.getElementById("visor");
if (visor && visor.showModal) {
  const foto = document.getElementById("visor-foto");
  const cuenta = document.getElementById("visor-cuenta");
  let fotos = [], cual = 0, origen = null, x0 = null;
  const poner = (n) => {
    cual = (n + fotos.length) % fotos.length;
    foto.src = fotos[cual].src;
    foto.alt = fotos[cual].alt;
    cuenta.textContent = `${cual + 1} / ${fotos.length}`;
    visor.querySelectorAll("[data-visor='-1'], [data-visor='1']").forEach((b) => { b.hidden = fotos.length < 2; });
    cuenta.hidden = fotos.length < 2;
  };
  const cerrar = () => { if (visor.open) visor.close(); };
  document.addEventListener("click", (e) => {
    const b = e.target.closest("[data-ampliar]");
    if (!b) return;
    const todas = [...b.closest(".galeria").querySelectorAll("[data-ampliar] img")];
    fotos = todas.map((i) => ({ src: i.currentSrc || i.src, alt: i.alt }));
    origen = b;
    poner(todas.indexOf(b.querySelector("img")));
    visor.showModal();
    if (visor.requestFullscreen) visor.requestFullscreen().catch(() => {});
  });
  visor.addEventListener("click", (e) => {
    const b = e.target.closest("[data-visor]");
    if (b && b.dataset.visor === "cerrar") cerrar();
    else if (b) poner(cual + Number(b.dataset.visor));
    else if (e.target === foto || e.target === visor) cerrar();
  });
  visor.addEventListener("keydown", (e) => {
    const rtl = document.documentElement.dir === "rtl" ? -1 : 1;
    if (e.key === "ArrowRight") poner(cual + rtl);
    if (e.key === "ArrowLeft") poner(cual - rtl);
  });
  foto.addEventListener("pointerdown", (e) => { x0 = e.clientX; });
  foto.addEventListener("pointerup", (e) => {
    const dx = x0 === null ? 0 : e.clientX - x0;
    x0 = null;
    if (Math.abs(dx) > 50 && fotos.length > 1) { poner(cual + (dx < 0 ? 1 : -1)); e.stopPropagation(); foto.dataset.paso = "1"; }
  });
  foto.addEventListener("click", (e) => {
    if (foto.dataset.paso) { delete foto.dataset.paso; e.stopPropagation(); }
  }, true);
  visor.addEventListener("close", () => {
    if (document.fullscreenElement === visor) document.exitFullscreen().catch(() => {});
    foto.removeAttribute("src");
    if (origen && origen.isConnected) origen.focus();
  });
  document.addEventListener("fullscreenchange", () => { if (!document.fullscreenElement) cerrar(); });
}
