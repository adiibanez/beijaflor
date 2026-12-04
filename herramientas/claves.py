#!/usr/bin/env python3
"""Guarda las claves de los servicios de IA en este Mac y comprueba que valen.

    python3 herramientas/claves.py          pide las claves (lo escrito no se ve) y las comprueba
    python3 herramientas/claves.py ver      dice cuáles hay, sin enseñarlas

Las claves se guardan en `.claves.env`, en la raíz del proyecto, legible solo por ti.
Ese fichero no entra en git ni en la imagen que se sube a fly.io: las imágenes y la música
se generan aquí, una vez, y al sitio solo van los resultados.
"""

import getpass
import json
import os
import sys
import urllib.error
import urllib.request

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FICHERO = os.path.join(RAIZ, ".claves.env")

# nombre de la variable, para qué sirve, dónde se consigue
CLAVES = [
    ("GEMINI_API_KEY", "Google Gemini (imágenes con Imagen, música con Lyria)", "https://aistudio.google.com/apikey"),
    ("SVGAI_API_KEY", "SVG AI (dibujos vectoriales; opcional)", "https://www.svgai.org → API & MCP"),
    ("ELEVENLABS_API_KEY", "ElevenLabs (la voz de Beija Flor en los demás idiomas)", "https://elevenlabs.io → Developers → API Keys"),
]


def leer():
    claves = {}
    if os.path.exists(FICHERO):
        for linea in open(FICHERO, encoding="utf-8"):
            linea = linea.strip()
            if linea and not linea.startswith("#") and "=" in linea:
                nombre, valor = linea.split("=", 1)
                claves[nombre.strip()] = valor.strip()
    return claves


def guardar(claves):
    descriptor = os.open(FICHERO, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(descriptor, "w", encoding="utf-8") as f:
        f.write("# Claves de los servicios de IA. No compartir. Se cambia con herramientas/claves.py\n")
        for nombre, valor in claves.items():
            f.write(f"{nombre}={valor}\n")
    os.chmod(FICHERO, 0o600)


def tapada(valor):
    return f"…{valor[-4:]} ({len(valor)} caracteres)"


def comprobar_gemini(clave):
    """Pide la lista de modelos: no gasta nada y dice si la clave vale y qué puede hacer."""
    peticion = urllib.request.Request(
        "https://generativelanguage.googleapis.com/v1beta/models?pageSize=1000",
        headers={"x-goog-api-key": clave},
    )
    try:
        with urllib.request.urlopen(peticion, timeout=20) as respuesta:
            modelos = [m["name"].split("/")[-1] for m in json.load(respuesta).get("models", [])]
    except urllib.error.HTTPError as e:
        return f"NO VALE: Google respondió {e.code}. Revisa que la copiaste entera."
    except Exception as e:  # sin red, etc.
        return f"No se pudo comprobar ({e.__class__.__name__}). La clave queda guardada."
    imagen = sorted(m for m in modelos if "imagen" in m or "image" in m)
    musica = sorted(m for m in modelos if "lyria" in m)
    return (
        f"vale. Modelos de imagen: {', '.join(imagen) or 'ninguno a la vista'}. "
        f"Modelos de música: {', '.join(musica) or 'ninguno a la vista'}."
    )


def comprobar_elevenlabs(clave):
    """Mira la cuenta: no gasta nada y dice si la clave vale y cuántos créditos quedan."""
    peticion = urllib.request.Request(
        "https://api.elevenlabs.io/v1/user/subscription", headers={"xi-api-key": clave}
    )
    try:
        with urllib.request.urlopen(peticion, timeout=20) as respuesta:
            cuenta = json.load(respuesta)
    except urllib.error.HTTPError as e:
        if e.code == 401:
            return (
                "ElevenLabs respondió 401: o la clave no está entera, o se creó sin permiso para ver "
                "la cuenta (para grabar basta el permiso de Text to Speech)."
            )
        return f"NO VALE: ElevenLabs respondió {e.code}."
    except Exception as e:  # sin red, etc.
        return f"No se pudo comprobar ({e.__class__.__name__}). La clave queda guardada."
    quedan = cuenta.get("character_limit", 0) - cuenta.get("character_count", 0)
    return f"vale. Plan «{cuenta.get('tier', '?')}»: quedan {quedan} de {cuenta.get('character_limit', 0)} créditos este mes."


def ver():
    claves = leer()
    for nombre, para, _donde in CLAVES:
        estado = tapada(claves[nombre]) if claves.get(nombre) else "falta"
        print(f"  {nombre}: {estado}   [{para}]")
    if claves.get("GEMINI_API_KEY"):
        print("  Google: " + comprobar_gemini(claves["GEMINI_API_KEY"]))
    if claves.get("ELEVENLABS_API_KEY"):
        print("  ElevenLabs: " + comprobar_elevenlabs(claves["ELEVENLABS_API_KEY"]))


def pedir():
    claves = leer()
    print("Pega cada clave y pulsa Intro. Lo que pegas no se ve en pantalla.")
    print("Intro sin escribir nada deja la clave como está.\n")
    for nombre, para, donde in CLAVES:
        hay = f" (ya hay una: {tapada(claves[nombre])})" if claves.get(nombre) else ""
        print(f"{para}\n  Se consigue en: {donde}{hay}")
        valor = getpass.getpass(f"  {nombre}: ").strip()
        if valor:
            claves[nombre] = valor
        print()
    guardar(claves)
    print(f"Guardado en {FICHERO} (solo tú puedes leerlo).\n")
    ver()


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "ver":
        ver()
    else:
        pedir()
