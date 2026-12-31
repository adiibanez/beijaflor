// Los colibrís de la página.
//
// El tuyo acompaña al ratón (o a donde tocas). No lo persigue pegado: hace lo que hace un
// colibrí de verdad con una flor. Llega de un tirón y frena en seco, se cierne casi quieto con
// el cuerpo levantado, da saltitos de un lado a otro, se retira un poco volando hacia atrás y
// vuelve, y de vez en cuando se escapa a mirar otra cosa y regresa.
//
// Los demás son las otras personas que están ahora mismo en la página: cada una con su color,
// volando por donde tiene el ratón. No se sabe quién es nadie: solo viaja la posición.
//
// Cuando son muchos no caben todos delante. Los pocos que se han movido hace menos se ven
// enteros; los demás pasan al fondo: más pequeños, translúcidos y quietos, y cuantos más son,
// más tenues. Así se nota que hay gente sin que la bandada tape la página.
//
// Las flores. Cuando un colibrí se posa cerca de un botón o de un enlace, ahí mismo brota una
// flor pequeña; el colibrí se arrima, mete el pico y bebe unos segundos. Luego la flor suelta
// los pétalos y él vuelve a lo suyo. Con mucha gente no florece todo a la vez: el tuyo siempre
// puede, de los demás solo algunos (los golosos), y nunca hay más de unas pocas flores abiertas.
//
// Quien pide menos movimiento no ve ninguno, y tampoco manda el suyo.

// Cuerpo, cabeza, ala, pecho y cola. El primero es el de siempre.
const PALETA = [
  ["#9A9FAB", "#0F52BA", "#C9BCE8", "#D9508A", "#6F7480"],
  ["#2FA39B", "#0B6E4F", "#BFE8D9", "#F2C14E", "#1F6F69"],
  ["#E4572E", "#A4161A", "#FFD6A5", "#F2C14E", "#9C3A1E"],
  ["#F2C14E", "#D98A00", "#FFF1B8", "#E4572E", "#A9842E"],
  ["#8E5BD9", "#4B2A99", "#E3D4FF", "#F2C14E", "#5E3C94"],
  ["#E86AA6", "#B0225F", "#FFD3E6", "#2FA39B", "#9C4570"],
  ["#4DA8E8", "#1B5E9E", "#D4ECFF", "#F28C38", "#2F6E9C"],
  ["#8BC34A", "#4E7A1E", "#E2F5C4", "#D9508A", "#5B8030"],
];
const PARTES = ["cuerpo", "cabeza", "ala", "pecho", "cola"];
const MAXIMO = 40; // más colibrís ajenos que estos no se pintan
const DELANTE = 5; // los que se ven enteros; el resto va al fondo
const ANCLAS = "[id^='panel-'], #quien-texto, #colibries, section[id]";
// Junto a qué brotan las flores: todo lo que se puede tocar o enfocar.
const FLORECE =
  "a[href], button, summary, [role=tab], input:not([type=hidden]), textarea, select, [tabindex]:not([tabindex='-1'])";
const FLORES_A_LA_VEZ = 9;
// También brotan donde alguien se queda mirando: una tarjeta, un panel, un título, una imagen.
const COSAS = ".vineta, .caja, .bocadillo, [role=tabpanel], article, figure, h1, h2, h3, blockquote";
// ---------- el jardín ----------
// Cada flor es un dibujo pequeño con su tallo, sus pétalos (.flor-petalos), su corazón
// (.flor-centro) y a veces un tercer color (--flor-otro) para estambres. Las de pie caben en
// un lienzo de 30×34 con el tallo naciendo en (15, 33) y la flor en (15, 11); las que cuelgan,
// en uno de 34×36 con el tallo en (17, 0) y la flor en (17, 23). Ahí es donde bebe el colibrí.
// Colores: [pétalo, corazón, otro].
const gira = (cuantos, cx, cy, forma) =>
  Array.from({ length: cuantos }, (_, i) => forma.replace("G", `rotate(${(360 / cuantos) * i} ${cx} ${cy})`)).join("");
const TALLO_PIE =
  `<path class="flor-tallo" pathLength="1" d="M15 33 C13 27 17 22 15 15"/>` +
  `<path class="flor-hoja" d="M15 27 C10 26 8 23 8 20 C12 20 15 23 15 27 Z"/>`;
