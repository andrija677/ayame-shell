import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Wayland
import "../../components"
import "../../settings"
import "../../services"
import "../../theme"
import "../settings"

PanelWindow {
    id: root

    signal powerRequested()
    signal utilityRequested(string page)

    required property var hostWindow
    readonly property bool open: panelOpen || settingsPanel.panelOpen
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var audio: sink?.audio ?? null
    readonly property var audioSinks: {
        Pipewire.nodes.values;
        const sinks = [];
        for (const node of Pipewire.nodes.values) {
            if (node.ready && node.audio
                    && (node.type & PwNodeType.AudioSink) !== 0)
                sinks.push(node);
        }
        sinks.sort((a, b) => a.description.localeCompare(b.description));
        return sinks;
    }
    readonly property var battery: UPower.displayDevice
    readonly property bool batteryAvailable: battery?.isPresent
        && battery?.isLaptopBattery
    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property var connectedWifi: {
        for (const device of Networking.devices.values) {
            if (device.type !== DeviceType.Wifi)
                continue;
            for (const network of device.networks.values) {
                if (network.connected)
                    return network;
            }
        }
        return null;
    }
    readonly property var connectedDevice: {
        let fallback = null;
        for (const device of Networking.devices.values) {
            if (!device.connected)
                continue;
            const name = (device.name || "").toLowerCase();
            if (/^(wl|wlan)/.test(name) || /^(enp|eno|ens|eth)/.test(name))
                return device;
            if (name !== "lo" && !fallback)
                fallback = device;
        }
        return fallback;
    }
    readonly property var wifiDevice: {
        for (const device of Networking.devices.values) {
            if (device.type === DeviceType.Wifi)
                return device;
        }
        return null;
    }
    readonly property bool networkOnline: Networking.connectivity
        === NetworkConnectivity.Full
    readonly property bool networkLimited: Networking.connectivity
        === NetworkConnectivity.Limited
        || Networking.connectivity === NetworkConnectivity.Portal

    function wifiSignalPercent(strength) {
        const value = Number(strength) || 0;
        return Math.round(Math.max(0, Math.min(100,
            value > 1 ? value : value * 100)));
    }
    readonly property int connectedBluetoothCount: {
        let count = 0;
        for (let device of Bluetooth.devices.values) {
            if (device.connected)
                count++;
        }
        return count;
    }
    readonly property var powerProfileOptions: {
        const options = [
            { label: "Saver", value: PowerProfile.PowerSaver },
            { label: "Balanced", value: PowerProfile.Balanced }
        ];
        if (PowerProfiles.hasPerformanceProfile)
            options.push({ label: "Performance", value: PowerProfile.Performance });
        return options;
    }
    property bool panelOpen: false
    property bool keepAwake: false
    property bool outputsOpen: false

    MotionProgress { id: motion; open: root.panelOpen }

    function toggle() {
        if (open)
            closePanel();
        else
            openPanel();
    }

    function openPanel() {
        if (settingsPanel.panelOpen)
            settingsPanel.closePanel();
        closeTimer.stop();
        panelOpen = false;
        visible = true;
        openTimer.restart();
    }

    function closePanel() {
        openTimer.stop();
        panelOpen = false;
        if (settingsPanel.panelOpen) {
            closeTimer.stop();
            settingsPanel.closePanel();
        } else {
            closeTimer.restart();
        }
    }

    function openSettings() {
        openTimer.stop();
        closeTimer.stop();
        panelOpen = false;
        visible = false;
        settingsPanel.openPanel();
    }

    function setVolumeFromX(position) {
        if (!audio)
            return;
        audio.volume = Math.max(0, Math.min(1, position / volumeTrack.width));
    }

    function setBrightnessFromX(position) {
        SystemControlService.setBrightness(Math.max(1,
            Math.min(100, position / brightnessTrack.width * 100)));
    }

    function setKeyboardBrightnessFromX(position) {
        SystemControlService.setKeyboardBrightness(Math.max(0,
            Math.min(100, position / keyboardTrack.width * 100)));
    }

    function nonWifiConnectionLabel(device) {
        const name = (device?.name || "").toLowerCase();
        if (/^(enp|eno|ens|eth)/.test(name))
            return "Connected • wired";
        if (/^(br-|docker|podman|virbr|vnet|tun|tap|wg|tailscale)/.test(name))
            return "Connected • virtual";
        return "Connected";
    }

    screen: hostWindow.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "ayame-shell-quick-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible
        ? WlrLayershell.OnDemand : WlrLayershell.None

    Shortcut {
        sequence: "Escape"
        enabled: root.visible
        onActivated: root.closePanel()
    }

    onVisibleChanged: {
        if (!visible) {
            closeTimer.stop();
            panelOpen = false;
        }
    }

    PwObjectTracker { objects: root.audioSinks }

    IdleInhibitor {
        window: root.hostWindow
        enabled: root.keepAwake
    }

    Timer {
        id: openTimer
        interval: Theme.motionMapGrace
        onTriggered: root.panelOpen = true
    }

    Timer {
        id: closeTimer
        interval: Theme.motionNormal + Theme.motionUnmapGrace
        onTriggered: root.visible = false
    }

    MouseArea { anchors.fill: parent; onClicked: root.closePanel() }

    Surface {
        id: panel
        anchors {
            top: parent.top
            right: parent.right
            topMargin: -Theme.space4
                + (Theme.space8 + Theme.space4) * motion.value
            rightMargin: Theme.outerMargin
        }
        width: Math.min(340, root.width - Theme.space16)
        height: Math.min(content.implicitHeight + Theme.space24,
            root.height - Theme.space24 * 2)
        opacity: motion.value
        radius: Theme.radiusLarge
        color: Theme.surface
        clip: true

        MouseArea { anchors.fill: parent }

        transform: Scale {
            id: panelScale
            origin.x: panel.width
            origin.y: 0
            xScale: 0.92 + 0.08 * motion.value
            yScale: 0.84 + 0.16 * motion.value
        }

        Flickable {
            id: quickSettingsFlickable
            anchors { fill: parent; margins: Theme.space12 }
            contentWidth: width
            contentHeight: content.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: content
                width: quickSettingsFlickable.width
                spacing: Theme.space12

            StyledText {
                text: "Quick Settings"
                font.pixelSize: Theme.fontTitle
                font.weight: Theme.fontWeightTitle
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 82 + (root.outputsOpen
                    ? root.audioSinks.length * 34 + Theme.space8 : 0)
                color: Theme.surfaceContainer

                Behavior on implicitHeight {
                    NumberAnimation { duration: Theme.motionNormal; easing.type: Theme.easeEnter }
                }

                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space8

                    RowLayout {
                        Layout.fillWidth: true
                        StyledText { text: "Volume"; Layout.fillWidth: true }
                        StyledText {
                            text: root.audio?.muted ? "Muted"
                                : Math.round((root.audio?.volume ?? 0) * 100) + "%"
                            color: root.audio?.muted
                                ? Theme.error : Theme.foregroundSurfaceVariant
                            font.pixelSize: Theme.fontSmall
                            font.weight: Theme.fontWeightLabel
                        }
                        Rectangle {
                            visible: root.audioSinks.length > 1
                            implicitWidth: 78
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: outputPointer.containsMouse || root.outputsOpen
                                ? Theme.primaryContainer : Theme.surfaceContainerHigh
                            StyledText {
                                anchors.centerIn: parent
                                text: root.outputsOpen ? "Outputs  ⌃" : "Outputs  ⌄"
                                color: Theme.foregroundPrimaryContainer
                                font.pixelSize: 9
                                font.weight: Theme.fontWeightTitle
                            }
                            MouseArea {
                                id: outputPointer
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.outputsOpen = !root.outputsOpen
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space8

                        Rectangle {
                            implicitWidth: 32
                            implicitHeight: 32
                            radius: Theme.radiusPill
                            color: root.audio?.muted
                                ? Theme.error
                                : mutePointer.containsMouse
                                    ? Theme.primaryContainer
                                    : Theme.surfaceContainerHigh
                            scale: mutePointer.pressed ? 0.9 : 1
                            Behavior on scale {
                                NumberAnimation { duration: Theme.motionFast }
                            }
                            StyledText {
                                anchors.centerIn: parent
                                text: root.audio?.muted ? "󰝟" : "󰕾"
                                color: root.audio?.muted
                                    ? Theme.foregroundPrimary
                                    : Theme.foregroundSurface
                                font.pixelSize: 15
                                font.weight: Theme.fontWeightTitle
                            }
                            MouseArea {
                                id: mutePointer
                                anchors.fill: parent
                                enabled: root.audio !== null
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: root.audio.muted = !root.audio.muted
                            }
                        }

                        Rectangle {
                            id: volumeTrack
                            Layout.fillWidth: true
                            implicitHeight: 6
                            radius: 3
                            color: Theme.outlineVariant

                            Rectangle {
                                width: parent.width * Math.min(1, root.audio?.volume ?? 0)
                                height: parent.height
                                radius: parent.radius
                                color: root.audio?.muted ? Theme.outline : Theme.primary
                            }
                            Rectangle {
                                x: Math.max(0, Math.min(parent.width - width,
                                    parent.width * Math.min(1, root.audio?.volume ?? 0)
                                    - width / 2))
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 14
                                radius: 7
                                color: root.audio?.muted ? Theme.outline : Theme.primary
                            }
                            MouseArea {
                                anchors { fill: parent; margins: -Theme.space8 }
                                enabled: root.audio !== null
                                cursorShape: Qt.PointingHandCursor
                                onPressed: event => root.setVolumeFromX(event.x)
                                onPositionChanged: event => {
                                    if (pressed)
                                        root.setVolumeFromX(event.x);
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.outputsOpen
                        spacing: Theme.space4

                        Repeater {
                            model: root.audioSinks

                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 30
                                radius: Theme.radiusMedium
                                color: modelData === Pipewire.defaultAudioSink
                                    ? Theme.primaryContainer
                                    : sinkPointer.containsMouse
                                        ? Theme.surfaceContainerHigh : "transparent"
                                RowLayout {
                                    anchors { fill: parent; leftMargin: Theme.space8; rightMargin: Theme.space8 }
                                    StyledText {
                                        text: modelData === Pipewire.defaultAudioSink ? "●" : "○"
                                        color: Theme.primary
                                        font.pixelSize: 9
                                    }
                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.description || modelData.nickname || modelData.name
                                        elide: Text.ElideRight
                                        font.pixelSize: Theme.fontSmall
                                    }
                                }
                                MouseArea {
                                    id: sinkPointer
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        Pipewire.preferredDefaultAudioSink = modelData;
                                        root.outputsOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: SystemControlService.brightnessAvailable ? 66 : 0
                visible: SystemControlService.brightnessAvailable
                color: Theme.surfaceContainer
                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space8
                    RowLayout {
                        Layout.fillWidth: true
                        StyledText { text: "Screen brightness"; Layout.fillWidth: true }
                        StyledText { text: SystemControlService.brightness + "%"; color: Theme.foregroundSurfaceVariant; font.pixelSize: Theme.fontSmall }
                    }
                    Rectangle {
                        id: brightnessTrack
                        Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.outlineVariant
                        Rectangle { width: parent.width * SystemControlService.brightness / 100; height: parent.height; radius: parent.radius; color: Theme.primary }
                        MouseArea {
                            anchors { fill: parent; margins: -Theme.space8 }
                            cursorShape: Qt.PointingHandCursor
                            onPressed: event => root.setBrightnessFromX(event.x)
                            onPositionChanged: event => { if (pressed) root.setBrightnessFromX(event.x); }
                        }
                    }
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: SystemControlService.keyboardBacklightAvailable ? 66 : 0
                visible: SystemControlService.keyboardBacklightAvailable
                color: Theme.surfaceContainer
                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space8
                    RowLayout {
                        Layout.fillWidth: true
                        StyledText { text: "Keyboard backlight"; Layout.fillWidth: true }
                        StyledText { text: SystemControlService.keyboardBrightness + "%"; color: Theme.foregroundSurfaceVariant; font.pixelSize: Theme.fontSmall }
                    }
                    Rectangle {
                        id: keyboardTrack
                        Layout.fillWidth: true; implicitHeight: 6; radius: 3; color: Theme.outlineVariant
                        Rectangle { width: parent.width * SystemControlService.keyboardBrightness / 100; height: parent.height; radius: parent.radius; color: Theme.primary }
                        MouseArea {
                            anchors { fill: parent; margins: -Theme.space8 }
                            cursorShape: Qt.PointingHandCursor
                            onPressed: event => root.setKeyboardBrightnessFromX(event.x)
                            onPositionChanged: event => { if (pressed) root.setKeyboardBrightnessFromX(event.x); }
                        }
                    }
                }
            }

            QuickToggleTile {
                Layout.fillWidth: true
                title: root.connectedWifi?.name || "Network"
                subtitle: SessionService.networkingBusy ? "Switching…"
                    : !SessionService.networkingEnabled ? "All connections disabled"
                    : root.connectedWifi
                        ? "Wi-Fi • " + root.wifiSignalPercent(root.connectedWifi.signalStrength) + "% signal"
                        : root.networkOnline
                            ? root.nonWifiConnectionLabel(root.connectedDevice)
                        : root.networkLimited ? "Limited internet access"
                        : Networking.wifiHardwareEnabled && Networking.wifiEnabled
                            ? "Wi-Fi enabled • not connected" : "Offline"
                checked: SessionService.networkingEnabled
                interactive: !SessionService.networkingBusy
                onActivated: SessionService.toggleNetworking()
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: root.wifiDevice ? 48 : 0
                visible: root.wifiDevice !== null
                color: wifiNetworksPointer.containsMouse
                    ? Theme.surfaceContainerHigh : Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    StyledText { text: "Wi-Fi networks"; Layout.fillWidth: true }
                    StyledText {
                        text: Networking.wifiEnabled ? "Browse  ›" : "Turn on  ›"
                        color: Theme.primary
                        font.pixelSize: 9
                        font.weight: Theme.fontWeightTitle
                    }
                }
                MouseArea {
                    id: wifiNetworksPointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.closePanel();
                        wifiSetup.openPanel();
                    }
                }
            }

            QuickToggleTile {
                Layout.fillWidth: true
                visible: root.bluetoothAdapter !== null
                title: "Bluetooth"
                subtitle: !root.bluetoothAdapter?.enabled ? "Off"
                    : root.connectedBluetoothCount === 0 ? "No devices connected"
                    : root.connectedBluetoothCount === 1 ? "1 device connected"
                    : root.connectedBluetoothCount + " devices connected"
                checked: root.bluetoothAdapter?.enabled ?? false
                interactive: root.bluetoothAdapter !== null
                onActivated: root.bluetoothAdapter.enabled
                    = !root.bluetoothAdapter.enabled
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: root.bluetoothAdapter ? 48 : 0
                visible: root.bluetoothAdapter !== null
                color: bluetoothDevicesPointer.containsMouse
                    ? Theme.surfaceContainerHigh : Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    StyledText { text: "Bluetooth devices"; Layout.fillWidth: true }
                    StyledText {
                        text: "Manage  ›"
                        color: Theme.primary
                        font.pixelSize: 9
                        font.weight: Theme.fontWeightTitle
                    }
                }
                MouseArea {
                    id: bluetoothDevicesPointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.closePanel();
                        bluetoothSetup.openPanel();
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.space8

                QuickToggleTile {
                    Layout.fillWidth: true
                    title: "Keep awake"
                    subtitle: checked ? "Screen stays on" : "Uses idle rules"
                    checked: root.keepAwake
                    onActivated: root.keepAwake = !checked
                }

                QuickToggleTile {
                    Layout.fillWidth: true
                    title: "Gaming mode"
                    subtitle: SessionService.gameModeBusy ? "Switching…"
                        : checked ? "Effects reduced" : "Standard mode"
                    checked: SessionService.gameMode
                    interactive: !SessionService.gameModeBusy
                    onActivated: SessionService.toggleGameMode()
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: 78
                color: Theme.surfaceContainer

                ColumnLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    spacing: Theme.space8

                    StyledText {
                        text: "Power profile"
                        font.weight: Theme.fontWeightLabel
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.space4

                        Repeater {
                            model: root.powerProfileOptions

                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 26
                                radius: Theme.radiusPill
                                color: PowerProfiles.profile === modelData.value
                                    ? Theme.primary : profilePointer.containsMouse
                                        ? Theme.surfaceContainerHigh
                                        : Theme.outlineVariant

                                StyledText {
                                    anchors.centerIn: parent
                                    text: parent.modelData.label
                                    color: PowerProfiles.profile === parent.modelData.value
                                        ? Theme.foregroundPrimary
                                        : Theme.foregroundSurfaceVariant
                                    font.pixelSize: 9
                                    font.weight: Theme.fontWeightTitle
                                }

                                MouseArea {
                                    id: profilePointer
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: PowerProfiles.profile
                                        = parent.modelData.value
                                }
                            }
                        }
                    }
                }
            }

            Surface {
                Layout.fillWidth: true
                implicitHeight: root.batteryAvailable ? 62 : 0
                visible: root.batteryAvailable
                color: Theme.surfaceContainer
                RowLayout {
                    anchors { fill: parent; margins: Theme.space12 }
                    StyledText { text: "Battery"; Layout.fillWidth: true }
                    StyledText {
                        text: Math.round(Math.max(0, Math.min(1,
                            root.battery?.percentage ?? 0)) * 100) + "%"
                        color: Theme.foregroundSurfaceVariant
                        font.pixelSize: Theme.fontSmall
                        font.weight: Theme.fontWeightLabel
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                uniformCellWidths: true
                uniformCellHeights: true
                rowSpacing: Theme.space8
                columnSpacing: Theme.space8

                QuickActionButton {
                    Layout.fillWidth: true
                    icon: "󰌌"
                    label: "Keybinds"
                    onActivated: {
                        root.closePanel();
                        root.utilityRequested("keys");
                    }
                }

                QuickActionButton {
                    Layout.fillWidth: true
                    icon: "󰄀"
                    label: "Screenshot"
                    onActivated: {
                        root.closePanel();
                        root.utilityRequested("capture");
                    }
                }

                QuickActionButton {
                    Layout.fillWidth: true
                    icon: "󰒓"
                    label: "Ayame Settings"
                    primary: true
                    onActivated: root.openSettings()
                }

                QuickActionButton {
                    Layout.fillWidth: true
                    icon: "󰅌"
                    label: "Clipboard"
                    onActivated: {
                        root.closePanel();
                        clipboardPanel.openPanel();
                    }
                }

                QuickActionButton {
                    Layout.fillWidth: true
                    visible: SystemControlService.displaysAvailable
                    icon: "󰍹"
                    label: "Displays"
                    onActivated: {
                        root.closePanel();
                        displayPanel.openPanel();
                    }
                }

                QuickActionButton {
                    Layout.fillWidth: true
                    icon: "󰐥"
                    label: "Power"
                    danger: true
                    onActivated: {
                        root.closePanel();
                        root.powerRequested();
                    }
                }
            }
        }
        }

        Rectangle {
            anchors {
                top: quickSettingsFlickable.top
                bottom: quickSettingsFlickable.bottom
                right: quickSettingsFlickable.right
            }
            width: 3
            radius: Theme.radiusPill
            color: Theme.translucent(Theme.outlineVariant, 0.3)
            visible: quickSettingsFlickable.interactive

            Rectangle {
                width: parent.width
                height: Math.max(36, parent.height
                    * quickSettingsFlickable.height
                    / quickSettingsFlickable.contentHeight)
                y: quickSettingsFlickable.contentY
                    / Math.max(1, quickSettingsFlickable.contentHeight
                        - quickSettingsFlickable.height)
                    * (parent.height - height)
                radius: Theme.radiusPill
                color: Theme.primary
            }
        }
    }

    SettingsPopup {
        id: settingsPanel
        hostWindow: root.hostWindow
        onDismissed: {
            closeTimer.stop();
            root.visible = false;
        }
    }

    WifiSetupPopup {
        id: wifiSetup
        hostWindow: root.hostWindow
        wifiDevice: root.wifiDevice
    }
    BluetoothSetupPopup {
        id: bluetoothSetup
        hostWindow: root.hostWindow
        adapter: root.bluetoothAdapter
    }
    ClipboardPopup { id: clipboardPanel; hostWindow: root.hostWindow }
    DisplayPopup { id: displayPanel; hostWindow: root.hostWindow }
}
