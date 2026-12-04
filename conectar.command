#!/bin/bash
# Beija Flor: conecta este proyecto con GitHub y con Fly. Una sola vez.
# Lo ejecutas tú con doble clic. Qué hace:
#   1. Crea el repositorio PRIVADO adiibanez/beijaflor en GitHub, si no existe.
#   2. Crea una llave de despliegue de Fly y la guarda como secreto en ese repositorio.
#      La llave va directa de Fly a GitHub: no se muestra ni se guarda en otro sitio.
#   3. Sube todo el proyecto a GitHub. Desde ahí cada cambio se despliega solo.
cd "$(dirname "$0")" || exit 1
export PATH="/opt/homebrew/bin:/usr/local/bin:$HOME/.fly/bin:$HOME/.asdf/shims:$PATH"
LOG=".conexion.log"
REPO="adiibanez/beijaflor"
: > "$LOG"
di()   { echo "$@" | tee -a "$LOG"; }
fin()  { echo; read -r -p "Pulsa Enter para cerrar esta ventana. " _; }
fallo(){ di "ERROR: $*"; di "RESULTADO: FALLO"; fin; exit 1; }

di "== Beija Flor: conectar GitHub y Fly =="
command -v git >/dev/null || fallo "falta git"
FLY="$(command -v fly || command -v flyctl)"
[ -n "$FLY" ] || fallo "falta fly (flyctl)"

if ! command -v gh >/dev/null; then
  di "Falta la herramienta gh de GitHub. La instalo con Homebrew…"
  command -v brew >/dev/null || fallo "falta gh y no hay Homebrew para instalarla"
  brew install gh >>"$LOG" 2>&1 || fallo "no pude instalar gh"
fi
if ! gh auth status >>"$LOG" 2>&1; then
  di "GitHub pide que entres una vez. Se abre el navegador…"
  gh auth login --hostname github.com --git-protocol https --web || fallo "no se completó la entrada en GitHub"
fi
gh auth setup-git >>"$LOG" 2>&1

di "1/3 Repositorio privado en GitHub…"
if gh repo view "$REPO" >/dev/null 2>&1; then
  di "    ya existe"
else
  gh repo create "$REPO" --private --description "Beija Flor" >>"$LOG" 2>&1 || fallo "no pude crear el repositorio"
  di "    creado"
fi

di "2/3 Llave de Fly → secretos de GitHub…"
"$FLY" auth whoami >>"$LOG" 2>&1 || fallo "fly no tiene sesión. Ejecuta: fly auth login"
ORG="$("$FLY" apps list --json 2>/dev/null | python3 -c '
import sys, json
try:
    apps = json.load(sys.stdin)
    print(next((a.get("Organization") or {}).get("Slug", "") for a in apps if a.get("Name") == "beijaflor"))
except Exception:
    print("")
' 2>/dev/null)"
[ -n "$ORG" ] || ORG="personal"
di "    organización de Fly: $ORG"
LLAVE="$("$FLY" tokens create org --org "$ORG" --name "github-actions-beijaflor" --expiry 8760h 2>>"$LOG")"
[ -n "$LLAVE" ] || LLAVE="$("$FLY" tokens create org "$ORG" --name "github-actions-beijaflor" --expiry 8760h 2>>"$LOG")"
[ -n "$LLAVE" ] || fallo "Fly no me dio la llave"
printf '%s' "$LLAVE" | gh secret set FLY_API_TOKEN --repo "$REPO" >>"$LOG" 2>&1 || fallo "no pude guardar la llave en GitHub"
unset LLAVE
gh variable set FLY_ORG --repo "$REPO" --body "$ORG" >>"$LOG" 2>&1
gh secret list --repo "$REPO" 2>/dev/null | grep -q PREVIEW_SECRET_KEY_BASE || openssl rand -hex 64 | tr -d '\n' | gh secret set PREVIEW_SECRET_KEY_BASE --repo "$REPO" >>"$LOG" 2>&1
gh secret list --repo "$REPO" 2>/dev/null | grep -q PREVIEW_TOKEN || openssl rand -hex 24 | tr -d '\n' | gh secret set PREVIEW_TOKEN --repo "$REPO" >>"$LOG" 2>&1
di "    guardada"

di "3/3 Subo el proyecto a GitHub…"
git config user.email >/dev/null || git config user.email "adiibanez@users.noreply.github.com"
git config user.name  >/dev/null || git config user.name "Adrian Ibanez"
git remote get-url origin >/dev/null 2>&1 || git remote add origin "https://github.com/$REPO.git"
git add -A >>"$LOG" 2>&1 || fallo "git add falló"
git diff --cached --quiet || git commit -m "Beija Flor: estado del $(date +%Y-%m-%d) y despliegue automático" >>"$LOG" 2>&1 || fallo "git commit falló"
git push -u origin main >>"$LOG" 2>&1 || fallo "no pude subir el proyecto"

di "RESULTADO: LISTO"
di "Ya puedes cerrar. Desde ahora solo hablas."
fin