const POLEN_PIE = `<g class="flor-polen" stroke="none"><circle cx="15" cy="9" r="1"/><circle cx="12" cy="8" r="0.8"/><circle cx="18" cy="8" r="0.9"/></g>`;
const POLEN_CUELGA = `<g class="flor-polen" stroke="none"><circle cx="17" cy="27" r="1"/><circle cx="14" cy="26" r="0.8"/><circle cx="20" cy="26" r="0.9"/></g>`;
const DE_PIE = [
  {
    // Flor de prado: cinco pétalos redondos.
    colores: [["#F0806B", "#FFE58A"], ["#E86AA6", "#FFE58A"], ["#F2C14E", "#E4572E"], ["#8E5BD9", "#FFE58A"], ["#4DA8E8", "#FFF1B8"], ["#FF9F6B", "#FFF1B8"]],
    dibujo:
      TALLO_PIE +
      `<g class="flor-cabeza"><g class="flor-petalos">${gira(5, 15, 11, `<ellipse cx="15" cy="6.2" rx="3.3" ry="4.6" transform="G"/>`)}</g>` +
      `<circle class="flor-centro" cx="15" cy="11" r="2.6"/></g>` + POLEN_PIE,
  },
  {
    // Hibisco: pétalos anchos, garganta oscura y el estambre largo que tanto les gusta.
    colores: [["#E4572E", "#8C1C3A", "#FFE58A"], ["#F58FB4", "#B0225F", "#FFE58A"], ["#FFD23F", "#C2410C", "#FFFDF6"], ["#FFFDF6", "#D9508A", "#F2C14E"]],
    dibujo:
      TALLO_PIE +
      `<g class="flor-cabeza"><g class="flor-petalos">${gira(5, 15, 11, `<path d="M15 11 C10 9.2 9 3.4 15 1.6 C21 3.4 20 9.2 15 11 Z" transform="G"/>`)}</g>` +
      `<circle class="flor-centro" cx="15" cy="11" r="2"/>` +
      `<path d="M15 11 C17 8.2 19 5.6 21.6 3.4" stroke-width="1.3" style="stroke:var(--flor-otro)"/>` +
      `<g stroke="none" fill="#F2C14E"><circle cx="21.8" cy="3.2" r="1"/><circle cx="20.2" cy="5.4" r="0.8"/><circle cx="22.6" cy="5.2" r="0.8"/></g></g>` + POLEN_PIE,
  },
  {
    // Azucena: seis pétalos en punta, pecas y estambres.
    colores: [["#FFFDF6", "#F2C14E", "#B0225F"], ["#F8B6CF", "#FFE58A", "#8C1C3A"], ["#FFB067", "#FFE58A", "#8C1C3A"], ["#FFF1B8", "#F2C14E", "#C2410C"]],
    dibujo:
      TALLO_PIE +
      `<g class="flor-cabeza"><g class="flor-petalos">${gira(6, 15, 11, `<path d="M15 11 C12.4 8 13 3.4 15 0.6 C17 3.4 17.6 8 15 11 Z" transform="G"/>`)}</g>` +
      `<g stroke="none" style="fill:var(--flor-otro)">${gira(6, 15, 11, `<circle cx="15" cy="6.6" r="0.55" transform="G"/>`)}</g>` +
      `<g stroke-width="0.8" style="stroke:var(--flor-otro)">${gira(3, 15, 11, `<path d="M15 11 L16.6 6.4" transform="G"/>`)}</g>` +
      `<circle class="flor-centro" cx="15" cy="11" r="1.5"/></g>` + POLEN_PIE,
  },
  {
    // Orquídea de pie: tres sépalos finos, dos pétalos anchos y el labio.
    colores: [["#FFFDF6", "#D9508A"], ["#F6C9DC", "#B0225F"], ["#E3D4FF", "#8E5BD9"], ["#FFF1B8", "#E4572E"], ["#D8F0C8", "#B0225F"]],
    dibujo:
      TALLO_PIE +
      `<g class="flor-cabeza"><g class="flor-petalos">${gira(3, 15, 11, `<ellipse cx="15" cy="4.8" rx="2.4" ry="5.4" transform="G"/>`)}` +
      `<ellipse cx="9.2" cy="9.8" rx="5" ry="4.1"/><ellipse cx="20.8" cy="9.8" rx="5" ry="4.1"/></g>` +
      `<path class="flor-centro" d="M15 11 C11.8 12.5 12.2 17 15 18.2 C17.8 17 18.2 12.5 15 11 Z"/>` +
      `<circle cx="15" cy="10.6" r="1.4" fill="#FFE58A" stroke-width="0.7"/></g>` + POLEN_PIE,
  },
];
const VARA = `<path class="flor-tallo" pathLength="1" d="M17 0 C23 5 24 11 20 17"/>`;
const HILO = `<path class="flor-tallo" pathLength="1" d="M17 0 C21 4 20 9 17 13"/>`;
const CUELGAN = [
  {
    // Orquídea en vara arqueada, con su capullo.
    colores: [["#FFFDF6", "#D9508A"], ["#F6C9DC", "#B0225F"], ["#E3D4FF", "#8E5BD9"], ["#FFF1B8", "#E4572E"]],
    dibujo:
      VARA +
      `<ellipse class="flor-hoja flor-capullo" cx="23.4" cy="8.4" rx="1.9" ry="2.9" transform="rotate(-24 23.4 8.4)" style="transform-origin:22px 6px"/>` +
      `<g class="flor-cabeza" style="transform-origin:19px 17px">` +
      `<g class="flor-petalos" style="transform-origin:17px 23px">${gira(3, 17, 23, `<ellipse cx="17" cy="16.6" rx="2.5" ry="5.6" transform="G"/>`)}` +
      `<ellipse cx="11" cy="21.8" rx="5.2" ry="4.3"/><ellipse cx="23" cy="21.8" rx="5.2" ry="4.3"/></g>` +
      `<path class="flor-centro" d="M17 23 C13.6 24.6 14 29.4 17 30.6 C20 29.4 20.4 24.6 17 23 Z"/>` +
      `<circle cx="17" cy="22.6" r="1.5" fill="#FFE58A" stroke-width="0.7"/></g>` + POLEN_CUELGA,
  },
  {
    // Fucsia: la flor de los colibrís. Sépalos abiertos, falda de otro color y estambres largos.
    colores: [["#E0457B", "#7B4BC9", "#E0457B"], ["#FFFDF6", "#F06C9B", "#D9508A"], ["#E4572E", "#8E5BD9", "#E4572E"], ["#F8B6CF", "#B0225F", "#B0225F"]],
    dibujo:
      HILO +
      `<ellipse class="flor-hoja" cx="17" cy="14.4" rx="1.7" ry="2.2" style="transform-origin:17px 13px"/>` +
      `<g class="flor-cabeza" style="transform-origin:17px 15px">` +
      `<g stroke-width="0.8" style="stroke:var(--flor-otro)"><path d="M16 28 L14.6 33.4 M17 28 L17 35 M18 28 L19.400 33.4"/></g>` +
      `<g stroke="none" style="fill:var(--flor-otro)"><circle cx="14.6" cy="33.6" r="0.8"/><circle cx="17" cy="35.2" r="0.8"/><circle cx="19.4" cy="33.6" r="0.8"/></g>` +
      `<path class="flor-centro" d="M13.8 19.5 C13 23.5 14 27.6 17 28.6 C20 27.6 21 23.5 20.2 19.5 Z"/>` +
      `<g class="flor-petalos" style="transform-origin:17px 17px">` +
      `<path d="M17 16 C13 17 9.5 20 8 24.6 C12 23 15 20.6 17 18.2 Z"/><path d="M17 16 C21 17 24.5 20 26 24.6 C22 23 19 20.6 17 18.2 Z"/>` +
      `<path d="M17 16 C15 18.4 13.6 21.6 13.4 25.2 C15.6 23 16.6 20.6 17 18.2 Z"/><path d="M17 16 C19 18.4 20.4 21.6 20.6 25.2 C18.4 23 17.400 20.6 17 18.2 Z"/></g></g>` +
      POLEN_CUELGA,
  },
  {
    // Trompeta de ángel: una campana larga que se abre hacia abajo.
    colores: [["#FFD3B0", "#F0A070", "#F2C14E"], ["#FFFDF6", "#FFE58A", "#F2C14E"], ["#FFE58A", "#F2A541", "#C2410C"], ["#F8C6DC", "#E86AA6", "#FFE58A"]],
    dibujo:
      HILO +
      `<ellipse class="flor-hoja" cx="17" cy="14" rx="1.9" ry="2" style="transform-origin:17px 13px"/>` +
      `<g class="flor-cabeza" style="transform-origin:17px 15px">` +
      `<g class="flor-petalos" style="transform-origin:17px 22px"><path d="M15.8 14.6 C15.2 20 12.4 24 8.6 28.4 C11.4 30.6 14 29 17 31 C20 29 22.6 30.6 25.4 28.4 C21.6 24 18.8 20 18.2 14.6 Z"/></g>` +
      `<ellipse class="flor-centro" cx="17" cy="28.4" rx="5.4" ry="1.5"/>` +
      `<g stroke="none" style="fill:var(--flor-otro)"><circle cx="15.4" cy="28.6" r="0.7"/><circle cx="17" cy="29" r="0.7"/><circle cx="18.6" cy="28.6" r="0.7"/></g></g>` +
      POLEN_CUELGA,
  },
  {
    // Glicinia: un racimo de florecitas que se va afinando.
    colores: [["#C9B3F5", "#8E5BD9"], ["#F6C9DC", "#D9508A"], ["#CFE4FF", "#4D7FD8"], ["#FFFDF6", "#C9B3F5"]],
    dibujo:
      `<path class="flor-tallo" pathLength="1" d="M17 0 C18.4 9 16.6 20 17 31"/>` +
      `<g class="flor-cabeza" style="transform-origin:17px 6px"><g class="flor-petalos" style="transform-origin:17px 20px">` +
      `<circle cx="13.2" cy="8" r="3.3"/><circle cx="20.8" cy="8.6" r="3.3"/><circle cx="12.8" cy="14" r="3.4"/><circle cx="21" cy="14.6" r="3.4"/>` +
      `<circle cx="13.6" cy="20" r="3.1"/><circle cx="20.4" cy="20.6" r="3.1"/><circle cx="14.4" cy="25.4" r="2.6"/><circle cx="19.6" cy="26" r="2.6"/>` +
      `<circle cx="17" cy="30.400" r="2.1"/></g>` +
      `<g class="flor-centro" stroke="none"><circle cx="13.2" cy="8.6" r="0.9"/><circle cx="20.8" cy="9.2" r="0.9"/><circle cx="12.8" cy="14.6" r="0.9"/><circle cx="21" cy="15.2" r="0.9"/>` +
      `<circle cx="13.6" cy="20.6" r="0.9"/><circle cx="20.4" cy="21.2" r="0.9"/><circle cx="14.4" cy="25.900" r="0.8"/><circle cx="19.6" cy="26.5" r="0.8"/><circle cx="17" cy="30.8" r="0.7"/></g></g>` +
      POLEN_CUELGA,
  },
];
const TAMANO = 1.35; // las flores se pintan algo más grandes que su lienzo
const ALTO_FLOR = 23 * TAMANO; // del nacimiento del tallo al corazón de la flor

