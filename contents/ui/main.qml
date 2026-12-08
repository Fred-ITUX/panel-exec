import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation      // show the text in the panel, not an icon

    property string output: "…"

    // ONE persistent source: the engine re-runs it every `interval`; it is never removed and recreated
    P5Support.DataSource {
        engine: "executable"
        connectedSources: [Plasmoid.configuration.command]
        interval: Plasmoid.configuration.interval * 1000
        onNewData: (source, data) => {
            const text = (data["stdout"] || "").trim()
            // a broken script must be visible, not a blank bar
            root.output = (data["exit code"] !== 0 || text === "") ? "⚠️" : text
        }
    }

    fullRepresentation: PlasmaComponents.Label {
        text: root.output
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
    }
}
