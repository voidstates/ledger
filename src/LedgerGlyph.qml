import QtQuick

Canvas {
    id: glyph
    required property string symbol
    required property color ink
    implicitWidth: 18
    implicitHeight: 18
    onSymbolChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.scale(width / 24, height / 24)
        ctx.strokeStyle = ink
        ctx.lineWidth = 1.7
        ctx.lineCap = "round"
        ctx.lineJoin = "round"
        ctx.beginPath()

        switch (symbol) {
        case "food":
            ctx.moveTo(5, 3); ctx.lineTo(5, 9); ctx.quadraticCurveTo(5, 13, 8, 13)
            ctx.quadraticCurveTo(11, 13, 11, 9); ctx.lineTo(11, 3)
            ctx.moveTo(8, 3); ctx.lineTo(8, 21)
            ctx.moveTo(18, 3); ctx.quadraticCurveTo(14, 8, 15, 12); ctx.lineTo(19, 12); ctx.lineTo(19, 21)
            break
        case "bus":
            ctx.rect(4, 4, 16, 14)
            ctx.moveTo(4, 12); ctx.lineTo(20, 12)
            ctx.moveTo(7, 18); ctx.lineTo(7, 21); ctx.moveTo(17, 18); ctx.lineTo(17, 21)
            break
        case "close":
            ctx.moveTo(6, 6); ctx.lineTo(18, 18); ctx.moveTo(18, 6); ctx.lineTo(6, 18)
            break
        case "back":
            ctx.moveTo(15, 5); ctx.lineTo(8, 12); ctx.lineTo(15, 19)
            break
        case "next":
            ctx.moveTo(9, 5); ctx.lineTo(16, 12); ctx.lineTo(9, 19)
            break
        case "check":
            ctx.moveTo(4, 12); ctx.lineTo(10, 18); ctx.lineTo(20, 6)
            break
        case "video":
            ctx.rect(3, 5, 18, 14)
            ctx.moveTo(10, 9); ctx.lineTo(15, 12); ctx.lineTo(10, 15); ctx.closePath()
            break
        case "education":
            ctx.moveTo(2, 8); ctx.lineTo(12, 3); ctx.lineTo(22, 8); ctx.lineTo(12, 13); ctx.closePath()
            ctx.moveTo(6, 10); ctx.lineTo(6, 16); ctx.quadraticCurveTo(12, 21, 18, 16); ctx.lineTo(18, 10)
            break
        case "gift":
            ctx.rect(4, 9, 16, 12)
            ctx.moveTo(12, 9); ctx.lineTo(12, 21); ctx.moveTo(4, 14); ctx.lineTo(20, 14)
            ctx.moveTo(12, 9); ctx.bezierCurveTo(3, 9, 5, 0, 12, 9)
            ctx.bezierCurveTo(19, 0, 21, 9, 12, 9)
            break
        case "wifi":
            ctx.moveTo(3, 8); ctx.quadraticCurveTo(12, 0, 21, 8)
            ctx.moveTo(6, 12); ctx.quadraticCurveTo(12, 6, 18, 12)
            ctx.moveTo(9, 16); ctx.quadraticCurveTo(12, 13, 15, 16)
            ctx.moveTo(13, 20); ctx.arc(12, 20, 1, 0, 2 * Math.PI)
            break
        case "phone":
            ctx.rect(7, 3, 10, 18)
            ctx.moveTo(11, 18); ctx.lineTo(13, 18)
            break
        case "cart":
            ctx.moveTo(2, 4); ctx.lineTo(5, 4); ctx.lineTo(8, 16); ctx.lineTo(18, 16)
            ctx.lineTo(21, 8); ctx.lineTo(6, 8)
            ctx.moveTo(11, 21); ctx.arc(10, 21, 1, 0, 2 * Math.PI)
            ctx.moveTo(18, 21); ctx.arc(17, 21, 1, 0, 2 * Math.PI)
            break
        case "filter":
            ctx.moveTo(3, 5); ctx.lineTo(21, 5); ctx.lineTo(14, 13)
            ctx.lineTo(14, 20); ctx.lineTo(10, 17); ctx.lineTo(10, 13); ctx.closePath()
            break
        case "plus":
            ctx.moveTo(5, 12); ctx.lineTo(19, 12); ctx.moveTo(12, 5); ctx.lineTo(12, 19)
            break
        case "search":
            ctx.arc(10, 10, 6, 0, 2 * Math.PI); ctx.moveTo(15, 15); ctx.lineTo(21, 21)
            break
        case "download":
            ctx.moveTo(12, 3); ctx.lineTo(12, 15); ctx.moveTo(7, 10); ctx.lineTo(12, 15)
            ctx.lineTo(17, 10); ctx.moveTo(4, 20); ctx.lineTo(20, 20)
            break
        case "list":
        case "settings":
            for (let y = 6; y <= 18; y += 6) {
                ctx.moveTo(7, y); ctx.lineTo(21, y)
                ctx.moveTo(3, y); ctx.lineTo(4, y)
                if (symbol === "settings") {
                    const x = y === 12 ? 11 : 16
                    ctx.moveTo(x + 2, y); ctx.arc(x, y, 2, 0, 2 * Math.PI)
                }
            }
            break
        case "crown":
            ctx.moveTo(3, 6); ctx.lineTo(7, 11); ctx.lineTo(12, 4); ctx.lineTo(17, 11)
            ctx.lineTo(21, 6); ctx.lineTo(19, 19); ctx.lineTo(5, 19); ctx.closePath()
            break
        case "home":
            ctx.moveTo(3, 11); ctx.lineTo(12, 3); ctx.lineTo(21, 11)
            ctx.lineTo(21, 21); ctx.lineTo(15, 21); ctx.lineTo(15, 14)
            ctx.lineTo(9, 14); ctx.lineTo(9, 21); ctx.lineTo(3, 21); ctx.closePath()
            break
        case "calendar":
            ctx.rect(4, 6, 16, 14)
            ctx.moveTo(4, 10); ctx.lineTo(20, 10)
            ctx.moveTo(8, 3); ctx.lineTo(8, 8); ctx.moveTo(16, 3); ctx.lineTo(16, 8)
            break
        case "chart":
            ctx.moveTo(5, 20); ctx.lineTo(5, 13); ctx.moveTo(12, 20); ctx.lineTo(12, 4)
            ctx.moveTo(19, 20); ctx.lineTo(19, 9)
            break
        case "transactions":
            ctx.moveTo(4, 8); ctx.lineTo(20, 8); ctx.lineTo(16, 4)
            ctx.moveTo(20, 16); ctx.lineTo(4, 16); ctx.lineTo(8, 20)
            break
        case "grid":
            ctx.rect(3, 3, 7, 7); ctx.rect(14, 3, 7, 7)
            ctx.rect(3, 14, 7, 7); ctx.rect(14, 14, 7, 7)
            break
        case "bell":
            ctx.moveTo(3, 17); ctx.lineTo(21, 17)
            ctx.bezierCurveTo(17, 15, 19, 5, 12, 5)
            ctx.bezierCurveTo(5, 5, 7, 15, 3, 17)
            ctx.moveTo(10, 20); ctx.quadraticCurveTo(12, 23, 14, 20)
            break
        case "pencil":
            ctx.moveTo(4, 20); ctx.lineTo(5, 14); ctx.lineTo(17, 2); ctx.lineTo(22, 7)
            ctx.lineTo(10, 19); ctx.lineTo(4, 20); ctx.moveTo(14, 5); ctx.lineTo(19, 10)
            break
        case "menu":
            for (let line = 6; line <= 18; line += 6) {
                ctx.moveTo(4, line); ctx.lineTo(20, line)
            }
            break
        case "refresh":
            ctx.arc(12, 12, 8, 0.73, 3.78)
            ctx.moveTo(3, 5); ctx.lineTo(3, 10); ctx.lineTo(8, 10)
            ctx.moveTo(20, 11); ctx.arc(12, 12, 8, -0.12, -2.5, true)
            ctx.moveTo(21, 19); ctx.lineTo(21, 14); ctx.lineTo(16, 14)
            break
        case "bank":
            ctx.moveTo(2, 9); ctx.lineTo(12, 3); ctx.lineTo(22, 9)
            for (let x = 5; x <= 20; x += 5) {
                ctx.moveTo(x, 10); ctx.lineTo(x, 19)
            }
            ctx.moveTo(2, 21); ctx.lineTo(22, 21)
            break
        case "savings":
            ctx.ellipse(5, 3, 14, 6)
            ctx.moveTo(5, 6); ctx.lineTo(5, 18)
            ctx.bezierCurveTo(5, 22, 19, 22, 19, 18); ctx.lineTo(19, 6)
            ctx.moveTo(5, 12); ctx.bezierCurveTo(5, 16, 19, 16, 19, 12)
            break
        case "trend":
            ctx.moveTo(2, 17); ctx.lineTo(8, 11); ctx.lineTo(12, 15); ctx.lineTo(21, 5)
            ctx.moveTo(15, 5); ctx.lineTo(21, 5); ctx.lineTo(21, 11)
            break
        case "target":
            ctx.arc(12, 12, 9, 0, 2 * Math.PI)
            ctx.moveTo(17, 12); ctx.arc(12, 12, 5, 0, 2 * Math.PI)
            ctx.moveTo(13, 12); ctx.arc(12, 12, 1, 0, 2 * Math.PI)
            break
        case "pie":
            ctx.arc(11, 13, 9, 0, 2 * Math.PI)
            ctx.moveTo(11, 4); ctx.lineTo(11, 13); ctx.lineTo(20, 13)
            break
        case "clock":
            ctx.arc(12, 12, 9, 0, 2 * Math.PI)
            ctx.moveTo(12, 6); ctx.lineTo(12, 12); ctx.lineTo(16, 14)
            break
        case "bolt":
            ctx.moveTo(13, 2); ctx.lineTo(4, 14); ctx.lineTo(11, 14)
            ctx.lineTo(10, 22); ctx.lineTo(20, 9); ctx.lineTo(13, 9); ctx.closePath()
            break
        case "heart":
            ctx.moveTo(12, 21)
            ctx.bezierCurveTo(10, 18, 3, 14, 3, 8)
            ctx.bezierCurveTo(3, 3, 9, 2, 12, 7)
            ctx.bezierCurveTo(15, 2, 21, 3, 21, 8)
            ctx.bezierCurveTo(21, 14, 14, 18, 12, 21)
            break
        case "bag":
            ctx.rect(4, 7, 16, 14)
            ctx.moveTo(8, 8); ctx.lineTo(8, 6)
            ctx.bezierCurveTo(8, 1, 16, 1, 16, 6); ctx.lineTo(16, 8)
            break
        default:
            ctx.rect(3, 5, 18, 14)
            ctx.moveTo(3, 8); ctx.lineTo(20, 8)
            ctx.moveTo(17, 14); ctx.lineTo(18, 14)
        }
        ctx.stroke()
    }
}
