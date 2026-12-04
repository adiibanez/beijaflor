# Beija Flor

Aplicación Phoenix LiveView, desplegada en fly.io. Es la base para todo lo que viene:
la página pública, el pulso de Adrián y, después, más sensores, el diario y la voz.

No depende de Sensocto ni de ninguna otra aplicación. La base de datos es SQLite en un
volumen de fly, así que tampoco hay un Postgres aparte.

## Arrancar en local

```sh
mix setup            # dependencias, base de datos y JavaScript de Phoenix/LiveView
mix phx.server       # http://localhost:4000
mix test
```

En desarrollo el token del pulso es `prueba`.

Tidewave está puesto (solo en desarrollo): con `mix phx.server` en marcha, abre
http://localhost:4000/tidewave, o conecta tu asistente al MCP en `http://localhost:4000/tidewave/mcp`.

## Subir a fly.io

```sh
fly volumes create beijaflor_data --region cdg --size 1     # solo la primera vez
fly secrets set SECRET_KEY_BASE="$(mix phx.gen.secret)" \
                BEIJAFLOR_TOKEN="$(openssl rand -hex 24)"   # solo la primera vez; apunta el token
fly deploy
```

Las migraciones se ejecutan solas al arrancar (la base de datos vive en el volumen).
La máquina se para cuando no hay visitas y arranca con la primera petición.

## Qué hay dentro

| Dónde | Qué |
| --- | --- |
| `lib/beijaflor_web/live/inicio_live.*` | La portada (LiveView). Paneles de «Quién está detrás» y panel del pulso, que se actualiza solo. |
| `lib/beijaflor_web/live/yo_live.ex` | `/yo`: página de captura del pulso. |
| `priv/static/js/pulso-captura.js` | Hook de LiveView: Web Bluetooth + cola local en IndexedDB + subida por lotes. |
| `lib/beijaflor/pulso.ex` | Guardar lotes, lo que se publica (media por minuto, con retraso), pausa. |
| `lib/beijaflor_web/controllers/pulso_controller.ex` | API: `GET /api/pulso` (público), `POST /api/pulso`, `GET /api/pulso/yo`, `POST /api/pulso/pausa` (con token). |
| `priv/i18n/textos.json` | Los textos de la portada en veinte idiomas. Se editan ahí. |
| `priv/static/css/app.css` | Estilos. |
| `movil/` | La app de iPhone: empareja el sensor de pulso y sube las medidas. |
| `herramientas/` | Guiones que escriben partes de la web: de momento, el muro de detrás de las viñetas. |
| `priv/static/audio/`, `voz/` | La voz de Beija Flor: los audios y cómo se graban. |
| `sensores/sensocto/` | Copia del JavaScript de sensores de Sensocto, para ir sacando bibliotecas. No se sirve. |
| `_antes/` | La versión estática anterior (nginx / Node). Se puede borrar. |

No hay compilación de assets: ni node, ni esbuild, ni tailwind. El navegador carga módulos ES
tal cual desde `priv/static`. `mix assets.vendor` copia `phoenix.mjs` y `phoenix_live_view.esm.js`
desde `deps/`. Cuando haga falta (3D, Svelte, etc.) se añade esbuild.

## El pulso

El pulso entra por el navegador, con Web Bluetooth, igual que en Sensocto: la página `/yo` habla
con el sensor y sube las medidas al mismo sitio. No hace falta ningún servidor aparte ni nada
instalado. La app de iPhone (`movil/`) es para más adelante, y solo ella usa el servidor de pruebas.

- **Captura:** abre `/yo` en Chrome o Edge (Android, Mac o Windows; en iPhone no hay Web Bluetooth),
  pon el token una vez y toca «Conectar sensor». Vale cualquier sensor con el servicio estándar
  de pulso (Polar H10, Movesense…). La página tiene que quedarse abierta.
- **Sin conexión:** cada medida se guarda primero en el dispositivo y solo se borra cuando el
  servidor confirma que la tiene. Al volver la conexión sube sola, con su hora real.
  Subir dos veces lo mismo no duplica nada.