const azar = (a, b) => a + Math.random() * (b - a);
const limita = (v, a, b) => Math.max(a, Math.min(b, v));

function pintar(el, color) {
  const tonos = PALETA[((color % PALETA.length) + PALETA.length) % PALETA.length];
  PARTES.forEach((p, i) => el.style.setProperty(`--c-${p}`, tonos[i]));
}

class Colibri {
  constructor(el, propio) {
    this.el = el;
    this.propio = propio;
    this.x = this.y = this.vx = this.vy = 0; // el centro del pájaro, en coordenadas de la página
    this.fx = this.fy = 0; // la flor: el ratón de esa persona
    this.px = this.py = 0; // el punto donde se cierne
    this.pfx = this.pfy = 0; // la flor para la que eligió ese punto
    this.lado = 1; // a qué lado de la flor se pone
    this.mira = -1; // hacia dónde mira: 1 derecha, -1 izquierda
    this.giro = 0;
    this.inclina = -20;
    this.viveza = 15;
    this.reaccion = this.libre = this.gesto = this.vuelta = this.florT = 0;
    this.atras = false;
    this.fase = Math.random() * 10;
    this.visto = false;
    this.adios = false;
    this.fondo = false; // al fondo: pequeño, tenue y sin gestos
    this.bebe = null; // la flor de la que está bebiendo
    this.sed = 0; // hasta cuándo no le apetece otra
    this.goloso = true; // si las flores le llaman (el propio, siempre)
    this.grande = 1; // cuánto crece (el fénix es mayor que el colibrí)
    this.talla = 1;
    this.peso = 0; // la carga que lleva (la batata): lo hunde y lo hace bregar
    this.hundido = 0;
  }

  // Ha brotado una flor a su lado: se arrima a beber.
  beber(flor) {
    this.bebe = flor;
    this.vuelta = 0;
    this.atras = false;
    this.viveza = 15;
  }

  // Se acabó: la flor se deshoja y él vuelve con su persona.
  dejarFlor(t) {
    if (!this.bebe) return;
    this.bebe = null; // la flor se queda: se deshoja ella sola cuando le toca
    this.sed = t + azar(2500, 7000);
    this.pfx = this.fx + 999; // que vuelva a buscar el ratón
    this.reaccion = 0;
    this.libre = 0;
  }

  // La flor se ha movido (o es la primera vez que se la ve).
  flor(x, y, t) {
    if (!this.visto) {
      // Entra volando desde fuera, no aparece de golpe.
      this.visto = true;
      const desde = Math.random() < 0.5 ? -1 : 1;
      this.x = x + desde * azar(160, 260);
      this.y = y - azar(110, 190);
      this.pfx = x + 999;
      this.el.hidden = false;
    }
    if (x !== this.fx || y !== this.fy) this.florT = t;
    this.fx = x;
    this.fy = y;
  }

  irALaFlor(t) {
    this.reaccion = 0;
    this.vuelta = 0;
    this.atras = false;
    // Se queda del lado por el que llega; cerca del borde, del lado donde cabe.
    if (Math.abs(this.x - this.fx) > 24) this.lado = this.x < this.fx ? -1 : 1;
    const ancho = document.documentElement.clientWidth;
    if (this.fx - window.scrollX > ancho - 90) this.lado = -1;
    if (this.fx - window.scrollX < 90) this.lado = 1;
    this.pfx = this.fx;
    this.pfy = this.fy;
    this.px = this.fx + this.lado * azar(38, 50);
    this.py = Math.max(this.fy - azar(28, 42), window.scrollY + 24);
    this.viveza = azar(13, 17);
    this.libre = t + 170; // no cambia de idea a media arrancada
    this.gesto = t + azar(1400, 3200);
  }

