#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "mflux",
# ]
# ///
"""Pinta las imágenes de los temas en este Mac, gratis, con un modelo abierto (Z-Image Turbo).

    uv run herramientas/pintar_local.py moebius perro            una prueba
    uv run herramientas/pintar_local.py moebius perro 4          cuatro pruebas
    uv run herramientas/pintar_local.py moebius perro 4 --svg    y además cada una en vector

Hermano de `pintar.py`, que usa el modelo de pago de Google: lee los mismos encargos de
`herramientas/temas.json` y deja las pruebas en la misma carpeta, `themes/<tema>/pruebas/`,
así que la elegida se pasa al sitio igual:

    python3 herramientas/pintar.py elegir moebius perro 2

No hace falta clave ni tarjeta. La primera vez descarga el modelo (varios gigas). Este modelo
solo lee texto: las `referencias` del tema no se le pueden enseñar. Para el vector hace falta
`vtracer` (`cargo install vtracer`); si no está, se avisa y se sigue.
Variables: BF_ANCHO y BF_ALTO (1024), BF_PASOS (9), BF_CUANT (8; ponlo vacío para sin comprimir).
"""

import json
import os
import random
import shutil
import subprocess
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def encargo(tema, imagen):
    todo = json.load(open(os.path.join(RAIZ, "herramientas", "temas.json"), encoding="utf-8"))
    t = todo[tema]
    # Las imágenes de `crudas` no llevan la coletilla de «tierno, seguro y esperanzador».
    final = todo["siempre_crudo"] if imagen in todo.get("crudas", []) else todo["siempre"]
    return f'{t["imagenes"][imagen]}\n\n{t["estilo"]}\n\n{final}'


def pintar(tema, imagen, cuantas, con_svg):
    from mflux.models.z_image import ZImageTurbo

    texto = encargo(tema, imagen)
    carpeta = os.path.join(RAIZ, "themes", tema, "pruebas")
    os.makedirs(carpeta, exist_ok=True)
    cuant = os.environ.get("BF_CUANT", "8")
    modelo = ZImageTurbo(quantize=int(cuant)) if cuant else ZImageTurbo()
    for _ in range(cuantas):
        semilla = random.randrange(2**31)
        dibujo = modelo.generate_image(
            prompt=texto,
            seed=semilla,
            num_inference_steps=int(os.environ.get("BF_PASOS", "9")),
            width=int(os.environ.get("BF_ANCHO", "1024")),
            height=int(os.environ.get("BF_ALTO", "1024")),
        )
        n = 1
        while any(f.startswith(f"{imagen}-{n}.") for f in os.listdir(carpeta)):
            n += 1
        ruta = os.path.join(carpeta, f"{imagen}-{n}.png")
        dibujo.save(ruta)
        print(f"{ruta}  (semilla {semilla})")
        if con_svg:
            if shutil.which("vtracer"):
                vector = ruta[:-4] + ".svg"
                subprocess.run(["vtracer", "--input", ruta, "--output", vector], check=True)
                print(vector)
            else:
                print("Sin vector: falta vtracer (cargo install vtracer)")


if __name__ == "__main__":
    a = [x for x in sys.argv[1:] if x != "--svg"]
    if len(a) in (2, 3):
        pintar(a[0], a[1], int(a[2]) if len(a) == 3 else 1, "--svg" in sys.argv)
    else:
        sys.exit(__doc__)
