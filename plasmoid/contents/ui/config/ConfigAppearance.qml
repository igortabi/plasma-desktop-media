import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.FormLayout {
    property alias cfg_panelColor: panelColor.colorValue
    property alias cfg_playerTextColor: playerText.colorValue
    property alias cfg_sungLyricColor: sung.colorValue
    property alias cfg_upcomingLyricColor: upcoming.colorValue
    property alias cfg_activeLineColor: activeLine.colorValue
    property alias cfg_panelOpacity: panelOpacity.value
    property alias cfg_lyricTextSize: lyricSize.value
    property alias cfg_showArtwork: albumArt.checked
    property alias cfg_followLyrics: followLyrics.checked

    component ColorButton: QQC.Button {
        id: button
        property string colorValue
        text: colorValue.toUpperCase()
        contentItem: RowLayout {
            spacing: 8
            Rectangle {
                implicitWidth: 18
                implicitHeight: 18
                radius: 4
                color: button.colorValue
                border.color: "#718198"
            }
            QQC.Label {
                text: button.text
                font.family: "monospace"
            }
        }
        onClicked: {
            dialog.selectedColor = button.colorValue;
            dialog.open();
        }

        ColorDialog {
            id: dialog
            title: button.Kirigami.FormData.label
            onAccepted: button.colorValue = String(selectedColor)
        }
    }

    ColorButton {
        id: panelColor
        Kirigami.FormData.label: "Player background"
        colorValue: "#101722"
    }
    ColorButton {
        id: playerText
        Kirigami.FormData.label: "Player text"
        colorValue: "#f8fbff"
    }
    ColorButton {
        id: sung
        Kirigami.FormData.label: "Sung lyrics"
        colorValue: "#ffda75"
    }
    ColorButton {
        id: upcoming
        Kirigami.FormData.label: "Upcoming lyrics"
        colorValue: "#e0e8f4"
    }
    ColorButton {
        id: activeLine
        Kirigami.FormData.label: "Active line background"
        colorValue: "#233754"
    }
    QQC.SpinBox {
        id: panelOpacity
        Kirigami.FormData.label: "Background opacity"
        from: 30
        to: 100
        value: 100
        editable: true
        textFromValue: (value, locale) => Number(value).toLocaleString(locale, "f", 0) + "%"
        valueFromText: (text, locale) => Number.fromLocaleString(locale, text.replace(/%$/, ""))
        validator: RegularExpressionValidator { regularExpression: /[0-9]{1,3}%?/ }
    }
    QQC.SpinBox {
        id: lyricSize
        Kirigami.FormData.label: "Lyric text size"
        from: 11
        to: 28
        value: 16
        editable: true
    }
    QQC.CheckBox {
        id: albumArt
        text: "Show album artwork"
        checked: true
    }
    QQC.CheckBox {
        id: followLyrics
        text: "Scroll to the active lyric"
        checked: true
    }
}
