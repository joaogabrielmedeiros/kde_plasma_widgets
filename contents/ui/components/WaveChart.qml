import QtQuick

Canvas {
    id: chart

    property var history: []
    property color accentColor: "#00f0ff"
    property real minScale: 10240.0
    property real fixedMax: 0.0
    property real fillOpacity: 0.20

    onHistoryChanged: requestPaint()
    onAccentColorChanged: requestPaint()
    onFixedMaxChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        ctx.clearRect(0, 0, width, height);
        if (!history || history.length < 2 || width <= 2 || height <= 2) {
            return;
        }

        var maxVal = fixedMax > 0.0 ? fixedMax : Math.max(1.0, minScale);
        if (fixedMax <= 0.0) {
            for (var i = 0; i < history.length; i++) {
                var v = Number(history[i]);
                if (isFinite(v) && v > maxVal) {
                    maxVal = v;
                }
            }
        }

        ctx.lineWidth = 1.5;
        ctx.strokeStyle = accentColor.toString();

        var grad = ctx.createLinearGradient(0, 0, 0, height);
        grad.addColorStop(0, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, fillOpacity));
        grad.addColorStop(1, Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.0));
        ctx.fillStyle = grad;

        ctx.beginPath();
        var dx = width / (history.length - 1);
        var usableH = Math.max(1.0, height - 4.0);
        var firstVal = Math.max(0.0, Math.min(maxVal, Number(history[0]) || 0.0));
        var firstY = height - (firstVal / maxVal) * usableH - 2.0;
        ctx.moveTo(0, firstY);

        for (var j = 1; j < history.length; j++) {
            var curVal = Math.max(0.0, Math.min(maxVal, Number(history[j]) || 0.0));
            var prevVal = Math.max(0.0, Math.min(maxVal, Number(history[j - 1]) || 0.0));
            var x = j * dx;
            var y = height - (curVal / maxVal) * usableH - 2.0;
            var prevX = (j - 1) * dx;
            var prevY = height - (prevVal / maxVal) * usableH - 2.0;
            ctx.bezierCurveTo(prevX + dx / 2.0, prevY, prevX + dx / 2.0, y, x, y);
        }

        ctx.stroke();
        ctx.lineTo(width, height);
        ctx.lineTo(0, height);
        ctx.closePath();
        ctx.fill();
    }
}
