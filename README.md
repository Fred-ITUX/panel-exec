# Panel Exec

![Version](https://img.shields.io/badge/version-1.0-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-%E2%89%A5%206.0-1d99f3?logo=kde&logoColor=white)
![Qt](https://img.shields.io/badge/Qt-6%20%2F%20QML-41cd52?logo=qt&logoColor=white)
![Shell](https://img.shields.io/badge/installer-bash-4eaa25?logo=gnubash&logoColor=white)

A tiny KDE Plasma 6 panel widget that runs a shell command on an interval and shows its output as text in the panel.

Typical uses: a workspace index, a CPU temperature, a VPN status, the output of any script you write.

## Features

- Shows the trimmed `stdout` of any command directly in the panel
- Refreshes every N seconds (default: 3)
- Shows `⚠️` when the command fails (non-zero exit code) or prints nothing, so a broken script is never a silent blank bar
- Several instances can run side by side, each with its own command
- No dependencies beyond Plasma itself

## Requirements

| Tool | Needed for |
|------|------------|
| KDE Plasma **6.0 or newer** | running the widget (`X-Plasma-API-Minimum-Version` is `6.0`) |
| `kpackagetool6` | installing the widget package |
| `qdbus-qt6` | adding the widget to the panel from `install.sh` (optional) |
| `bash` | running `install.sh` |

## Install

```bash
git clone https://github.com/Fred-ITUX/panel-exec.git
cd panel-exec
./install.sh
```

`install.sh` installs the package for the current user in `~/.local/share/plasma/plasmoids/com.github.fred-itux.panel-exec`. If it is already installed, the script upgrades it. It works from wherever you cloned the repo.

To also add widgets to your first panel, pass one `--add COMMAND INTERVAL` per widget. Re-running is safe: a widget that already runs the same command is skipped.

```bash
./install.sh --add "date +%H:%M:%S" 5 --add "$HOME/bin/vpn-status.sh" 10
```

Or install the package by hand:

```bash
kpackagetool6 -t Plasma/Applet -i .   # first install
kpackagetool6 -t Plasma/Applet -u .   # upgrade
```

## Configure

The widget has no settings dialog. It has two options, stored in the `General` config group:

| Key | Type | Default | Meaning |
|-----|------|---------|---------|
| `command` | String | *(empty)* | Command to run. It runs through the Plasma `executable` engine. |
| `interval` | Int | `3` | Seconds between runs |

Set them with `./install.sh --add` (see above), or through Plasma scripting directly. This example adds a widget that shows the date every 5 seconds:

```bash
qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
const w = panels()[0].addWidget("com.github.fred-itux.panel-exec");
w.currentConfigGroup = ["General"];
w.writeConfig("command", "date +%H:%M:%S");
w.writeConfig("interval", 5);
'
```

## Uninstall

```bash
kpackagetool6 -t Plasma/Applet -r com.github.fred-itux.panel-exec
```

## Project layout

```
panel-exec/
├── metadata.json            # plugin id, name, version, API level
├── install.sh               # install/upgrade + add widgets to the panel (--add)
├── LICENSE                  # MIT
└── contents/
    ├── config/main.xml      # config keys and defaults
    └── ui/main.qml          # the widget itself
```

For how it works internally and how to maintain it, see [HOW_IT_WORKS.md](HOW_IT_WORKS.md).

## Known limitations

- No graphical settings page, so configuration goes through scripting or by editing `plasma-org.kde.plasma.desktop-appletsrc`
- Shows plain text only (no colors, icons or click actions)
- `install.sh --add` only targets the first panel

## License

Released under the [MIT License](LICENSE).
