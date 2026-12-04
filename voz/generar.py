#!/usr/bin/env python3
"""
Genera la voz de Beija Flor: lee voz/guiones.json y escribe priv/static/audio/<clip>.mp3.

La voz es «dora» de Kokoro (modelo libre, licencia Apache 2.0), elegida tras comparar las voces
libres en español con voz/comparar.py (docs/voces.md): es la que se entiende mejor con diferencia.
Con VOZ=daniela se vuelve a la anterior, «daniela» de Piper (CC BY-SA 4.0, datos OpenSLR 61).
Cada párrafo se graba varias veces y se queda la toma que Whisper entiende mejor: así
se descartan solas las tomas en las que alguna palabra sale borrosa.
Lo que no pase de 0.97 se imprime con lo que Whisper ha oído, para repasarlo.

Preparar (una vez):
    pip install 'sherpa-onnx<2' soundfile numpy scipy      # la 2.x ya no trae espeak dentro
    cd voz/modelos
    curl -LO https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-multi-lang-v1_0.tar.bz2
    curl -LO https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-whisper-small.tar.bz2
    tar xjf kokoro-multi-lang-v1_0.tar.bz2 && tar xjf sherpa-onnx-whisper-small.tar.bz2
    (hace falta ffmpeg para pasar a mp3)

Los guiones son, palabra por palabra, el texto que se ve en la página en español (lo comprueba
`mix test`). Si una palabra no le sale a la voz, no se cambia el guion: se le enseña a decirla
en DICCION. La única excepción es «saludo», que es el saludo hablado de Beija Flor y no tiene
texto en pantalla.

Usar, desde la raíz del proyecto:
    python3 voz/generar.py              # todos los clips
    python3 voz/generar.py saludo como  # solo esos
"""
import difflib, json, os, re, subprocess, sys, unicodedata
import numpy as np, soundfile as sf, sherpa_onnx
from scipy.signal import resample_poly

AQUI = os.path.dirname(os.path.abspath(__file__))
MODELOS = os.environ.get("VOZ_MODELOS", os.path.join(AQUI, "modelos"))
OIDO = os.path.join(MODELOS, "sherpa-onnx-whisper-small")
SALIDA = os.path.join(AQUI, "..", "priv", "static", "audio")

# Cómo se escribe para que suene bien; el texto en pantalla no cambia.
# «Beiya», dicho por una argentina, suena muy cerca del «beija» portugués.
DICCION = [(r"Beija[- ]?[Ff]lor", "Beiya Flor"), (r"beija-flor", "beiya flor"), (r"Phoenix", "Fénix"),
           (r"Soft White Underbelly", "Soft Uait Ánderbeli"), (r"Wörgl", "Vérguel")]

_tts = _asr = None
# La mejor toma de cada párrafo ya grabado en esta ejecución: un párrafo que sale en varios
# clips (los de «Quién está detrás» se van sumando) se graba una sola vez y suena igual en todos.
_tomas = {}


def piper(carpeta, fichero):
    d = os.path.join(MODELOS, carpeta)
    return lambda: sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            vits=sherpa_onnx.OfflineTtsVitsModelConfig(
                model=f"{d}/{fichero}.onnx", tokens=f"{d}/tokens.txt", data_dir=f"{d}/espeak-ng-data"),
            num_threads=2), max_num_sentences=20))


def kokoro():
    d = os.path.join(MODELOS, "kokoro-multi-lang-v1_0")
    return sherpa_onnx.OfflineTts(sherpa_onnx.OfflineTtsConfig(
        model=sherpa_onnx.OfflineTtsModelConfig(
            kokoro=sherpa_onnx.OfflineTtsKokoroModelConfig(
                model=f"{d}/model.onnx", voices=f"{d}/voices.bin", tokens=f"{d}/tokens.txt",
                data_dir=f"{d}/espeak-ng-data", lexicon=f"{d}/lexicon-us-en.txt,{d}/lexicon-zh.txt",
                dict_dir=f"{d}/dict", lang="es"),
            num_threads=2), max_num_sentences=1))


# Las voces libres en español: nombre -> (cómo se carga, hablante, velocidad, carpeta del modelo).
VOCES = {
    "dora": (kokoro, 28, 0.9, "kokoro-multi-lang-v1_0"),
    "daniela": (piper("vits-piper-es_AR-daniela-high", "es_AR-daniela-high"), 0, 0.8, "vits-piper-es_AR-daniela-high"),
    "sharvard-f": (piper("vits-piper-es_ES-sharvard-medium", "es_ES-sharvard-medium"), 1, 0.9, "vits-piper-es_ES-sharvard-medium"),
    "sharvard-m": (piper("vits-piper-es_ES-sharvard-medium", "es_ES-sharvard-medium"), 0, 0.9, "vits-piper-es_ES-sharvard-medium"),
    "claude-mx": (piper("vits-piper-es_MX-claude-high", "es_MX-claude-high"), 0, 0.9, "vits-piper-es_MX-claude-high"),
}
VOZ = os.environ.get("VOZ", "dora")


def tts():
    global _tts
    if _tts is None:
        _tts = VOCES[VOZ][0]()
    return _tts


def asr():
    global _asr
    if _asr is None:
        _asr = sherpa_onnx.OfflineRecognizer.from_whisper(
            encoder=f"{OIDO}/small-encoder.int8.onnx", decoder=f"{OIDO}/small-decoder.int8.onnx",
            tokens=f"{OIDO}/small-tokens.txt", language="es", task="transcribe", num_threads=2)
    return _asr


def para_decir(t):
    for a, b in DICCION:
        t = re.sub(a, b, t)
    return t


