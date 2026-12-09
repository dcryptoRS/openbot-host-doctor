#!/usr/bin/env bash
# openbot-host-doctor · chequeo de solo lectura del equipo Linux que ejecuta OpenBot.
# No usa sudo, no instala nada y no cambia ningún archivo. Solo lee y propone arreglos.
#
# Uso:  bash doctor.sh            (chequeo completo, con red)
#       bash doctor.sh --offline  (sin consultas de red)
#
# Salida: una línea por comprobación con [OK], [AVISO] o [FALLO], el arreglo propuesto
# en la línea siguiente ("  arreglo: ...") y un resumen final. Código de salida 0 si no
# hay fallos, 1 si hay alguno.

set -u
OFFLINE=0
[ "${1:-}" = "--offline" ] && OFFLINE=1

ok=0; aviso=0; fallo=0
OK()    { printf '[OK]    %s\n' "$1"; ok=$((ok+1)); }
AVISO() { printf '[AVISO] %s\n' "$1"; [ -n "${2:-}" ] && printf '  arreglo: %s\n' "$2"; aviso=$((aviso+1)); }
FALLO() { printf '[FALLO] %s\n' "$1"; [ -n "${2:-}" ] && printf '  arreglo: %s\n' "$2"; fallo=$((fallo+1)); }
INFO()  { printf '[INFO]  %s\n' "$1"; }
SEC()   { printf '\n== %s ==\n' "$1"; }
tiene() { command -v "$1" >/dev/null 2>&1; }

SEC "Sistema"
. /etc/os-release 2>/dev/null || true
INFO "Distribución: ${PRETTY_NAME:-desconocida} · arquitectura $(uname -m) · núcleo $(uname -r)"
case "$(uname -m)" in
  x86_64|aarch64) OK "Arquitectura compatible con la AppImage oficial" ;;
  *) FALLO "Arquitectura $(uname -m) sin AppImage oficial" "usa un equipo x64 o arm64" ;;
esac
glibc=$(ldd --version 2>/dev/null | head -1 | grep -oE '[0-9]+\.[0-9]+$')
if [ -n "$glibc" ]; then
  if [ "$(printf '%s\n2.32\n' "$glibc" | sort -V | head -1)" = "2.32" ]; then
    OK "glibc $glibc (el dictado por voz necesita 2.32 o más)"
  else
    AVISO "glibc $glibc: el dictado por voz de la AppImage x64 no cargará" "usa Ubuntu 22.04 / Debian 12 o más nuevo"
  fi
fi
sesion="${XDG_SESSION_TYPE:-desconocida}"
if [ "$sesion" = "x11" ]; then
  OK "Sesión X11: el escritorio remoto de OpenBot puede funcionar"
else
  AVISO "Sesión $sesion: el escritorio remoto de OpenBot solo funciona en X11 (x64)" "si lo necesitas, entra con una sesión Xorg"
fi