  // Lo que hace mientras la flor está quieta.
  hacerGesto(t) {
    const quieta = t - this.florT;
    const r = Math.random();
    this.gesto = t + azar(1300, 3400);
    if (quieta > 4500 && r < 0.22) {
      // Se escapa a mirar otra cosa, sobre todo hacia arriba, y vuelve.
      const hacia = azar(-Math.PI * 0.95, -Math.PI * 0.05);
      const lejos = azar(110, 240);
      this.px = this.fx + Math.cos(hacia) * lejos;
      this.py = Math.max(this.fy + Math.sin(hacia) * lejos * 0.7, window.scrollY + 24);
      this.viveza = 14;
      this.vuelta = t + azar(700, 1400);
      this.gesto = this.vuelta + azar(1500, 3000);
    } else if (r < 0.5) {
      // Un saltito sin cambiar de lado.
      this.px = this.fx + this.lado * azar(34, 58);
      this.py = Math.max(this.fy - azar(18, 50), window.scrollY + 24);
      this.viveza = 20;
    } else if (r < 0.75) {
      // Pasa al otro lado de la flor.
      this.lado = -this.lado;
      this.px = this.fx + this.lado * azar(38, 50);
      this.py = Math.max(this.fy - azar(26, 44), window.scrollY + 24);
      this.viveza = 16;
    } else {
      // Se retira volando hacia atrás, sin dejar de mirar la flor, y vuelve.
      this.px = this.fx + this.lado * azar(78, 104);
      this.py = this.py + azar(-14, 6);
      this.atras = true;
      this.viveza = 12;
      this.vuelta = t + azar(450, 900);
      this.gesto = this.vuelta + azar(1300, 3000);
    }
  }

  // Se va: sale disparado hacia arriba y desaparece.
  despedir() {
    this.adios = true;
    this.bebe = null;
    this.px = this.x + azar(-220, 220);
    this.py = this.y - 520;
    this.viveza = 9;
    this.el.style.opacity = "0";
    setTimeout(() => this.el.remove(), 650);
  }

  paso(t, dt) {
    if (!this.visto) return;
    if (this.bebe) {
      const f = this.bebe;
      // Bebe hasta que se sacia, o hasta que su persona se va lejos.
      if (t > f.hasta || this.fondo || Math.hypot(this.fx - f.x, this.fy - f.y) > 170) {
        this.dejarFlor(t);
      } else {
        // Se cierne con el pico en la flor, entrando y saliendo un pelo: sorbitos.
        const sorbo = Math.sin(t / 170 + this.fase) * 2.4;
        this.px = f.x - f.mira * (33 - sorbo);
        this.py = f.y + 4;
      }
    } else if (!this.adios) {
      if (Math.hypot(this.fx - this.pfx, this.fy - this.pfy) > 30) {
        // Tarda un instante en darse cuenta, y entonces va de un tirón.
        if (!this.reaccion) this.reaccion = t + azar(50, 140);
        if (t >= this.reaccion && t >= this.libre) this.irALaFlor(t);
      } else if (this.vuelta) {
        if (t >= this.vuelta) this.irALaFlor(t);
      } else if (t >= this.gesto && !this.fondo) {
        this.hacerGesto(t);
      }
    }

    // Un muelle con poco freno: arranca fuerte, se pasa un pelo y se asienta.
    const w = this.viveza, freno = 0.78;
    this.vx += (w * w * (this.px - this.x) - 2 * freno * w * this.vx) * dt;
    this.vy += (w * w * (this.py - this.y) - 2 * freno * w * this.vy) * dt;
    const v = Math.hypot(this.vx, this.vy);
    this.v = v;
    if (v > 2800) { this.vx *= 2800 / v; this.vy *= 2800 / v; }
    this.x += this.vx * dt;
    this.y += this.vy * dt;

    // Volando mira hacia donde va; cernido, mira a la flor.
    let quiere = this.mira;
    if (v > 220 && !this.atras && Math.abs(this.vx) > 90) quiere = Math.sign(this.vx);
    else if (v < 120 && !this.adios) quiere = Math.sign(this.fx - this.x) || this.mira;
    if (this.bebe && v < 260) quiere = this.bebe.mira;
    if (quiere !== this.mira && t - this.giro > 300) {
      this.mira = quiere;
      this.giro = t;
      // Da la vuelta enseñando el pecho un instante (ver .girando en app.css).
      const el = this.el;
      el.classList.remove("girando");
      requestAnimationFrame(() => el.classList.add("girando"));
    }

    // Cernido va con el cuerpo levantado; a toda velocidad se tumba hacia delante.
    const rapidez = limita(v / 900, 0, 1);
    const bebiendo = this.bebe && v < 160;
    const meta = bebiendo ? -6 : this.atras ? -30 : -22 + 34 * rapidez + limita(this.vy * 0.012, -12, 12);
    this.inclina += (meta - this.inclina) * Math.min(1, dt * 12);

    // Quieto del todo no se queda nunca: tiembla un poco y deriva.
    const s = t / 1000 + this.fase, calma = (1 - rapidez) * (bebiendo ? 0.3 : 1);
    let sx = this.x + (Math.sin(s * 5.2) * 1.6 + Math.sin(s * 1.3) * 2.4) * calma - window.scrollX;
    let sy = this.y + (Math.sin(s * 10.4) * 1.1 + Math.cos(s * 1.7) * 2.6) * calma - window.scrollY;
    this.talla += (this.grande - this.talla) * Math.min(1, dt * 4);
    let escala = (this.fondo ? 0.58 : 1) * this.talla;
    if (!this.propio && !this.adios) {
      // Quien está más arriba o más abajo de lo que ves se asoma por el borde.
      const alto = window.innerHeight;
      const fuera = sy < 14 || sy > alto - 14;
      if (fuera) { sy = limita(sy, 14, alto - 14); escala *= 0.72; }
      this.el.classList.toggle("asoma", fuera);
    }
    this.el.classList.toggle("al-reves", this.mira < 0);
    this.el.classList.toggle("veloz", v > 450);
    // Con carga vuela más bajo, se hunde a ratos y remonta a tirones.
    this.hundido += (this.peso - this.hundido) * Math.min(1, dt * 3);
    if (this.hundido > 0.01) {
      const s = t / 1000;
      sy += this.hundido * (9 + 8 * Math.sin(s * 2.3) + 2.5 * Math.sin(s * 19));
      sx += this.hundido * 1.5 * Math.sin(s * 23);
    }
    this.el.style.transform =
      `translate(${(sx - 34).toFixed(1)}px, ${(sy - 20).toFixed(1)}px) ` +
      `rotate(${(this.inclina * this.mira).toFixed(1)}deg) scale(${escala})`;
  }
}

