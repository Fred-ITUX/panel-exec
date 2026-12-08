#!/bin/bash
#### Installs the Panel Exec widget for the current user (~/.local/share/plasma/plasmoids/com.github.fred-itux.panel-exec)
#### -i fails when the widget is already installed, so fall back to -u (upgrade)
####
#### Usage: ./install.sh [--add COMMAND INTERVAL]...
####   --add  also add a widget to the first panel that runs COMMAND every INTERVAL seconds (repeatable)
#### Example: ./install.sh --add "date +%H:%M:%S" 5

usage() {
    cat <<'EOF'
Usage: ./install.sh [--add COMMAND INTERVAL]...
Installs or upgrades the Panel Exec widget for the current user.
  --add COMMAND INTERVAL   also add a widget to the first panel that runs COMMAND
                           every INTERVAL seconds (repeatable)
  -h, --help               show this help
Example: ./install.sh --add "date +%H:%M:%S" 5
EOF
}

#### The package is the folder this script lives in, wherever the repo was cloned
widgetDir="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

#### Turn each --add pair into an addPanelExec() call.
#### The command is escaped as a JS string, so quotes, backslashes and newlines cannot break the Plasma script
calls=""
while [[ $# -gt 0 ]]; do
    if [[ "$1" == "-h" || "$1" == "--help" ]]; then
        usage
        exit 0
    fi
    if [[ "$1" != "--add" || $# -lt 3 ]]; then
        usage >&2
        exit 1
    fi
    if ! [[ "$3" =~ ^[1-9][0-9]*$ ]]; then
        echo "INTERVAL must be a whole number of seconds, 1 or more: '$3'" >&2
        exit 1
    fi
    cmd="${2//\\/\\\\}"
    cmd="${cmd//\"/\\\"}"
    cmd="${cmd//$'\n'/\\n}"
    cmd="${cmd//$'\r'/\\r}"
    calls+="addPanelExec(\"$cmd\", $3);"$'\n'
    shift 3
done

if ! kpackagetool6 -t Plasma/Applet -i "$widgetDir"; then
    if ! kpackagetool6 -t Plasma/Applet -u "$widgetDir"; then
        echo "Install and upgrade both failed for $widgetDir" >&2
        exit 1
    fi
fi

#### Add the widgets to the main panel (skips a widget that already runs the same command)
#### The widget has no settings dialog: command and interval are written through Plasma scripting
if [[ -n "$calls" ]]; then
    panelScript="$(cat <<'EOF'
function addPanelExec(cmd, interval) {
    const p = panels()[0];
    for (const w of p.widgets()) {
        if (w.type === "com.github.fred-itux.panel-exec") {
            w.currentConfigGroup = ["General"];
            if (w.readConfig("command") === cmd) { return; }
        }
    }
    const n = p.addWidget("com.github.fred-itux.panel-exec");
    n.currentConfigGroup = ["General"];
    n.writeConfig("command", cmd);
    n.writeConfig("interval", interval);
}
EOF
)"
    panelScript+=$'\n'"$calls"

    if ! qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$panelScript" > /dev/null; then
        echo "plasmashell not reachable: run this from a Plasma session" >&2
        exit 1
    fi
fi

#### Uninstall:
# kpackagetool6 -t Plasma/Applet -r com.github.fred-itux.panel-exec
