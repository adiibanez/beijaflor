#!/bin/bash
# Toca la pantalla dibujando un corazón, una y otra vez.
CX=300            # centro del corazón, en píxeles; vacío = a dos tercios hacia la derecha
CY=1000
ANCHO=320      # ancho del corazón, en píxeles
PUNTOS=28      # toques por vuelta
WORKERS=1      # parallel tappers (cada uno empieza en otro punto del corazón)
MAX=900        # hard stop after this many seconds

# Sin CX, se mira el ancho de la pantalla y se pone a dos tercios (720 si no se sabe).
if [ -z "$CX" ]; then
  W=$(adb shell wm size 2>/dev/null | tr -d '\r' | sed -n 's/.*: *\([0-9]*\)x.*/\1/p' | tail -1)
  CX=$(( ${W:-1080} * 2 / 3 ))
fi

# Los puntos del corazón: x = 16·sin³t, y = 13·cos t − 5·cos 2t − 2·cos 3t − cos 4t.
PTS=($(awk -v cx="$CX" -v cy="$CY" -v ancho="$ANCHO" -v n="$PUNTOS" 'BEGIN {
  pi = atan2(0, -1); s = ancho / 32
  for (i = 0; i < n; i++) {
    t = 2 * pi * i / n
    x = 16 * sin(t) ^ 3
    y = 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)
    printf "%d,%d\n", cx + x * s + 0.5, cy - (y + 2.5) * s + 0.5
  }
}'))

trap 'trap - INT TERM EXIT; kill 0' INT TERM EXIT
for w in $(seq $WORKERS); do
  (
    i=$(( (w - 1) * PUNTOS / WORKERS ))
    while [ $SECONDS -lt $MAX ]; do
      p=${PTS[$(( i % PUNTOS ))]}
      adb shell input tap ${p%,*} ${p#*,} >/dev/null 2>&1 || break
      i=$(( i + 1 ))
    done
  ) &
done
wait
