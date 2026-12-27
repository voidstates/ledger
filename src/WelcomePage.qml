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
        MobileWelcomePage {
            app: route.app
        }
    }
    Component {
        id: desktop
        DesktopWelcomePage {
            app: route.app
        }
    }
}
