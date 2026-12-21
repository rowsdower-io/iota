import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 980
    height: 700
    minimumWidth: 720
    minimumHeight: 560
    visible: true
    title: "Iota"
    color: theme.background

    Material.theme: theme.light ? Material.Light : Material.Dark
    Material.accent: theme.accent
    Material.background: theme.background
    Material.foreground: theme.foreground

    readonly property bool rightToLeft: Qt.application.layoutDirection === Qt.RightToLeft
    // 0 = Typing practice, 1 = Progress dashboard.
    property int viewMode: 0
    readonly property bool modalOpen: help.opened || bookDialog.opened || modeDialog.opened || userDialog.opened

    function modeName(mode) {
        switch (mode) {
        case 0: return qsTr("Scripture")
        case 1: return qsTr("Short Verses")
        case 2: return qsTr("Home Row Focus")
        case 3: return qsTr("Smooth Flow")
        case 4: return qsTr("Punctuation & Capitals")
        case 5: return qsTr("Psalms & Proverbs")
        default: return qsTr("Scripture")
        }
    }

    function escapeHtml(text) {
        return text
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
    }

    // Renders the current verse with correctly typed characters in foreground,
    // mistyped characters highlighted in red (requiring Backspace to fix), the
    // active target character highlighted in accent, and remaining characters
    // in muted color.
    function formattedVerse() {
        const verse = backend.verseText
        if (!verse)
            return ""
        const typed = backend.typedText
        const pos = typed.length
        const fg = theme.foreground.toString()
        const muted = (theme.colors.muted || theme.foreground).toString()
        const accent = theme.accent.toString()
        const accentFg = theme.accentForeground.toString()
        const err = (theme.colors.red || "#f7768e").toString()
        const errBg = Qt.alpha(theme.colors.red || "#f7768e", theme.light ? 0.22 : 0.28).toString()

        let html = ""
        let i = 0
        while (i < pos && i < verse.length) {
            const ok = typed.charAt(i) === verse.charAt(i)
            let chunk = ""
            while (i < pos && i < verse.length && (typed.charAt(i) === verse.charAt(i)) === ok) {
                const expectedChar = verse.charAt(i)
                const typedChar = typed.charAt(i)
                if (!ok && expectedChar === " ") {
                    chunk += escapeHtml(typedChar)
                } else {
                    chunk += escapeHtml(expectedChar)
                }
                ++i
            }
            if (ok) {
                html += "<span style=\"color:" + fg + ";\">" + chunk + "</span>"
            } else {
                html += "<span style=\"color:" + err + "; background-color:" + errBg + "; text-decoration:underline;\">" + chunk + "</span>"
            }
        }

        if (backend.completed || pos >= verse.length) {
            return html
        }

        const currentChar = verse.charAt(pos)
        const currentShown = currentChar === " " ? "&nbsp;" : escapeHtml(currentChar)
        const cursorBg = (errorFlash.active || backend.hasError) ? err : accent
        const cursorFg = (errorFlash.active || backend.hasError) ? "#ffffff" : accentFg
        const rest = escapeHtml(verse.slice(pos + 1))

        return html
            + "<span style=\"background-color:" + cursorBg + "; color:" + cursorFg + ";\">" + currentShown + "</span>"
            + "<span style=\"color:" + muted + ";\">" + rest + "</span>"
    }

    // Typing apps keep bare keys for typing, so window commands use Ctrl or F1.
    Shortcut { sequence: "F1"; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Ctrl+?"; onActivated: help.opened ? help.close() : help.open() }
    Shortcut { sequence: "Ctrl+U"; onActivated: userDialog.opened ? userDialog.close() : userDialog.open() }
    Shortcut { sequence: "Ctrl+G"; enabled: !win.modalOpen; onActivated: { win.viewMode = win.viewMode === 0 ? 1 : 0; if (win.viewMode === 0) typingArea.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+B"; enabled: !userDialog.opened; onActivated: bookDialog.opened ? bookDialog.close() : bookDialog.open() }
    Shortcut { sequence: "Ctrl+M"; enabled: !userDialog.opened; onActivated: modeDialog.opened ? modeDialog.close() : modeDialog.open() }
    Shortcut { sequence: "Ctrl+N"; enabled: !win.modalOpen && win.viewMode === 0; onActivated: backend.nextVerse() }
    Shortcut { sequence: "Ctrl+Right"; enabled: !win.modalOpen && win.viewMode === 0; onActivated: backend.nextVerse() }
    Shortcut { sequence: "Ctrl+P"; enabled: !win.modalOpen && win.viewMode === 0; onActivated: backend.previousVerse() }
    Shortcut { sequence: "Ctrl+Left"; enabled: !win.modalOpen && win.viewMode === 0; onActivated: backend.previousVerse() }
    Shortcut { sequence: "Ctrl+R"; enabled: !win.modalOpen && win.viewMode === 0; onActivated: backend.randomVerse() }
    Shortcut { sequence: "Escape"; enabled: !win.modalOpen && win.viewMode === 1; onActivated: { win.viewMode = 0; typingArea.forceActiveFocus() } }
    Shortcut { sequence: "Ctrl+Q"; onActivated: Qt.quit() }

    // Brief visual flash when the user presses the wrong key.
    Timer {
        id: errorFlash
        property bool active: false
        interval: 220
        onTriggered: active = false
    }

    Connections {
        target: backend
        function onKeyEventCounterChanged() {
            if (!backend.lastKeyCorrect) {
                errorFlash.active = true
                errorFlash.restart()
            } else {
                errorFlash.active = false
            }
        }
    }

    // Right-to-left languages mirror the chrome; the English verse and physical
    // QWERTY keyboard opt out locally.
    Item {
        id: typingArea
        objectName: "typingArea"
        anchors.fill: parent
        focus: true
        LayoutMirroring.enabled: win.rightToLeft
        LayoutMirroring.childrenInherit: true

        Keys.onPressed: function(event) {
            if (win.modalOpen || win.viewMode !== 0)
                return
            if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) {
                event.accepted = false
                return
            }
            if (event.key === Qt.Key_Backspace) {
                backend.backspace()
                event.accepted = true
                return
            }
            if (event.key === Qt.Key_Tab) {
                backend.restartVerse()
                event.accepted = true
                return
            }
            if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && backend.completed) {
                backend.nextVerse()
                event.accepted = true
                return
            }
            if (event.text.length > 0) {
                const code = event.text.charCodeAt(0)
                if (code >= 32 && code < 127) {
                    backend.typeText(event.text)
                    event.accepted = true
                }
            }
        }

        StackLayout {
            anchors.fill: parent
            currentIndex: win.viewMode

            // Page 0: Typing practice stage + animated QWERTY keyboard.
            Item {
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    // Top bar: user & passage navigation on the left, live metrics & progress on the right.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Button {
                            id: userButton
                            objectName: "userButton"
                            text: backend.activeUserName
                            highlighted: true
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            onClicked: userDialog.open()
                            contentItem: Label {
                                text: userButton.text
                                font: userButton.font
                                color: theme.accentForeground
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        Button {
                            id: bookButton
                            objectName: "bookButton"
                            text: backend.verseReference !== "" ? backend.verseReference : qsTr("Books")
                            flat: true
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            onClicked: bookDialog.open()
                        }

                        Button {
                            id: modeButton
                            objectName: "modeButton"
                            text: win.modeName(backend.practiceMode)
                            flat: true
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            onClicked: modeDialog.open()
                        }

                        ToolButton {
                            objectName: "prevButton"
                            text: win.rightToLeft ? "→" : "←"
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Previous verse")
                            onClicked: backend.previousVerse()
                        }

                        ToolButton {
                            objectName: "nextButton"
                            text: win.rightToLeft ? "←" : "→"
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Next verse")
                            onClicked: backend.nextVerse()
                        }

                        ToolButton {
                            objectName: "randomButton"
                            text: qsTr("Random")
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            onClicked: backend.randomVerse()
                        }

                        Item { Layout.fillWidth: true }

                        // Live stats
                        RowLayout {
                            spacing: 14

                            Label {
                                objectName: "wpmLabel"
                                text: {
                                    const _lang = translator.language
                                    return qsTr("%1 WPM").arg(backend.wpm.toLocaleString(Qt.locale(), 'f', 0))
                                }
                                font.pixelSize: 13
                                font.bold: true
                                color: theme.accent
                            }

                            Label {
                                objectName: "accuracyLabel"
                                text: {
                                    const _lang = translator.language
                                    return qsTr("%1% accuracy").arg(backend.accuracy.toLocaleString(Qt.locale(), 'f', 0))
                                }
                                font.pixelSize: 13
                                color: backend.errorCount > 0 ? (theme.colors.red || theme.foreground) : theme.foreground
                            }

                            Button {
                                id: progressButton
                                objectName: "progressButton"
                                text: {
                                    const _lang = translator.language
                                    return qsTr("Progress (%1/%2)")
                                        .arg(backend.todayVerses.toLocaleString(Qt.locale(), 'f', 0))
                                        .arg(backend.dailyGoal.toLocaleString(Qt.locale(), 'f', 0))
                                }
                                flat: true
                                Material.roundedScale: theme.radius
                                focusPolicy: Qt.NoFocus
                                onClicked: win.viewMode = 1
                            }
                        }

                        ToolButton {
                            objectName: "helpButton"
                            text: "?"
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            ToolTip.visible: hovered
                            ToolTip.text: qsTr("Show or hide the shortcuts")
                            onClicked: help.opened ? help.close() : help.open()
                        }
                    }

                    // Center typing stage: either an error report if BSB failed to load,
                    // or the active Berean Standard Bible verse with live progress.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: theme.radius
                        color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.10 : 0.16)
                        border.color: (errorFlash.active || backend.hasError)
                                      ? (theme.colors.red || "#f7768e")
                                      : Qt.alpha(theme.colors.selection || theme.foreground, 0.45)
                        border.width: (errorFlash.active || backend.hasError) ? 2 : 1

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 28
                            spacing: 14

                            // Error fallback (never silently hide a load error).
                            Label {
                                visible: !backend.loaded
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                text: qsTr("Could not load the Berean Standard Bible: %1").arg(backend.errorMessage)
                                color: theme.colors.red || theme.foreground
                                font.pixelSize: 16
                            }

                            // Reference header & position inside the current mode.
                            RowLayout {
                                visible: backend.loaded
                                Layout.fillWidth: true
                                spacing: 12

                                Label {
                                    objectName: "verseReference"
                                    text: backend.verseReference
                                    font.pixelSize: 15
                                    font.bold: true
                                    color: theme.accent
                                }

                                Label {
                                    text: "·  " + qsTr("Berean Standard Bible")
                                    font.pixelSize: 12
                                    color: theme.colors.muted || theme.foreground
                                }

                                Item { Layout.fillWidth: true }

                                Label {
                                    objectName: "doneLabel"
                                    text: qsTr("%Ln verses", "", backend.versesCompleted)
                                    font.pixelSize: 12
                                    color: theme.colors.muted || theme.foreground
                                }

                                Label {
                                    text: {
                                        const _lang = translator.language
                                        return "·  " + qsTr("%1 / %2")
                                            .arg(backend.currentVersePosition.toLocaleString(Qt.locale(), 'f', 0))
                                            .arg(backend.totalVersesInMode.toLocaleString(Qt.locale(), 'f', 0))
                                    }
                                    font.pixelSize: 12
                                    color: theme.colors.muted || theme.foreground
                                }
                            }

                            Item { Layout.fillHeight: true; visible: backend.loaded }

                            // The English BSB verse stays left-to-right even in RTL locales.
                            Label {
                                id: verseDisplay
                                objectName: "verseDisplay"
                                visible: backend.loaded
                                Layout.fillWidth: true
                                Layout.maximumWidth: 840
                                Layout.alignment: Qt.AlignHCenter
                                LayoutMirroring.enabled: false
                                horizontalAlignment: Text.AlignLeft
                                textFormat: Text.RichText
                                wrapMode: Text.Wrap
                                lineHeight: 1.45
                                font.pixelSize: backend.verseText.length > 180 ? 20 : 25
                                text: win.formattedVerse()
                            }

                            Item { Layout.fillHeight: true; visible: backend.loaded }

                            // Completion / status bar inside the verse card.
                            RowLayout {
                                visible: backend.loaded
                                Layout.fillWidth: true
                                spacing: 12

                                // Thin progress bar across the verse
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 4
                                    radius: Math.min(2, theme.radius)
                                    color: Qt.alpha(theme.colors.selection || theme.foreground, 0.35)

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        radius: parent.radius
                                        width: backend.verseText.length > 0
                                               ? parent.width * (backend.cursorIndex / backend.verseText.length)
                                               : 0
                                        color: backend.completed
                                               ? (theme.colors.green || theme.accent)
                                               : (backend.hasError ? (theme.colors.red || theme.accent) : theme.accent)
                                        Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
                                    }
                                }

                                Label {
                                    objectName: "statusHint"
                                    visible: !backend.completed
                                    text: backend.hasError
                                          ? qsTr("Backspace to fix mistakes")
                                          : (backend.cursorIndex === 0
                                             ? qsTr("Start typing to begin")
                                             : qsTr("Tab to restart"))
                                    font.pixelSize: 12
                                    font.bold: backend.hasError
                                    color: backend.hasError ? (theme.colors.red || theme.foreground) : (theme.colors.muted || theme.foreground)
                                }

                                Button {
                                    id: nextVerseButton
                                    objectName: "nextVerseButton"
                                    visible: backend.completed
                                    text: qsTr("Next verse (Enter)")
                                    highlighted: true
                                    Material.roundedScale: theme.radius
                                    focusPolicy: Qt.NoFocus
                                    onClicked: backend.nextVerse()
                                    contentItem: Label {
                                        text: nextVerseButton.text
                                        font: nextVerseButton.font
                                        color: theme.accentForeground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }

                    // Bottom animated QWERTY keyboard and finger-placement guide.
                    KeyboardGuide {
                        id: keyboardGuide
                        objectName: "keyboardGuide"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 332
                        visible: backend.loaded
                        targetKeyId: backend.targetKeyId
                        targetDisplayChar: backend.targetDisplayChar
                        targetFinger: backend.targetFinger
                        targetNeedsShift: backend.targetNeedsShift
                        targetShiftKeyId: backend.targetShiftKeyId
                        targetShiftFinger: backend.targetShiftFinger
                        targetHomeKeyId: backend.targetHomeKeyId
                        lastKeyId: backend.lastKeyId
                        lastKeyCorrect: backend.lastKeyCorrect
                        keyEventCounter: backend.keyEventCounter
                        completed: backend.completed
                        rightToLeft: win.rightToLeft
                    }
                }
            }

            // Page 1: Per-user progress dashboard with charts and daily goals.
            ProgressView {
                id: progressView
                objectName: "progressView"
                rightToLeft: win.rightToLeft
                onBackRequested: {
                    win.viewMode = 0
                    typingArea.forceActiveFocus()
                }
                onManageUsersRequested: userDialog.open()
            }
        }
    }

    // Passwordless User Switcher & Manager Popup.
    Popup {
        id: userDialog
        objectName: "userDialog"
        anchors.centerIn: Overlay.overlay
        width: 480
        height: 430
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }

        property int deleteConfirmIndex: -1

        onOpened: {
            deleteConfirmIndex = -1
            newUserField.text = ""
            newUserField.forceActiveFocus()
        }
        onClosed: {
            deleteConfirmIndex = -1
            typingArea.forceActiveFocus()
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 12
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Switch or add user")
                font.pixelSize: 16
                font.bold: true
            }

            ListView {
                id: userList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: backend.users
                spacing: 6

                delegate: Rectangle {
                    id: userRow
                    required property int index
                    required property var modelData
                    width: ListView.view.width
                    height: 54
                    radius: Math.min(4, theme.radius)
                    color: modelData.active
                           ? theme.accent
                           : Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            backend.selectUser(userRow.index)
                            userDialog.close()
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Label {
                                Layout.fillWidth: true
                                text: userRow.modelData.name
                                font.pixelSize: 14
                                font.bold: true
                                elide: Text.ElideRight
                                color: userRow.modelData.active ? theme.accentForeground : theme.foreground
                            }

                            Label {
                                Layout.fillWidth: true
                                text: {
                                    const _lang = translator.language
                                    return qsTr("%1/%2 today · %3 WPM avg")
                                        .arg(Number(userRow.modelData.todayVerses).toLocaleString(Qt.locale(), 'f', 0))
                                        .arg(Number(userRow.modelData.dailyGoal).toLocaleString(Qt.locale(), 'f', 0))
                                        .arg(Number(userRow.modelData.averageWpm).toLocaleString(Qt.locale(), 'f', 0))
                                }
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                color: userRow.modelData.active
                                       ? theme.accentForeground
                                       : (theme.colors.muted || theme.foreground)
                            }
                        }

                        ToolButton {
                            id: removeUserBtn
                            objectName: "removeUserButton_" + userRow.index
                            visible: backend.users.length > 1
                            readonly property bool confirming: userDialog.deleteConfirmIndex === userRow.index
                            text: confirming ? qsTr("Remove?") : "×"
                            leftPadding: confirming ? 10 : 6
                            rightPadding: confirming ? 10 : 6
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            background: Rectangle {
                                radius: Math.min(4, theme.radius)
                                color: removeUserBtn.confirming
                                       ? (userRow.modelData.active ? theme.background : (theme.colors.red || "#f7768e"))
                                       : "transparent"
                                border.width: removeUserBtn.confirming ? 1 : 0
                                border.color: removeUserBtn.confirming
                                              ? (theme.colors.red || theme.foreground)
                                              : "transparent"
                            }
                            contentItem: Label {
                                text: removeUserBtn.text
                                font.pixelSize: removeUserBtn.confirming ? 12 : 15
                                font.bold: removeUserBtn.confirming
                                color: {
                                    if (removeUserBtn.confirming) {
                                        if (userRow.modelData.active)
                                            return theme.colors.red || theme.foreground
                                        const r = theme.colors.red || Qt.color("#f7768e")
                                        return (0.299 * r.r + 0.587 * r.g + 0.114 * r.b) > 0.55 ? "#111111" : "#ffffff"
                                    }
                                    return userRow.modelData.active ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                                }
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                            onClicked: {
                                if (userDialog.deleteConfirmIndex === userRow.index) {
                                    backend.deleteUser(userRow.index)
                                    userDialog.deleteConfirmIndex = -1
                                } else {
                                    userDialog.deleteConfirmIndex = userRow.index
                                }
                            }
                        }
                    }
                }
            }

            // Add new user row (no password required).
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                TextField {
                    id: newUserField
                    objectName: "newUserField"
                    Layout.fillWidth: true
                    placeholderText: qsTr("New user name")
                    Material.roundedScale: theme.radius
                    onAccepted: {
                        if (backend.addUser(newUserField.text)) {
                            userDialog.close()
                        }
                    }
                }

                Button {
                    id: addUserButton
                    objectName: "addUserButton"
                    text: qsTr("Add")
                    highlighted: true
                    enabled: newUserField.text.trim().length > 0
                    Material.roundedScale: theme.radius
                    focusPolicy: Qt.NoFocus
                    onClicked: {
                        if (backend.addUser(newUserField.text)) {
                            userDialog.close()
                        }
                    }
                    contentItem: Label {
                        text: addUserButton.text
                        font: addUserButton.font
                        color: addUserButton.enabled ? theme.accentForeground : theme.foreground
                        opacity: addUserButton.enabled ? 1.0 : 0.45
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    // Book & Chapter picker dialog.
    Popup {
        id: bookDialog
        objectName: "bookDialog"
        anchors.centerIn: Overlay.overlay
        width: 560
        height: 420
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }

        property int pickedBook: 0

        onOpened: {
            pickedBook = backend.currentBookIndex
            bookList.currentIndex = pickedBook
            bookList.positionViewAtIndex(pickedBook, ListView.Center)
        }
        onClosed: typingArea.forceActiveFocus()

        ColumnLayout {
            anchors.fill: parent
            spacing: 12
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Choose passage")
                font.pixelSize: 16
                font.bold: true
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 16

                // Books list
                Rectangle {
                    Layout.preferredWidth: 210
                    Layout.fillHeight: true
                    radius: Math.min(4, theme.radius)
                    color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)

                    ListView {
                        id: bookList
                        anchors.fill: parent
                        anchors.margins: 6
                        clip: true
                        model: backend.books
                        spacing: 2
                        delegate: Rectangle {
                            required property int index
                            required property var modelData
                            width: ListView.view.width
                            height: 34
                            radius: Math.min(4, theme.radius)
                            color: bookDialog.pickedBook === index ? theme.accent : "transparent"

                            Label {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.name
                                elide: Text.ElideRight
                                color: bookDialog.pickedBook === index ? theme.accentForeground : theme.foreground
                                font.bold: bookDialog.pickedBook === index
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: bookDialog.pickedBook = index
                            }
                        }
                    }
                }

                // Chapters grid for the picked book
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 8

                    Label {
                        text: qsTr("Chapter")
                        font.pixelSize: 13
                        font.bold: true
                        color: theme.colors.muted || theme.foreground
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: chapterFlow.implicitHeight

                        Flow {
                            id: chapterFlow
                            width: parent.width
                            spacing: 6

                            Repeater {
                                model: backend.books.length > bookDialog.pickedBook
                                       ? backend.books[bookDialog.pickedBook].chapters
                                       : 0
                                delegate: Button {
                                    id: chapterBtn
                                    required property int index
                                    readonly property bool isCurrent: bookDialog.pickedBook === backend.currentBookIndex
                                                                      && (index + 1) === backend.currentChapter
                                    width: 46
                                    height: 34
                                    text: {
                                        const _lang = translator.language
                                        return (index + 1).toLocaleString(Qt.locale(), 'f', 0)
                                    }
                                    highlighted: isCurrent
                                    flat: !isCurrent
                                    Material.roundedScale: theme.radius
                                    focusPolicy: Qt.NoFocus
                                    onClicked: {
                                        backend.selectPassage(bookDialog.pickedBook, index + 1)
                                        win.viewMode = 0
                                        bookDialog.close()
                                    }
                                    contentItem: Label {
                                        text: chapterBtn.text
                                        font: chapterBtn.font
                                        color: chapterBtn.isCurrent ? theme.accentForeground : theme.foreground
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Practice mode picker dialog.
    Popup {
        id: modeDialog
        objectName: "modeDialog"
        anchors.centerIn: Overlay.overlay
        width: 420
        modal: true
        focus: true
        padding: 20
        Material.roundedScale: theme.radius
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }
        onClosed: typingArea.forceActiveFocus()

        ColumnLayout {
            width: parent.width
            spacing: 6
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Practice mode")
                font.pixelSize: 16
                font.bold: true
                Layout.bottomMargin: 6
            }

            Repeater {
                model: [
                    { id: 0, title: qsTr("Scripture"), desc: qsTr("All Berean Standard Bible verses in order") },
                    { id: 1, title: qsTr("Short Verses"), desc: qsTr("Brief verses for quick typing rounds") },
                    { id: 2, title: qsTr("Home Row Focus"), desc: qsTr("Verses rich in home-row letters (A–L)") },
                    { id: 3, title: qsTr("Smooth Flow"), desc: qsTr("Moderate length with light punctuation") },
                    { id: 4, title: qsTr("Punctuation & Capitals"), desc: qsTr("Drills Shift keys, quotes, and symbols") },
                    { id: 5, title: qsTr("Psalms & Proverbs"), desc: qsTr("Wisdom and poetry selections") }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: backend.practiceMode === modelData.id
                    Layout.fillWidth: true
                    implicitHeight: 54
                    radius: Math.min(4, theme.radius)
                    color: selected ? theme.accent : Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 6
                        anchors.bottomMargin: 6
                        spacing: 2

                        Label {
                            Layout.fillWidth: true
                            text: modelData.title
                            font.pixelSize: 13
                            font.bold: true
                            color: selected ? theme.accentForeground : theme.foreground
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.desc
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            color: selected ? theme.accentForeground : (theme.colors.muted || theme.foreground)
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: {
                            backend.setPracticeMode(modelData.id)
                            win.viewMode = 0
                            modeDialog.close()
                        }
                    }
                }
            }
        }
    }

    // Keyboard shortcuts overlay.
    Popup {
        id: help
        objectName: "help"
        anchors.centerIn: Overlay.overlay
        modal: true
        focus: true
        padding: 24
        background: Rectangle {
            color: theme.background
            border.color: theme.colors.selection
            radius: theme.radius
        }
        onClosed: typingArea.forceActiveFocus()

        ColumnLayout {
            spacing: 8
            LayoutMirroring.enabled: win.rightToLeft
            LayoutMirroring.childrenInherit: true

            Label {
                text: qsTr("Keyboard shortcuts")
                font.pixelSize: 16
                font.bold: true
                Layout.bottomMargin: 6
            }

            Repeater {
                model: [
                    { keys: "Enter", action: qsTr("Next verse after completing one") },
                    { keys: "Tab", action: qsTr("Restart the current verse") },
                    { keys: "Ctrl+U", action: qsTr("Switch or add user") },
                    { keys: "Ctrl+G", action: qsTr("Show progress and graphs") },
                    { keys: "Ctrl+N", action: qsTr("Next verse") },
                    { keys: "Ctrl+P", action: qsTr("Previous verse") },
                    { keys: "Ctrl+R", action: qsTr("Random verse") },
                    { keys: "Ctrl+B", action: qsTr("Choose passage") },
                    { keys: "Ctrl+M", action: qsTr("Practice mode") },
                    { keys: "F1", action: qsTr("Show or hide the shortcuts") },
                    { keys: "Ctrl+Q", action: qsTr("Quit") }
                ]
                delegate: RowLayout {
                    required property var modelData
                    spacing: 24

                    Label {
                        Layout.preferredWidth: 80
                        text: modelData.keys
                        color: theme.accent
                        font.bold: true
                    }
                    Label { text: modelData.action }
                }
            }
        }
    }
}
