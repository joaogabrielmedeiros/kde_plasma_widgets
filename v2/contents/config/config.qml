import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: "Geral"
        icon: "configure"
        source: "config/ConfigGeneral.qml"
    }
    ConfigCategory {
        name: "Aparência"
        icon: "preferences-desktop-color"
        source: "config/ConfigAppearance.qml"
    }
}
