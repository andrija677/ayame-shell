import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../components"
import "../../services"
import "../../settings"
import "../../theme"

FloatingWindow {
    id: root

    signal dismissed()

    required property var hostWindow
    property bool panelOpen: false
    property bool otherQuickshellDetected: false
    property bool updateBusy: false
    property string updateStatus: "Install the newest version from GitHub :3"
    property string activeCategory: "appearance"
    readonly property var categoryModel: [
        { label: "Appearance", value: "appearance", icon: "◐", description: "Colors, wallpaper and the feel of Ayame" },
        { label: "Interface", value: "interface", icon: "▦", description: "Make the desktop work your way" },
        { label: "Services", value: "services", icon: "◇", description: "Choose the features you want to use" },
        { label: "System", value: "system", icon: "⚙", description: "Controls, diagnostics and updates" }
    ]

    Component.onCompleted: quickshellDetector.running = true

    Process {
        id: quickshellDetector
        command: [
            "sh", "-c",
            "pgrep -x qs | grep -vx " + Quickshell.processId
                + " | grep -q . && echo 1 || echo 0"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                root.otherQuickshellDetected = text.trim() === "1";
                if (!root.otherQuickshellDetected)
                    ShellConfig.notificationServerEnabled = true;
            }
        }
    }

    Process {
        id: updateProcess
        command: [Quickshell.shellDir + "/../../scripts/ayame-update.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    root.updateStatus = text.trim();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim().length > 0)
                    root.updateStatus = "Update failed • check update.log";
            }
        }
        onRunningChanged: root.updateBusy = running
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0)
                root.updateStatus = "Update failed • check update.log";
        }
    }

    function openPanel() {
        panelOpen = true;
        visible = true;
    }

    function closePanel() {
        visible = false;
    }

    function updateAyame() {
        if (updateProcess.running)
            return;
        updateStatus = "Downloading and installing…";
        updateProcess.running = true;
    }

    function openCategory(category) {
        if (activeCategory === category)
            return;
        activeCategory = category;
        settingsFlickable.contentY = 0;
    }

    title: "Ayame Settings"
    implicitWidth: Math.min(1000, hostWindow.screen.width - 48)
    implicitHeight: Math.min(720, hostWindow.screen.height - 48)
    minimumSize: Qt.size(560, 400)
    color: Theme.surface
    visible: false

    Shortcut {
        sequence: "Escape"
        enabled: root.visible
        onActivated: root.closePanel()
    }

    onVisibleChanged: {
        if (!visible && panelOpen) {
            panelOpen = false;
            root.dismissed();
        }
    }

    Rectangle {
        id: navigation
        anchors { top: parent.top; bottom: parent.bottom; left: parent.left }
        width: Math.max(150, Math.min(210, root.width * 0.24))
        color: Theme.surfaceContainer

        ColumnLayout {
            anchors { fill: parent; margins: Theme.space16 }
            spacing: Theme.space8

            StyledText {
                text: "AYAME"
                color: Theme.primary
                font.pixelSize: Theme.fontTitle
                font.weight: Theme.fontWeightTitle
            }
            StyledText {
                text: "Settings"
                color: Theme.foregroundSurfaceVariant
                font.pixelSize: 11
                Layout.bottomMargin: Theme.space16
            }
            Repeater {
                model: root.categoryModel
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 48
                    radius: Theme.radiusMedium
                    color: root.activeCategory === modelData.value
                        ? Theme.primaryContainer : "transparent"
                    StyledText {
                        id: categoryIcon
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter; leftMargin: Theme.space12 }
                        text: parent.modelData.icon
                        color: root.activeCategory === parent.modelData.value
                            ? Theme.foregroundPrimaryContainer : Theme.foregroundSurfaceVariant
                        font.pixelSize: 17
                    }
                    StyledText {
                        anchors { left: categoryIcon.right; verticalCenter: parent.verticalCenter; leftMargin: Theme.space12 }
                        text: parent.modelData.label
                        color: root.activeCategory === parent.modelData.value
                            ? Theme.foregroundPrimaryContainer : Theme.foregroundSurfaceVariant
                        font.weight: Theme.fontWeightTitle
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.openCategory(parent.modelData.value)
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    Surface {
        id: settingsSurface
        anchors { left: navigation.right; right: parent.right; top: parent.top; bottom: parent.bottom }
        radius: 0
        color: Theme.surface

        RowLayout {
            id: windowHeader
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: Theme.space24 }
            height: 56
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Theme.space4
                StyledText {
                    text: root.categoryModel.find(category => category.value === root.activeCategory)?.label ?? "Settings"
                    font.pixelSize: 22
                    font.weight: Theme.fontWeightTitle
                }
                StyledText {
                    text: root.categoryModel.find(category => category.value === root.activeCategory)?.description ?? ""
                    color: Theme.foregroundSurfaceVariant
                    font.pixelSize: Theme.fontSmall
                }
            }
            Rectangle {
                implicitWidth: 40; implicitHeight: 40
                radius: Theme.radiusMedium
                color: closePointer.containsMouse ? Theme.primaryContainer : Theme.surfaceContainer
                StyledText { anchors.centerIn: parent; text: "×"; font.pixelSize: 20 }
                MouseArea {
                    id: closePointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closePanel()
                }
            }
        }

        Flickable {
            id: settingsFlickable
            anchors { top: windowHeader.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.space24; topMargin: Theme.space8 }
            contentWidth: width
            contentHeight: settingsContent.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height
            clip: true

            ColumnLayout {
                id: settingsContent
                width: Math.min(820, settingsFlickable.width
                    - (settingsFlickable.interactive ? Theme.space8 : 0))
                x: Math.max(0, (settingsFlickable.width - width) / 2)
                spacing: Theme.space16

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.activeCategory === "appearance"
                spacing: Theme.space12

            StyledText {
                id: appearanceHeading
                text: "Appearance"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

                Surface {
                Layout.fillWidth: true
                implicitHeight: 62
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    StyledText { text: "Color scheme"; Layout.fillWidth: true }
                    Repeater {
                        model: [
                            { label: "Dark", value: "dark" },
                            { label: "Light", value: "light" }
                        ]
                        Rectangle {
                            required property var modelData
                            implicitWidth: 58
                            implicitHeight: 28
                            radius: Theme.radiusPill
                            color: ShellConfig.colorScheme === modelData.value
                                ? Theme.primary : Theme.outlineVariant
                            StyledText {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                color: ShellConfig.colorScheme === parent.modelData.value
                                    ? Theme.foregroundPrimary : Theme.foregroundSurfaceVariant
                                font.pixelSize: 11
                                font.weight: Theme.fontWeightTitle
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    ShellConfig.colorScheme = parent.modelData.value;
                                    // Apply this explicitly from the user action as well as
                                    // through the singleton listener. This keeps external KDE,
                                    // Qt and GTK apps in sync even after a live shell update.
                                    AppearanceService.applyColorScheme();
                                    DynamicPalette.syncKitty();
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Wallpaper tint"
                    subtitle: checked ? "Color-rich surfaces" : "Neutral surfaces"
                    checked: ShellConfig.wallpaperTintEnabled
                    onActivated: ShellConfig.wallpaperTintEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Background blur"
                    subtitle: checked ? "Translucent glass" : "Solid surfaces"
                    checked: ShellConfig.blurEnabled
                    onActivated: ShellConfig.blurEnabled = !checked
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 66
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    ColumnLayout {
                        StyledText { text: "Wallpaper & colors"; font.weight: Theme.fontWeightLabel }
                        StyledText {
                            text: DynamicPalette.active
                                ? (ShellConfig.dynamicColorMode === "automatic"
                                    ? "Following wallpaper • " : "Manual • ")
                                    + ShellConfig.dynamicColorStyle
                                : "Ayame Violet • choose a wallpaper to match"
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: 104
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: wallpaperPointer.containsMouse ? Theme.primary : Theme.primaryContainer
                        StyledText {
                            anchors.centerIn: parent
                            text: "Customize"
                            color: wallpaperPointer.containsMouse
                                ? Theme.foregroundPrimary : Theme.foregroundPrimaryContainer
                            font.pixelSize: 11
                            font.weight: Theme.fontWeightTitle
                        }
                        MouseArea {
                            id: wallpaperPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wallpaperPicker.open()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Animations"
                    subtitle: checked ? "Expressive motion" : "Reduced motion"
                    checked: ShellConfig.animationsEnabled
                    onActivated: ShellConfig.animationsEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Compact layout"
                    subtitle: checked ? "Tighter spacing" : "Comfortable spacing"
                    checked: ShellConfig.densityMode === "compact"
                    onActivated: ShellConfig.densityMode = checked ? "normal" : "compact"
                }
            }

            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.activeCategory === "interface"
                spacing: Theme.space12

            StyledText {
                id: interfaceHeading
                text: "UI Interface"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 62
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space2
                        StyledText { text: "Top-bar style"; font.weight: Theme.fontWeightLabel }
                        StyledText {
                            text: "Changes apply instantly"
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                    Repeater {
                        model: [
                            { label: "Float", value: "floating" },
                            { label: "Edge", value: "edge" },
                            { label: "Minimal", value: "minimal" }
                        ]
                        Rectangle {
                            required property var modelData
                            implicitWidth: modelData.value === "minimal" ? 64 : 50
                            implicitHeight: 28
                            radius: Theme.radiusPill
                            color: ShellConfig.barStyle === modelData.value
                                ? Theme.primary : Theme.outlineVariant
                            StyledText {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                color: ShellConfig.barStyle === parent.modelData.value
                                    ? Theme.foregroundPrimary : Theme.foregroundSurfaceVariant
                                font.pixelSize: 11
                                font.weight: Theme.fontWeightTitle
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellConfig.barStyle = parent.modelData.value
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Top bar"
                    subtitle: checked ? "Visible" : "Hidden"
                    checked: ShellConfig.barEnabled
                    onActivated: ShellConfig.barEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Workspaces"
                    subtitle: checked ? "Visible in bar" : "Hidden from bar"
                    checked: ShellConfig.workspacesEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.workspacesEnabled = !checked
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 54
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    StyledText { text: "Clock format"; Layout.fillWidth: true }
                    Repeater {
                        model: [
                            { label: "24-hour", value: "24h" },
                            { label: "12-hour AM/PM", value: "12h" }
                        ]
                        Rectangle {
                            required property var modelData
                            implicitWidth: modelData.value === "12h" ? 106 : 70
                            implicitHeight: 28
                            radius: Theme.radiusPill
                            color: ShellConfig.clockFormat === modelData.value
                                ? Theme.primary : Theme.outlineVariant
                            StyledText {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                color: ShellConfig.clockFormat === parent.modelData.value
                                    ? Theme.foregroundPrimary : Theme.foregroundSurfaceVariant
                                font.pixelSize: 11
                                font.weight: Theme.fontWeightTitle
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: ShellConfig.clockFormat = parent.modelData.value
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Dock"
                    subtitle: checked ? "Visible" : "Hidden"
                    checked: ShellConfig.dockEnabled
                    onActivated: ShellConfig.dockEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Window title"
                    subtitle: checked ? "Visible in bar" : "Hidden from bar"
                    checked: ShellConfig.activeWindowEnabled
                    onActivated: ShellConfig.activeWindowEnabled = !checked
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Clock"
                    subtitle: checked ? "Visible in bar" : "Hidden from bar"
                    checked: ShellConfig.clockEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.clockEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Dashboard"
                    subtitle: checked ? "Clock opens dashboard" : "Dashboard hidden"
                    checked: ShellConfig.dashboardEnabled
                    interactive: ShellConfig.clockEnabled && ShellConfig.barEnabled
                    onActivated: ShellConfig.dashboardEnabled = !checked
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Weather"
                    subtitle: checked ? "Visible in bar" : "Hidden from bar"
                    checked: ShellConfig.weatherEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.weatherEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Audio"
                    subtitle: checked ? "Volume control shown" : "Hidden from bar"
                    checked: ShellConfig.audioEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.audioEnabled = !checked
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Network"
                    subtitle: checked ? "Connection shown" : "Hidden from bar"
                    checked: ShellConfig.networkEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.networkEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Battery"
                    subtitle: checked ? "Shown when available" : "Hidden from bar"
                    checked: ShellConfig.batteryEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.batteryEnabled = !checked
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "System tray"
                    subtitle: checked ? "App indicators shown" : "Hidden from bar"
                    checked: ShellConfig.trayEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.trayEnabled = !checked
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Quick settings"
                    subtitle: checked ? "Control button shown" : "Hidden from bar"
                    checked: ShellConfig.quickSettingsEnabled
                    interactive: ShellConfig.barEnabled
                    onActivated: ShellConfig.quickSettingsEnabled = !checked
                }
            }

            QuickToggleTile {
                Layout.fillWidth: true
                title: "Intelligent dock hide"
                subtitle: checked ? "Reveal at the bottom edge" : "Dock stays visible"
                checked: ShellConfig.dockAutoHide
                interactive: ShellConfig.dockEnabled
                onActivated: ShellConfig.dockAutoHide = !checked
            }

            QuickToggleTile {
                Layout.fillWidth: true
                title: "Passive tray icons"
                subtitle: checked ? "Included in system tray" : "Active icons only"
                checked: ShellConfig.showPassiveTrayItems
                onActivated: ShellConfig.showPassiveTrayItems = !checked
            }

            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.activeCategory === "services"
                spacing: Theme.space12

            StyledText {
                id: servicesHeading
                text: "Services"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 66
                color: ShellConfig.aiEnabled
                    ? Theme.primaryContainer : Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    ColumnLayout {
                        spacing: 1
                        StyledText {
                            text: "Ayame AI"
                            font.weight: Theme.fontWeightLabel
                            color: ShellConfig.aiEnabled
                                ? Theme.foregroundPrimaryContainer
                                : Theme.foregroundSurface
                        }
                        StyledText {
                            text: ShellConfig.aiEnabled
                                ? ShellConfig.aiProvider + " • "
                                    + ShellConfig.aiPersonality
                                : "Optional • disabled by default"
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: 86
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: aiSetupPointer.containsMouse
                            ? Theme.primary : Theme.primaryContainer
                        StyledText {
                            anchors.centerIn: parent
                            text: "Configure"
                            color: aiSetupPointer.containsMouse
                                ? Theme.foregroundPrimary
                                : Theme.foregroundPrimaryContainer
                            font.pixelSize: 11
                            font.weight: Theme.fontWeightTitle
                        }
                        MouseArea {
                            id: aiSetupPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: aiSetup.open()
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8

                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    visible: root.otherQuickshellDetected
                    title: "Ayame notifications"
                    subtitle: checked ? "Owns notification popups" : "Safe preview mode"
                    checked: ShellConfig.notificationServerEnabled
                    onActivated: ShellConfig.notificationServerEnabled = !checked
                }

                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    title: "Do Not Disturb"
                    subtitle: checked ? "History only" : "Popups allowed"
                    checked: ShellConfig.doNotDisturb
                    interactive: ShellConfig.notificationServerEnabled
                    onActivated: ShellConfig.doNotDisturb = !checked
                }
            }

            StyledText {
                Layout.fillWidth: true
                visible: !ShellConfig.notificationServerEnabled
                text: "Enable only when Ayame replaces your current notification service."
                color: Theme.warning
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            QuickToggleTile {
                Layout.fillWidth: true
                title: "Clipboard history"
                subtitle: checked ? "Text and images • stored locally" : "Off by default for privacy"
                checked: ShellConfig.clipboardHistoryEnabled
                onActivated: {
                    ShellConfig.clipboardHistoryEnabled = !checked;
                    ClipboardService.applyEnabled();
                }
            }

            StyledText {
                Layout.fillWidth: true
                text: "Password-manager clipboard entries are always excluded."
                color: Theme.foregroundSurfaceVariant
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 66
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        StyledText { text: "Weather"; font.weight: Theme.fontWeightLabel }
                        StyledText {
                            text: WeatherService.configured
                                ? ShellConfig.weatherLocationName : "No city configured"
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                            elide: Text.ElideRight
                        }
                    }
                    Rectangle {
                        implicitWidth: 46
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: unitPointer.containsMouse
                            ? Theme.surfaceContainerHigh : Theme.outlineVariant
                        StyledText {
                            anchors.centerIn: parent
                            text: ShellConfig.weatherTemperatureUnit === "celsius" ? "°C" : "°F"
                            font.family: Theme.fontFamilyNumeric
                        }
                        MouseArea {
                            id: unitPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                ShellConfig.weatherTemperatureUnit
                                    = ShellConfig.weatherTemperatureUnit === "celsius"
                                        ? "fahrenheit" : "celsius";
                                WeatherService.refresh();
                            }
                        }
                    }
                    Rectangle {
                        implicitWidth: 66
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: weatherPointer.containsMouse ? Theme.primary : Theme.primaryContainer
                        StyledText {
                            anchors.centerIn: parent
                            text: WeatherService.configured ? "Change" : "Set up"
                            color: weatherPointer.containsMouse
                                ? Theme.foregroundPrimary
                                : Theme.foregroundPrimaryContainer
                            font.pixelSize: 11
                            font.weight: Theme.fontWeightTitle
                        }
                        MouseArea {
                            id: weatherPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: weatherSetup.open()
                        }
                    }
                }
            }

            StyledText {
                id: diagnosticsHeading
                visible: false
                text: ""
            }

            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.activeCategory === "system"
                spacing: Theme.space12

            StyledText {
                id: systemControlsHeading
                text: "System"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    visible: SystemControlService.nightLightAvailable
                    title: "Night Light"
                    subtitle: checked ? ShellConfig.nightLightTemperature + " K" : "Natural display colors"
                    checked: ShellConfig.nightLightEnabled
                    onActivated: {
                        ShellConfig.nightLightEnabled = !checked;
                        SystemControlService.applyNightLight();
                    }
                }
                QuickToggleTile {
                    highlightChecked: false
                    Layout.fillWidth: true
                    visible: SystemControlService.idleAvailable
                    title: "Screen timeout"
                    subtitle: checked
                        ? Math.round(ShellConfig.idleTimeoutSeconds / 60) + " minutes"
                        : "Disabled"
                    checked: ShellConfig.idleEnabled
                    onActivated: {
                        ShellConfig.idleEnabled = !checked;
                        SystemControlService.applyIdle();
                    }
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 74
                visible: SystemControlService.nightLightAvailable
                color: Theme.surfaceContainer
                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space6
                    StyledText { text: "Night Light warmth"; font.weight: Theme.fontWeightLabel }
                    RowLayout {
                        Layout.fillWidth: true; spacing: Theme.space4
                        Repeater {
                            model: [
                                { label: "Warm", value: 3500 },
                                { label: "Balanced", value: 4500 },
                                { label: "Gentle", value: 5500 }
                            ]
                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; implicitHeight: 26; radius: Theme.radiusPill
                                color: ShellConfig.nightLightTemperature === modelData.value
                                    ? Theme.primary : Theme.outlineVariant
                                StyledText { anchors.centerIn: parent; text: parent.modelData.label; font.pixelSize: 11; font.weight: Theme.fontWeightTitle }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ShellConfig.nightLightTemperature = parent.modelData.value;
                                        if (ShellConfig.nightLightEnabled)
                                            SystemControlService.applyNightLight();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 132
                visible: SystemControlService.idleAvailable
                color: Theme.surfaceContainer
                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space6
                    StyledText { text: "Automatic screen timeout"; font.weight: Theme.fontWeightLabel }
                    RowLayout {
                        Layout.fillWidth: true; spacing: Theme.space4
                        Repeater {
                            model: [
                                { label: "5 min", value: 300 },
                                { label: "10 min", value: 600 },
                                { label: "20 min", value: 1200 },
                                { label: "30 min", value: 1800 }
                            ]
                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true; implicitHeight: 26; radius: Theme.radiusPill
                                color: ShellConfig.idleTimeoutSeconds === modelData.value
                                    ? Theme.primary : Theme.outlineVariant
                                StyledText { anchors.centerIn: parent; text: parent.modelData.label; font.pixelSize: 11; font.weight: Theme.fontWeightTitle }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        ShellConfig.idleTimeoutSeconds = parent.modelData.value;
                                        if (ShellConfig.idleEnabled)
                                            SystemControlService.applyIdle();
                                    }
                                }
                            }
                        }
                    }
                    QuickToggleTile {
                    highlightChecked: false
                        Layout.fillWidth: true
                        implicitHeight: 48
                        title: "Lock before turning the display off"
                        subtitle: checked ? "Authentication required on return" : "Display only"
                        checked: ShellConfig.idleLockEnabled
                        onActivated: {
                            ShellConfig.idleLockEnabled = !checked;
                            if (ShellConfig.idleEnabled)
                                SystemControlService.applyIdle();
                        }
                    }
                }
            }

            StyledText {
                text: "Diagnostics"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 66
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space2
                        StyledText { text: "Ayame health"; font.weight: Theme.fontWeightLabel }
                        StyledText {
                            text: "Services, dependencies and feature support"
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                        }
                    }
                    Rectangle {
                        implicitWidth: 92
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: diagnosticsPointer.containsMouse
                            ? Theme.primary : Theme.primaryContainer
                        StyledText {
                            anchors.centerIn: parent
                            text: "Run check"
                            color: diagnosticsPointer.containsMouse
                                ? Theme.foregroundPrimary : Theme.foregroundPrimaryContainer
                            font.pixelSize: 11
                            font.weight: Theme.fontWeightTitle
                        }
                        MouseArea {
                            id: diagnosticsPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: diagnostics.openPanel()
                        }
                    }
                }
            }

            StyledText {
                text: "Updates"
                color: Theme.primary
                font.pixelSize: 12
                font.weight: Theme.fontWeightTitle
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 66
                color: Theme.surfaceContainer

                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space12

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space2
                        StyledText {
                            text: "Ayame Shell"
                            font.weight: Theme.fontWeightLabel
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: root.updateStatus
                            color: Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        implicitWidth: 82
                        implicitHeight: 30
                        radius: Theme.radiusPill
                        color: updatePointer.containsMouse && !root.updateBusy
                            ? Theme.primary : Theme.primaryContainer
                        opacity: root.updateBusy ? 0.65 : 1

                        StyledText {
                            anchors.centerIn: parent
                            text: root.updateBusy ? "Updating…" : "Update"
                            color: updatePointer.containsMouse && !root.updateBusy
                                ? Theme.foregroundPrimary
                                : Theme.foregroundPrimaryContainer
                            font.pixelSize: 11
                            font.weight: Theme.fontWeightTitle
                        }

                        MouseArea {
                            id: updatePointer
                            anchors.fill: parent
                            enabled: !root.updateBusy
                            hoverEnabled: true
                            cursorShape: enabled
                                ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.updateAyame()
                        }
                    }
                }
                }
            }
            }
        }

        Rectangle {
            id: scrollTrack
            anchors {
                top: settingsFlickable.top
                bottom: settingsFlickable.bottom
                right: settingsFlickable.right
            }
            width: 4
            radius: Theme.radiusPill
            color: Theme.translucent(Theme.outlineVariant, 0.35)
            visible: settingsFlickable.interactive

            Rectangle {
                width: parent.width
                height: Math.max(40, parent.height
                    * settingsFlickable.height / settingsFlickable.contentHeight)
                y: settingsFlickable.contentY
                    / Math.max(1, settingsFlickable.contentHeight
                        - settingsFlickable.height)
                    * (parent.height - height)
                radius: Theme.radiusPill
                color: Theme.primary
            }
        }

    }

    WallpaperPickerPopup { id: wallpaperPicker; hostWindow: root.hostWindow }
    AiSetupPopup { id: aiSetup; hostWindow: root.hostWindow }
    WeatherSetupPopup { id: weatherSetup; hostWindow: root.hostWindow }
    DiagnosticsPopup { id: diagnostics; hostWindow: root.hostWindow }
}