// ---------- la bandada ----------
const quieto = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
let mio = null; // el colibrí de quien mira
let raton = null; // dónde está su ratón, en la ventana
const otros = new Map(); // id -> { ave, sitio }
let red = null; // el gancho de LiveView, cuando hay conexión
let volando = false, antes = 0, repaso = 0, olfato = 0, enviado = 0, pendiente = null;

// ---------- las flores ----------
const flores = new Set(); // las que están abiertas ahora
const descanso = new WeakMap(); // botón -> hasta cuándo no vuelve a florecer

// (x, y) es donde nace el tallo. Hacia arriba crece una flor de pie; hacia abajo cuelga una
// de las que cuelgan de verdad (orquídea, fucsia, trompeta, glicinia). `cual` elige la especie.
export function plantar(x, y, mira, t, abajo, cual) {
  const jardin = abajo ? CUELGAN : DE_PIE;
  const flor_ = jardin[cual ?? Math.floor(Math.random() * jardin.length)];
  const [petalo, centro, otro] = flor_.colores[Math.floor(Math.random() * flor_.colores.length)];
  const el = document.createElement("div");
  el.className = abajo ? "flor abajo" : "flor";
  el.setAttribute("aria-hidden", "true");
  el.style.left = `${x.toFixed(1)}px`;
  el.style.top = `${y.toFixed(1)}px`;
  el.style.setProperty("--flor-petalo", petalo);
  el.style.setProperty("--flor-centro", centro);
  el.style.setProperty("--flor-otro", otro || centro);
  const [ancho, alto] = abajo ? [34, 36] : [30, 34];
  const sitio = abajo
    ? `left:${-17 * TAMANO}px;top:0;transform-origin:${17 * TAMANO}px 0`
    : `left:${-15 * TAMANO}px;top:${-34 * TAMANO}px;transform-origin:${15 * TAMANO}px ${33 * TAMANO}px`;
  el.innerHTML =
    `<svg viewBox="0 0 ${ancho} ${alto}" width="${ancho * TAMANO}" height="${alto * TAMANO}" style="${sitio}" ` +
    `fill="none" stroke="#2A2440" stroke-width="0.9" stroke-linecap="round" stroke-linejoin="round">${flor_.dibujo}</svg>`;
  // Una capa más, que es la que dobla el viento cuando pasa una racha.
  el.innerHTML = `<div class="flor-viento">${el.innerHTML}</div>`;
  document.body.appendChild(el);
  // El colibrí bebe lo que le apetece: a veces un sorbo de dos segundos, a veces se queda diez.
  const sorbo = Math.random() < 0.35 ? azar(1800, 3200) : azar(3500, 10000);
  const flor = {
    el,
    x, // la cabeza de la flor, en coordenadas de la página
    y: abajo ? y + ALTO_FLOR : y - ALTO_FLOR,
    mira,
    petalo,
    hasta: t + sorbo,
    // La flor dura más que la visita: se queda sola un rato, meciéndose.
    muere: t + sorbo + azar(1500, 7000),
    cerrar() {
      if (!flores.delete(flor)) return;
      el.classList.add("se-va");
      setTimeout(() => el.remove(), 900);
    },
  };
  flores.add(flor);
  return flor;
}

// ¿Tiene este colibrí un botón o un enlace a mano donde pueda brotar una flor?
function olfatear(ave, t) {
  if (ave.bebe || ave.adios || ave.fondo || !ave.visto || !ave.goloso) return;
  if (t < ave.sed || flores.size >= FLORES_A_LA_VEZ) return;
  if (t - ave.florT < 320) return; // su persona aún va de paso: se espera a que se pose
  const cx = ave.fx - window.scrollX, cy = ave.fy - window.scrollY;
  const ancho = document.documentElement.clientWidth;
  if (cx < 0 || cy < 0 || cx > ancho || cy > window.innerHeight) return;
  let boton = null;
  for (const [dx, dy] of [[0, 0], [0, 24], [0, -24], [28, 0], [-28, 0], [0, 46]]) {
    const debajo = document.elementFromPoint(cx + dx, cy + dy);
    boton = debajo && debajo.closest(FLORECE);
    if (boton) break;
  }
  // Si no hay botón a mano, vale cualquier cosa en la que se haya quedado mirando.
  let suelto = false;
  if (!boton) {
    const debajo = document.elementFromPoint(cx, cy);
    boton = debajo && debajo.closest(COSAS);
    suelto = Boolean(boton);
  }
  if (!boton || (descanso.get(boton) || 0) > t) return;
  const r = boton.getBoundingClientRect();
  if (r.width < 28 || r.height < 16) return;
  const cabe = r.bottom < window.innerHeight - 60;
  let abajo, nace;
  if (suelto && cy - r.top > 110 && (r.bottom - cy > 90 || !cabe)) {
    // En mitad de una tarjeta grande, lejos de los bordes: la flor brota ahí mismo, a sus pies.
    if (cy < 80) return;
    abajo = false;
    nace = cy + ALTO_FLOR + 4;
  } else {
    // Sale del borde de arriba, o cuelga del de abajo: en el menú, pegado al techo, solo cabe
    // colgando; en lo demás, a veces una cosa y a veces otra.
    const lejosArriba = cy - r.top > 110;
    abajo = r.top < 52 || lejosArriba || (cabe && !suelto && Math.random() < 0.45);
    if (abajo && !cabe) return;
    nace = abajo ? r.bottom - 3 : r.top + 3;
  }
  // Lo más cerca posible de donde está el ratón.
  const fx = limita(cx, r.left + 12, r.right - 12);
  // El colibrí bebe del lado donde ya está, salvo que no quepa.
  let mira = ave.x - window.scrollX < fx ? 1 : -1;
  if (fx < 70) mira = -1;
  if (fx > ancho - 70) mira = 1;
  descanso.set(boton, t + azar(8000, 14000));
  ave.beber(plantar(fx + window.scrollX, nace + window.scrollY, mira, t, abajo));
}

