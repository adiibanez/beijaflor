#!/usr/bin/env python3
"""
La voz de Beija Flor en los demás idiomas, grabada con ElevenLabs.

Lee el texto de la página en ese idioma (priv/i18n/textos.json), lo graba con la voz elegida y
deja un mp3 por trozo de página en priv/static/audio/<idioma>/<clip>.mp3. La página pone sola
la grabación donde la hay; donde todavía no, sigue leyendo el navegador.

Cada párrafo se paga una sola vez: lo grabado se guarda en voz/elevenlabs/<idioma>/ y se
reutiliza (los textos de «Quién está detrás» se repiten en varios clips). Si cambia el texto,
la voz o el modelo, solo se vuelve a grabar ese párrafo.

Antes (una vez):
    python3 herramientas/claves.py                 guarda ELEVENLABS_API_KEY en .claves.env
    (hace falta ffmpeg para juntar los párrafos)

Usar, desde la raíz del proyecto:
    python3 voz/elevenlabs.py cuenta               cuántos créditos quedan este mes
    python3 voz/elevenlabs.py voces                las voces que esta clave puede usar
    python3 voz/elevenlabs.py voz de <voice_id>    elegir la voz para alemán
    python3 voz/elevenlabs.py plan de              qué se grabaría y cuánto cuesta (no gasta)
    python3 voz/elevenlabs.py prueba de            graba solo «cuidamos», para oír la voz
    python3 voz/elevenlabs.py grabar de            graba lo que quepa en los créditos del mes
    python3 voz/elevenlabs.py grabar de como hablemos     solo esos clips
    python3 voz/elevenlabs.py grabar es            también el español: sustituye los clips de Piper

Con el plan gratuito de ElevenLabs: 10 000 créditos al mes, uso no comercial, hay que decir
que la voz es de ElevenLabs (la página lo pone sola al pie) y por la API solo valen las voces
propias y las «default», no las de la Voice Library. El modelo se cambia en voz/elevenlabs.json:
«eleven_multilingual_v2» gasta un crédito por carácter; «eleven_flash_v2_5» y
«eleven_turbo_v2_5», medio.
"""
import hashlib, json, os, shutil, subprocess, sys, tempfile, urllib.error, urllib.request

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
API = os.environ.get("ELEVENLABS_URL", "https://api.elevenlabs.io")
AJUSTES = os.path.join(AQUI, "elevenlabs.json")
GRABADO = os.path.join(AQUI, "elevenlabs")
SALIDA = os.path.join(RAIZ, "priv", "static", "audio")
MEDIO_CREDITO = ("eleven_flash_v2_5", "eleven_turbo_v2_5", "eleven_flash_v2", "eleven_turbo_v2")
CON_IDIOMA = ("eleven_flash_v2_5", "eleven_turbo_v2_5")
POR_DEFECTO = {
    "modelo": "eleven_multilingual_v2",
    "voces": {},
    "voz": {"stability": 0.5, "similarity_boost": 0.75, "style": 0.0, "use_speaker_boost": True},
    "pausa": 0.7,
    # Cómo se escribe para que suene bien; el texto en pantalla no cambia. Por idioma.
    "diccion": {},
}


def ajustes():
    a = dict(POR_DEFECTO)
    if os.path.exists(AJUSTES):
        a.update(json.load(open(AJUSTES, encoding="utf-8")))
    return a


def guardar_ajustes(a):
    with open(AJUSTES, "w", encoding="utf-8") as f:
        f.write(json.dumps(a, ensure_ascii=False, indent=1) + "\n")


def clave():
    valor = os.environ.get("ELEVENLABS_API_KEY")
    fichero = os.path.join(RAIZ, ".claves.env")
    if not valor and os.path.exists(fichero):
        for linea in open(fichero, encoding="utf-8"):
            if linea.strip().startswith("ELEVENLABS_API_KEY="):
                valor = linea.strip().split("=", 1)[1].strip()
    if not valor:
        sys.exit("Falta la clave de ElevenLabs. Guárdala con: python3 herramientas/claves.py")
    return valor


def pedir(ruta, cuerpo=None):
    """Una llamada a ElevenLabs. Devuelve los bytes; si falla, dice lo que ha respondido."""
    cabeceras = {"xi-api-key": clave(), "Accept": "*/*"}
    datos = None
    if cuerpo is not None:
        datos = json.dumps(cuerpo).encode("utf-8")
        cabeceras["Content-Type"] = "application/json"
    try:
        with urllib.request.urlopen(urllib.request.Request(API + ruta, data=datos, headers=cabeceras), timeout=180) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        texto = e.read().decode("utf-8", "replace")
        try:
            detalle = json.loads(texto).get("detail", texto)
            if isinstance(detalle, dict):
                detalle = f"{detalle.get('status', '')}: {detalle.get('message', '')}"
        except ValueError:
            detalle = texto[:300]
        raise SystemExit(f"ElevenLabs respondió {e.code}. {detalle}")
    except urllib.error.URLError as e:
        raise SystemExit(f"No se pudo llegar a ElevenLabs ({e.reason}).")


