import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Full-window student progress dashboard: quick profile switcher, daily goal
// controls, summary metrics, WPM/accuracy/daily charts, and recent verse log.
Item {
    id: view

    required property bool rightToLeft
    signal backRequested()
    signal manageUsersRequested()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        // Top header: Back button, quick student profile chips, daily goal control.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Button {
                id: backButton
                objectName: "backToTypingButton"
                text: qsTr("Back to typing")
                highlighted: true
                Material.roundedScale: theme.radius
                focusPolicy: Qt.NoFocus
                onClicked: view.backRequested()
                contentItem: Label {
                    text: backButton.text
                    font: backButton.font
                    color: theme.accentForeground
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            // Quick student switcher strip so parents/teachers can inspect each child.
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                clip: true
                contentWidth: userChipsRow.implicitWidth
                contentHeight: height

                Row {
                    id: userChipsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Repeater {
                        model: backend.users
                        delegate: Button {
                            id: chipBtn
                            required property int index
                            required property var modelData
                            text: modelData.name
                            highlighted: modelData.active
                            flat: !modelData.active
                            Material.roundedScale: theme.radius
                            focusPolicy: Qt.NoFocus
                            onClicked: backend.selectUser(index)
                            contentItem: Label {
                                text: chipBtn.text
                                font: chipBtn.font
                                color: chipBtn.modelData.active ? theme.accentForeground : theme.foreground
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }

            // Daily verse goal stepper for the active student.
            RowLayout {
                spacing: 4

                Label {
                    text: qsTr("Daily goal:")
                    font.pixelSize: 12
                    color: theme.colors.muted || theme.foreground
                }

                ToolButton {
                    objectName: "goalMinusButton"
                    text: "−"
                    Material.roundedScale: theme.radius
                    focusPolicy: Qt.NoFocus
                    enabled: backend.dailyGoal > 1
                    onClicked: backend.setDailyGoal(Math.max(1, backend.dailyGoal - 5))
                }

                Label {
                    objectName: "goalValueLabel"
                    text: {
                        const _lang = translator.language
                        return backend.dailyGoal.toLocaleString(Qt.locale(), 'f', 0)
                    }
                    font.pixelSize: 13
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    Layout.minimumWidth: 24
                }

                ToolButton {
                    objectName: "goalPlusButton"
                    text: "+"
                    Material.roundedScale: theme.radius
                    focusPolicy: Qt.NoFocus
                    onClicked: backend.setDailyGoal(Math.min(200, backend.dailyGoal + 5))
                }
            }

            Button {
                objectName: "manageUsersButton"
                text: qsTr("Users")
                flat: true
                Material.roundedScale: theme.radius
                focusPolicy: Qt.NoFocus
                onClicked: view.manageUsersRequested()
            }
        }

        // Summary metric cards.
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            // Today's verses vs daily goal
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                radius: theme.radius
                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
                border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 4

                    Label {
                        text: qsTr("Today")
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }

                    Label {
                        objectName: "todaySummary"
                        text: {
                            const _lang = translator.language
                            return qsTr("%1 / %2")
                                .arg(backend.todayVerses.toLocaleString(Qt.locale(), 'f', 0))
                                .arg(backend.dailyGoal.toLocaleString(Qt.locale(), 'f', 0))
                        }
                        font.pixelSize: 22
                        font.bold: true
                        color: backend.todayVerses >= backend.dailyGoal
                               ? (theme.colors.green || theme.accent)
                               : theme.accent
                    }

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
                            width: parent.width * Math.min(1.0, backend.dailyGoal > 0 ? backend.todayVerses / backend.dailyGoal : 0)
                            color: backend.todayVerses >= backend.dailyGoal
                                   ? (theme.colors.green || theme.accent)
                                   : theme.accent
                        }
                    }
                }
            }

            // Average & Best WPM
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                radius: theme.radius
                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
                border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 2

                    Label {
                        text: qsTr("Average WPM")
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }

                    Label {
                        objectName: "avgWpmSummary"
                        text: {
                            const _lang = translator.language
                            return backend.averageWpm.toLocaleString(Qt.locale(), 'f', 0)
                        }
                        font.pixelSize: 22
                        font.bold: true
                        color: theme.foreground
                    }

                    Label {
                        text: {
                            const _lang = translator.language
                            return qsTr("Best: %1 WPM").arg(backend.bestWpm.toLocaleString(Qt.locale(), 'f', 0))
                        }
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }
                }
            }

            // Average Accuracy
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                radius: theme.radius
                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
                border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 2

                    Label {
                        text: qsTr("Average accuracy")
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }

                    Label {
                        objectName: "avgAccuracySummary"
                        text: {
                            const _lang = translator.language
                            return qsTr("%1%").arg(backend.averageAccuracy.toLocaleString(Qt.locale(), 'f', 0))
                        }
                        font.pixelSize: 22
                        font.bold: true
                        color: theme.colors.green || theme.foreground
                    }

                    Label {
                        text: qsTr("Across completed verses")
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }

            // Total verses & day streak
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 84
                radius: theme.radius
                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
                border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 2

                    Label {
                        text: qsTr("Total verses")
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }

                    Label {
                        objectName: "totalVersesSummary"
                        text: {
                            const _lang = translator.language
                            return backend.versesCompleted.toLocaleString(Qt.locale(), 'f', 0)
                        }
                        font.pixelSize: 22
                        font.bold: true
                        color: theme.foreground
                    }

                    Label {
                        text: qsTr("%Ln day streak", "", backend.streakDays)
                        font.pixelSize: 11
                        color: theme.colors.muted || theme.foreground
                    }
                }
            }
        }

        // Row 1 of charts: WPM over time + Accuracy over time.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            ProgressChart {
                objectName: "wpmChart"
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: qsTr("WPM over time")
                chartType: "line"
                series: backend.wpmSeries
                seriesColor: theme.accent
            }

            ProgressChart {
                objectName: "accuracyChart"
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: qsTr("Accuracy over time")
                chartType: "line"
                series: backend.accuracySeries
                seriesColor: theme.colors.green || theme.accent
                unitSuffix: "%"
                minY: 0
                maxY: 100
            }
        }

        // Row 2: Daily verses bar chart + Recent verses log.
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            ProgressChart {
                objectName: "dailyChart"
                Layout.fillWidth: true
                Layout.preferredWidth: 3
                Layout.fillHeight: true
                title: qsTr("Verses per day (last 14 days)")
                chartType: "bar"
                series: backend.dailySeries
                seriesColor: theme.colors.blue || theme.accent
                goalValue: backend.dailyGoal
            }

            // Recent sessions log
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 2
                Layout.fillHeight: true
                radius: theme.radius
                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
                border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
                border.width: 1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    Label {
                        text: qsTr("Recent verses")
                        font.pixelSize: 13
                        font.bold: true
                        color: theme.foreground
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            id: recentList
                            anchors.fill: parent
                            clip: true
                            model: backend.recentSessions
                            spacing: 4
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width
                                height: 30
                                radius: Math.min(4, theme.radius)
                                color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.16)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    Label {
                                        Layout.fillWidth: true
                                        text: modelData.reference
                                        font.pixelSize: 12
                                        elide: Text.ElideRight
                                    }

                                    Label {
                                        text: {
                                            const _lang = translator.language
                                            return qsTr("%1 WPM").arg(Number(modelData.wpm).toLocaleString(Qt.locale(), 'f', 0))
                                        }
                                        font.pixelSize: 11
                                        font.bold: true
                                        color: theme.accent
                                    }

                                    Label {
                                        text: {
                                            const _lang = translator.language
                                            return qsTr("%1%").arg(Number(modelData.accuracy).toLocaleString(Qt.locale(), 'f', 0))
                                        }
                                        font.pixelSize: 11
                                        color: Number(modelData.accuracy) >= 95
                                               ? (theme.colors.green || theme.foreground)
                                               : (theme.colors.muted || theme.foreground)
                                    }

                                    Label {
                                        text: modelData.date
                                        font.pixelSize: 10
                                        color: theme.colors.muted || theme.foreground
                                    }
                                }
                            }
                        }

                        Label {
                            anchors.centerIn: parent
                            visible: recentList.count === 0
                            text: qsTr("No completed verses yet")
                            font.pixelSize: 12
                            color: theme.colors.muted || theme.foreground
                        }
                    }
                }
            }
        }
    }
}