- **Público:** botón «El pulso» en «Quién está detrás». Media por minuto de las últimas 6 horas.
  Si llegan datos mientras alguien lo mira, cambia sin recargar.
- **Los corazones de la portada:** el del torito (una ventana en el pecho) y el de la firma son
  un corazón dibujado como es, que late primero con las aurículas y luego con los ventrículos.
  Laten al ritmo del último minuto de pulso que se puede ver desde fuera
  (`Beijaflor.Pulso.pulso_visible/0`: con el retraso, y nada en pausa) y cambian solos cuando
  llega pulso nuevo. Sin dato de las últimas 6 horas laten tranquilos, a unos 65 por minuto.
- **Retraso:** `RETRASO_MINUTOS` en `fly.toml`. Ahora es `0`: se publica en directo.
- **Pausa:** botón en `/yo`. En pausa no se publica nada; los datos se siguen guardando.
- **Resúmenes:** de cada minuto se guarda además un resumen (tabla `pulso_minutos`): cuántas
  medidas, pulso medio, mínimo y máximo, y la variabilidad (RMSSD de los intervalos RR seguidos,
  sin contar latidos perdidos). Con ellos se hace el resumen de cada día: minutos con pulso,
  media, mínimo, máximo, pulso en reposo (el del 5 % de minutos más tranquilos) y variabilidad.
  Son solo para quien tiene el token: `GET /api/pulso/yo/minutos?horas=24` y
  `GET /api/pulso/yo/dias?dias=14&desfase_min=60` (`desfase_min`: minutos respecto a UTC, para
  que el día sea el de quien pregunta). Hacia fuera sigue saliendo solo la media por minuto,
  con retraso. Los resúmenes se rehacen solos al llegar medidas; `Beijaflor.Pulso.rehacer_todo/0`
  los reconstruye enteros desde `pulso`.

## En directo: pulso, movimiento y lugar

La página `/yo` manda además en directo, por su propia conexión, lo que se active en ella:

- **Pulso:** cada latido que da el sensor.
- **Movimiento:** acelerómetro, giroscopio y orientación del móvil o la tableta, cinco veces por
  segundo, y una vez por segundo cuánto se ha movido. Los ordenadores no suelen tener el sensor.
- **Lugar:** la posición del dispositivo cada vez que cambia.

Puede hacerse con dos dispositivos a la vez: el ordenador con la banda de pulso y el móvil con
movimiento y lugar. En «En directo» de `/yo` se ve lo que llega al servidor desde cualquiera.

- **Quién lo ve:** con el token, todo (`Beijaflor.Vivo.suscribir_privado/0`). En la portada, solo
  el pulso de ahora y si hay movimiento o quietud, y solo sin pausa y con `RETRASO_MINUTOS=0`.
  **El lugar no sale nunca en público.**
- **Qué se guarda:** movimiento (una medida por segundo) y lugar, en la tabla `sensores`
  (`Beijaflor.Vivo.recientes/2`). El pulso, por su camino de siempre.
- **Sin conexión:** el movimiento y el lugar no tienen cola; lo que no sale en el momento se
  pierde. El pulso sí la tiene.
- **El estado del sensor, a la vista:** la página de captura dice en qué estado está el sensor
  de pulso (sin conexión, conectando, reconectando, no toca la piel, guardando para subir, en
  directo) y lo repite cada 10 segundos. Si deja de oírse, el servidor dice «sin noticias»; en
  pausa, «en pausa» (`Beijaflor.Vivo.estado_publico/0`). En la portada sale junto al torito y
  junto a la firma, y en «El pulso» con el recorrido entero. Salvo «en directo», los corazones
  siguen latiendo pero en gris. Con `RETRASO_MINUTOS` mayor que 0 no se dice el estado.
- **La app de iPhone** todavía no manda movimiento ni lugar: es lo siguiente.

## La app móvil

`movil/` es la app de iPhone de Beija Flor. Lo primero que hace es el pulso: se empareja con una
banda o sensor de pulso por Bluetooth y sube las medidas al servidor, también con la app en
segundo plano o el móvil bloqueado (que es lo que la página `/yo` no puede hacer en un iPhone).