def cuenta():
    c = json.loads(pedir("/v1/user/subscription"))
    return c.get("tier", "?"), c.get("character_limit", 0) - c.get("character_count", 0), c.get("character_limit", 0)


# ---------- qué se graba ----------

def guion(lang):
    """Los clips de la página en ese idioma: {clip: [(clave, texto), …]}, en el orden de la página.

    Los clips y su orden salen de voz/guiones.json (el guion en español, que `mix test` comprueba
    palabra por palabra contra la página): cada párrafo español se busca en los textos y se toma
    el mismo texto en el otro idioma. «saludo» no tiene texto en pantalla y no se graba; los
    números sueltos de los pasos, tampoco."""
    textos = json.load(open(os.path.join(RAIZ, "priv", "i18n", "textos.json"), encoding="utf-8"))
    if lang not in textos:
        sys.exit(f"Idiomas que se pueden grabar: {', '.join(sorted(textos))}")
    es, otro = textos["es"], textos[lang]
    de_texto = {}
    for k, v in es.items():
        de_texto.setdefault(v, k)
    clips = {}
    for clip, parrafos in json.load(open(os.path.join(AQUI, "guiones.json"), encoding="utf-8")).items():
        if clip == "saludo":
            continue
        partes = []
        for p in parrafos:
            if p.strip().isdigit():
                continue
            k = de_texto.get(p)
            if k is None or not otro.get(k):
                sys.exit(f"«{clip}»: no encuentro en {lang} el texto de «{p[:50]}…»")
            partes.append((k, otro[k]))
        clips[clip] = partes
    return clips


def para_decir(texto, lang, a):
    for de, a_ in a.get("diccion", {}).get(lang, {}).items():
        texto = texto.replace(de, a_)
    # A un título sin punto final se le pone al decirlo, para que la voz baje el tono.
    return texto if texto.rstrip()[-1:] in ".?!:…。？！؟।" else texto.rstrip() + "."


def huella(texto, voz, a):
    return hashlib.sha1(json.dumps([texto, voz, a["modelo"], a["voz"]], ensure_ascii=False, sort_keys=True).encode()).hexdigest()[:16]


def fichero(lang, texto, voz, a):
    return os.path.join(GRABADO, lang, huella(texto, voz, a) + ".mp3")


def coste(texto, a):
    return len(texto) * (0.5 if a["modelo"] in MEDIO_CREDITO else 1)


def repaso(lang, a, solo=None):
    """Por clip, lo que falta por grabar y lo que cuesta. Un párrafo que sale en varios clips
    se cuenta en el primero que lo trae."""
    voz = a["voces"].get(lang)
    if not voz:
        sys.exit(f"Aún no hay voz elegida para «{lang}». Mira las que hay con\n"
                 f"    python3 voz/elevenlabs.py voces\ny elige una con\n    python3 voz/elevenlabs.py voz {lang} <voice_id>")
    vistos, lista = set(), []
    for clip, partes in guion(lang).items():
        if solo and clip not in solo:
            continue
        faltan = []
        for _k, texto in partes:
            dicho = para_decir(texto, lang, a)
            f = fichero(lang, dicho, voz, a)
            if f not in vistos and not os.path.exists(f):
                faltan.append((dicho, f))
            vistos.add(f)
        lista.append((clip, partes, faltan, sum(coste(d, a) for d, _ in faltan)))
    return voz, lista


# ---------- grabar ----------

def grabar_parrafo(dicho, destino, lang, voz, a):
    cuerpo = {"text": dicho, "model_id": a["modelo"], "voice_settings": a["voz"]}
    if a["modelo"] in CON_IDIOMA:
        cuerpo["language_code"] = lang
    audio = pedir(f"/v1/text-to-speech/{voz}?output_format=mp3_44100_128", cuerpo)
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    with open(destino + ".parte", "wb") as f:
        f.write(audio)
    os.replace(destino + ".parte", destino)


def montar(lang, clip, partes, voz, a):
    """Junta los párrafos de un clip, con su pausa, y lo deja como los clips en español."""
    trozos = [fichero(lang, para_decir(t, lang, a), voz, a) for _k, t in partes]
    # El español es el idioma de casa: sus clips van sueltos en audio/ y sustituyen a los de Piper
    # (voz/generar.py los vuelve a hacer si hiciera falta). Los demás, en su carpeta.
    destino = os.path.join(SALIDA, clip + ".mp3") if lang == "es" else os.path.join(SALIDA, lang, clip + ".mp3")
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    orden = ["ffmpeg", "-y", "-loglevel", "error"]
    for t in trozos:
        orden += ["-i", t]
    pausa = a.get("pausa", 0.7)
    filtros = [f"[{i}:a]aresample=44100,aformat=channel_layouts=mono,apad=pad_dur={pausa}[a{i}]" for i in range(len(trozos))]
    filtros.append("".join(f"[a{i}]" for i in range(len(trozos))) + f"concat=n={len(trozos)}:v=0:a=1,loudnorm=I=-17:TP=-1.5:LRA=11[s]")
    with tempfile.TemporaryDirectory() as tmp:
        medio = os.path.join(tmp, "clip.mp3")
        subprocess.run(orden + ["-filter_complex", ";".join(filtros), "-map", "[s]", "-ar", "44100", "-ac", "1",
                                "-codec:a", "libmp3lame", "-b:a", "96k", medio], check=True)
        shutil.move(medio, destino)
    if lang != "es":
        # La señal por la que la página sabe que estos clips son de ElevenLabs y lo dice al pie.
        open(os.path.join(os.path.dirname(destino), "elevenlabs.txt"), "w").write("Voz: ElevenLabs\n")
    return destino


