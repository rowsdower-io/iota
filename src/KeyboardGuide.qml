import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Animated 5-row US QWERTY keyboard with color-coded finger zones, animated
// home-row reach trails, key press feedback, and a two-hand placement diagram.
Item {
    id: root

    required property string targetKeyId
    required property string targetDisplayChar
    required property int targetFinger
    required property bool targetNeedsShift
    required property string targetShiftKeyId
    required property int targetShiftFinger
    required property string targetHomeKeyId
    required property string lastKeyId
    required property bool lastKeyCorrect
    required property int keyEventCounter
    required property bool completed
    required property bool rightToLeft

    implicitHeight: 332

    // Guaranteed legible foreground color on top of any finger-zone color.
    function contrastOn(c) {
        const lum = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
        return lum > 0.55 ? "#111111" : "#ffffff"
    }

    // Color for each touch-typing finger zone (0..9), derived from the live
    // Omarchy palette so light and dark themes both stay crisp and readable.
    function fingerColor(finger) {
        switch (finger) {
        case 0: // Left pinky
        case 9: // Right pinky
            return theme.colors.magenta || theme.accent
        case 1: // Left ring
        case 8: // Right ring
            return theme.colors.blue || theme.accent
        case 2: // Left middle
        case 7: // Right middle
            return theme.colors.cyan || theme.accent
        case 3: // Left index
            return theme.colors.green || theme.accent
        case 6: // Right index
            return theme.colors.orange || theme.colors.yellow || theme.accent
        case 4: // Left thumb
        case 5: // Right thumb
            return theme.accent
        default:
            return theme.colors.muted || theme.foreground
        }
    }

    function fingerName(finger) {
        switch (finger) {
        case 0: return qsTr("Left pinky")
        case 1: return qsTr("Left ring")
        case 2: return qsTr("Left middle")
        case 3: return qsTr("Left index")
        case 4:
        case 5: return qsTr("Thumb")
        case 6: return qsTr("Right index")
        case 7: return qsTr("Right middle")
        case 8: return qsTr("Right ring")
        case 9: return qsTr("Right pinky")
        default: return ""
        }
    }

    function keyLabel(ch) {
        if (ch === "Space")
            return qsTr("Space")
        if (ch === "Enter")
            return qsTr("Enter")
        if (ch === "Backspace")
            return qsTr("Backspace")
        return ch
    }

    // 5-row US QWERTY layout. Each row sums to 15.0 width units so left and
    // right edges align cleanly.
    readonly property var rows: [
        [
            { id: "`", label: "`", shift: "~", w: 1.0, finger: 0 },
            { id: "1", label: "1", shift: "!", w: 1.0, finger: 0 },
            { id: "2", label: "2", shift: "@", w: 1.0, finger: 1 },
            { id: "3", label: "3", shift: "#", w: 1.0, finger: 2 },
            { id: "4", label: "4", shift: "$", w: 1.0, finger: 3 },
            { id: "5", label: "5", shift: "%", w: 1.0, finger: 3 },
            { id: "6", label: "6", shift: "^", w: 1.0, finger: 6 },
            { id: "7", label: "7", shift: "&", w: 1.0, finger: 6 },
            { id: "8", label: "8", shift: "*", w: 1.0, finger: 7 },
            { id: "9", label: "9", shift: "(", w: 1.0, finger: 8 },
            { id: "0", label: "0", shift: ")", w: 1.0, finger: 9 },
            { id: "-", label: "-", shift: "_", w: 1.0, finger: 9 },
            { id: "=", label: "=", shift: "+", w: 1.0, finger: 9 },
            { id: "backspace", label: "⌫", shift: "", w: 2.0, finger: 9, mod: true }
        ],
        [
            { id: "tab", label: "Tab", shift: "", w: 1.5, finger: 0, mod: true },
            { id: "q", label: "Q", shift: "", w: 1.0, finger: 0 },
            { id: "w", label: "W", shift: "", w: 1.0, finger: 1 },
            { id: "e", label: "E", shift: "", w: 1.0, finger: 2 },
            { id: "r", label: "R", shift: "", w: 1.0, finger: 3 },
            { id: "t", label: "T", shift: "", w: 1.0, finger: 3 },
            { id: "y", label: "Y", shift: "", w: 1.0, finger: 6 },
            { id: "u", label: "U", shift: "", w: 1.0, finger: 6 },
            { id: "i", label: "I", shift: "", w: 1.0, finger: 7 },
            { id: "o", label: "O", shift: "", w: 1.0, finger: 8 },
            { id: "p", label: "P", shift: "", w: 1.0, finger: 9 },
            { id: "[", label: "[", shift: "{", w: 1.0, finger: 9 },
            { id: "]", label: "]", shift: "}", w: 1.0, finger: 9 },
            { id: "\\", label: "\\", shift: "|", w: 1.5, finger: 9 }
        ],
        [
            { id: "caps", label: "Caps", shift: "", w: 1.75, finger: 0, mod: true },
            { id: "a", label: "A", shift: "", w: 1.0, finger: 0, home: true },
            { id: "s", label: "S", shift: "", w: 1.0, finger: 1, home: true },
            { id: "d", label: "D", shift: "", w: 1.0, finger: 2, home: true },
            { id: "f", label: "F", shift: "", w: 1.0, finger: 3, home: true, bump: true },
            { id: "g", label: "G", shift: "", w: 1.0, finger: 3 },
            { id: "h", label: "H", shift: "", w: 1.0, finger: 6 },
            { id: "j", label: "J", shift: "", w: 1.0, finger: 6, home: true, bump: true },
            { id: "k", label: "K", shift: "", w: 1.0, finger: 7, home: true },
            { id: "l", label: "L", shift: "", w: 1.0, finger: 8, home: true },
            { id: ";", label: ";", shift: ":", w: 1.0, finger: 9, home: true },
            { id: "'", label: "'", shift: "\"", w: 1.0, finger: 9 },
            { id: "enter", label: "↵", shift: "", w: 2.25, finger: 9, mod: true }
        ],
        [
            { id: "shift_l", label: "⇧ Shift", shift: "", w: 2.25, finger: 0, mod: true },
            { id: "z", label: "Z", shift: "", w: 1.0, finger: 0 },
            { id: "x", label: "X", shift: "", w: 1.0, finger: 1 },
            { id: "c", label: "C", shift: "", w: 1.0, finger: 2 },
            { id: "v", label: "V", shift: "", w: 1.0, finger: 3 },
            { id: "b", label: "B", shift: "", w: 1.0, finger: 3 },
            { id: "n", label: "N", shift: "", w: 1.0, finger: 6 },
            { id: "m", label: "M", shift: "", w: 1.0, finger: 6 },
            { id: ",", label: ",", shift: "<", w: 1.0, finger: 7 },
            { id: ".", label: ".", shift: ">", w: 1.0, finger: 8 },
            { id: "/", label: "/", shift: "?", w: 1.0, finger: 9 },
            { id: "shift_r", label: "Shift ⇧", shift: "", w: 2.75, finger: 9, mod: true }
        ],
        [
            { id: "ctrl_l", label: "Ctrl", shift: "", w: 1.5, finger: -1, mod: true },
            { id: "alt_l", label: "Alt", shift: "", w: 1.5, finger: -1, mod: true },
            { id: "space", label: "Space", shift: "", w: 9.0, finger: 5, home: true },
            { id: "alt_r", label: "Alt", shift: "", w: 1.5, finger: -1, mod: true },
            { id: "ctrl_r", label: "Ctrl", shift: "", w: 1.5, finger: -1, mod: true }
        ]
    ]

    // Precomputed normalized center position (row, column index, row count,
    // xCenterUnits) of every key for exact reach-path coordinates.
    readonly property var keyGeometry: {
        const map = {}
        for (let r = 0; r < rows.length; ++r) {
            let cursor = 0.0
            const count = rows[r].length
            for (let c = 0; c < count; ++c) {
                const k = rows[r][c]
                map[k.id] = { row: r, col: c, count: count, cx: cursor + k.w / 2.0, w: k.w }
                cursor += k.w
            }
        }
        return map
    }

    function keyCenterX(keyId, totalWidth, keyGap) {
        const g = keyGeometry[keyId]
        if (!g)
            return totalWidth / 2
        const unitWidth = (totalWidth - keyGap * (g.count - 1)) / 15.0
        return g.col * keyGap + g.cx * unitWidth
    }

    function keyCenterY(keyId, rowHeight, rowGap) {
        var g = keyGeometry[keyId]
        if (!g)
            return rowHeight / 2
        return g.row * (rowHeight + rowGap) + rowHeight / 2
    }

    // Track recently pressed key for brief tactile press / error flash.
    property string flashKeyId: ""
    property bool flashCorrect: true

    onKeyEventCounterChanged: {
        if (lastKeyId !== "") {
            flashKeyId = lastKeyId
            flashCorrect = lastKeyCorrect
            flashTimer.restart()
        }
    }

    Timer {
        id: flashTimer
        interval: 190
        onTriggered: root.flashKeyId = ""
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // Finger guidance bar (respects UI layout direction for RTL languages).
        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            LayoutMirroring.enabled: root.rightToLeft
            LayoutMirroring.childrenInherit: true
            spacing: 8

            Item { Layout.fillWidth: true }

            // Shift finger pill (only when Shift is required).
            Rectangle {
                visible: root.targetNeedsShift && root.targetShiftFinger >= 0
                radius: Math.min(4, theme.radius)
                color: Qt.alpha(root.fingerColor(root.targetShiftFinger), theme.light ? 0.18 : 0.24)
                border.color: root.fingerColor(root.targetShiftFinger)
                border.width: 1
                implicitWidth: shiftHintLabel.implicitWidth + 16
                implicitHeight: 26

                Label {
                    id: shiftHintLabel
                    anchors.centerIn: parent
                    text: qsTr("%1 (Shift)").arg(root.fingerName(root.targetShiftFinger))
                    font.pixelSize: 12
                    font.bold: true
                    color: theme.foreground
                }
            }

            Label {
                visible: root.targetNeedsShift && root.targetShiftFinger >= 0
                text: "+"
                font.pixelSize: 13
                font.bold: true
                color: theme.colors.muted || theme.foreground
            }

            // Primary finger pill.
            Rectangle {
                visible: root.targetFinger >= 0
                radius: Math.min(4, theme.radius)
                color: Qt.alpha(root.fingerColor(root.targetFinger), theme.light ? 0.20 : 0.28)
                border.color: root.fingerColor(root.targetFinger)
                border.width: 1
                implicitWidth: fingerHintLabel.implicitWidth + 16
                implicitHeight: 26

                Label {
                    id: fingerHintLabel
                    objectName: "fingerHint"
                    anchors.centerIn: parent
                    text: root.fingerName(root.targetFinger)
                    font.pixelSize: 12
                    font.bold: true
                    color: theme.foreground
                }
            }

            Label {
                visible: root.targetFinger >= 0
                text: root.rightToLeft ? "←" : "→"
                font.pixelSize: 14
                color: theme.colors.muted || theme.foreground
            }

            // Target key cap pill.
            Rectangle {
                visible: root.targetDisplayChar !== ""
                radius: Math.min(4, theme.radius)
                color: theme.accent
                implicitWidth: Math.max(28, targetKeyCapLabel.implicitWidth + 16)
                implicitHeight: 26

                Label {
                    id: targetKeyCapLabel
                    objectName: "targetKeyBadge"
                    anchors.centerIn: parent
                    text: root.keyLabel(root.targetDisplayChar)
                    font.pixelSize: 12
                    font.bold: true
                    color: theme.accentForeground
                }
            }

            Item { Layout.fillWidth: true }
        }

        // Physical QWERTY keyboard stays left-to-right even in RTL locales.
        Item {
            id: keyboardFrame
            Layout.fillWidth: true
            Layout.maximumWidth: 780
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 196
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            readonly property real rowGap: 5
            readonly property real keyGap: 5
            readonly property real rowHeight: (height - rowGap * 4) / 5

            Column {
                id: rowsColumn
                anchors.fill: parent
                spacing: keyboardFrame.rowGap

                Repeater {
                    model: root.rows
                    delegate: Row {
                        id: keyRow
                        required property var modelData
                        width: keyboardFrame.width
                        height: keyboardFrame.rowHeight
                        spacing: keyboardFrame.keyGap

                        readonly property real unitWidth: (width - keyboardFrame.keyGap * (modelData.length - 1)) / 15.0

                        Repeater {
                            model: modelData
                            delegate: Rectangle {
                                id: keyCap
                                required property var modelData

                                readonly property bool isTarget: modelData.id === root.targetKeyId
                                readonly property bool isShiftTarget: root.targetNeedsShift && modelData.id === root.targetShiftKeyId
                                readonly property bool isActive: isTarget || isShiftTarget
                                readonly property bool isFlashing: root.flashKeyId === modelData.id
                                readonly property bool isHome: !!modelData.home
                                readonly property color zoneColor: root.fingerColor(modelData.finger)

                                width: Math.max(16, modelData.w * keyRow.unitWidth)
                                height: keyboardFrame.rowHeight
                                radius: Math.min(5, Math.max(theme.radius, 3))

                                color: {
                                    if (isFlashing)
                                        return root.flashCorrect ? theme.accent : (theme.colors.red || "#f7768e")
                                    if (isActive)
                                        return zoneColor
                                    if (modelData.finger >= 0)
                                        return Qt.alpha(zoneColor, theme.light ? 0.11 : 0.14)
                                    return Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.18 : 0.25)
                                }

                                border.width: isActive ? 2 : 1
                                border.color: {
                                    if (isFlashing && !root.flashCorrect)
                                        return theme.colors.red || "#f7768e"
                                    if (isActive)
                                        return theme.foreground
                                    if (isHome)
                                        return Qt.alpha(zoneColor, 0.7)
                                    return Qt.alpha(theme.colors.selection || theme.foreground, 0.45)
                                }

                                scale: isFlashing ? 0.92 : (isActive ? keyPulse.pulseScale : 1.0)
                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                                Behavior on color { ColorAnimation { duration: 110 } }

                                // Subtle finger-zone accent strip at the bottom of resting keys.
                                Rectangle {
                                    visible: keyCap.modelData.finger >= 0 && !keyCap.isActive && !keyCap.isFlashing
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 2
                                    height: 3
                                    radius: 1
                                    color: Qt.alpha(keyCap.zoneColor, 0.65)
                                }

                                // Shifted symbol legend (top-left of dual keys).
                                Label {
                                    visible: keyCap.modelData.shift !== ""
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.topMargin: 2
                                    anchors.leftMargin: 5
                                    text: keyCap.modelData.shift
                                    font.pixelSize: 9
                                    font.bold: keyCap.isTarget && root.targetNeedsShift
                                    color: keyCap.isActive || keyCap.isFlashing
                                           ? root.contrastOn(keyCap.color)
                                           : (theme.colors.muted || theme.foreground)
                                }

                                // Main key legend.
                                Label {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: keyCap.modelData.shift !== "" ? 3 : 0
                                    text: keyCap.modelData.id === "space" ? qsTr("Space") : keyCap.modelData.label
                                    font.pixelSize: keyCap.modelData.mod ? 10 : 12
                                    font.bold: keyCap.isActive || keyCap.isHome
                                    color: keyCap.isActive || keyCap.isFlashing ? root.contrastOn(keyCap.color) : theme.foreground
                                }

                                // Homing bars on F and J.
                                Rectangle {
                                    visible: !!keyCap.modelData.bump
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 5
                                    width: 10
                                    height: 2
                                    radius: 1
                                    color: keyCap.isActive ? root.contrastOn(keyCap.color) : theme.foreground
                                    opacity: 0.75
                                }
                            }
                        }
                    }
                }
            }

            // Gentle scale pulse shared by active target keys.
            QtObject {
                id: keyPulse
                property real pulseScale: 1.0
                SequentialAnimation on pulseScale {
                    loops: Animation.Infinite
                    running: root.visible && root.targetKeyId !== ""
                    NumberAnimation { to: 1.05; duration: 520; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 520; easing.type: Easing.InOutSine }
                }
            }

            // Animated reach-path overlay: glides a translucent finger bead
            // from the resting home key to the target key, fading out on
            // arrival into a ripple ring so the key legend stays readable.
            Item {
                id: reachOverlay
                anchors.fill: parent
                visible: root.targetKeyId !== "" && root.targetHomeKeyId !== ""

                readonly property real startX: root.keyCenterX(root.targetHomeKeyId, width, keyboardFrame.keyGap)
                readonly property real startY: root.keyCenterY(root.targetHomeKeyId, keyboardFrame.rowHeight, keyboardFrame.rowGap)
                readonly property real endX: root.keyCenterX(root.targetKeyId, width, keyboardFrame.keyGap)
                readonly property real endY: root.keyCenterY(root.targetKeyId, keyboardFrame.rowHeight, keyboardFrame.rowGap)
                readonly property bool hasReach: root.targetHomeKeyId !== root.targetKeyId
                readonly property color activeColor: root.fingerColor(root.targetFinger)

                // Connecting reach line between home key and target key.
                Rectangle {
                    visible: reachOverlay.hasReach
                    readonly property real dx: reachOverlay.endX - reachOverlay.startX
                    readonly property real dy: reachOverlay.endY - reachOverlay.startY
                    readonly property real len: Math.sqrt(dx * dx + dy * dy)
                    x: reachOverlay.startX
                    y: reachOverlay.startY - 1
                    width: len
                    height: 2
                    radius: 1
                    color: Qt.alpha(reachOverlay.activeColor, 0.45)
                    transformOrigin: Item.Left
                    rotation: Math.atan2(dy, dx) * 180 / Math.PI
                }

                // Subtle home-row anchor ring at the bottom edge of the home key
                // so the home key letter itself stays unobscured.
                Rectangle {
                    visible: reachOverlay.hasReach
                    x: reachOverlay.startX - 4
                    y: reachOverlay.startY + keyboardFrame.rowHeight / 2 - 7
                    width: 8
                    height: 8
                    radius: 4
                    color: theme.background
                    border.color: reachOverlay.activeColor
                    border.width: 2
                }

                // Traveling animated finger bead from home key -> target key.
                Item {
                    id: reachBead
                    property real progress: 0.0
                    property real tapRing: 0.0

                    x: reachOverlay.startX + (reachOverlay.endX - reachOverlay.startX) * progress
                    y: reachOverlay.startY + (reachOverlay.endY - reachOverlay.startY) * progress

                    // Moving bead fades out near arrival so the target letter never gets covered.
                    Rectangle {
                        visible: reachOverlay.hasReach
                        anchors.centerIn: parent
                        width: 10
                        height: 10
                        radius: 5
                        color: reachOverlay.activeColor
                        border.color: theme.foreground
                        border.width: 1.5
                        opacity: Math.max(0.0, 1.0 - reachBead.tapRing * 2.5) * 0.85
                    }

                    // Expanding tap ripple around the target key on arrival.
                    Rectangle {
                        anchors.centerIn: parent
                        width: 18 + reachBead.tapRing * 24
                        height: width
                        radius: width / 2
                        color: "transparent"
                        border.color: reachOverlay.activeColor
                        border.width: 2
                        opacity: (1.0 - reachBead.tapRing) * 0.8
                    }

                    SequentialAnimation {
                        id: reachAnim
                        loops: Animation.Infinite
                        running: root.visible && root.targetKeyId !== ""

                        ScriptAction {
                            script: {
                                reachBead.progress = reachOverlay.hasReach ? 0.0 : 1.0
                                reachBead.tapRing = 0.0
                            }
                        }
                        NumberAnimation {
                            target: reachBead
                            property: "progress"
                            to: 1.0
                            duration: reachOverlay.hasReach ? 520 : 10
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: reachBead
                            property: "tapRing"
                            from: 0.0
                            to: 1.0
                            duration: 560
                            easing.type: Easing.OutQuad
                        }
                        PauseAnimation { duration: 260 }
                    }
                }
            }
        }

        // Animated Left & Right Hands diagram showing resting home keys and
        // lifting whichever finger(s) press the next character.
        Item {
            id: handsRow
            Layout.fillWidth: true
            Layout.maximumWidth: 640
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 82
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true

            readonly property var leftFingers: [
                { finger: 0, home: "A", h: 42 },
                { finger: 1, home: "S", h: 52 },
                { finger: 2, home: "D", h: 58 },
                { finger: 3, home: "F", h: 52 },
                { finger: 4, home: "␣", h: 34, thumb: true }
            ]

            readonly property var rightFingers: [
                { finger: 5, home: "␣", h: 34, thumb: true },
                { finger: 6, home: "J", h: 52 },
                { finger: 7, home: "K", h: 58 },
                { finger: 8, home: "L", h: 52 },
                { finger: 9, home: ";", h: 42 }
            ]

            RowLayout {
                anchors.fill: parent
                spacing: 36

                // Left hand
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        spacing: 7

                        Repeater {
                            model: handsRow.leftFingers
                            delegate: Item {
                                id: lf
                                required property var modelData
                                readonly property bool primary: root.targetFinger === modelData.finger
                                readonly property bool shifting: root.targetNeedsShift && root.targetShiftFinger === modelData.finger
                                readonly property bool active: primary || shifting
                                readonly property color zone: root.fingerColor(modelData.finger)

                                width: modelData.thumb ? 34 : 28
                                height: 74

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: lf.active ? 12 : 0
                                    width: parent.width
                                    height: lf.modelData.h
                                    radius: width / 2
                                    color: lf.active ? lf.zone : Qt.alpha(lf.zone, theme.light ? 0.16 : 0.22)
                                    border.color: lf.active ? theme.foreground : Qt.alpha(lf.zone, 0.75)
                                    border.width: lf.active ? 2 : 1

                                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    // Fingernail / active tip indicator
                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        width: parent.width - 10
                                        height: 8
                                        radius: 4
                                        color: lf.active ? root.contrastOn(lf.zone) : Qt.alpha(theme.foreground, 0.2)
                                        opacity: lf.active ? 0.85 : 0.5
                                    }

                                    Label {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 6
                                        text: lf.shifting ? "⇧" : lf.modelData.home
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: lf.active ? root.contrastOn(lf.zone) : theme.foreground
                                    }
                                }
                            }
                        }
                    }
                }

                // Right hand
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        spacing: 7

                        Repeater {
                            model: handsRow.rightFingers
                            delegate: Item {
                                id: rf
                                required property var modelData
                                readonly property bool primary: root.targetFinger === modelData.finger
                                readonly property bool shifting: root.targetNeedsShift && root.targetShiftFinger === modelData.finger
                                readonly property bool active: primary || shifting
                                readonly property color zone: root.fingerColor(modelData.finger)

                                width: modelData.thumb ? 34 : 28
                                height: 74

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: rf.active ? 12 : 0
                                    width: parent.width
                                    height: rf.modelData.h
                                    radius: width / 2
                                    color: rf.active ? rf.zone : Qt.alpha(rf.zone, theme.light ? 0.16 : 0.22)
                                    border.color: rf.active ? theme.foreground : Qt.alpha(rf.zone, 0.75)
                                    border.width: rf.active ? 2 : 1

                                    Behavior on anchors.bottomMargin { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Rectangle {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.top: parent.top
                                        anchors.topMargin: 4
                                        width: parent.width - 10
                                        height: 8
                                        radius: 4
                                        color: rf.active ? root.contrastOn(rf.zone) : Qt.alpha(theme.foreground, 0.2)
                                        opacity: rf.active ? 0.85 : 0.5
                                    }

                                    Label {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 6
                                        text: rf.shifting ? "⇧" : rf.modelData.home
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: rf.active ? root.contrastOn(rf.zone) : theme.foreground
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
