#!/usr/bin/env python3
"""
El muro que asoma detrás de las viñetas de la web: yeso con un poco de relieve, grano, manchas
de musgo apagado, grietas y arañazos finos, y ramitas con hojas. Todo con muy poco contraste.

Es una baldosa SVG que se repite. Es casi blanca porque se pinta «multiplicada» sobre el fondo:
así toma el tono de cada franja de la página (papel, verde, lila) y nunca tapa nada.
El texto no va nunca encima: el muro queda detrás de las viñetas, que son lisas.

Debajo de la baldosa va su color medio: si con algún zoom raro quedara una rendija entre dos
baldosas, no se nota.

Este guion escribe la baldosa dentro de priv/static/css/app.css, entre las marcas
«muro:inicio» y «muro:fin». Para cambiar el muro, toca aquí y vuelve a ejecutarlo:

    python3 herramientas/muro.py            # reescribe la hoja de estilos
    python3 herramientas/muro.py muro.svg   # además deja la baldosa suelta, para mirarla
"""
import os, re, sys, urllib.parse

FUERZA = 1.2  # cuánto se notan el relieve, el musgo, las grietas y las plantas


def hoja(x, y, giro, largo=11, ancho=5.2, color="#9DBB97"):
    return (f'<g transform="translate({x} {y}) rotate({giro})">'
            f'<path d="M0 0C{largo*.3:.1f} {-ancho} {largo*.75:.1f} {-ancho*.9:.1f} {largo} 0C{largo*.75:.1f} {ancho*.9:.1f} {largo*.3:.1f} {ancho} 0 0Z" fill="{color}"/>'
            f'<path d="M1 0H{largo-1.5}" stroke-width=".5"/></g>')

def rama(puntos, hojas, color="#9DBB97"):
    d = f"M{puntos[0][0]} {puntos[0][1]}"
    for i in range(1, len(puntos)):
        (x0, y0), (x1, y1) = puntos[i-1], puntos[i]
        d += f"Q{(x0+x1)/2 + (y1-y0)*.18:.1f} {(y0+y1)/2 - (x1-x0)*.18:.1f} {x1} {y1}"
    return f'<path d="{d}" stroke-width=".9"/>' + "".join(hoja(x, y, g, l, a, color) for x, y, g, l, a in hojas)