SEC "OpenBot instalado"
appimages=$(find "$HOME" -maxdepth 3 -name 'OpenBot-*.AppImage' 2>/dev/null | sort -V)
if [ -n "$appimages" ]; then
  n=$(printf '%s\n' "$appimages" | wc -l)
  ultima=$(printf '%s\n' "$appimages" | tail -1)
  local_ver=$(basename "$ultima" | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
  OK "AppImage encontrada: $ultima"
  [ -x "$ultima" ] || FALLO "La AppImage no es ejecutable" "chmod +x \"$ultima\""
  [ "$n" -gt 1 ] && AVISO "Hay $n AppImages de OpenBot guardadas (ocupan ~270 MB cada una)" "borra las versiones viejas cuando la nueva funcione"
else
  local_ver=""
  AVISO "No encuentro ninguna OpenBot-*.AppImage en tu carpeta personal (3 niveles)" "si usas Docker, Nix o el instalador de servidor, ignora este aviso"
fi
procs=$(ps -eo pid=,args= 2>/dev/null | grep -E '[O]penBot-[0-9.]+-[a-z0-9_]+\.AppImage|\.mount_OpenB[^ ]*/openbot( |$)' || true)
if [ -n "$procs" ]; then
  versiones=$(printf '%s\n' "$procs" | grep -oE 'OpenBot-[0-9]+\.[0-9]+\.[0-9]+' | sort -u)
  nv=$(printf '%s\n' "$versiones" | grep -c . || true)
  if [ "$nv" -gt 1 ]; then
    AVISO "Siguen vivos procesos de varias versiones: $(echo $versiones)" "cierra OpenBot del todo y termina los procesos viejos (kill <pid>) antes de abrir la nueva"
  else
    OK "OpenBot está en marcha"
  fi
  if printf '%s\n' "$procs" | grep -q -- '--no-sandbox'; then
    FALLO "OpenBot se está ejecutando con --no-sandbox (la documentación oficial lo prohíbe)" "instala el perfil de AppArmor (ver más abajo) y arranca OpenBot sin --no-sandbox"
  else
    OK "OpenBot no usa --no-sandbox"
  fi
else
  INFO "OpenBot no está en marcha ahora mismo"
fi
if [ "$OFFLINE" = 0 ] && tiene curl; then
  ultima_pub=$(curl -fsSL --max-time 10 -o /dev/null -w '%{url_effective}' https://github.com/nightly-labs/openbot/releases/latest 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+$')
  if [ -n "$ultima_pub" ] && [ -n "$local_ver" ]; then
    if [ "$ultima_pub" = "$local_ver" ]; then OK "Versión al día ($local_ver)"
    else AVISO "Tienes $local_ver y la última publicada es $ultima_pub" "actualiza desde el menú de la cuenta o descarga la nueva AppImage"; fi
  fi
fi

SEC "Arranque y aislamiento (sandbox)"
if tiene fusermount3; then OK "fusermount3 presente (la AppImage puede montarse)"
else FALLO "Falta fusermount3: la AppImage no podrá montarse" "sudo apt install fuse3"; fi
restr=$(sysctl -n kernel.apparmor_restrict_unprivileged_userns 2>/dev/null || echo "")
if [ "$restr" = "1" ]; then
  if [ -f /etc/apparmor.d/openbot ]; then
    OK "AppArmor restringe los espacios de nombres y el perfil /etc/apparmor.d/openbot está instalado"
  else
    if [ -n "${ultima:-}" ]; then
      # Se extrae de TU AppImage a una carpeta privada (mktemp -d). Nunca de /tmp/.mount_*:
      # cualquier usuario puede crear ahí una carpeta con un perfil falso.
      FALLO "AppArmor restringe los espacios de nombres y falta el perfil de OpenBot" "D=\$(mktemp -d) && (cd \"\$D\" && \"$ultima\" --appimage-extract resources/linux/openbot.apparmor >/dev/null) && sudo install -m 0644 \"\$D/squashfs-root/resources/linux/openbot.apparmor\" /etc/apparmor.d/openbot && sudo systemctl reload apparmor; rm -rf \"\$D\""
    else
      FALLO "AppArmor restringe los espacios de nombres y falta el perfil de OpenBot" "extrae resources/linux/openbot.apparmor de tu AppImage con --appimage-extract en una carpeta de mktemp -d e instálalo en /etc/apparmor.d/openbot"
    fi
  fi
  # El lanzador de la AppImage hace esta misma prueba y, si falla, añade --no-sandbox sin avisar.
  if [ ! -f /etc/apparmor.d/openbot ] && tiene unshare && ! unshare -Ur true >/dev/null 2>&1; then
    AVISO "unshare -Ur falla para tu usuario: el lanzador de la AppImage arrancará OpenBot con --no-sandbox sin avisar" "instala el perfil de AppArmor y ejecuta OpenBot desde una ruta que el perfil cubra"
  fi
  # El perfil oficial solo se aplica a estas rutas. En sistemas en español la carpeta es
  # ~/Descargas, que NO está en la lista: la AppImage hay que moverla (o editar el perfil).
  if [ -n "${ultima:-}" ]; then
    case "$ultima" in
      "$HOME"/Applications/OpenBot*.AppImage|"$HOME"/Desktop/OpenBot*.AppImage|"$HOME"/Downloads/OpenBot*.AppImage|"$HOME"/.local/bin/OpenBot*.AppImage|/opt/OpenBot/OpenBot*.AppImage)
        OK "La AppImage está en una carpeta que cubre el perfil de AppArmor" ;;
      *)
        AVISO "La AppImage está en $(dirname "$ultima"), fuera de las rutas del perfil de AppArmor (~/Applications, ~/Desktop, ~/Downloads, ~/.local/bin, /opt/OpenBot)" "mkdir -p ~/Applications && mv \"$ultima\" ~/Applications/ (y vuelve a abrirla desde ahí)" ;;
    esac
  fi
