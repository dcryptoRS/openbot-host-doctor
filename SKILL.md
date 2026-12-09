---
name: openbot-host-doctor
description: Chequeo de salud, de solo lectura, del equipo Linux que ejecuta OpenBot. Detecta lo que rompe agentes y rutinas (AppArmor sin perfil, --no-sandbox, falta de bubblewrap o socat para «Workspace only», AppImage fuera de las rutas del perfil, versiones viejas vivas, reloj desfasado, dpkg a medias, repos apt sin Signed-By) y propone el arreglo exacto. Úsala tras instalar o actualizar OpenBot, cuando un agente o rutina falle al arrancar, o antes de dejar el equipo como servidor.
example-prompt: Revisa si este ordenador está bien preparado para OpenBot y dime qué arreglar.
---

# OpenBot Host Doctor

Diagnostica el equipo Linux donde corre OpenBot y entrega un informe corto, ordenado por gravedad, con el comando exacto para cada arreglo. **Nunca cambia nada por su cuenta**: los arreglos que piden `sudo` los ejecuta la persona.

## Cuándo usarla

- Justo después de instalar o actualizar OpenBot.
- Un agente en modo **Workspace only** no arranca, o una rutina falla con un error de sandbox.
- OpenBot se cierra al abrirlo, o se abrió con `--no-sandbox`.
- Antes de dejar el equipo encendido como servidor de rutinas o webhooks.

## Flujo

1. Ejecuta `bash scripts/doctor.sh` desde la carpeta de la skill (o `--offline` sin red). Tarda unos 3 segundos, no usa `sudo` y solo lee.
2. Lee el resumen. Por cada `[FALLO]` y cada `[AVISO]`, busca su apartado en [references/arreglos.md](references/arreglos.md). Ahí está la causa, el arreglo y cómo comprobarlo.
3. Responde a la persona en este orden:
   - **Estado**: «listo», o «con N fallos y M avisos».
   - **Fallos**: qué rompe cada uno, explicado en una frase sencilla, con el comando listo para copiar.
   - **Avisos**: solo los que afecten a lo que esa persona usa.
   - **Lo que está bien**: una sola línea, sin enumerarlo.
4. Si un arreglo necesita `sudo`, entrega el comando y pide a la persona que lo ejecute ella. No intentes `sudo` ni lo esquives.
5. Cuando la persona diga que lo aplicó, vuelve a ejecutar el chequeo y confirma con el resultado nuevo, nunca de memoria.

## Reglas

- Solo lectura. No borres AppImages, no mates procesos y no edites `/etc` sin una petición explícita para ese arreglo concreto.
- Antes de proponer un cambio en `/etc/apt`, propón una copia de seguridad (está en [references/arreglos.md](references/arreglos.md)).
- No recomiendes `--no-sandbox` ni dar **Full access** a un agente para esquivar un fallo de sandbox. Arregla la causa: el perfil de AppArmor, `bubblewrap` o `socat`.
- No copies en el informe IPs, nombres de usuario ni rutas personales más allá de lo necesario. Si el informe se va a compartir, cambia `/home/<usuario>` por `~`.

## Verificación

Lo das por terminado cuando una segunda ejecución de `doctor.sh` sale sin `[FALLO]`, o cuando los fallos que quedan dependen de una decisión que la persona ha tomado y que figura en el informe.