def grabar(lang, solo=None):
    a = ajustes()
    voz, lista = repaso(lang, a, solo)
    try:
        plan, quedan, _tope = cuenta()
    except SystemExit as e:
        # Una clave sin permiso para ver la cuenta sirve igual para grabar.
        print(f"(No se pudo mirar la cuenta: {e}. Se graba hasta que ElevenLabs diga basta.)")
        plan, quedan = "?", float("inf")
    hechos, sin_sitio = [], []
    for clip, partes, faltan, cuesta in lista:
        if cuesta > quedan:
            sin_sitio.append((clip, cuesta))
            continue
        for dicho, destino in faltan:
            print(f"   grabando ({len(dicho)} caracteres): {dicho[:60]}…", flush=True)
            grabar_parrafo(dicho, destino, lang, voz, a)
        quedan -= cuesta
        montar(lang, clip, partes, voz, a)
        hechos.append(clip)
        print(f"== {lang}/{clip}.mp3 ({'nuevo' if faltan else 'ya estaba grabado; vuelto a montar'})", flush=True)
    print(f"\nHechos: {', '.join(hechos) or 'ninguno'}.")
    if sin_sitio:
        total = sum(c for _, c in sin_sitio)
        print(f"No caben este mes ({int(total)} créditos): {', '.join(c for c, _ in sin_sitio)}.")
        print("Vuelve a lanzar lo mismo cuando se renueven los créditos: lo ya grabado no se paga otra vez.")
    if quedan != float("inf"):
        print(f"Quedan unos {int(quedan)} créditos (plan «{plan}»).")
    if hechos:
        print("En la página, esos trozos ya suenan con esta voz al abrirla en ese idioma (falta desplegar).")


def plan(lang):
    a = ajustes()
    voz, lista = repaso(lang, a)
    print(f"Idioma «{lang}», voz {voz}, modelo {a['modelo']}\n")
    total = 0
    for clip, partes, faltan, cuesta in lista:
        letras = sum(len(d) for d, _ in faltan)
        estado = "ya grabado" if not faltan else f"{len(faltan)} párrafos, {letras} caracteres, {int(cuesta)} créditos"
        print(f"  {clip:<18} {estado}")
        total += cuesta
    print(f"\nPor grabar: {int(total)} créditos.")
    try:
        nombre, quedan, tope = cuenta()
        print(f"En la cuenta (plan «{nombre}») quedan {quedan} de {tope}.")
        if total > quedan:
            print("No cabe todo este mes: se grabarán los clips que quepan, por el orden de arriba.")
    except SystemExit as e:
        print(f"(No se pudo mirar la cuenta: {e})")


def voces():
    lista = json.loads(pedir("/v1/voices")).get("voices", [])
    print("Voces que esta clave puede usar (con el plan gratuito, las de la Voice Library no valen por la API):\n")
    for v in sorted(lista, key=lambda v: (v.get("category", ""), v.get("name", ""))):
        e = v.get("labels") or {}
        rasgos = ", ".join(x for x in (e.get("gender"), e.get("age"), e.get("accent"), e.get("language"), e.get("descriptive") or e.get("description")) if x)
        print(f"  {v['voice_id']}  {v.get('name', ''):<28} [{v.get('category', '')}] {rasgos}")
    print("\nPara oírlas: elevenlabs.io → Voices. Para elegir una: python3 voz/elevenlabs.py voz de <voice_id>")


if __name__ == "__main__":
    orden, resto = (sys.argv[1] if len(sys.argv) > 1 else ""), sys.argv[2:]
    if orden == "cuenta":
        nombre, quedan, tope = cuenta()
        print(f"Plan «{nombre}»: quedan {quedan} de {tope} créditos este mes.")
    elif orden == "voces":
        voces()
    elif orden == "voz" and len(resto) == 2:
        a = ajustes()
        a["voces"] = {**a["voces"], resto[0]: resto[1]}
        guardar_ajustes(a)
        print(f"Voz para «{resto[0]}»: {resto[1]} (guardado en voz/elevenlabs.json)")
    elif orden == "plan" and resto:
        plan(resto[0])
    elif orden == "prueba" and resto:
        grabar(resto[0], ["cuidamos"])
    elif orden == "grabar" and resto:
        grabar(resto[0], resto[1:] or None)
    else:
        print(__doc__)