else
  OK "AppArmor no restringe los espacios de nombres sin privilegios"
fi
if tiene bwrap; then
  if bwrap --ro-bind / / --unshare-net true >/dev/null 2>&1; then OK "bubblewrap funciona (caja aislada de prueba creada)"
  else FALLO "bubblewrap está instalado pero no puede crear la caja aislada" "revisa AppArmor (kernel.apparmor_restrict_unprivileged_userns) y el perfil de bwrap"; fi
else
  FALLO "Falta bubblewrap: los agentes en modo «Workspace only» no podrán arrancar" "sudo apt install bubblewrap"
fi
if tiene socat; then OK "socat presente (lo usa la caja aislada de Claude para la red)"
else FALLO "Falta socat: los agentes Claude en «Workspace only» fallan al arrancar" "sudo apt install socat"; fi

SEC "Proveedores de IA en el PATH"
for c in claude codex grok opencode; do
  if tiene "$c"; then OK "$c: $("$c" --version 2>/dev/null | head -1)"; else INFO "$c no está en el PATH (OpenBot puede descargar su copia gestionada)"; fi
done

SEC "Reloj, disco y reposo"
if tiene timedatectl; then
  if [ "$(timedatectl show -p NTPSynchronized --value 2>/dev/null)" = "yes" ]; then OK "Reloj sincronizado (los webhooks rechazan firmas con más de 5 min de desfase)"
  else AVISO "El reloj no está sincronizado por NTP" "sudo timedatectl set-ntp true"; fi
fi
libre=$(df -Pk "$HOME" | awk 'NR==2{print int($4/1048576)}')
if [ "${libre:-0}" -ge 10 ]; then OK "Espacio libre en la carpeta personal: ${libre} GB"
else AVISO "Solo quedan ${libre} GB libres en la carpeta personal" "libera espacio: los agentes, descargas y CLIs crecen"; fi
if tiene systemctl; then
  if systemctl is-enabled sleep.target 2>/dev/null | grep -q masked; then OK "La suspensión está desactivada: las rutinas no se pierden"
  else INFO "El equipo puede suspenderse: mientras duerme, las rutinas y los webhooks no se ejecutan"; fi
fi

SEC "Paquetes del sistema (apt)"
if tiene dpkg; then
  audit=$(dpkg --audit 2>/dev/null)
  if [ -z "$audit" ]; then OK "dpkg no tiene paquetes a medio configurar"
  else FALLO "dpkg tiene paquetes a medio instalar o configurar" "sudo dpkg --configure -a"; fi
  foreign=$(dpkg --print-foreign-architectures 2>/dev/null | tr '\n' ' ')
  for f in /etc/apt/sources.list.d/*.sources; do
    [ -f "$f" ] || continue
    if ! grep -qi '^Signed-By:' "$f"; then
      AVISO "$(basename "$f") no declara Signed-By (apt avisa de clave antigua)" "mueve su clave a /usr/share/keyrings/ y añade «Signed-By: <ruta>» al archivo"
    fi
    if [ -n "$foreign" ] && grep -qi 'download.docker.com' "$f" && ! grep -qi '^Architectures:' "$f"; then
      AVISO "$(basename "$f"): Docker no publica para $foreign y apt avisará en cada update" "añade «Architectures: $(dpkg --print-architecture)» al archivo"
    fi
  done
  ls /etc/apt/trusted.gpg.d/*.gpg >/dev/null 2>&1 && INFO "Hay claves en /etc/apt/trusted.gpg.d (método antiguo, válidas para todos los repos)"
fi

if [ "$OFFLINE" = 0 ] && tiene curl; then
  SEC "Red hacia los servicios de OpenBot"
  for h in openbot.run api.openbot.run signal.openbot.run github.com; do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 "https://$h/" 2>/dev/null)
    if [ "$code" != "000" ]; then OK "$h responde (HTTP $code)"
    else FALLO "$h no responde" "revisa cortafuegos, proxy o DNS: OpenBot necesita HTTPS (443) y WebSocket hacia *.openbot.run y github.com"; fi
  done
fi

printf '\n== Resumen ==\n%s correctos · %s avisos · %s fallos\n' "$ok" "$aviso" "$fallo"
[ "$fallo" -eq 0 ]
