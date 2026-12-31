// El globo de las lenguas: la primera vista del selector de idioma. Un mundo dibujado, que se
// gira con el dedo, con cada idioma puesto donde se habla. Quien viene de un sitio busca su
// tierra y encuentra su idioma; no hace falta saber de qué familia es. Debajo salen, con sus
// países, los idiomas de lo que se está mirando. El árbol de familias sigue ahí, de segunda vista.
//
// No es 3D de verdad: es un dibujo en un <canvas>, la esfera vista de frente (proyección
// ortográfica) con los contornos de priv/static/js/mundo.js.
import MUNDO from "./mundo.js";

const RAD = Math.PI / 180;
const limita = (v, a, b) => Math.max(a, Math.min(b, v));
const quieto = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

let hecho = null;

export function abrir(lenguas) {
  if (hecho) { hecho.medir(); return; }
  const panel = lenguas.querySelector(".lenguas-panel");
  const arbol = lenguas.querySelector(".lenguas-arbol");
  const busca = document.getElementById("lenguas-busca");
  if (!panel || !arbol || !busca) return;

  // Los idiomas salen de los enlaces del árbol: nombre, dirección, sitios y países.
  const idiomas = [...arbol.querySelectorAll("a[data-lugar]")]
    .map((a) => ({
      a,
      codigo: a.lang,
      nombre: a.textContent.trim(),
      ahora: a.getAttribute("aria-current") === "true",
      sitios: a.dataset.lugar.split(";").filter(Boolean).map((s) => s.split(",").map(Number)),
    }))
    .filter((i) => i.sitios.length > 0);
  if (idiomas.length === 0) return;

  // ---------- lo que se ve ----------
  const barra = document.createElement("div");
  barra.className = "lenguas-barra";
  barra.innerHTML =
    `<div class="lenguas-vistas" role="group" aria-label="Mapa · Map · Karte">` +
    `<button type="button" class="idioma" data-vista="globo" aria-label="Mapa · Map · Karte" title="Mapa · Map · Karte">🌍</button>` +
    `<button type="button" class="idioma" data-vista="arbol" aria-label="Familias · Families · Familien" title="Familias · Families · Familien">🌳</button>` +
    `</div>`;
  busca.before(barra);
  barra.append(busca);

  const mapa = document.createElement("div");
  mapa.className = "lenguas-mapa";
  mapa.innerHTML =
    `<div class="lenguas-globo">` +
    `<canvas aria-label="Mapa · Map · Karte" role="img"></canvas>` +
    `<div class="lenguas-zoom"><button type="button" class="idioma" data-zoom="1.5" aria-label="+">+</button>` +
    `<button type="button" class="idioma" data-zoom="0.667" aria-label="−">−</button></div>` +
    `</div><div class="lenguas-cerca" aria-live="polite"></div>`;
  arbol.before(mapa);
  const lienzo = mapa.querySelector("canvas");
  const cerca = mapa.querySelector(".lenguas-cerca");
  const ctx = lienzo.getContext("2d");

  let vista = "globo";
  const ver = (cual) => {
    vista = cual;
    const buscando = busca.value.trim() !== "";
    const efectiva = buscando ? "arbol" : vista;
    panel.classList.toggle("ver-globo", efectiva === "globo");
    panel.classList.toggle("ver-arbol", efectiva === "arbol");
    barra.querySelectorAll("[data-vista]").forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.vista === vista)));
    if (efectiva === "globo") medir();
  };
  barra.addEventListener("click", (e) => {
    const b = e.target.closest("[data-vista]");
    if (b) ver(b.dataset.vista);
  });
  // Mientras se escribe en el buscador se ven los resultados (el árbol filtrado).
  busca.addEventListener("input", () => ver(vista));

  // ---------- el estado ----------
  const actual = idiomas.find((i) => i.ahora) || idiomas[0];
  let lat0 = limita(actual.sitios[0][0], -60, 70), lon0 = actual.sitios[0][1], zoom = 1;
  let lado = 0, pide = 0, anima = null;
  let puntos = []; // lo último pintado: { i, x, y, z } por sitio visible

  const tintas = () => {
    const e = getComputedStyle(panel);
    const v = (n, d) => e.getPropertyValue(n).trim() || d;
    return { tinta: v("--tinta", "#2A2440"), papel: v("--papel-claro", "#FFFBF2"), tierra: v("--papel-tostado", "#F4D9A8"), acento: v("--acento", "#F2C14E"), letra: e.fontFamily };
  };

  // De (lon, lat) a la esfera vista de frente: x a la derecha, y arriba, z hacia quien mira.
  const gira = (lon, lat) => {
    const l = (lon - lon0) * RAD, f = lat * RAD, f0 = lat0 * RAD;
    const cf = Math.cos(f), sf = Math.sin(f), c0 = Math.cos(f0), s0 = Math.sin(f0), cl = Math.cos(l);
    return [cf * Math.sin(l), c0 * sf - s0 * cf * cl, s0 * sf + c0 * cf * cl];
  };

  function pintar() {
    pide = 0;
    if (!lado) return;
    const c = tintas(), dpr = window.devicePixelRatio || 1;
    const cx = lado / 2, cy = lado / 2, R = (lado / 2 - 5) * zoom;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
    ctx.clearRect(0, 0, lado, lado);
    ctx.lineJoin = ctx.lineCap = "round";

    // El mar.
    ctx.save();
    ctx.beginPath();
    ctx.arc(cx, cy, R, 0, 7);
    ctx.fillStyle = "#BFE3DF";
    ctx.fill();
    ctx.clip();

    // Meridianos y paralelos, finos y a rayas.
    ctx.strokeStyle = c.tinta;
    ctx.globalAlpha = 0.16;
    ctx.lineWidth = 1;
    ctx.setLineDash([2, 5]);
    const raya = (pts) => {
      ctx.beginPath();
      let antes = false;
      for (const [lon, lat] of pts) {
        const [x, y, z] = gira(lon, lat);
        if (z > 0) { if (antes) ctx.lineTo(cx + R * x, cy - R * y); else ctx.moveTo(cx + R * x, cy - R * y); }
        antes = z > 0;
      }
      ctx.stroke();
    };
    for (let lon = -180; lon < 180; lon += 30) raya(Array.from({ length: 35 }, (_, k) => [lon, -85 + k * 5]));
    for (let lat = -60; lat <= 60; lat += 30) raya(Array.from({ length: 73 }, (_, k) => [-180 + k * 5, lat]));
    ctx.setLineDash([]);
    ctx.globalAlpha = 1;

    // La tierra: cada contorno, recortado por el horizonte.
    ctx.fillStyle = c.tierra;
    ctx.strokeStyle = c.tinta;
    ctx.lineWidth = zoom > 2.2 ? 1.1 : 0.9;
    ctx.beginPath();
    for (const cont of MUNDO) {
      const n = cont.length / 2, P = new Array(n);
      let primero = -1;
      for (let k = 0; k < n; k++) { P[k] = gira(cont[2 * k], cont[2 * k + 1]); if (primero < 0 && P[k][2] > 0) primero = k; }
      if (primero < 0) continue;
      let sale = 0;
      ctx.moveTo(cx + R * P[primero][0], cy - R * P[primero][1]);
      for (let paso = 1; paso <= n; paso++) {
        const a = P[(primero + paso - 1) % n], b = P[(primero + paso) % n];
        if (a[2] > 0 !== b[2] > 0) {
          // El borde del disco: el punto del tramo donde z = 0, llevado al círculo.
          const t = a[2] / (a[2] - b[2]);
          const x = a[0] + t * (b[0] - a[0]), y = a[1] + t * (b[1] - a[1]), m = Math.hypot(x, y) || 1;
          const ang = Math.atan2(-y / m, x / m);
          if (a[2] > 0) { ctx.lineTo(cx + (R * x) / m, cy - (R * y) / m); sale = ang; }
          else {
            // Vuelve a verse: del punto por donde se fue a este, por el borde (el camino corto).
            let d = ang - sale;
            while (d > Math.PI) d -= 2 * Math.PI;
            while (d < -Math.PI) d += 2 * Math.PI;
            ctx.arc(cx, cy, R, sale, ang, d < 0);
          }
        }
        if (b[2] > 0) ctx.lineTo(cx + R * b[0], cy - R * b[1]);
      }
      ctx.closePath();
    }
    ctx.fill();
    ctx.stroke();

    // La sombra, rayada a pluma, abajo a la derecha.
    ctx.save();
    ctx.beginPath();
    ctx.rect(cx - R, cy - R, 2 * R, 2 * R);
    ctx.arc(cx - R * 0.16, cy - R * 0.16, R * 0.99, 0, 7);
    ctx.clip("evenodd");
    ctx.globalAlpha = 0.28;
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let d = -2 * R; d < 2 * R; d += 5) { ctx.moveTo(cx + d, cy + R); ctx.lineTo(cx + d + R, cy - R * 0.2); }
    ctx.stroke();
    ctx.restore();
    ctx.restore();

    // El borde, a tinta.
    ctx.beginPath();
    ctx.arc(cx, cy, Math.min(R, lado), 0, 7);
    ctx.lineWidth = 2;
    ctx.strokeStyle = c.tinta;
    if (R <= lado / 2) ctx.stroke();

    // Los idiomas: un punto por sitio y el nombre junto al sitio que mejor se ve.
    puntos = [];
    const mejores = [];
    for (const i of idiomas) {
      let mejor = null;
      for (const [lat, lon] of i.sitios) {
        const [x, y, z] = gira(lon, lat);
        if (z < 0.08) continue;
        const p = { i, x: cx + R * x, y: cy - R * y, z };
        if (p.x < -10 || p.x > lado + 10 || p.y < -10 || p.y > lado + 10) continue;
        puntos.push(p);
        if (!mejor || z > mejor.z) mejor = p;
      }
      if (mejor) mejores.push(mejor);
    }
    for (const p of puntos) {
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.i.ahora ? 6 : 4.5, 0, 7);
      ctx.fillStyle = p.i.ahora ? "#D9508A" : c.acento;
      ctx.fill();
      ctx.lineWidth = 1.4;
      ctx.strokeStyle = c.tinta;
      ctx.stroke();
    }
    // Nombres: primero el de ahora y los del centro; el que pisa a otro no se escribe.
    mejores.sort((a, b) => (b.i.ahora - a.i.ahora) || (b.z - a.z));
    ctx.font = `700 ${zoom > 1.6 ? 14 : 13}px ${c.letra}`;
    ctx.textBaseline = "middle";
    ctx.direction = "ltr";
    const cajas = [];
    for (const p of mejores) {
      const ancho = ctx.measureText(p.i.nombre).width, alto = 18;
      // A la derecha del punto; si no cabe, a la izquierda.
      let x = p.x + 9;
      if (x + ancho > lado - 2) x = p.x - 9 - ancho;
      const caja = { x: x - 3, y: p.y - alto / 2, w: ancho + 6, h: alto, p };
      if (caja.x < 0 || cajas.some((o) => caja.x < o.x + o.w && o.x < caja.x + caja.w && caja.y < o.y + o.h && o.y < caja.y + caja.h)) continue;
      cajas.push(caja);
      ctx.lineWidth = 4;
      ctx.strokeStyle = c.papel;
      ctx.strokeText(p.i.nombre, x, p.y);
      ctx.fillStyle = c.tinta;
      ctx.fillText(p.i.nombre, x, p.y);
    }
    rotulos = cajas;
  }
  let rotulos = [];
  const repinta = () => { if (!pide) pide = requestAnimationFrame(pintar); };

  // Debajo: los idiomas de lo que se está mirando, los más cercanos al centro primero.
  let cercaDe = "";
  function listar() {
    const orden = idiomas
      .map((i) => ({ i, z: Math.max(...i.sitios.map(([lat, lon]) => gira(lon, lat)[2])) }))
      .filter((o) => o.z > (zoom > 1.5 ? 0.9 : 0.55))
      .sort((a, b) => b.z - a.z)
      .slice(0, 6);
    const clave = orden.map((o) => o.i.codigo).join(" ");
    if (clave === cercaDe) return;
    cercaDe = clave;
    cerca.replaceChildren(...orden.map(({ i }) => {
      const a = document.createElement("a");
      a.className = "idioma lenguas-sitio";
      a.href = i.a.href;
      a.lang = i.codigo;
      if (i.ahora) a.setAttribute("aria-current", "true");
      const nombre = document.createElement("span");
      nombre.textContent = i.nombre;
      const pais = document.createElement("small");
      pais.textContent = i.a.dataset.pais || "";
      pais.lang = document.documentElement.lang;
      a.append(nombre, pais);
      return a;
    }));
  }

  function medir() {
    const ancho = Math.floor(mapa.querySelector(".lenguas-globo").clientWidth);
    if (!ancho) return;
    const dpr = window.devicePixelRatio || 1;
    if (ancho !== lado) {
      lado = ancho;
      lienzo.width = lienzo.height = Math.round(lado * dpr);
      lienzo.style.height = `${lado}px`;
    }
    repinta();
    listar();
  }

  // Ir a un sitio, despacio.
  function ir(lat, lon, z) {
    cancelAnimationFrame(anima);
    const de = { lat: lat0, lon: lon0, zoom };
    let dl = lon - de.lon;
    while (dl > 180) dl -= 360;
    while (dl < -180) dl += 360;
    const a = { lat: limita(lat, -80, 80), zoom: limita(z, 1, 7) };
    if (quieto) { lat0 = a.lat; lon0 = de.lon + dl; zoom = a.zoom; repinta(); listar(); return; }
    const t0 = performance.now();
    const paso = (t) => {
      const k = Math.min(1, (t - t0) / 520), s = k * k * (3 - 2 * k);
      lat0 = de.lat + (a.lat - de.lat) * s;
      lon0 = de.lon + dl * s;
      zoom = de.zoom + (a.zoom - de.zoom) * s;
      repinta();
      if (k < 1) anima = requestAnimationFrame(paso); else listar();
    };
    anima = requestAnimationFrame(paso);
  }

  // ---------- los dedos ----------
  const dedos = new Map();
  let movido = 0, pellizco = 0, listaT = 0;
  lienzo.addEventListener("pointerdown", (e) => {
    cancelAnimationFrame(anima);
    lienzo.setPointerCapture(e.pointerId);
    dedos.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (dedos.size === 1) movido = 0;
    if (dedos.size === 2) { const [a, b] = [...dedos.values()]; pellizco = Math.hypot(a.x - b.x, a.y - b.y); }
  });
  lienzo.addEventListener("pointermove", (e) => {
    const d = dedos.get(e.pointerId);
    if (!d) return;
    const dx = e.clientX - d.x, dy = e.clientY - d.y;
    d.x = e.clientX; d.y = e.clientY;
    if (dedos.size === 2) {
      const [a, b] = [...dedos.values()], ahora = Math.hypot(a.x - b.x, a.y - b.y);
      if (pellizco > 0) zoom = limita(zoom * (ahora / pellizco), 1, 7);
      pellizco = ahora;
      movido = 99;
    } else {
      movido += Math.abs(dx) + Math.abs(dy);
      const R = (lado / 2 - 5) * zoom;
      lon0 -= (dx / R) / RAD;
      lat0 = limita(lat0 + (dy / R) / RAD, -80, 80);
    }
    repinta();
    const t = performance.now();
    if (t - listaT > 160) { listaT = t; listar(); }
  });
  const suelta = (e) => {
    const estaba = dedos.delete(e.pointerId);
    if (!estaba || dedos.size > 0) return;
    listar();
    if (movido > 8 || e.type === "pointercancel") return;
    // Un toque: en un nombre o en un punto solo, se elige ese idioma; donde hay varios juntos,
    // el globo se acerca para que se separen.
    const r = lienzo.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
    const rotulo = rotulos.find((c) => x >= c.x && x <= c.x + c.w && y >= c.y - 4 && y <= c.y + c.h + 4);
    if (rotulo) { location.href = rotulo.p.i.a.href; return; }
    const juntos = puntos.filter((p) => Math.hypot(p.x - x, p.y - y) < 22);
    if (juntos.length === 0) return;
    const distintos = new Set(juntos.map((p) => p.i.codigo));
    if (distintos.size === 1) { location.href = juntos[0].i.a.href; return; }
    const p = juntos.sort((a, b) => Math.hypot(a.x - x, a.y - y) - Math.hypot(b.x - x, b.y - y))[0];
    const sitio = p.i.sitios.reduce((m, s) => (gira(s[1], s[0])[2] > gira(m[1], m[0])[2] ? s : m));
    ir(sitio[0], sitio[1], zoom * 2.2);
  };
  lienzo.addEventListener("pointerup", suelta);
  lienzo.addEventListener("pointercancel", suelta);
  lienzo.addEventListener("wheel", (e) => {
    e.preventDefault();
    zoom = limita(zoom * (e.deltaY < 0 ? 1.15 : 1 / 1.15), 1, 7);
    repinta();
    listar();
  }, { passive: false });
  mapa.querySelector(".lenguas-zoom").addEventListener("click", (e) => {
    const b = e.target.closest("[data-zoom]");
    if (b) ir(lat0, lon0, zoom * Number(b.dataset.zoom));
  });
  window.addEventListener("resize", () => { if (lenguas.open) medir(); });

  hecho = { medir };
  ver("globo");
}
