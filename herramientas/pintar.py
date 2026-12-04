#!/usr/bin/env python3
"""Pinta las imágenes de los temas con el modelo de imagen de Google.

    python3 herramientas/pintar.py van-gogh portada          una prueba
    python3 herramientas/pintar.py van-gogh portada 3        tres pruebas
    python3 herramientas/pintar.py elegir van-gogh portada 2 la prueba 2 pasa al sitio

Lo que se pide para cada imagen está en `herramientas/temas.json`. Si el tema tiene
`referencias` (imágenes de `themes/…`), se le enseñan al modelo como guía de estilo: trazo y
color, no para copiar lo que sale en ellas. Las pruebas quedan en
`themes/<tema>/pruebas/` (no se suben). La elegida se guarda, más pequeña, en
`priv/static/images/temas/<tema>/<imagen>.jpg`, que es de donde la coge el sitio.
Cada prueba cuesta dinero (céntimos); la clave se mete con `herramientas/claves.py`.
"""

import base64
import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import claves  # noqa: E402

RAIZ = claves.RAIZ
MODELO = os.environ.get("BF_MODELO", "gemini-3-pro-image")
ANCHO_EN_EL_SITIO = 1600


def encargo(tema, imagen):
    todo = json.load(open(os.path.join(RAIZ, "herramientas", "temas.json"), encoding="utf-8"))
    t = todo[tema]
    texto = f'{t["imagenes"][imagen]}\n\n{t["estilo"]}\n\n{todo["siempre"]}'
    referencias = [os.path.join(RAIZ, "themes", r) for r in t.get("referencias", [])]
    if referencias:
        texto += "\n\n" + todo["con_referencias"]
    return texto, t.get("formato", "1:1"), referencias


def parte_de_imagen(ruta):
    """La referencia, encogida a 1024 px y en JPEG, lista para mandar."""
    with tempfile.TemporaryDirectory() as d:
        pequena = os.path.join(d, "r.jpg")
        subprocess.run(
            ["sips", "-s", "format", "jpeg", "-Z", "1024", ruta, "--out", pequena],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        datos = base64.b64encode(open(pequena, "rb").read()).decode()
    return {"inlineData": {"mimeType": "image/jpeg", "data": datos}}


def carpeta_de_pruebas(tema):
    c = os.path.join(RAIZ, "themes", tema, "pruebas")
    os.makedirs(c, exist_ok=True)
    return c


def pintar(tema, imagen, cuantas):
    clave = claves.leer().get("GEMINI_API_KEY")
    if not clave:
        sys.exit("Falta la clave de Google: python3 herramientas/claves.py")
    texto, formato, referencias = encargo(tema, imagen)
    partes_de_referencia = [parte_de_imagen(r) for r in referencias]
    carpeta = carpeta_de_pruebas(tema)
    hechas = []
    for _ in range(cuantas):
        cuerpo = {
            "contents": [{"parts": partes_de_referencia + [{"text": texto}]}],
            "generationConfig": {
                "responseModalities": ["IMAGE"],
                "imageConfig": {"aspectRatio": formato, "imageSize": "2K"},
            },
        }
        peticion = urllib.request.Request(
            f"https://generativelanguage.googleapis.com/v1beta/models/{MODELO}:generateContent",
            data=json.dumps(cuerpo).encode(),
            headers={"x-goog-api-key": clave, "Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(peticion, timeout=300) as r:
                respuesta = json.load(r)
        except urllib.error.HTTPError as e:
            sys.exit(f"Google respondió {e.code}: {e.read().decode()[:600]}")
        partes = respuesta.get("candidates", [{}])[0].get("content", {}).get("parts", [])
        datos = next((p["inlineData"] for p in partes if "inlineData" in p), None)
        if not datos:
            sys.exit("No vino imagen: " + json.dumps(respuesta)[:600])
        n = 1
        while any(f.startswith(f"{imagen}-{n}.") for f in os.listdir(carpeta)):
            n += 1
        ext = "png" if "png" in datos.get("mimeType", "") else "jpg"
        ruta = os.path.join(carpeta, f"{imagen}-{n}.{ext}")
        with open(ruta, "wb") as f:
            f.write(base64.b64decode(datos["data"]))
        hechas.append(ruta)
        print(ruta)
    return hechas


def elegir(tema, imagen, n):
    carpeta = carpeta_de_pruebas(tema)
    origen = next((os.path.join(carpeta, f) for f in os.listdir(carpeta) if f.startswith(f"{imagen}-{n}.")), None)
    if not origen:
        sys.exit(f"No hay prueba {n} de {imagen} en {carpeta}")
    destino = os.path.join(RAIZ, "priv", "static", "images", "temas", tema)
    os.makedirs(destino, exist_ok=True)
    salida = os.path.join(destino, f"{imagen}.jpg")
    subprocess.run(
        ["sips", "-s", "format", "jpeg", "-s", "formatOptions", "82", "-Z", str(ANCHO_EN_EL_SITIO), origen, "--out", salida],
        check=True,
        stdout=subprocess.DEVNULL,
    )
    print(f"{salida} ({os.path.getsize(salida) // 1024} KB)")


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) == 4 and a[0] == "elegir":
        elegir(a[1], a[2], int(a[3]))
    elif len(a) in (2, 3):
        pintar(a[0], a[1], int(a[2]) if len(a) == 3 else 1)
    else:
        sys.exit(__doc__)
