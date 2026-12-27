import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts

Control {
    id: picker
    required property var app
    property bool compactCalendar: false
    property string objectPrefix: ""
    property alias text: dateInput.text
    implicitHeight: picker.compactCalendar ? 46 : 54
    function choose(value) {
        dateInput.text = Qt.formatDate(value, "yyyy-MM-dd");
        calendar.close();
    }
    function showCalendar(inputMethod) { picker.app.amountPadOpen = false; inputMethod.hide(); calendar.open(); }
    contentItem: RowLayout {
    spacing: 8
    LedgerField {
        id: dateInput
        objectName: picker.objectPrefix + "dateInput"
        font.family: LedgerStyle.mono
        font.pixelSize: picker.compactCalendar ? 12 : 15
        leftPadding: picker.compactCalendar ? 8 : 16
        rightPadding: picker.compactCalendar ? 8 : 16
        Layout.fillWidth: true
        placeholderText: qsTr("YYYY-MM-DD")
        Accessible.name: qsTr("Date")
        maximumLength: 10
    }
    LedgerButton {
        objectName: picker.objectPrefix + "chooseDate"
        text: picker.compactCalendar ? "▦" : qsTr("Calendar")
        implicitWidth: picker.compactCalendar ? 44 : contentItem.implicitWidth + 32
        Accessible.name: qsTr("Calendar")
        fill: LedgerStyle.surface
        implicitHeight: picker.compactCalendar ? 46 : 54
        onClicked: picker.showCalendar(Qt.inputMethod)
    }
    }
    Popup {
        id: calendar
        objectName: picker.objectPrefix + "dateCalendar"
        parent: Overlay.overlay
        width: Math.min(picker.app.width, 384)
        height: Math.min(calendarBody.implicitHeight + padding * 2, picker.app.usableHeight - 16)
        padding: picker.app.width < 360 ? 6 : 12
        x: (parent.width - width) / 2
        y: picker.app.systemTopInset + Math.max(0, (picker.app.usableHeight - height) / 2)
        modal: true
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        property date shownMonth: new Date()
        onOpened: {
            const date = new Date(dateInput.text + "T12:00:00");
            shownMonth = isNaN(date.getTime()) ? new Date() : date;
        }
        background: Rectangle { color: LedgerStyle.paper; radius: 22; border.color: LedgerStyle.border; border.width: 1.5 }
        contentItem: ScrollView {
            id: calendarScroll
            contentWidth: availableWidth
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ColumnLayout {
            id: calendarBody
            width: calendarScroll.availableWidth
            spacing: 8
            LayoutMirroring.enabled: picker.app.rightToLeft
            LayoutMirroring.childrenInherit: true
            RowLayout {
                Layout.fillWidth: true
                LedgerButton {
                    text: "‹"
                    Accessible.name: qsTr("Previous month")
                    onClicked: calendar.shownMonth = new Date(calendar.shownMonth.getFullYear(), calendar.shownMonth.getMonth() - 1, 1)
                }
                LedgerLabel {
                    text: calendar.shownMonth.toLocaleDateString(Qt.locale(translator.language), "MMMM yyyy")
                    font.weight: Font.ExtraBold
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                }
                LedgerButton {
                    text: "›"
                    Accessible.name: qsTr("Next month")
                    onClicked: calendar.shownMonth = new Date(calendar.shownMonth.getFullYear(), calendar.shownMonth.getMonth() + 1, 1)
                }
            }
            DayOfWeekRow {
                Layout.fillWidth: true
                locale: days.locale
                spacing: 0
                font.family: LedgerStyle.family
                palette.text: LedgerStyle.muted
            }
            MonthGrid {
                id: days
                objectName: picker.objectPrefix + "calendarGrid"
                Layout.fillWidth: true
                Layout.preferredHeight: 264
                spacing: 0
                month: calendar.shownMonth.getMonth()
                year: calendar.shownMonth.getFullYear()
                locale: Qt.locale(translator.language)
                delegate: AbstractButton {
                    id: day
                    required property var model
                    objectName: picker.objectPrefix + "calendarDay" + Qt.formatDate(model.date, "yyyy-MM-dd")
                    readonly property bool selected: picker.text === Qt.formatDate(model.date, "yyyy-MM-dd")
                    focusPolicy: Qt.StrongFocus
                    Accessible.name: model.date.toLocaleDateString(days.locale, Locale.LongFormat)
                    Accessible.role: Accessible.Button
                    Accessible.checked: selected
                    onClicked: picker.choose(model.date)
                    background: Rectangle {
                        radius: 13
                        color: day.selected ? LedgerStyle.neon : day.model.today ? LedgerStyle.surface : "transparent"
                        border.width: day.visualFocus ? 2 : 0
                        border.color: LedgerStyle.ink
                    }
                    contentItem: LedgerLabel {
                        text: days.locale.toString(day.model.date, "d")
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: day.model.month === days.month ? LedgerStyle.ink : LedgerStyle.muted
                        font.weight: day.selected ? Font.ExtraBold : Font.Medium
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                LedgerButton { text: qsTr("Today"); fill: LedgerStyle.surface; onClicked: picker.choose(new Date()) }
                Item { Layout.fillWidth: true }
                LedgerButton { text: qsTr("Close"); onClicked: calendar.close() }
            }
        }
        }
    }
}
