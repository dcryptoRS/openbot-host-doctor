# Arreglos por comprobación

Cada apartado tiene: **qué significa**, **arreglo** y **cómo comprobarlo**. Los comandos con `sudo` los ejecuta la persona.

## AppArmor restringe los espacios de nombres y falta el perfil

**Qué significa.** En Ubuntu 23.10 o posterior y en Debian 13, AppArmor bloquea los *user namespaces* sin privilegios, y el aislamiento de Electron depende de ellos. La documentación dice que OpenBot se cierra al arrancar. Sin embargo, el lanzador de la AppImage (`AppRun`) prueba `unshare -Ur true` y, si falla, **añade `--no-sandbox` sin avisar**. Lo normal, por tanto, es que OpenBot funcione aparentemente bien, pero sin protección.

**Arreglo.** Extrae el perfil de **tu propia** AppImage a una carpeta privada e instálalo:

```bash
D=$(mktemp -d)
(cd "$D" && ~/Applications/OpenBot-*.AppImage --appimage-extract resources/linux/openbot.apparmor >/dev/null)
sudo install -m 0644 "$D/squashfs-root/resources/linux/openbot.apparmor" /etc/apparmor.d/openbot
sudo systemctl reload apparmor
rm -rf "$D"
```

No copies el perfil de `/tmp/.mount_OpenB*` con un patrón. En `/tmp` puede escribir cualquier usuario, así que alguien podría dejar una carpeta con un perfil falso que el patrón elija antes que la buena, y `sudo` la instalaría. Además, con varias versiones abiertas el patrón encuentra varias carpetas e `install` falla con «el objetivo no es un directorio».

**Comprobar.** `sudo aa-status | grep openbot` muestra el perfil. Después, OpenBot arranca sin `--no-sandbox`.

## La AppImage está fuera de las rutas del perfil

**Qué significa.** El perfil oficial solo se aplica a las AppImages guardadas en `~/Applications`, `~/Desktop`, `~/Downloads`, `~/.local/bin` y `/opt/OpenBot`. En un sistema en español, el navegador guarda en `~/Descargas`, que **no** está en esa lista, así que el perfil no se aplica aunque esté instalado.

**Arreglo** (recomendado):

```bash
mkdir -p ~/Applications && mv ~/Descargas/OpenBot-*.AppImage ~/Applications/
```

OpenBot reescribe su acceso directo (`~/.local/share/applications/openbot.desktop`) cada vez que arranca, así que basta con abrirlo una vez desde la nueva ruta. La alternativa es añadir la ruta en `/etc/apparmor.d/local/openbot`, pero se pierde de vista con facilidad.

**Comprobar.** Vuelve a ejecutar `doctor.sh`: el aviso desaparece.

## OpenBot se ejecuta con --no-sandbox

**Qué significa.** Se ha quitado la barrera entre las páginas web (incluido el navegador de los agentes) y el resto del equipo. La documentación oficial dice que no es un arreglo válido.

**Arreglo.** Instala el perfil de AppArmor y coloca la AppImage en una ruta cubierta (los dos apartados anteriores). Cierra OpenBot del todo y ábrelo desde el menú de aplicaciones.

**Comprobar.** `ps -eo args | grep '[.]mount_OpenB'` ya no muestra `--no-sandbox`.

## Falta bubblewrap o socat

**Qué significa.** El modo **Workspace only** encierra al agente en una caja aislada. En Linux, Claude Code la monta con `bubblewrap` (`bwrap`) y usa `socat` para la red de dentro. Si falta cualquiera de los dos, la ejecución falla con un mensaje como «Claude cannot use a sandbox on this computer, so Workspace only does not work for it».

**Arreglo.**

```bash
sudo apt install bubblewrap socat
```

**Comprobar.** `bwrap --ro-bind / / --unshare-net true && echo ok`, y luego una ejecución de prueba del agente.

No lo arregles pasando el agente a **Full access**, sobre todo si lee mensajes de desconocidos: un mensaje preparado con mala intención podría intentar que ejecute comandos.

## Siguen vivos procesos de varias versiones

**Qué significa.** Las AppImages viejas dejan procesos montados que ocupan memoria y pueden confundir el manejo de enlaces `openbot://`.

**Arreglo.** Cierra OpenBot del todo y revisa lo que queda vivo:

```bash
ps -eo pid,args | grep -E '[O]penBot-[0-9.]+-.*AppImage'
kill <pid-de-la-version-vieja>
```

Cuando la versión nueva funcione, borra las AppImages viejas.

## Falta fusermount3

```bash
sudo apt install fuse3        # Ubuntu / Debian
sudo pacman -S fuse3          # Arch / Omarchy
```

Sin FUSE, por ejemplo dentro de un contenedor, arranca la AppImage con `--appimage-extract-and-run`.

## El reloj no está sincronizado

Las rutinas por webhook rechazan con `401` cualquier firma cuya hora se desvíe más de 5 minutos.

```bash
sudo timedatectl set-ntp true
```

## dpkg tiene paquetes a medio configurar

Suele pasar cuando se interrumpe una actualización (por ejemplo, del núcleo o de NVIDIA).

```bash
sudo dpkg --configure -a
sudo apt-get -f install
```

Comprueba que `dpkg --audit` ya no devuelve nada y, si se tocó el controlador gráfico, que `nvidia-smi` responde.

## Repositorio apt sin Signed-By, o Docker con avisos de i386

Primero, la copia de seguridad:

```bash
sudo cp -a /etc/apt /root/apt-backup-$(date +%Y%m%d-%H%M%S)
```

- **Sin Signed-By**: mueve la clave del repositorio a `/usr/share/keyrings/<nombre>.gpg` y añade `Signed-By: /usr/share/keyrings/<nombre>.gpg` a su archivo `.sources`.
- **Docker y arquitecturas ajenas**: si `dpkg --print-foreign-architectures` muestra `i386`, añade `Architectures: amd64` al `.sources` de Docker.

Después ejecuta `sudo apt-get update`. Si aparece un error, restaura la copia de seguridad.

## Un servicio de OpenBot no responde

OpenBot necesita HTTPS (443) y WebSocket hacia `api.openbot.run`, `signal.openbot.run`, `openbot.run`, `*.openbot.run`, `github.com` y `*.githubusercontent.com`. Si hay un proxy, añade la regla `DOMAIN-SUFFIX,openbot.run,DIRECT`. No desactives la comprobación de certificados para esquivar un bloqueo.

## El equipo puede suspenderse

Mientras el equipo duerme, las rutinas y los webhooks no se ejecutan, y la pasarela de webhooks no guarda los eventos que llegan en ese tiempo. Para un servidor siempre disponible:

```bash
sudo systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
```

La otra opción es un servidor alojado o autoalojado de OpenBot.
