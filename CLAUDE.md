# Beija Flor: cómo se trabaja aquí

Adrián solo habla. Tú haces el resto y le enseñas el resultado.

## La cadena
- `main` → pruebas y despliegue automático en https://beijaflor.fly.dev (dev). Workflow: `.github/workflows/dev.yml`.
- Pull request → pruebas y app de prueba `https://beijaflor-pr-<número>.fly.dev`. Duerme sin visitas y se borra al cerrar el pull request. Workflow: `.github/workflows/preview.yml`, configuración `fly.review.toml`.
- Producción → https://beijaflor.app (app de Fly `beijaflor-prod`, `fly.prod.toml`). Workflow: `.github/workflows/prod.yml`. Se lanza poniendo una etiqueta `prod-AAAAMMDD-N` sobre un commit de `main` (`git tag prod-… && git push origin prod-…`). El workflow se niega si ese commit no terminó bien su despliegue en dev. La primera vez crea la app, el volumen y los secretos. El dominio beijaflor.app aún no está registrado: hasta entonces producción responde en beijaflor-prod.fly.dev.
- Cuando Adrián dice «despliega en desarrollo»: commit a `main` y comprobar el workflow. «Despliega en producción»: etiqueta `prod-…` sobre el último commit de `main` que salió bien en dev, y comprobar.
- Despliegue en caliente (FlyDeploy, sin reinicio): pendiente. Será un modo opcional, solo cuando Adrián lo pida; lo normal es el despliegue automático.

## Reglas
- Cambio pequeño y seguro: commit directo a `main`.
- Cambio que toca la experiencia de la gente, los datos o textos sobre personas: rama y pull request; pásale la dirección de la preview y espera su «sí» antes de unir.
- Lo que escribe una persona no se recorta nunca. Si no cabe, se rechaza entero, se avisa a la vista y se deja como estaba. Nada de `maxlength` en lo que la gente escribe, ni de recortarlo en el servidor: en el buzón se perdió así el final de un mensaje.
- Nunca subas secretos. Las claves viven en `.claves.env` (ignorado por git) y en los secretos de GitHub y de Fly.
- Después de cada despliegue comprueba que la página carga y dile en una frase qué cambió.
- La app usa SQLite en un volumen: una sola máquina, siempre `--ha=false`.
- En los workflows, todo lo que llama a `flyctl` lleva tope de tiempo (`timeout-minutes`, o `timeout` delante de la orden): `flyctl` no pone límite a sus llamadas y una sin respuesta deja el job colgado hasta seis horas.
- El nombre es Beija Flor (B-E-I-J-A), nunca «Bella».
- Responde en el idioma en que habla, con frases cortas.