def baldosa(fuerza=1.0):
    w, h, m = 400, 300, 20
    claro, medio = "#A9C4A0", "#9DBB97"
    ramas = "".join([
        rama([(26,268),(40,244),(34,220),(48,196),(44,174)], [(31,258,-150,10,4.6),(40,244,-20,11,5),(35,226,-160,10,4.6),(43,208,-25,11,5),(48,192,-150,9,4.2),(44,178,-40,9,4.2),(44,174,-95,8,3.8)]),
        rama([(222,44),(244,34),(268,42),(292,32),(314,40)], [(229,41,-70,10,4.6),(244,34,60,10,4.6),(258,38,-75,11,5),(274,40,55,10,4.6),(289,33,-70,10,4.6),(304,36,60,9,4.2),(314,40,-10,9,4)], claro),
        rama([(352,250),(340,230),(348,210),(336,192)], [(349,244,20,9,4.2),(340,230,-170,10,4.6),(346,218,15,9,4.2),(342,202,-165,9,4.2),(336,192,-100,8,3.8)]),
        rama([(132,158),(148,150),(162,158)], [(137,155,-80,8,3.8),(148,150,50,8,3.8),(162,158,-20,8,3.6)], claro),
        rama([(96,36),(84,52),(92,70),(80,86)], [(92,42,-30,9,4.2),(84,52,170,9,4.2),(90,62,-20,9,4.2),(86,78,165,9,4),(80,86,100,8,3.6)], claro),
        rama([(196,262),(214,254),(232,262),(250,252)], [(203,259,-75,9,4.2),(214,254,55,9,4.2),(226,260,-70,9,4.2),(240,257,50,9,4),(250,252,-15,8,3.6)]),
        rama([(374,84),(362,100),(370,118)], [(371,90,-25,8,3.8),(362,100,175,9,4.2),(368,110,-15,8,3.8),(370,118,80,8,3.6)]),
        rama([(170,96),(186,88),(200,96)], [(176,93,-80,8,3.8),(186,88,50,8,3.8),(200,96,-20,8,3.6)]),
        '<path d="M300 150q2 -9 -1 -16M304 150q4 -7 6 -14M296 150q-4 -6 -7 -12M118 240q1 -8 -2 -14M122 240q4 -6 5 -12M20 120q2 -8 0 -14M24 120q4 -6 6 -11M262 196q1 -7 -1 -12M266 196q3 -5 5 -10" stroke-width=".9"/>',
    ])
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}">
<defs>
<filter id="y" filterUnits="userSpaceOnUse" x="{-m}" y="{-m}" width="{w+2*m}" height="{h+2*m}" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency=".0125 .0167" numOctaves="4" seed="8" stitchTiles="stitch" x="0" y="0" width="{w}" height="{h}" result="r"/>
<feTile in="r" x="{-m}" y="{-m}" width="{w+2*m}" height="{h+2*m}"/>
<feDiffuseLighting surfaceScale="{4.2*fuerza:.2f}" diffuseConstant="1.05" lighting-color="#fff"><feDistantLight azimuth="235" elevation="58"/></feDiffuseLighting>
<feComponentTransfer><feFuncR type="linear" slope=".5" intercept=".53"/><feFuncG type="linear" slope=".5" intercept=".505"/><feFuncB type="linear" slope=".54" intercept=".435"/></feComponentTransfer>
</filter>
<filter id="m" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency=".02 .0267" numOctaves="4" seed="21" stitchTiles="stitch"/>
<feColorMatrix values="0 0 0 0 .55 0 0 0 0 .69 0 0 0 0 .53 4.6 0 0 0 -2.55"/>
</filter>
<filter id="g" x="0" y="0" width="100%" height="100%" color-interpolation-filters="sRGB">
<feTurbulence type="fractalNoise" baseFrequency=".9" numOctaves="1" seed="5" stitchTiles="stitch"/>
<feColorMatrix values="0 0 0 0 .2 0 0 0 0 .17 0 0 0 0 .26 1.4 0 0 0 -.6"/>
</filter>
</defs>
<rect x="{-m}" y="{-m}" width="{w+2*m}" height="{h+2*m}" filter="url(#y)"/>
<rect width="{w}" height="{h}" filter="url(#m)" opacity="{.46*fuerza:.2f}"/>
<rect width="{w}" height="{h}" filter="url(#g)" opacity="{.3*fuerza:.2f}"/>
<g fill="none" stroke="#2A2440" stroke-linecap="round" stroke-linejoin="round" opacity="{.22*fuerza:.2f}">
<path d="M116 20l8 10l-3 8l9 9l-2 7l7 9l-2 6M127 48l9 2l6 -3M280 156l-7 9l3 7l-8 9l2 8l-6 7M272 181l-9 2M48 114l9 5l7 -2l9 6M330 64l6 9l-2 7l8 8M210 210l-8 6l-2 8l-9 5" stroke-width="1"/>
<path d="M182 84l12 -7M187 89l9 -6M68 230l10 -5M72 235l8 -4M322 74l9 -8M230 262l11 -6M235 267l7 -4M150 230l8 7M384 192l8 -6M16 46l8 -5M256 110l10 -4M104 190l7 6M352 140l9 -3" stroke-width=".8"/>
</g>
<g fill="none" stroke="#6F8F6E" stroke-linecap="round" stroke-linejoin="round" opacity="{.66*fuerza:.2f}">{ramas}</g>
</svg>'''


def css(svg):
    dato = urllib.parse.quote(svg.replace("\n", ""), safe=" =:/'(),.-_;")
    return (
        "/* muro:inicio (lo escribe herramientas/muro.py: para cambiar el muro, toca ese guion) */\n"
        ".muro{position:relative}\n"
        '.muro::before,.vineta::after{content:"";position:absolute;z-index:-1;pointer-events:none;'
        'background:#EEE8DE url("data:image/svg+xml,' + dato + '");mix-blend-mode:multiply;box-shadow:inset 0 0 7px 3px #fff}\n'
        ".muro::before{top:-24px;left:-22px;right:-22px;bottom:-26px;border-radius:46px 30px 52px 34px/34px 50px 30px 48px}\n"
        ".vineta::after{top:-10px;left:-12px;right:-12px;bottom:-10px;border-radius:26px 16px 30px 18px/18px 28px 16px 26px}\n"
        ".muro .vineta::after{display:none}\n"
        "/* muro:fin */"
    )


if __name__ == "__main__":
    aqui = os.path.dirname(os.path.abspath(__file__))
    hoja_de_estilos = os.path.join(aqui, "..", "priv", "static", "css", "app.css")
    svg = baldosa(FUERZA)
    if len(sys.argv) > 1:
        open(sys.argv[1], "w").write(svg)
    texto = open(hoja_de_estilos).read()
    nuevo, veces = re.subn(r"/\* muro:inicio.*?/\* muro:fin \*/", lambda _: css(svg), texto, flags=re.S)
    if veces != 1:
        sys.exit("No encuentro las marcas muro:inicio … muro:fin en app.css")
    open(hoja_de_estilos, "w").write(nuevo)
    print("muro escrito en", os.path.normpath(hoja_de_estilos))
