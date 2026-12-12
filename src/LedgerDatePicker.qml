import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: picker
    required property LedgerPalette colors
    required property string today
    required property bool rightToLeft
    property string selectedDate: ""
    property bool clearable: false
    property var acceptDate: null
    property int shownYear: 2000
    property int shownMonth: 0
    property var calendarLocale: Qt.locale()

    objectName: "ledgerDatePicker"
    width: 306
    padding: 10
    margins: 8
    modal: true
    dim: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    background: LedgerFrame { colors: picker.colors }
    onClosed: acceptDate = null

    function dateKey(year, month, day) {
        return String(year).padStart(4, "0") + "-" + String(month + 1).padStart(2, "0") + "-" + String(day).padStart(2, "0")
    }
    function parseDate(value) {
        if (!/^\d{4}-\d{2}-\d{2}$/.test(value))
            return null
        const [year, month, day] = value.split("-").map(Number)
        const date = new Date(2000, 0, 1, 12)
        date.setFullYear(year, month - 1, day)
        return year > 0 && date.getFullYear() === year && date.getMonth() === month - 1 && date.getDate() === day ? date : null
    }
    function openFor(anchor, value, allowClear, callback) {
        calendarLocale = Qt.locale()
        const selected = parseDate(value)
        const date = selected || parseDate(today) || new Date()
        shownYear = date.getFullYear()
        shownMonth = date.getMonth()
        selectedDate = selected ? value : ""
        clearable = allowClear
        acceptDate = callback
        const position = anchor.mapToItem(parent, 0, 0)
        const bottom = position.y + anchor.height + 4
        x = rightToLeft ? position.x : position.x + anchor.width - width
        y = bottom + implicitHeight + margins <= parent.height ? bottom : position.y - implicitHeight - 4
        open()
    }
    function shiftMonth(step) {
        const month = shownYear * 12 + shownMonth + step
        shownYear = Math.floor(month / 12)
        shownMonth = month % 12
    }
    function selectDate(value) {
        const callback = acceptDate
        close()
        if (callback)
            callback(value)
    }

    contentItem: ColumnLayout {
        spacing: 7
        LayoutMirroring.enabled: picker.rightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            Layout.fillWidth: true
            LedgerButton {
                objectName: "calendarPreviousMonth"
                colors: picker.colors
                text: picker.rightToLeft ? "›" : "‹"
                Accessible.name: qsTr("Previous month")
                enabled: picker.shownYear > 1 || picker.shownMonth > 0
                onClicked: picker.shiftMonth(-1)
            }
            Label {
                Layout.fillWidth: true
                text: monthGrid.title
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: picker.colors.ink
                font.family: picker.colors.family
                font.bold: true
            }
            LedgerButton {
                objectName: "calendarNextMonth"
                colors: picker.colors
                text: picker.rightToLeft ? "‹" : "›"
                Accessible.name: qsTr("Next month")
                enabled: picker.shownYear < 9999 || picker.shownMonth < 11
                onClicked: picker.shiftMonth(1)
            }
        }

        DayOfWeekRow {
            Layout.fillWidth: true
            Layout.preferredHeight: 21
            spacing: monthGrid.spacing
            locale: picker.calendarLocale
            delegate: Label {
                required property string shortName
                required property string longName
                text: shortName
                Accessible.name: longName
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                color: picker.colors.muted
                font.family: picker.colors.family
                font.pixelSize: 11
            }
        }

        MonthGrid {
            id: monthGrid
            Layout.fillWidth: true
            Layout.preferredHeight: 177
            spacing: 2
            month: picker.shownMonth
            year: picker.shownYear
            locale: picker.calendarLocale
            background: null

            delegate: Button {
                id: dayButton
                required property var model
                readonly property string key: picker.dateKey(model.year, model.month, model.day)
                readonly property bool selected: enabled && key === picker.selectedDate
                readonly property bool currentDay: enabled && key === picker.today
                objectName: "calendarDay_" + key
                enabled: model.month === monthGrid.month
                text: monthGrid.locale.toString(model.day, "f", 0)
                Accessible.name: monthGrid.locale.toString(model.date, Locale.LongFormat)
                onClicked: picker.selectDate(key)

                contentItem: Label {
                    text: dayButton.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    font.family: picker.colors.family
                    font.bold: dayButton.currentDay || dayButton.selected
                    color: dayButton.selected ? picker.colors.accentText : picker.colors.ink
                    opacity: dayButton.enabled ? 1 : 0.32
                }
                background: Rectangle {
                    color: dayButton.selected ? picker.colors.accent
                         : dayButton.down ? picker.colors.down
                         : dayButton.hovered ? picker.colors.hover : "transparent"
                    border.width: dayButton.activeFocus || dayButton.currentDay ? 1 : 0
                    border.color: picker.colors.accent
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            LedgerButton {
                colors: picker.colors
                visible: picker.clearable
                objectName: "calendarClearDate"
                text: qsTr("Clear date")
                onClicked: picker.selectDate("")
            }
            Item { Layout.fillWidth: true }
            LedgerButton {
                colors: picker.colors
                enabled: !!picker.today
                text: qsTr("Today")
                onClicked: picker.selectDate(picker.today)
            }
        }
    }
}
