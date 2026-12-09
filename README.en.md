<p align="center"><img src="assets/icon.png" width="96" alt=""></p>

# OpenBot Host Doctor

[Español](README.md) · **English**

**Read-only health check of the Linux machine that runs OpenBot.**

A skill for [OpenBot](https://openbot.run), the local workspace for teams of AI agents. Standard `SKILL.md` format.

In 3 seconds it finds what breaks agents and routines, and gives the exact fix for each failure:

| Check | Why it matters |
| --- | --- |
| AppArmor profile and `--no-sandbox` | On Ubuntu 23.10+ and Debian 13, without the profile the AppImage launcher quietly adds `--no-sandbox` and starts anyway, which removes the security barrier |
| AppImage outside the profile paths | The official profile only covers `~/Applications`, `~/Desktop`, `~/Downloads`, `~/.local/bin` and `/opt/OpenBot`; translated folders such as `~/Descargas` are **not** covered |
| `bubblewrap` and `socat` | Without them, agents in “Workspace only” mode do not start |
| Old-version processes still running | They use memory and cause confusion |
| NTP clock | Webhooks reject signatures more than 5 minutes off |
| Half-finished `dpkg`, repos without `Signed-By`, Docker with i386 | apt warnings that drag on at every update |
| Network access to `*.openbot.run` and GitHub | Accounts, signaling and updates |

```bash
bash scripts/doctor.sh            # full check
bash scripts/doctor.sh --offline  # without network
```

The script output is in Spanish (`OK`, `AVISO` = warning, `FALLO` = failure, `arreglo` = fix). Sample output:

```text
== Arranque y aislamiento (sandbox) ==
[FALLO] AppArmor restringe los espacios de nombres y falta el perfil de OpenBot
  arreglo: D=$(mktemp -d) && (cd "$D" && ~/Applications/OpenBot-0.87.0-x86_64.AppImage --appimage-extract resources/linux/openbot.apparmor >/dev/null) && sudo install -m 0644 "$D/squashfs-root/resources/linux/openbot.apparmor" /etc/apparmor.d/openbot && sudo systemctl reload apparmor; rm -rf "$D"
[OK]    bubblewrap funciona (caja aislada de prueba creada)
== Resumen ==
17 correctos · 1 avisos · 1 fallos
```

It does not use `sudo`, installs nothing and changes no files. Detailed fixes are in [`references/arreglos.md`](references/arreglos.md) (Spanish).

## Install in OpenBot

Ask any OpenBot agent:

> Clone https://github.com/dcryptoRS/openbot-host-doctor into your workspace and register it as a local skill with `create_skill`.

The agent saves it in the local skill library and turns it on for itself. To give it to other agents, go to **Settings → Skills → Local skills**.

It also works as a Claude Code skill: clone the folder into `~/.claude/skills/openbot-host-doctor`.

The skill instructions are written in Spanish; agents follow them and answer you in your language.

## Disclaimer

Community skill, **not official**. OpenBot is a product of Synthetify Labs: <https://openbot.run> · <https://github.com/nightly-labs/openbot>. Tested with OpenBot 0.87 on Ubuntu 26.04. Platform and OpenBot rules change, so always check the official documentation.

Step-by-step install guide (PDF): [English](https://drive.google.com/uc?export=download&id=1POqGVy1X1ewaLOWBDnpqCK24mQM_bSuC) · [Español](https://drive.google.com/uc?export=download&id=1cUo-JnX5oknzYaAVhc9Vuu-fg7esoJli)

MIT License · © 2026 SenseiLabs