def oir(x, sr):
    x = np.concatenate([np.zeros(int(sr * 0.3), np.float32), x, np.zeros(int(sr * 0.7), np.float32)])
    s = asr().create_stream()
    s.accept_waveform(16000, resample_poly(x, 16000, sr).astype(np.float32))
    asr().decode_stream(s)
    return s.result.text.strip()


def _palabras(t):
    t = unicodedata.normalize("NFD", para_decir(t).lower())
    t = "".join(c for c in t if unicodedata.category(c) != "Mn")
    t = re.sub(r"\b(bella|beilla|beiya|beija|beja)\s+flor[ae]?\b", "beijaflor", t)
    cifras = {"1": "uno", "2": "dos", "3": "tres", "4": "cuatro", "5": "cinco", "6": "seis",
              "7": "siete", "8": "ocho", "9": "nueve", "10": "diez"}
    return [cifras.get(w, w) for w in re.sub(r"[^a-z0-9 ]+", " ", t).split()]


def parecido(dicho, oido):
    return difflib.SequenceMatcher(None, _palabras(dicho), _palabras(oido)).ratio()


def frases(parrafo):
    """El párrafo, frase a frase: las tomas cortas salen más claras. Las palabras no cambian.
    A un título sin punto final se le pone al decirlo, para que la voz baje el tono."""
    trozos = [f for f in re.split(r"(?<=[.?!])\s+", parrafo.strip()) if f]
    return [f if f[-1] in ".?!:" else f + "." for f in trozos]


def unidades(parrafos, cortas=4):
    """Lo que se graba de una vez, con la pausa que lleva detrás. Una frase muy corta sola le
    sale mal a la voz: se dice junto con su vecina del mismo párrafo. Y un párrafo que es solo
    un título o un número se dice junto con el principio del siguiente."""
    corta = lambda f: len(f.split()) < cortas
    juntas, pendiente = [], ""
    for par in parrafos:
        fs, grupos = frases(par), []
        for f in fs:
            if grupos and corta(grupos[-1]):
                grupos[-1] += " " + f
            else:
                grupos.append(f)
        if len(grupos) > 1 and corta(grupos[-1]):
            grupos[-2:] = [grupos[-2] + " " + grupos[-1]]
        if len(grupos) == 1 and corta(grupos[0]):
            pendiente = (pendiente + " " + grupos[0]).strip()
            continue
        grupos[0] = (pendiente + " " + grupos[0]).strip()
        pendiente = ""
        juntas += [(g, i == len(grupos) - 1) for i, g in enumerate(grupos)]
    if pendiente:
        juntas.append((pendiente, True))
    return juntas


def seguido(texto, cortas=3):
    """El mismo texto, con las frases muy cortas pegadas a su vecina por una coma en vez de un
    punto. Las palabras no cambian; solo la pausa. A «dora» una frase de una o dos palabras dicha
    sola («Hola.», «1.», «Ver.») le sale mal, y así la dice de corrido con la siguiente."""
    fs = [f for f in re.split(r"(?<=[.?!])\s+", texto.strip()) if f]
    for i, f in enumerate(fs):
        if len(f.split()) >= cortas:
            continue
        if i < len(fs) - 1 and f.endswith("."):
            fs[i] = f[:-1] + ","
        elif i == len(fs) - 1 and i > 0 and fs[i - 1].endswith("."):
            fs[i - 1] = fs[i - 1][:-1] + ","
    return " ".join(fs)


def grabar(nombre, parrafos, velocidad=None, pausa=0.75, entre_frases=0.4, tomas=8, basta=0.97):
    sid, velocidad = VOCES[VOZ][1], velocidad or VOCES[VOZ][2]
    sr, trozos, peor = 22050, [], 1.0
    for frase, fin_de_parrafo in unidades(parrafos):
        mejor = _tomas.get(frase)
        maneras = list(dict.fromkeys([frase, seguido(frase)]))
        for n in range(0 if mejor else tomas):
            # Cada toma, a un paso un pelo distinto: así no se repite el mismo tropiezo. Y si hay
            # frases muy cortas, se prueba también a decirlas de corrido con su vecina.
            texto = maneras[n % len(maneras)]
            a = tts().generate(para_decir(texto), sid=sid, speed=velocidad + (0, -0.03, 0.03, -0.06)[n // len(maneras) % 4])
            x, sr = np.asarray(a.samples, dtype=np.float32), a.sample_rate
            o = oir(x, sr)
            p = parecido(frase, o)
            if mejor is None or p > mejor[0]:
                mejor = (p, x, o, n + 1)
            if p >= basta:
                break
        _tomas[frase] = mejor
        if mejor[0] < basta:
            print(f"   [{mejor[0]:.2f}, toma {mejor[3]}] {frase}\n        oído: {mejor[2]}", flush=True)
        peor = min(peor, mejor[0])
        trozos += [mejor[1], np.zeros(int(sr * (pausa if fin_de_parrafo else entre_frases)), np.float32)]
    x = np.concatenate([np.zeros(int(sr * 0.25), np.float32)] + trozos)
    os.makedirs(SALIDA, exist_ok=True)
    wav = os.path.join(SALIDA, f"{nombre}.wav")
    mp3 = os.path.join(SALIDA, f"{nombre}.mp3")
    sf.write(wav, x, sr, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-af", "loudnorm=I=-17:TP=-1.5:LRA=11",
                    "-ar", str(sr), "-ac", "1", "-codec:a", "libmp3lame", "-b:a", "64k", mp3], check=True)
    os.remove(wav)
    print(f"== {nombre}: {len(x) / sr:.1f} s; el párrafo peor entendido: {peor:.2f}")


if __name__ == "__main__":
    guiones = json.load(open(os.path.join(AQUI, "guiones.json"), encoding="utf-8"))
    for nombre in sys.argv[1:] or guiones:
        grabar(nombre, guiones[nombre])