- **Tecnología**, la misma base que la app de Sensocto: proyecto generado con XcodeGen, SwiftUI y
  CoreBluetooth. No usa LiveView Native ni Ditto: habla con la API que ya existe (`/api/pulso`).
- **Abrir:** `cd movil && xcodegen && open BeijaFlor.xcodeproj`. El proyecto de Xcode no se guarda:
  sale de `movil/project.yml`.
- **Instalar en un iPhone:** conecta el iPhone, elígelo arriba en Xcode y pulsa ▶. Firma con el
  equipo personal de Adrián (`DEVELOPMENT_TEAM` en `project.yml`). La primera vez el iPhone pide
  confiar en el desarrollador: Ajustes › General › VPN y gestión de dispositivos.
- **Usarla:** «Poner el token» (el mismo de `/yo`), «Guardar» y «Conectar sensor». Vale cualquier
  sensor con el servicio estándar de pulso: bandas de pecho y de brazo (Polar, Wahoo, Garmin,
  Coospo…). En relojes y pulseras hay que activar antes «transmitir frecuencia cardíaca».
- **Probar contra este ordenador**, viendo el pulso en la web al momento:
  `movil/servidor-para-el-movil.sh` arranca un segundo servidor en el puerto 4010 que el iPhone
  sí alcanza, sin retraso y con el token `prueba`, y dice qué poner en los Ajustes de la app.
  No toca el servidor de siempre. Mientras está en marcha, esa copia de desarrollo se ve desde
  toda tu red local: úsalo solo en una red de confianza y páralo al acabar.
  Con `SOLO_LOCAL=1` escucha solo en esta máquina, para el simulador.
- **Sin conexión:** igual que en `/yo`. Cada medida se guarda primero en el móvil (SQLite) y solo
  se borra cuando el servidor confirma que la tiene.
- **Variabilidad en directo:** con bandas que dan el tiempo entre latidos (las de pecho), enseña
  el RMSSD del último minuto. Es la misma cuenta que hace el servidor (`Variabilidad.swift`).
- **«Hoy»:** cuánto rato llevas con pulso, media, mínimo y máximo, pulso en reposo, variabilidad,
  la línea de las últimas 24 horas y los seis días anteriores. Sale de los resúmenes del
  servidor; con un servidor que aún no los tenga, la tarjeta lo dice y lo demás funciona igual.
- **Avisos:** al llegar el primer latido pregunta si quieres que avise cuando el pulso deje de
  llegar (a los 30 min, 1 h o 3 h, a elegir en Ajustes). Es un aviso local y sin sonido: cada
  latido lo va empujando, así que salta aunque la app ya no esté en marcha. También avisa si
  lleva 2 horas sin poder subir o si al sensor le queda poca batería.
- **El sensor** se recuerda: si se aleja o se apaga, la app vuelve a conectarse sola al reaparecer,
  y si iOS había cerrado la app, la vuelve a abrir en segundo plano. Dos cosas que iOS no perdona:
  si cierras la app deslizándola hacia arriba, o reinicias el iPhone, hay que abrirla una vez.
- **El token** se guarda en el llavero del iPhone.
- **Pruebas:** `xcodebuild test -project BeijaFlor.xcodeproj -scheme BeijaFlor -destination
  'platform=iOS Simulator,id=<id>'`. Unitarias (lectura del sensor, cola, subida, variabilidad,
  resúmenes, avisos, dibujos) y de pantalla (conectar, ver el pulso, soltar, poner el token, y
  que el aviso llega de verdad cuando el pulso se para).
- **En el simulador** no hay Bluetooth: aparece una «Banda simulada» con un pulso inventado, para
  probar la app entera. Ese pulso solo se sube a `localhost`; nunca a un servidor de verdad. La
  banda simulada no existe en la app que se instala en un iPhone. Se puede arrancar ya colocada en
  una situación (`-BFEscena conectado`, etc.; están explicadas en `movil/BeijaFlor/Arranque.swift`).
