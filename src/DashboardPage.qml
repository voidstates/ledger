import QtQuick

Item {
    id: route
    required property var app
    implicitHeight: content.item ? content.item.implicitHeight : 0
    Loader {
        id: content
        anchors.fill: parent
        sourceComponent: route.app.mobile ? phone : desktop
    }
    Component {
        id: phone
        MobileDashboardPage {
            app: route.app
        }
    }
    Component {
        id: desktop
        DesktopDashboardPage {
            app: route.app
        }
    }
}
