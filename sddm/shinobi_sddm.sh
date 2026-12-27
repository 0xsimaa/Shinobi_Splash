#!/usr/bin/env bash
# Installs the "shinobi" SDDM theme. It does NOT switch to it.
set -e
# usage: shinobi_sddm.sh [background-image]      QUOTE="your line" to change the text
wall=${1:-}
if [ -z "$wall" ]; then   # no argument: use the current desktop wallpaper
    wall=$(jq -r '.background.wallpaperPath // empty' "$HOME/.config/illogical-impulse/config.json" 2>/dev/null || true)
    wall=${wall#file://}
    [ -f "$wall" ] || wall="$HOME/Pictures/shinobi.jpg"
fi
echo "Wallpaper: $wall"
[ -f "$wall" ] || { echo "Wallpaper not found: $wall"; exit 1; }
quote=$(printf '%s' "${QUOTE:-Stay in the shadows}" | tr -d '"\\|&\n')
t=$(mktemp -d)

cat > "$t/metadata.desktop" <<'META'
[SddmGreeterTheme]
Name=shinobi
Description=Blurred wallpaper, clock and password box
Type=sddm-theme
MainScript=Main.qml
ConfigFile=theme.conf
QtVersion=6
META

printf '[General]\nbackground=background.jpg\n' > "$t/theme.conf"

cat > "$t/Main.qml" <<'QML'
import QtQuick
import QtQuick.Effects

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#120b0f"
    property date now: new Date()
    readonly property real u: height / 1080
    readonly property string ff: textFont.status === FontLoader.Ready ? textFont.name : "sans-serif"
    readonly property color fg: "#f8dde4"
    readonly property color pillColor: "#e622161b"

    FontLoader { id: textFont; source: Qt.resolvedUrl("font.ttf") }
    FontLoader { id: iconFont; source: Qt.resolvedUrl("icons.ttf") }

    function login() { if (pass.text) sddm.login(userInput.text, pass.text, sessionModel.lastIndex) }

    Connections {
        target: sddm
        function onLoginFailed() { pass.text = ""; pass.forceActiveFocus(); shake.restart() }
    }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: { root.now = new Date(); face.requestPaint() } }

    Image {
        id: bg
        anchors.fill: parent
        source: Qt.resolvedUrl(config.background)
        fillMode: Image.PreserveAspectCrop
    }
    MultiEffect {
        anchors.fill: bg
        source: bg
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1.0
        blurMax: 64
        blurMultiplier: 1.5
        scale: 1.1
    }
    Rectangle { anchors.fill: parent; color: "#33000000" }

    component Icon: Text {
        font.family: iconFont.name
        font.pixelSize: 20
        color: root.fg
        visible: iconFont.status === FontLoader.Ready
    }
    component Label: Text {
        font.family: root.ff
        font.pixelSize: 16
        color: root.fg
    }

    Item {
        width: 1920
        height: 1080
        anchors.centerIn: parent
        scale: root.u

        // cookie clock
        Canvas {
            id: face
            x: 960 - 115; y: 498 - 115
            width: 230; height: 230
            onPaint: {
                var c = getContext("2d")
                c.reset()
                c.translate(115, 115)
                c.beginPath()
                for (var i = 0; i <= 720; i++) {
                    var a = i * Math.PI / 360, r = 108 + 5 * Math.cos(16 * a)
                    c.lineTo(r * Math.cos(a), r * Math.sin(a))
                }
                c.fillStyle = "#a8345a"
                c.fill()
                c.lineCap = "round"
                c.strokeStyle = "#e88aa6"
                for (var k = 0; k < 60; k++) {
                    var t = k * Math.PI / 30, big = k % 5 === 0
                    c.lineWidth = big ? 4 : 1.5
                    c.beginPath()
                    c.moveTo((big ? 80 : 90) * Math.cos(t), (big ? 80 : 90) * Math.sin(t))
                    c.lineTo(96 * Math.cos(t), 96 * Math.sin(t))
                    c.stroke()
                }
            }
        }
        Column {
            x: 960 - width / 2; y: 498 - height / 2
            spacing: -18
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(root.now, "hh"); font.pixelSize: 66; color: "#f4b6c8" }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(root.now, "mm"); font.pixelSize: 66; color: "#f4b6c8" }
        }
        // hands sit above the digits
        Rectangle {
            x: 960 - 8; y: 498 - 8; height: 16; width: 70; radius: 8; color: "#ffe3ea"
            transform: Rotation { origin.x: 8; origin.y: 8; angle: (root.now.getHours() % 12 + root.now.getMinutes() / 60) * 30 - 90 }
        }
        Rectangle {
            x: 960 - 5; y: 498 - 5; height: 10; width: 98; radius: 5; color: "#ffd9a8"
            transform: Rotation { origin.x: 5; origin.y: 5; angle: root.now.getMinutes() * 6 - 90 }
        }
        Rectangle { x: 956; y: 494; width: 8; height: 8; radius: 4; color: "#a8345a" }

        // date badges
        Canvas {
            x: 876 - 30; y: 416 - 30; width: 60; height: 60
            onPaint: {
                var c = getContext("2d")
                c.reset()
                c.beginPath()
                for (var i = 0; i < 5; i++) {
                    var a = i * 2 * Math.PI / 5 - Math.PI / 2
                    c.lineTo(30 + 27 * Math.cos(a), 31 + 27 * Math.sin(a))
                }
                c.closePath()
                c.fillStyle = c.strokeStyle = "#8a5414"
                c.lineJoin = "round"
                c.lineWidth = 6
                c.fill()
                c.stroke()
            }
            Label { anchors.centerIn: parent; text: Qt.formatDate(root.now, "dd"); font.pixelSize: 26; font.bold: true }
        }
        Rectangle {
            x: 1043 - 31; y: 580 - 31; width: 62; height: 62; radius: 31; color: "#7c4256"
            Label { anchors.centerIn: parent; text: Qt.formatDate(root.now, "MM"); font.pixelSize: 26; font.bold: true }
        }

        // quote and locked chips
        Rectangle {
            x: 960 - width / 2; y: 622; width: quote.width + 28; height: 36; radius: 10; color: "#b3703a4a"
            Row {
                id: quote
                anchors.centerIn: parent
                spacing: 8
                Icon { text: "format_quote"; anchors.verticalCenter: parent.verticalCenter }
                Label { text: "Stay in the shadows"; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Rectangle {
            x: 960 - width / 2; y: 669; width: locked.width + 34; height: 36; radius: 10; color: "#b3703a4a"
            Row {
                id: locked
                anchors.centerIn: parent
                spacing: 7
                Icon { text: "lock"; anchors.verticalCenter: parent.verticalCenter }
                Label { text: "Locked"; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        // bottom left: user and keyboard layout
        Rectangle {
            x: 824 - width; y: 1008; width: who.width + 36; height: 54; radius: 27; color: root.pillColor
            Row {
                id: who
                anchors.centerIn: parent
                spacing: 8
                Icon { text: "account_circle"; anchors.verticalCenter: parent.verticalCenter }
                TextInput {
                    id: userInput
                    text: userModel.lastUser
                    color: root.fg
                    font.family: root.ff
                    font.pixelSize: 16
                    anchors.verticalCenter: parent.verticalCenter
                    onAccepted: pass.forceActiveFocus()
                }
                Item { width: 6; height: 1 }
                Icon { text: "keyboard"; anchors.verticalCenter: parent.verticalCenter }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (typeof keyboard !== "undefined" && keyboard.layouts.length) ? keyboard.layouts[keyboard.currentLayout].shortName : "us"
                }
            }
        }

        // bottom middle: password
        Rectangle {
            id: box
            x: 838; y: 1008; width: 258; height: 54; radius: 27; color: root.pillColor
            SequentialAnimation {
                id: shake
                NumberAnimation { target: box; property: "x"; to: 820; duration: 60 }
                NumberAnimation { target: box; property: "x"; to: 856; duration: 90 }
                NumberAnimation { target: box; property: "x"; to: 838; duration: 60 }
            }
            TextInput {
                id: pass
                objectName: "pass"
                width: 1; height: 1
                opacity: 0
                echoMode: TextInput.Password
                focus: true
                onAccepted: root.login()
                onTextChanged: {
                    while (chars.count < text.length) chars.append({})
                    while (chars.count > text.length) chars.remove(chars.count - 1)
                }
            }
            MouseArea { anchors.fill: parent; onClicked: pass.forceActiveFocus() }
            Label {
                x: 18; anchors.verticalCenter: parent.verticalCenter
                visible: !pass.text
                text: "Enter password"
                color: "#88f8dde4"
            }
            ListView {
                id: shapes
                x: 16; anchors.verticalCenter: parent.verticalCenter
                width: Math.min(contentWidth, 180); height: 22
                orientation: ListView.Horizontal
                clip: true
                interactive: false
                model: ListModel { id: chars }
                onCountChanged: Qt.callLater(positionViewAtEnd)
                delegate: Canvas {
                    required property int index
                    width: 21
                    height: 22
                    onPaint: {
                        var c = getContext("2d"), k = index % 7, i, a, r
                        c.reset()
                        c.translate(10, 11)
                        c.fillStyle = c.strokeStyle = root.fg
                        c.lineJoin = "round"
                        c.lineWidth = 3
                        function poly(n, r1, r2, sx, sy) {
                            c.beginPath()
                            for (i = 0; i < n; i++) {
                                a = i * 2 * Math.PI / n - Math.PI / 2
                                r = i % 2 ? r2 : r1
                                c.lineTo(r * sx * Math.cos(a), r * sy * Math.sin(a))
                            }
                            c.closePath()
                            c.fill()
                            c.stroke()
                        }
                        function dot(x, y, rad) { c.beginPath(); c.arc(x, y, rad, 0, 2 * Math.PI); c.fill() }
                        if (k === 0) { dot(-3.5, -3.5, 4.6); dot(3.5, -3.5, 4.6); dot(-3.5, 3.5, 4.6); dot(3.5, 3.5, 4.6) }
                        else if (k === 1) poly(3, 8, 8, 1.15, 1)
                        else if (k === 2) { c.rotate(-0.7); c.scale(1, 0.7); dot(0, 0, 9) }
                        else if (k === 3) poly(20, 9, 7, 1, 1)
                        else if (k === 4) poly(4, 8, 8, 0.85, 1.1)
                        else if (k === 5) { c.rotate(Math.PI / 2); poly(6, 8, 8, 0.75, 1.1) }
                        else poly(5, 8, 8, 1, 1)
                    }
                    NumberAnimation on scale { from: 0; to: 1; duration: 250; easing.type: Easing.OutBack }
                }
            }
            Rectangle {
                x: shapes.x + shapes.width + 1; anchors.verticalCenter: parent.verticalCenter
                visible: pass.text !== ""
                width: 2; height: 22; color: "#ffb1c3"
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    PauseAnimation { duration: 500 }
                    PropertyAction { value: 0 }
                    PauseAnimation { duration: 500 }
                    PropertyAction { value: 1 }
                }
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 7; verticalCenter: parent.verticalCenter }
                width: 40; height: 40; radius: 20; color: "#ffb1c3"
                Label { anchors.centerIn: parent; text: "→"; color: "#4a1426"; font.pixelSize: 22 }
                MouseArea { anchors.fill: parent; onClicked: root.login() }
            }
        }

        // bottom right: sleep, power, restart
        Rectangle {
            x: 1106; y: 1008; width: actions.width + 24; height: 54; radius: 27; color: root.pillColor
            Row {
                id: actions
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["dark_mode", "power_settings_new", "restart_alt"]
                    Rectangle {
                        required property string modelData
                        width: 40; height: 40; radius: 20
                        color: area.containsMouse ? "#40ffb1c3" : "transparent"
                        Icon { anchors.centerIn: parent; text: parent.modelData; font.pixelSize: 22 }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                if (parent.modelData === "dark_mode") sddm.suspend()
                                else if (parent.modelData === "power_settings_new") sddm.powerOff()
                                else sddm.reboot()
                            }
                        }
                    }
                }
            }
        }
    }
}
QML

sed -i "s|Stay in the shadows|$quote|" "$t/Main.qml"
cp "$wall" "$t/background.jpg"

# the login screen cannot read your home folder, so copy the fonts into the theme
copyfont() {
    f=$(fc-list --format='%{file}\n' ":family=$1" | head -n 1)
    if [ -n "$f" ]; then cp "$f" "$t/$2"; else echo "Font not found: $1"; fi
}
copyfont "Google Sans Flex" font.ttf
copyfont "Material Symbols Rounded" icons.ttf
chmod 755 "$t"; chmod 644 "$t"/*
sudo rm -rf /usr/share/sddm/themes/shinobi
sudo cp -r "$t" /usr/share/sddm/themes/shinobi
echo "Theme installed. Test it before switching to it."