- **Dibujos e icono:** el colibrí es el de la web, con los mismos trazos (`Dibujo/Dibujos.swift`).
  El icono y la imagen de arranque se generan con `movil/herramientas/iconos/main.swift`, que
  también hace las dos imágenes de la web: la que sale al compartir el enlace
  (`priv/static/images/compartir.png`) y el icono para la pantalla de inicio.
- **Letra:** Balsamiq Sans (licencia OFL, incluida en `movil/BeijaFlor/Fuentes/`).

## Compartir, letras y móvil

- **Al compartir el enlace** sale una imagen con el colibrí, el título de la página y su
  descripción en el idioma del enlace (etiquetas `og:` en `root.html.heex`).
- **Las letras** (Balsamiq Sans, Bricolage Grotesque y Nunito, licencia OFL) se sirven desde
  `priv/static/css/fonts/`: la página no le pide nada a Google ni a nadie más.
- **En el móvil** la cabecera se queda en el logo y «Hablemos», y los idiomas van en una fila
  que se desliza, para que el titular y el botón principal quepan en la primera pantalla.
- **El muro** que asoma detrás de las viñetas (yeso con algo de relieve, musgo apagado, grietas
  finas y ramitas) es una baldosa SVG que escribe `herramientas/muro.py` dentro de `app.css`.
  Va detrás de cada grupo de viñetas (`class="muro"`) y de las viñetas sueltas, toma el tono de
  la franja donde está y nunca queda debajo de un texto. Para que se note más o menos, cambia
  `FUERZA` en ese guion y vuelve a ejecutarlo.

## El carrusel del colibrí

Arriba, junto al saludo, el colibrí sale de cinco maneras: el dibujo, el vuelo a cámara lenta
(El Búho), dos vídeos de BBC Earth (toda su belleza y una pelea por una flor) y uno de origami. Los vídeos están en
`inicio_live.html.heex` (`<.colibri_video video="…" />`) y sus textos en las claves
`c1`…`c4t` de `textos.json`. Los vídeos van puestos directamente, por `youtube-nocookie.com`
y con `loading="lazy"` (cada uno se pide al acercarse a su hoja); al pasar de hoja se pausan.

## Temas

Cada persona elige con qué aspecto ve Beija Flor («Estilo», junto a los idiomas; en el móvil,
una lista desplegable). Lo elegido se recuerda, y también vale `/?tema=<id>`. Ahora mismo solo
está a la vista Moebius, así que el selector no sale; vuelve solo cuando haya dos temas públicos.

- La lista de temas está en `lib/beijaflor/temas.ex`. Un tema con `publico: false` está
  guardado (hoy, Van Gogh): no se ofrece ni se puede elegir hasta marcarlo como público.
- Sus colores son variables en `priv/static/css/app.css` (`[data-tema="…"]{--tinta:…}`).
  Siempre tinta oscura sobre papel claro.
- Sus imágenes van en `priv/static/images/temas/<id>/`. De momento hay un sitio: `portada.webp`
  (o `.jpg`/`.png`), que sustituye al dibujo del colibrí. Sin imagen sale el dibujo de siempre.
- Las referencias de cada tema (`themes/`) son solo para hacerlo: no se suben.

## Claves de IA

Las imágenes y la música hechas con IA se generan en este Mac, una vez, y al sitio solo van los
resultados. Las claves se meten con `python3 herramientas/claves.py` (lo que se pega no se ve);
quedan en `.claves.env`, que no entra en git ni en lo que se sube a fly.io.
`python3 herramientas/claves.py ver` dice cuáles hay y si la de Google vale.

## La voz

Beija Flor habla. De momento en español, con frases grabadas: no hay que descargar ningún
modelo, así que suena igual de rápido en un móvil viejo.

- **En la página:** botón «Escúchame» en la portada (se presenta) y un altavoz en cada parte
  (te la lee). Solo aparecen con la página en español.
- **Los audios** están en `priv/static/audio/*.mp3` y los textos que dice en `voz/guiones.json`.
- **Cambiar lo que dice:** edita `voz/guiones.json` y vuelve a grabar con
  `python3 voz/generar.py` (las instrucciones están al principio de ese archivo).
  Graba varias tomas de cada párrafo y se queda la que mejor se entiende.
