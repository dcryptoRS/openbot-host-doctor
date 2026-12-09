<p align="center"><img src="assets/icon.png" width="96" alt=""></p>

# OpenBot Host Doctor

**Español** · [English](README.en.md)

**Chequeo de salud, de solo lectura, del equipo Linux que ejecuta OpenBot.**

Skill para [OpenBot](https://openbot.run), el espacio de trabajo local para equipos de agentes de IA. Formato `SKILL.md` estándar.

Encuentra en 3 segundos lo que rompe agentes y rutinas, y propone el arreglo exacto para cada fallo:

| Comprobación | Por qué importa |
| --- | --- |
| Perfil de AppArmor y `--no-sandbox` | En Ubuntu 23.10+ y Debian 13, sin el perfil el lanzador de la AppImage añade `--no-sandbox` por su cuenta y arranca igual, sin la barrera de seguridad |
| La AppImage está fuera de las rutas del perfil | En sistemas en español, `~/Descargas` **no** está cubierta por el perfil oficial |
| `bubblewrap` y `socat` | Sin ellos, los agentes en modo «Workspace only» no arrancan |
| Procesos vivos de versiones viejas | Ocupan memoria y causan confusiones |
| Reloj NTP | Los webhooks rechazan firmas que se desvían más de 5 minutos |
| `dpkg` a medias, repos sin `Signed-By`, Docker con i386 | Avisos de apt que se arrastran en cada actualización |
| Acceso de red a `*.openbot.run` y GitHub | Cuentas, señalización y actualizaciones |

```bash
bash scripts/doctor.sh            # chequeo completo
bash scripts/doctor.sh --offline  # sin red
```

Ejemplo de salida:

```text
== Arranque y aislamiento (sandbox) ==
[FALLO] AppArmor restringe los espacios de nombres y falta el perfil de OpenBot
  arreglo: D=$(mktemp -d) && (cd "$D" && ~/Applications/OpenBot-0.87.0-x86_64.AppImage --appimage-extract resources/linux/openbot.apparmor >/dev/null) && sudo install -m 0644 "$D/squashfs-root/resources/linux/openbot.apparmor" /etc/apparmor.d/openbot && sudo systemctl reload apparmor; rm -rf "$D"
[OK]    bubblewrap funciona (caja aislada de prueba creada)
== Resumen ==
17 correctos · 1 avisos · 1 fallos
```

No usa `sudo`, no instala nada y no cambia ningún archivo. Los arreglos detallados están en [`references/arreglos.md`](references/arreglos.md).

## Instalar en OpenBot

Pídele a cualquier agente de OpenBot:

> Clona https://github.com/dcryptoRS/openbot-host-doctor en tu espacio de trabajo y regístrala como skill local con `create_skill`.

El agente la guarda en la biblioteca local de skills y la activa para sí mismo. Para dársela a otros agentes, ve a **Settings → Skills → Local skills**.

También funciona como skill de Claude Code: clona la carpeta en `~/.claude/skills/openbot-host-doctor`.

## Aviso

Skill de la comunidad, **no oficial**. OpenBot es un producto de Synthetify Labs: <https://openbot.run> · <https://github.com/nightly-labs/openbot>. Probada con OpenBot 0.87 en Ubuntu 26.04. Las reglas de las plataformas y de OpenBot cambian, así que comprueba siempre la documentación oficial.

Guía de instalación paso a paso (PDF): [Español](https://drive.google.com/uc?export=download&id=1cUo-JnX5oknzYaAVhc9Vuu-fg7esoJli) · [English](https://drive.google.com/uc?export=download&id=1POqGVy1X1ewaLOWBDnpqCK24mQM_bSuC)

Licencia MIT · © 2026 SenseiLabs
