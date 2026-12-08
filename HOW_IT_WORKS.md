# How Panel Exec works and how to maintain it

This is the maintainer's guide. For installation and usage, see [README.md](README.md).

## 1. The package

A Plasma widget is a *KPackage*: a folder with a fixed layout that `kpackagetool6` copies into `~/.local/share/plasma/plasmoids/<Id>`.

| File | Role |
|------|------|
| `metadata.json` | Identity of the widget: `Id` (`com.github.fred-itux.panel-exec`), name, version, category, minimum Plasma API (`6.0`). `KPackageStructure` must stay `Plasma/Applet`. |
| `contents/config/main.xml` | Declares the config keys and their defaults (KConfigXT format). Without a key here, `Plasmoid.configuration.<key>` does not exist. |
| `contents/ui/main.qml` | The whole widget: runs the command and draws the label. |
| `install.sh` | Installs or upgrades the package from its own folder, then adds one widget per `--add COMMAND INTERVAL` to the panel. |

The `Id` in `metadata.json` is also the folder name after install and the type name used in Plasma scripting (`"com.github.fred-itux.panel-exec"`). Do not rename it casually: existing panel instances would be orphaned.

## 2. Runtime flow

```
panel loads widget
      │
      ▼
main.qml: PlasmoidItem
      │  reads Plasmoid.configuration.command / .interval
      ▼
P5Support.DataSource (engine "executable")
      │  runs `command`, then re-runs it every interval×1000 ms
      ▼
onNewData(source, data)
      │  text = data["stdout"].trim()
      │  if exit code != 0 or text is empty → "⚠️"
      ▼
root.output  ──►  PlasmaComponents.Label shows it in the panel
```

Key points in [contents/ui/main.qml](contents/ui/main.qml):

- **`preferredRepresentation: fullRepresentation`**: without it a panel widget shows only an icon that opens a popup. Here we want the text itself in the panel.
- **One persistent source**: `connectedSources: [Plasmoid.configuration.command]` connects once, and the `executable` engine re-runs the command on the `interval`. The source is never removed and re-added, which avoids flicker and process pile-ups. Keep it that way.
- **Error visibility**: a non-zero exit code or empty output shows `⚠️`. This is deliberate, so a broken script cannot look like a blank bar.
- **Sizing**: the label sets `Layout.minimumWidth` and `Layout.preferredWidth` to `implicitWidth`, so the widget grows and shrinks with the text.
- `output` starts as `"…"` until the first result arrives.

The command string is the DataSource *source name*. The `executable` engine runs it through a shell, so pipes, arguments and `$VARS` work, but `~` and `$HOME` should be written as absolute paths or tested first.

## 3. Configuration

`main.xml` defines two entries in the `General` group:

```xml
<entry name="command"  type="String"><default></default></entry>
<entry name="interval" type="Int"><default>3</default></entry>
```

There is no `config.qml` and no `configGeneral.qml`, so Plasma shows no settings dialog. Values are written from outside, through Plasma scripting, which is what `install.sh` does:

```js
const n = panels()[0].addWidget("com.github.fred-itux.panel-exec");
n.currentConfigGroup = ["General"];
n.writeConfig("command", cmd);
n.writeConfig("interval", interval);
```

Values end up in `~/.config/plasma-org.kde.plasma.desktop-appletsrc`, in the section of that applet.

### Adding a new option (example: `fontSize`)

1. Add `<entry name="fontSize" type="Int"><default>10</default></entry>` to `main.xml`.
2. Use it in `main.qml`, e.g. `font.pixelSize: Plasmoid.configuration.fontSize` on the Label.
3. Upgrade the package (section 4) and restart the shell.
4. Write it with `writeConfig("fontSize", 12)`.

## 4. Install, upgrade, uninstall

```bash
kpackagetool6 -t Plasma/Applet -i <dir>   # install, fails if already installed
kpackagetool6 -t Plasma/Applet -u <dir>   # upgrade in place
kpackagetool6 -t Plasma/Applet -r com.github.fred-itux.panel-exec   # remove
```

`install.sh` finds the package from its own location (`readlink -f "${BASH_SOURCE[0]}"`), so it works from any clone path. It tries `-i` first and falls back to `-u`. If `--add` was given, it then runs a Plasma script over D-Bus (`org.kde.PlasmaShell.evaluateScript`). Each `--add` pair becomes one `addPanelExec(cmd, interval)` call; the command is escaped as a JS string (quotes, backslashes, newlines) so it cannot break the script. The script adds one widget per call, **skipping any widget that already runs the same command**, so re-running the installer is safe.

Plasma caches QML, so after changing `main.qml` upgrade and reload the shell:

```bash
./install.sh
kquitapp6 plasmashell && kstart plasmashell    # or: plasmashell --replace &
```

## 5. Everyday maintenance

### Change what the panel shows
Run `./install.sh --add COMMAND INTERVAL`, or write the config key on an existing widget. The command itself lives in your own script, not in this package.

### Release a new version
1. Change `Version` in `metadata.json`.
2. Update the version badge in `README.md`.
3. Run `./install.sh` (upgrade) and reload the shell.

### Debug a widget
- Run the command in a terminal first. If it exits non-zero or prints nothing, the widget shows `⚠️`.
- Run the widget in a window, with logs on your terminal:
  ```bash
  plasmawindowed com.github.fred-itux.panel-exec
  ```
- Look for QML errors in the journal: `journalctl --user -b | grep -i panel-exec`.
- Check what is stored: `grep -A5 panel-exec ~/.config/plasma-org.kde.plasma.desktop-appletsrc`.

### Common problems

| Symptom | Likely cause |
|---------|--------------|
| `⚠️` forever | The command fails, prints nothing, or uses a path/env var that does not exist in the shell Plasma runs. Use absolute paths. |
| Text never updates | `interval` is 0 or missing, or the command is blocking. Keep commands fast (well under the interval). |
| Code edit has no effect | The package was not upgraded, or Plasma still has the old QML loaded. Run `-u` and restart plasmashell. |
| `-i` says already installed | Use `-u`, or run `install.sh`, which does it for you. |
| `plasmashell not reachable` | `install.sh` was run outside a Plasma session (SSH, a Flatpak sandbox). Run it from a desktop terminal. |
| Widget missing from panel after install | The package installed, but `panels()[0]` is not the panel you wanted. Add it by hand or adjust the script. |

## 6. Known limitations and ideas

- No settings dialog. Adding `contents/ui/configGeneral.qml` and a `contents/config/config.qml` would give a normal GUI for `command` and `interval`.
- Output is a plain Label: no color, tooltip, or click action. A tooltip (`Plasmoid.toolTipMainText`) showing the last exit code would be a cheap addition.
- It only targets the first panel (`panels()[0]`).
- It depends on `org.kde.plasma.plasma5support`, which is the Plasma 6 home of the old `executable` data engine. If a future Plasma release removes it, the DataSource block in `main.qml` is the only part to replace.