- **La voz** es «dora» de [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M), un modelo libre
  (licencia Apache 2.0), elegida tras comparar las voces libres en español (`voz/comparar.py`,
  resultados en `docs/voces.md`). Antes fue «daniela» de Piper; se vuelve a ella con
  `VOZ=daniela`. Se puede cambiar por otra sin tocar la página, solo regrabando.
- **Su nombre:** para la voz se escribe «Beiya Flor». Así suena muy cerca del «beija» portugués. El texto en pantalla no cambia.
- **Lo que falta:** que escuche (voz a texto), que hable en los otros quince idiomas y que diga
  cosas nuevas en el momento. Las dos primeras se pueden hacer con sherpa-onnx en el navegador.

### En los demás idiomas: ElevenLabs

- `python3 voz/elevenlabs.py` graba la página en otro idioma con una voz de ElevenLabs y deja
  los clips en `priv/static/audio/<idioma>/`. Donde hay clip, suena; donde no, sigue leyendo el
  navegador. Las instrucciones están al principio de ese archivo.
- La clave se guarda con `python3 herramientas/claves.py` (`ELEVENLABS_API_KEY`).
- Cada párrafo se paga una vez: lo grabado queda en `voz/elevenlabs/<idioma>/`.
- Con el plan gratuito: 10 000 créditos al mes, uso no comercial, hay que nombrar a ElevenLabs
  (la página lo pone al pie cuando hay clips de ese idioma) y por la API no valen las voces de
  la Voice Library, solo las propias y las «default».

## Los colibrís de los demás

Cada persona que tiene la portada abierta es un colibrí con su color, y los demás lo ven volar
por donde tiene el ratón. No se sabe quién es nadie y no se guarda nada: solo viaja la posición,
dicha como «tal sitio dentro de tal parte de la página», para que cuadre en cualquier pantalla e
idioma. Quien está más arriba o más abajo se asoma por el borde.

- Servidor: `lib/beijaflor_web/presencia.ex` (Phoenix.Presence) y los avisos en `InicioLive`.
- Navegador: `priv/static/js/colibries.js`, que también lleva el vuelo: llega de un tirón, se
  cierne, da saltitos, se retira hacia atrás, se escapa y vuelve.
- Quien pide menos movimiento no ve colibrís ni manda el suyo.

## Idiomas

- `?lang=de` (o `es`, `en`, `fr`, `it`, `pt`, `ru`, `uk`, `ca`, `ja`, `ko`, `zh`, `ar`, `hi`, `ur`, `dv`, `am`, `ti`, `gsw`, `wae`) elige idioma y se recuerda.
- Sin elegir, se usa el del navegador si es uno de los veinte; si no, español.

## Pendiente (otro día)

- Acelerómetro y más sensores; seguimiento de atención.
- Diario.
- Aspecto Moebius más juguetón; colibrí en 3D u origami.
- Que Beija Flor escuche y converse (ya habla: ver «La voz»).
- Voces de otras edades (anciana, joven): probar cambiando tono y timbre a la voz actual, o con otra voz.
- Dar voz a los niños: sus propias palabras, con permiso suyo y de su familia. Si hay que proteger
  su identidad, las dice una voz sintética y se avisa de que lo es. Nunca mensajes escritos por
  adultos con voz de niño.
- Antes de montar nada sobre representación de los niños: buscar quién trabaja ya en eso y hablar con ellos.
- Contexto en tres cajones: público (este repo), de trabajo (repo privado) e íntimo o de otras
  personas (cifrado, fuera de GitHub). La Beija Flor de la web solo lee el primero.
- Fichas de personas: un dato por línea, con fecha y quién lo dijo. Solo se añade, nunca se
  reescribe, y cada cambio se enseña antes de guardarlo. Habilidades y discapacidades, en listas aparte.
- Conectar el cerebro (API de Claude desde el servidor, clave como secreto de fly) cuando estén
  escritos el contexto público y las reglas de qué puede decir sola y cuándo pasa a una persona.
- Grafo: CozoDB (Leapsight, los de Partisan, tienen binding para Erlang). Después, cargando las fichas.
