#!/usr/bin/env python3
"""
La voz de Beija Flor en japonés, grabada aquí mismo con Kokoro (modelo libre, Apache 2.0).

Lee el texto de la página en ese idioma (priv/i18n/textos.json, por el mismo camino que
voz/elevenlabs.py: los clips y su orden salen de voz/guiones.json) y deja un mp3 por trozo de
página en priv/static/audio/<idioma>/<clip>.mp3. La página pone sola la grabación donde la hay.

Para el japonés Kokoro necesita saber cómo se lee cada palabra: eso lo hace «misaki» con el
diccionario UniDic. Por eso va en un entorno aparte (voz/modelos/venv-ko), no en el de generar.py.

Preparar (una vez):
    cd voz/modelos
    uv venv --python 3.12 venv-ko
    uv pip install --python venv-ko/bin/python kokoro-onnx "misaki[ja]" soundfile scipy numpy 'sherpa-onnx<2'
    venv-ko/bin/python -m unidic download                       # 1 GB
    mkdir kokoro-onnx && cd kokoro-onnx
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin

Usar, desde la raíz del proyecto:
    voz/modelos/venv-ko/bin/python voz/grabar_kokoro.py ja               # todos los clips
    voz/modelos/venv-ko/bin/python voz/grabar_kokoro.py ja cuidamos como # solo esos
    VOZ=jf_tebukuro voz/modelos/venv-ko/bin/python voz/grabar_kokoro.py ja   # con otra voz

Whisper escucha cada frase, pero en japonés es un oído flojo (se come palabras poco corrientes):
la nota solo sirve para elegir entre tomas y para avisar de lo que sale muy mal. Que suene bien
lo tiene que decir alguien que hable japonés.
"""
import difflib, os, re, subprocess, sys, unicodedata
import numpy as np, soundfile as sf, sherpa_onnx
from scipy.signal import resample_poly

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
import elevenlabs as guiones  # solo por guion(): no llama a ElevenLabs

MODELOS = os.environ.get("VOZ_MODELOS", os.path.join(AQUI, "modelos"))
OIDO = os.path.join(MODELOS, "sherpa-onnx-whisper-small")
SALIDA = os.path.join(AQUI, "..", "priv", "static", "audio")

# Por idioma: la voz, el paso, y cómo se escribe para que se lea bien (el texto en pantalla no
# cambia). Los nombres en letras latinas se los salta; los números con contador los lee mal.
IDIOMAS = {
    "ja": {
        "voz": "jf_alpha",
        "velocidad": 0.95,
        "diccion": [
            ("Soft White Underbelly", "ソフト・ホワイト・アンダーベリー"), ("WhatsApp", "ワッツアップ"),
            ("Telegram", "テレグラム"), ("Instagram", "インスタグラム"), ("Excel", "エクセル"),
            ("Wörgl", "ヴェルグル"), ("Beija Flor", "ベイジャ・フロール"), ("AI", "エーアイ"),
            ("1932年", "1932ねん"), ("11月1日", "11月ついたち"), ("5分前", "ごふんまえ"), ("6か月", "ろっかげつ"),
        ],
    },
}

_k = _g2p = _asr = None


def fonemas(texto, lang):
    global _g2p
    if _g2p is None:
        from misaki import ja
        _g2p = ja.JAG2P()
    return _g2p(texto)[0]


def decir(texto, lang, velocidad):
    global _k
    if _k is None:
        from kokoro_onnx import Kokoro
        d = os.path.join(MODELOS, "kokoro-onnx")
        _k = Kokoro(f"{d}/kokoro-v1.0.onnx", f"{d}/voices-v1.0.bin")
    voz = os.environ.get("VOZ", IDIOMAS[lang]["voz"])
    x, sr = _k.create(fonemas(texto, lang), voice=voz, speed=velocidad, is_phonemes=True)
    return np.asarray(x, dtype=np.float32), sr