// Quién va delante y quién al fondo. Delante, los que se han movido hace menos; si alguien del
// fondo se mueve, pasa delante y el más quieto le deja el sitio.
function repartir() {
  const n = otros.size;
  const sobran = n - DELANTE;
  const orden = [...otros.values()].sort((a, b) => b.movido - a.movido);
  orden.forEach((o, i) => {
    const fondo = sobran > 0 && i >= DELANTE;
    if (o.ave.fondo !== fondo) {
      o.ave.fondo = fondo;
      o.ave.el.classList.toggle("fondo", fondo);
    }
  });
  // Cuantos más hay al fondo, más tenue cada uno: de 0,42 con uno solo a 0,14 con muchos.
  const tenue = sobran > 0 ? limita(0.42 - 0.012 * (sobran - 1), 0.14, 0.42) : 0.42;
  document.documentElement.style.setProperty("--pajaro-tenue", tenue.toFixed(2));
}

// Quien va con el teclado también tiene su flor: al enfocar algo, brota ahí y el colibrí acude.
function alEnfocar(e) {
  const boton = e.target instanceof Element && e.target.closest(FLORECE);
  if (!boton || !mio) return;
  if (!boton.matches(":focus-visible")) return; // con el ratón ya florece al acercarse
  const t = performance.now();
  // Si estaba bebiendo en otro sitio, deja esa flor y viene a la nueva.
  if (mio.bebe) { mio.bebe.muere = Math.min(mio.bebe.muere, t + 1500); mio.dejarFlor(t); }
  if (flores.size >= FLORES_A_LA_VEZ) return;
  const r = boton.getBoundingClientRect();
  if (r.width < 28 || r.height < 16 || r.width > 700) return;
  const ancho = document.documentElement.clientWidth;
  const cabe = r.bottom < window.innerHeight - 60;
  const abajo = r.top < 52 && cabe;
  if (r.top < 52 && !cabe) return;
  const fx = limita(r.left + Math.min(r.width / 2, 90), 30, ancho - 30);
  const nace = (abajo ? r.bottom - 3 : r.top + 3) + window.scrollY;
  const mira = fx > ancho - 80 ? 1 : fx < 80 ? -1 : mio.x - window.scrollX < fx ? 1 : -1;
  descanso.set(boton, t + azar(8000, 14000));
  // Para el colibrí, su persona está ahora donde está el foco (hasta que mueva el ratón).
  raton = { x: fx, y: nace - window.scrollY + (abajo ? ALTO_FLOR : -ALTO_FLOR) };
  mio.flor(fx + window.scrollX, nace + (abajo ? ALTO_FLOR : -ALTO_FLOR), t);
  mio.beber(plantar(fx + window.scrollX, nace, mira, t, abajo));
  arrancar();
}

// Leer va primero. Si el colibrí está parado encima de algo escrito, se vuelve casi
// transparente; en cuanto sale a un hueco, o se pone a beber, recupera el color.
const ESCRITO = "p, h1, h2, h3, h4, li, label, blockquote, figcaption, summary, a, button, input, textarea, select, dt, dd";
function apartar(ave) {
  if (!ave.visto || ave.adios) return;
  const x = ave.x - window.scrollX, y = ave.y - window.scrollY;
  const debajo = x >= 0 && y >= 0 ? document.elementFromPoint(x, y) : null;
  const encima = Boolean(debajo && !ave.bebe && debajo.closest(ESCRITO));
  if (ave.encima !== encima) {
    ave.encima = encima;
    ave.el.classList.toggle("sobre-texto", encima);
  }
}

// ---------- el viento ----------
// De vez en cuando pasa una racha, de izquierda a derecha: las flores se doblan una detrás de
// otra, alguna suelta un pétalo que se va volando, y a los colibrís los empuja un poco.
let racha = 0;
function soplar(t) {
  racha = t + azar(5000, 13000);
  if (!flores.size) return;
  const ancho = document.documentElement.clientWidth;
  flores.forEach((f) => {
    const cuando = limita((f.x - window.scrollX) / ancho, 0, 1) * 700;
    setTimeout(() => {
      f.el.classList.remove("racha");
      void f.el.offsetWidth;
      f.el.classList.add("racha");
      if (Math.random() < 0.6) soltarPetalo(f);
    }, cuando);
  });
  const empuja = (ave) => { if (ave.visto && !ave.adios) { ave.vx += azar(90, 170); ave.vy -= azar(10, 50); } };
  if (mio) empuja(mio);
  otros.forEach((o) => { if (!o.ave.fondo) empuja(o.ave); });
}

function soltarPetalo(f) {
  const p = document.createElement("div");
  p.className = "petalo-suelto";
  p.setAttribute("aria-hidden", "true");
  p.style.left = `${f.x.toFixed(1)}px`;
  p.style.top = `${f.y.toFixed(1)}px`;
  p.style.background = f.petalo;
  p.style.setProperty("--vuela-x", `${azar(160, 320).toFixed(0)}px`);
  p.style.setProperty("--vuela-y", `${azar(-70, 60).toFixed(0)}px`);
  document.body.appendChild(p);
  setTimeout(() => p.remove(), 2600);
}

function bucle(t) {
  if (document.visibilityState !== "visible") { volando = false; return; }
  // Mientras todos están cernidos, basta con moverlos unas doce veces por segundo: el temblor es
  // de un par de píxeles y no se nota. En cuanto alguno vuela, se vuelve a cada fotograma.
  let vuela = Boolean(mio && mio.v > 25);
  otros.forEach((o) => { if (o.ave.v > 25) vuela = true; });
  if (!vuela && t - antes < 80) { requestAnimationFrame(bucle); return; }
  const dt = Math.min(0.032, (t - antes) / 1000 || 0.016);
  antes = t;
  // La página cambia de forma (se abre un panel, llega una imagen): cada poco se vuelve a
  // mirar dónde cae ahora el sitio de cada uno.
  if (t - repaso > 600) {
    repaso = t;
    repartir();
    otros.forEach((o) => { const p = desanclar(o.sitio); o.ave.flor(p.x, p.y, t); });
  }
  if (t - olfato > 180) {
    olfato = t;
    if (mio) { olfatear(mio, t); apartar(mio); }
    otros.forEach((o) => { olfatear(o.ave, t); if (!o.ave.fondo) apartar(o.ave); });
    // Las flores que ya han vivido lo suyo se deshojan (si nadie está bebiendo de ellas).
    const ocupadas = new Set([mio && mio.bebe, ...[...otros.values()].map((o) => o.ave.bebe)]);
    flores.forEach((f) => { if (t > f.muere && !ocupadas.has(f)) f.cerrar(); });
    if (t > racha) soplar(t);
  }
  if (mio) mio.paso(t, dt);
  otros.forEach((o) => o.ave.paso(t, dt));
  requestAnimationFrame(bucle);
}
function arrancar() {
  if (volando || document.visibilityState !== "visible") return;
  volando = true;
  antes = performance.now();
  requestAnimationFrame(bucle);
}

