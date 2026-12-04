#!/usr/bin/env python3
"""
Compara voces libres en español sobre las frases que peor le salen a la voz de ahora.

Graba cada frase con cada voz, mide con Whisper cuánto se entiende (lo mismo que hace
voz/generar.py) y deja las muestras en voz/muestras/<voz>.mp3 para oírlas: el número solo dice
si se entienden las palabras; si la voz suena bien lo decide quien escucha.

Usar, desde la raíz del proyecto:
    voz/modelos/venv/bin/python voz/comparar.py            # todas las voces que estén bajadas
    voz/modelos/venv/bin/python voz/comparar.py dora       # solo esas
"""
import os, subprocess, sys
import numpy as np, soundfile as sf, sherpa_onnx
import generar as g

M = g.MODELOS
MUESTRAS = os.path.join(g.AQUI, "muestras")
FRASES = [
    "Ni ideología ni dogma. Cuatro cosas que cuidar.",
    "El dinero no me importa. No ahorro ni tengo ningún plan con él.",
    "Quien lo acumulaba pagaba un precio.",
    "Y me anestesio con vídeos, horas y horas: Soft White Underbelly, guerras, tragedias humanas.",
    "Me da miedo salir de casa y encontrarme con uno de ellos. Sé que es irracional.",
    "No es mi primer rodeo.",
    "Y lo que yo no consiga, que lo haga otra persona.",
    "Habla con Beija Flor.",
    "Beija Flor es una asistente que acompaña a Adrián y a quien lo necesite. Detrás hay mucha tecnología. Delante, alguien que escucha.",
    "Empezamos por quien peor lo está pasando, porque quiere que alguien le escuche y entienda su problema.",
]


VOCES = g.VOCES

if __name__ == "__main__":
    os.makedirs(MUESTRAS, exist_ok=True)
    for nombre in sys.argv[1:] or VOCES:
        cargar, sid, vel, carpeta = VOCES[nombre]
        if not os.path.isdir(os.path.join(M, carpeta)):
            print(f"-- {nombre}: no está bajada ({carpeta})", flush=True)
            continue
        tts = cargar()
        notas, trozos, sr = [], [], 22050
        for f in FRASES:
            a = tts.generate(g.para_decir(f), sid=sid, speed=vel)
            x, sr = np.asarray(a.samples, dtype=np.float32), a.sample_rate
            oido = g.oir(x, sr)
            p = g.parecido(f, oido)
            notas.append(p)
            if p < 0.97:
                print(f"   [{nombre} {p:.2f}] {f}\n        oído: {oido}", flush=True)
            trozos += [x, np.zeros(int(sr * 0.6), np.float32)]
        wav = os.path.join(MUESTRAS, nombre + ".wav")
        sf.write(wav, np.concatenate(trozos), sr, subtype="PCM_16")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-af", "loudnorm=I=-17:TP=-1.5:LRA=11",
                        "-ac", "1", "-codec:a", "libmp3lame", "-b:a", "96k", wav[:-4] + ".mp3"], check=True)
        os.remove(wav)
        print(f"== {nombre}: media {np.mean(notas):.2f}, peor {min(notas):.2f}, "
              f"claras {sum(n >= 0.97 for n in notas)}/{len(notas)} (una sola toma por frase)", flush=True)