def oir(x, sr, lang):
    global _asr
    if _asr is None:
        _asr = sherpa_onnx.OfflineRecognizer.from_whisper(
            encoder=f"{OIDO}/small-encoder.int8.onnx", decoder=f"{OIDO}/small-decoder.int8.onnx",
            tokens=f"{OIDO}/small-tokens.txt", language=lang, task="transcribe", num_threads=2)
    x = np.concatenate([np.zeros(int(sr * 0.3), np.float32), x, np.zeros(int(sr * 0.7), np.float32)])
    s = _asr.create_stream()
    s.accept_waveform(16000, resample_poly(x, 16000, sr).astype(np.float32))
    _asr.decode_stream(s)
    return s.result.text.strip()


def _letras(t):
    return "".join(c for c in unicodedata.normalize("NFKC", t) if unicodedata.category(c)[0] in "LN")


def parecido(dicho, oido):
    return difflib.SequenceMatcher(None, _letras(dicho), _letras(oido)).ratio()


def frases(parrafo):
    trozos = [f for f in re.split(r"(?<=[。？！?!])\s*", parrafo.strip()) if f]
    return [f if f[-1] in "。？！?!:：" else f + "。" for f in trozos]


_tomas = {}


def unidades(partes, cortas=8):
    """Lo que se dice de una vez, con la pausa que lleva detrás. Una frase muy corta sola (un
    título de una palabra) le sale cortada a la voz: se dice junto con la frase siguiente; si
    cierra un párrafo, con la anterior. Las palabras no cambian."""
    todas = []
    for _clave, texto in partes:
        fs = frases(texto)
        todas += [(f, i == len(fs) - 1) for i, f in enumerate(fs)]
    juntas, pendiente = [], ""
    for f, fin in todas:
        if len(_letras(f)) < cortas and fin and juntas and not juntas[-1][1] and not pendiente:
            # Una coletilla al final de un párrafo («Jajaja.») va con la frase de antes, no con
            # el párrafo siguiente.
            juntas[-1][0] += f
            juntas[-1][1] = True
            continue
        f = pendiente + f
        if len(_letras(f)) < cortas:
            pendiente = f
            continue
        pendiente = ""
        juntas.append([f, fin])
    if pendiente:
        if juntas:
            juntas[-1][0] += pendiente
        else:
            juntas.append([pendiente, True])
    return juntas


def grabar(lang, clip, partes, pausa=0.7, entre_frases=0.35):
    a = IDIOMAS[lang]
    sr, trozos, peor = 24000, [], 1.0
    for frase, fin in unidades(partes):
        dicho = frase
        for de, por in a["diccion"]:
            dicho = dicho.replace(de, por)
        mejor = _tomas.get(dicho)
        for n in range(0 if mejor else 3):
            x, sr = decir(dicho, lang, a["velocidad"] + (0, -0.04, 0.04)[n])
            o = oir(x, sr, lang)
            p = parecido(dicho, o)
            if mejor is None or p > mejor[0]:
                mejor = (p, x, o)
            if p >= 0.9:
                break
        _tomas[dicho] = mejor
        if mejor[0] < 0.6:
            print(f"   [{mejor[0]:.2f}] {frase}\n        oído: {mejor[2]}", flush=True)
        peor = min(peor, mejor[0])
        trozos += [mejor[1], np.zeros(int(sr * (pausa if fin else entre_frases)), np.float32)]
    x = np.concatenate([np.zeros(int(sr * 0.25), np.float32)] + trozos)
    carpeta = os.path.join(SALIDA, lang)
    os.makedirs(carpeta, exist_ok=True)
    wav, mp3 = os.path.join(carpeta, clip + ".wav"), os.path.join(carpeta, clip + ".mp3")
    sf.write(wav, x, sr, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-af", "loudnorm=I=-17:TP=-1.5:LRA=11",
                    "-ar", str(sr), "-ac", "1", "-codec:a", "libmp3lame", "-b:a", "64k", mp3], check=True)
    os.remove(wav)
    print(f"== {lang}/{clip}: {len(x) / sr:.1f} s; la frase peor entendida: {peor:.2f}", flush=True)


if __name__ == "__main__":
    if len(sys.argv) < 2 or sys.argv[1] not in IDIOMAS:
        sys.exit(__doc__)
    lang, solo = sys.argv[1], sys.argv[2:]
    for clip, partes in guiones.guion(lang).items():
        if not solo or clip in solo:
            grabar(lang, clip, partes)