// Las pantallas y los idiomas no miden igual: la posición viaja como «tal sitio dentro de tal
// parte de la página», y cada cual la coloca en la suya.
function anclar(cx, cy) {
  const raiz = document.documentElement;
  const sitio = {
    px: limita((cx + window.scrollX) / raiz.scrollWidth, 0, 1),
    py: limita((cy + window.scrollY) / raiz.scrollHeight, 0, 1),
    rtl: raiz.dir === "rtl",
  };
  const debajo = document.elementFromPoint(cx, cy);
  const parte = debajo && debajo.closest(ANCLAS);
  if (parte && parte.id) {
    const r = parte.getBoundingClientRect();
    if (r.width > 0 && r.height > 0) {
      sitio.a = parte.id;
      sitio.fx = limita((cx - r.left) / r.width, 0, 1);
      sitio.fy = limita((cy - r.top) / r.height, 0, 1);
    }
  }
  return sitio;
}
function desanclar(sitio) {
  const raiz = document.documentElement;
  const espejo = Boolean(sitio.rtl) !== (raiz.dir === "rtl");
  const de = (f) => (espejo ? 1 - f : f);
  const parte = sitio.a && document.getElementById(sitio.a);
  const r = parte && parte.getBoundingClientRect();
  if (r && r.width > 0 && r.height > 0) {
    return { x: r.left + de(sitio.fx) * r.width + window.scrollX, y: r.top + sitio.fy * r.height + window.scrollY };
  }
  return { x: de(sitio.px) * raiz.scrollWidth, y: sitio.py * raiz.scrollHeight };
}

// Se cuenta dónde está el ratón unas ocho veces por segundo como mucho.
function avisar(ya) {
  if (!red || !raton || quieto) return;
  const t = performance.now();
  const falta = ya ? 0 : 125 - (t - enviado);
  if (falta > 0) {
    if (!pendiente) pendiente = setTimeout(() => { pendiente = null; avisar(true); }, falta);
    return;
  }
  enviado = t;
  red.pushEvent("vuelo", anclar(raton.x, raton.y));
}

// ---------- el fénix ----------
// En las páginas kurdas el colibrí propio llega un momento como pájaro de fuego: del gris de la
// ceniza prende, vuela unos segundos con plumas de llama y ascuas, y vuelve a ser colibrí. Es un
// saludo: el fuego de Newroz, y el ave que sale de la ceniza. Solo lo ve quien abre la página.
const CON_FENIX = ["ku", "ckb"];
const LLAMAS = `<g class="fenix-llamas" stroke="none">
<defs>
<linearGradient id="fenix-fuego" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE27A"/><stop offset=".45" stop-color="#FF9A1F"/><stop offset="1" stop-color="#D4241A" stop-opacity=".85"/></linearGradient>
<linearGradient id="fenix-fuego2" x1="0" y1="1" x2="0" y2="0"><stop offset="0" stop-color="#FFD35A"/><stop offset=".55" stop-color="#FF7A1A"/><stop offset="1" stop-color="#E0301E" stop-opacity=".55"/></linearGradient>
</defs>
<path class="fenix-pluma p1" d="M94 27 C80 22 64 15 49 19 C40 21.5 35 28 36.5 35.5 C40 29.5 46 26.5 54 26.5 C68 26.5 82 31 94 29.5 Z"/>
<path class="fenix-pluma p2" d="M94 28.5 C80 30 66 27 53 34 C45 38.5 41 46 44.5 52.5 C45.5 45.5 50.5 41.5 58.5 39.5 C70.5 36.5 84 36.5 94.5 30.5 Z"/>
<path class="fenix-pluma p3" d="M95 29.5 C85 36 75 40.5 67.5 50 C63.5 55 63.5 61 67.5 65 C67.5 59 70.5 54 76.5 49 C84 42.5 91.5 38.5 96 31.5 Z"/>
<path class="fenix-llama l1" d="M86 13 C81 6 87 -1 83 -9 C91 -3.5 93 4 90 10.5 C93 7.5 94 3.5 93 -0.5 C98 6.5 97 14 92 19 Z"/>
<path class="fenix-llama l2" d="M96 12 C93 7 97 2.5 95 -3 C100.500 1 101.500 6.500 99.500 11 C101.500 9 102.200 6.500 101.800 4 C105 9 104 14.500 100 18 Z"/>
<path class="fenix-llama l3" d="M78 20 C73 15.500 77 10 73 4.500 C80 8 82.500 13.500 81 18.500 C83 16.500 84 14 83.500 11.500 C87.500 16.500 86.500 22 82.500 25.500 Z"/>
<path class="fenix-llama l4" d="M112 16.500 C110.300 12.500 113 9 111.300 5 C116 8 117 12.300 115.300 15.800 C117 14 117.800 11.800 117.500 9.800 C120 13 119.300 16.500 117 18.200 Z"/>
</g>`;

export function fenix(ave, dura = 7000) {
  const el = ave && ave.el;
  const lado = el && el.querySelector(".lado");
  if (!lado || el.classList.contains("fenix")) return;
  if (!lado.querySelector(".fenix-llamas")) lado.insertAdjacentHTML("afterbegin", LLAMAS);
  el.classList.remove("fenix-fin");
  el.classList.add("fenix");
  ave.grande = 1.7;
  // Las ascuas suben desde donde vuela y se apagan solas.
  const ascuas = setInterval(() => {
    if (el.hidden || document.hidden || document.querySelectorAll(".ascua").length > 40) return;
    const r = el.getBoundingClientRect();
    const a = document.createElement("i");
    a.className = "ascua";
    a.style.setProperty("--x", `${(r.left + azar(0.05, 0.95) * r.width).toFixed(1)}px`);
    a.style.setProperty("--y", `${(r.top + azar(0.2, 0.9) * r.height).toFixed(1)}px`);
    a.style.setProperty("--dx", `${azar(-34, 34).toFixed(1)}px`);
    a.style.setProperty("--dy", `${azar(46, 120).toFixed(1)}px`);
    a.style.setProperty("--dura", `${azar(0.9, 1.9).toFixed(2)}s`);
    a.style.setProperty("--talla", `${azar(2.5, 5.5).toFixed(1)}px`);
    a.addEventListener("animationend", () => a.remove());
    document.body.appendChild(a);
  }, 75);
  setTimeout(() => {
    clearInterval(ascuas);
    el.classList.add("fenix-fin");
    ave.grande = 1;
    setTimeout(() => el.classList.remove("fenix", "fenix-fin"), 1300);
  }, dura);
}

