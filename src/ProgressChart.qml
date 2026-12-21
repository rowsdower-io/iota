import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// Theme-aware line or bar chart for student typing progress (WPM, accuracy,
// and daily verses typed).
Rectangle {
    id: card

    required property string title
    required property var series
    property string chartType: "line" // "line" or "bar"
    property color seriesColor: theme.accent
    property string unitSuffix: ""
    property int minY: 0
    property int maxY: 0 // 0 = auto-scale from data
    property int goalValue: 0
    property string emptyText: qsTr("Complete a verse to see progress")

    radius: theme.radius
    color: Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.08 : 0.14)
    border.color: Qt.alpha(theme.colors.selection || theme.foreground, 0.4)
    border.width: 1

    readonly property bool hasData: {
        if (!series || series.length === 0)
            return false
        if (chartType === "bar") {
            for (let i = 0; i < series.length; ++i) {
                if ((series[i].value || 0) > 0)
                    return true
            }
            return false
        }
        return true
    }

    onSeriesChanged: canvas.requestPaint()
    onGoalValueChanged: canvas.requestPaint()
    onSeriesColorChanged: canvas.requestPaint()

    Connections {
        target: theme
        function onChanged() { canvas.requestPaint() }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Label {
                text: card.title
                font.pixelSize: 13
                font.bold: true
                color: theme.foreground
            }

            Item { Layout.fillWidth: true }

            Label {
                visible: card.chartType === "bar" && card.goalValue > 0
                text: {
                    const _lang = translator.language
                    return qsTr("Goal: %1").arg(card.goalValue.toLocaleString(Qt.locale(), 'f', 0))
                }
                font.pixelSize: 11
                color: theme.colors.muted || theme.foreground
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            LayoutMirroring.enabled: false

            Canvas {
                id: canvas
                anchors.fill: parent
                renderTarget: Canvas.Image
                visible: card.hasData || card.chartType === "bar"
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    const w = width
                    const h = height
                    if (w < 40 || h < 30 || !card.series || card.series.length === 0)
                        return

                    const padLeft = 36
                    const padRight = 12
                    const padTop = 10
                    const padBottom = 22
                    const plotW = Math.max(10, w - padLeft - padRight)
                    const plotH = Math.max(10, h - padTop - padBottom)

                    // Determine Y scale.
                    let dataMax = card.goalValue > 0 ? card.goalValue : 1
                    for (let i = 0; i < card.series.length; ++i) {
                        const v = Number(card.series[i].value || 0)
                        if (v > dataMax)
                            dataMax = v
                    }
                    const yMin = card.minY
                    let yMax = card.maxY > 0 ? card.maxY : Math.ceil(dataMax * 1.15)
                    if (yMax <= yMin)
                        yMax = yMin + 10

                    const mutedColor = (theme.colors.muted || theme.foreground).toString()
                    const gridColor = Qt.alpha(theme.colors.selection || theme.foreground, theme.light ? 0.35 : 0.45).toString()
                    const mainColor = card.seriesColor.toString()

                    // Horizontal gridlines + Y labels (3 levels).
                    ctx.font = "10px sans-serif"
                    ctx.textAlign = "right"
                    ctx.textBaseline = "middle"
                    const ticks = 3
                    for (let t = 0; t <= ticks; ++t) {
                        const frac = t / ticks
                        const val = Math.round(yMin + (yMax - yMin) * (1 - frac))
                        const py = padTop + plotH * frac
                        ctx.strokeStyle = gridColor
                        ctx.lineWidth = 1
                        ctx.beginPath()
                        ctx.moveTo(padLeft, Math.round(py) + 0.5)
                        ctx.lineTo(w - padRight, Math.round(py) + 0.5)
                        ctx.stroke()

                        ctx.fillStyle = mutedColor
                        ctx.fillText(String(val) + card.unitSuffix, padLeft - 6, py)
                    }

                    const n = card.series.length
                    if (card.chartType === "bar") {
                        const slotW = plotW / n
                        const barW = Math.max(4, Math.min(24, slotW * 0.62))

                        for (let i = 0; i < n; ++i) {
                            const v = Number(card.series[i].value || 0)
                            const barH = Math.max(0, ((v - yMin) / (yMax - yMin)) * plotH)
                            const bx = padLeft + i * slotW + (slotW - barW) / 2
                            const by = padTop + plotH - barH

                            if (v > 0) {
                                const metGoal = card.goalValue > 0 && v >= card.goalValue
                                ctx.fillStyle = metGoal ? (theme.colors.green || mainColor).toString() : mainColor
                                ctx.fillRect(bx, by, barW, barH)

                                ctx.fillStyle = theme.foreground.toString()
                                ctx.textAlign = "center"
                                ctx.textBaseline = "bottom"
                                ctx.fillText(String(v), bx + barW / 2, by - 2)
                            } else {
                                ctx.fillStyle = gridColor
                                ctx.fillRect(bx, padTop + plotH - 2, barW, 2)
                            }
                        }

                        // Dashed daily goal line.
                        if (card.goalValue > 0 && card.goalValue <= yMax) {
                            const gy = padTop + plotH - ((card.goalValue - yMin) / (yMax - yMin)) * plotH
                            ctx.save()
                            ctx.strokeStyle = (theme.accent).toString()
                            ctx.lineWidth = 1.5
                            ctx.setLineDash([4, 4])
                            ctx.beginPath()
                            ctx.moveTo(padLeft, gy)
                            ctx.lineTo(w - padRight, gy)
                            ctx.stroke()
                            ctx.restore()
                        }

                        // X-axis date labels (first, middle, last).
                        ctx.fillStyle = mutedColor
                        ctx.textBaseline = "top"
                        const labelIndices = n > 2 ? [0, Math.floor((n - 1) / 2), n - 1] : [0, n - 1]
                        for (let k = 0; k < labelIndices.length; ++k) {
                            const idx = labelIndices[k]
                            const lx = padLeft + idx * slotW + slotW / 2
                            ctx.textAlign = k === 0 ? "left" : (k === labelIndices.length - 1 ? "right" : "center")
                            ctx.fillText(String(card.series[idx].label || ""), lx, padTop + plotH + 6)
                        }
                    } else {
                        // Line chart with soft area fill and data markers.
                        const coords = []
                        for (let i = 0; i < n; ++i) {
                            const v = Number(card.series[i].value || 0)
                            const px = n === 1 ? padLeft + plotW / 2 : padLeft + (i / (n - 1)) * plotW
                            const clamped = Math.max(yMin, Math.min(yMax, v))
                            const py = padTop + plotH - ((clamped - yMin) / (yMax - yMin)) * plotH
                            coords.push({ x: px, y: py, v: v })
                        }

                        if (n > 1) {
                            ctx.beginPath()
                            ctx.moveTo(coords[0].x, padTop + plotH)
                            for (let i = 0; i < n; ++i)
                                ctx.lineTo(coords[i].x, coords[i].y)
                            ctx.lineTo(coords[n - 1].x, padTop + plotH)
                            ctx.closePath()
                            ctx.fillStyle = Qt.alpha(card.seriesColor, theme.light ? 0.16 : 0.22).toString()
                            ctx.fill()

                            ctx.beginPath()
                            ctx.moveTo(coords[0].x, coords[0].y)
                            for (let i = 1; i < n; ++i)
                                ctx.lineTo(coords[i].x, coords[i].y)
                            ctx.strokeStyle = mainColor
                            ctx.lineWidth = 2.2
                            ctx.stroke()
                        }

                        for (let i = 0; i < n; ++i) {
                            ctx.beginPath()
                            ctx.arc(coords[i].x, coords[i].y, n > 18 ? 2.5 : 3.5, 0, Math.PI * 2)
                            ctx.fillStyle = mainColor
                            ctx.fill()
                        }

                        // X-axis first and last verse labels.
                        ctx.fillStyle = mutedColor
                        ctx.textBaseline = "top"
                        ctx.textAlign = "left"
                        ctx.fillText(String(card.series[0].label || ""), padLeft, padTop + plotH + 6)
                        if (n > 1) {
                            ctx.textAlign = "right"
                            ctx.fillText(String(card.series[n - 1].label || ""), w - padRight, padTop + plotH + 6)
                        }
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: !card.hasData && card.chartType !== "bar"
                text: card.emptyText
                font.pixelSize: 12
                color: theme.colors.muted || theme.foreground
            }
        }
    }
}
