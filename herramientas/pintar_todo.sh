#!/bin/sh
# Pinta en este Mac, gratis, el torito, el colibrí y el perro en los dos temas: tres pruebas de cada uno.
# Uso: sh herramientas/pintar_todo.sh        (añade --svg para tenerlas también en vector)
cd "$(dirname "$0")/.." || exit 1
for tema in moebius van-gogh; do
  for imagen in torito colibri perro; do
    uv run herramientas/pintar_local.py "$tema" "$imagen" 3 "$@" || exit 1
  done
done