// ---------- la batata ----------
// En la página de Ghana (twi) el colibrí propio llega cargando una batata gorda, recién cocida,
// que humea y pesa mucho más que él. Es fuerte: aletea como un loco, se hunde y remonta, y no
// la suelta. Al cabo de un rato la deja y sigue como siempre.
const CON_BATATA = ["tw"];
const BATATA = `<g class="batata-carga" stroke="#2A2440" stroke-linecap="round" stroke-linejoin="round">
<path d="M100.500 26 L98.500 42 M106 26.500 L106.500 42" fill="none" stroke-width="1.2"/>
<g transform="translate(0 8)">
<g class="batata-cuerpo">
<path d="M80 44 C79.500 36 90 33 103 33.500 C116 34 127 36.500 129 42 C131 48 124 54 110 55.500 C95 57 80.500 53 80 44 Z" fill="#B4532A" stroke-width="1.4"/>
<path d="M93 37.500 C99 35.500 111 36 118 39 C113 43.500 100 44 93 37.500 Z" fill="#F59A23" stroke-width="1"/>
<path d="M86 46 l3.500 1 M103 50.500 l4.500 -.5 M118 47.500 l3.500 1 M95 51 l2 .8" fill="none" stroke-width="1" opacity=".55"/>
</g>
<path class="batata-vapor v1" d="M82 35 C79 31 85 28.500 82 24.500 C80 21.500 84 19.500 83 16.500" fill="none" stroke-width="1.3"/>
<path class="batata-vapor v2" d="M126 34 C123 30.500 129 28 126 24 C124 21 128 19.500 127 17" fill="none" stroke-width="1.3"/>
<path class="batata-vapor v3" d="M75 40 C72 36.500 77 34 74.500 30.500 C73 28 76 26.500 75.500 24" fill="none" stroke-width="1.1"/>
</g>
</g>`;

export function batata(ave, dura = 16000) {
  const el = ave && ave.el;
  const lado = el && el.querySelector(".lado");
  if (!lado || el.classList.contains("batata")) return;
  if (!lado.querySelector(".batata-carga")) lado.insertAdjacentHTML("beforeend", BATATA);
  el.classList.remove("batata-fin");
  el.classList.add("batata");
  ave.peso = 1;
  ave.grande = 1.3;
  setTimeout(() => {
    el.classList.add("batata-fin"); // la deja: cae, y él sube de golpe
    ave.peso = 0;
    ave.grande = 1;
    setTimeout(() => el.classList.remove("batata", "batata-fin"), 1100);
  }, dura);
}

let batataVista = false;
function saludoDeGhana() {
  if (batataVista || !mio || !CON_BATATA.includes(document.documentElement.lang)) return;
  batataVista = true;
  setTimeout(() => batata(mio), 500);
}

let fenixVisto = false;
function saludoKurdo() {
  if (fenixVisto || !mio || !CON_FENIX.includes(document.documentElement.lang)) return;
  fenixVisto = true;
  setTimeout(() => fenix(mio), 900); // primero entra volando, como siempre
}

function seguir() {
  if (!mio || !raton) return;
  saludoKurdo();
  saludoDeGhana();
  mio.flor(raton.x + window.scrollX, raton.y + window.scrollY, performance.now());
  arrancar();
  avisar(false);
}

let puesto = false;
function iniciar(el) {
  if (quieto || !el) return;
  if (!mio || mio.el !== el) mio = new Colibri(el, true);
  if (puesto) return;
  puesto = true;
  const hacia = (e) => { raton = { x: e.clientX, y: e.clientY }; seguir(); };
  window.addEventListener("pointermove", hacia, { passive: true });
  window.addEventListener("pointerdown", hacia, { passive: true });
  // Al deslizar la página, el ratón queda sobre otra cosa: el colibrí va detrás.
  window.addEventListener("scroll", seguir, { passive: true });
  document.addEventListener("visibilitychange", arrancar);
  document.addEventListener("focusin", alEnfocar);
}

function llega({ id, c, ...sitio }) {
  if (quieto || !mio) return;
  let o = otros.get(id);
  if (!o) {
    if (otros.size >= MAXIMO) return;
    const el = mio.el.cloneNode(true);
    el.removeAttribute("id");
    el.removeAttribute("phx-hook");
    el.removeAttribute("phx-update");
    el.classList.add("pajaro-ajeno");
    el.hidden = true;
    pintar(el, c);
    document.body.appendChild(el);
    o = { ave: new Colibri(el, false), sitio, movido: 0 };
    otros.set(id, o);
    // Con poca gente, a todos les gustan las flores; con mucha, solo a algunos.
    o.ave.goloso = otros.size <= 3 || Math.random() < 0.35;
    // Con la página ya llena, el que llega entra directamente por el fondo.
    if (otros.size > DELANTE) { o.ave.fondo = true; el.classList.add("fondo"); }
  }
  if (sitio.px !== o.sitio.px || sitio.py !== o.sitio.py || !o.movido) o.movido = performance.now();
  o.sitio = sitio;
  const p = desanclar(sitio);
  o.ave.flor(p.x, p.y, performance.now());
  arrancar();
}

function sale(id) {
  const o = otros.get(id);
  if (!o) return;
  otros.delete(id);
  o.ave.despedir();
  // Sigue en el bucle hasta que se pierde de vista.
  const hasta = performance.now() + 650;
  const irse = (t) => { o.ave.paso(t, 0.016); if (t < hasta) requestAnimationFrame(irse); };
  requestAnimationFrame(irse);
}

iniciar(document.getElementById("companero"));

// El gancho de LiveView: por aquí se cuenta dónde vuela el propio y llegan los demás.
export const Bandada = {
  mounted() {
    iniciar(this.el);
    red = this;
    this.handleEvent("colibri-yo", ({ c }) => pintar(this.el, c));
    this.handleEvent("colibri", llega);
    this.handleEvent("colibri-fuera", ({ id }) => sale(id));
    // Ha entrado alguien: se le dice dónde está uno, para que lo vea sin esperar a que se mueva.
    this.handleEvent("colibri-nuevo", () => avisar(true));
  },
  reconnected() {
    [...otros.keys()].forEach(sale);
    avisar(true);
  },
  destroyed() {
    if (red === this) red = null;
    [...otros.keys()].forEach(sale);
  },
};
