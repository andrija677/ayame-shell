pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property bool ready: false

    property alias barEnabled: values.barEnabled
    property alias barStyle: values.barStyle
    property alias dockEnabled: values.dockEnabled
    property alias dockAutoHide: values.dockAutoHide
    property alias pinnedDockApps: values.pinnedDockApps
    property alias dockAppOrder: values.dockAppOrder
    property alias dockPinHintShown: values.dockPinHintShown
    property alias workspacesEnabled: values.workspacesEnabled
    property alias activeWindowEnabled: values.activeWindowEnabled
    property alias clockEnabled: values.clockEnabled
    property alias clockFormat: values.clockFormat
    property alias dashboardEnabled: values.dashboardEnabled
    property alias quickSettingsEnabled: values.quickSettingsEnabled
    property alias audioEnabled: values.audioEnabled
    property alias networkEnabled: values.networkEnabled
    property alias batteryEnabled: values.batteryEnabled
    property alias trayEnabled: values.trayEnabled
    property alias showPassiveTrayItems: values.showPassiveTrayItems
    property alias animationsEnabled: values.animationsEnabled
    property alias densityMode: values.densityMode
    property alias dynamicColorsEnabled: values.dynamicColorsEnabled
    property alias dynamicColorMode: values.dynamicColorMode
    property alias dynamicColorWallpaper: values.dynamicColorWallpaper
    property alias dynamicColorStyle: values.dynamicColorStyle
    property alias colorScheme: values.colorScheme
    property alias blurEnabled: values.blurEnabled
    property alias wallpaperTintEnabled: values.wallpaperTintEnabled
    property alias workspaceCount: values.workspaceCount
    property alias weatherEnabled: values.weatherEnabled
    property alias weatherLocationName: values.weatherLocationName
    property alias weatherLatitude: values.weatherLatitude
    property alias weatherLongitude: values.weatherLongitude
    property alias weatherTemperatureUnit: values.weatherTemperatureUnit
    property alias notificationServerEnabled: values.notificationServerEnabled
    property alias doNotDisturb: values.doNotDisturb
    property alias clipboardHistoryEnabled: values.clipboardHistoryEnabled
    property alias nightLightEnabled: values.nightLightEnabled
    property alias nightLightTemperature: values.nightLightTemperature
    property alias idleEnabled: values.idleEnabled
    property alias idleTimeoutSeconds: values.idleTimeoutSeconds
    property alias idleLockEnabled: values.idleLockEnabled
    property alias onboardingCompleted: values.onboardingCompleted
    property alias aiEnabled: values.aiEnabled
    property alias aiProvider: values.aiProvider
    property alias aiModel: values.aiModel
    property alias aiBaseUrl: values.aiBaseUrl
    property alias aiPersonality: values.aiPersonality
    property alias aiCustomPrompt: values.aiCustomPrompt

    function save() {
        saveTimer.restart();
    }

    function dockFavorites() {
        return values.pinnedDockApps.length > 0
            ? values.pinnedDockApps.split("|").filter(id => id.length > 0)
            : [];
    }

    function dockAppPinned(desktopId) {
        return desktopId.length > 0 && dockFavorites().indexOf(desktopId) >= 0;
    }

    function dockOrder() {
        return values.dockAppOrder.length > 0
            ? values.dockAppOrder.split("|").filter(id => id.length > 0)
            : [];
    }

    function reorderDockApp(sourceId, targetId, visibleIds, afterTarget) {
        if (!sourceId || !targetId || sourceId === targetId)
            return;
        const order = dockOrder();
        for (let id of visibleIds) {
            if (order.indexOf(id) < 0)
                order.push(id);
        }
        const sourceIndex = order.indexOf(sourceId);
        const targetIndex = order.indexOf(targetId);
        if (sourceIndex < 0 || targetIndex < 0)
            return;
        order.splice(sourceIndex, 1);
        const insertion = order.indexOf(targetId) + (afterTarget ? 1 : 0);
        order.splice(insertion, 0, sourceId);
        values.dockAppOrder = order.join("|");
    }

    function toggleDockFavorite(desktopId) {
        if (desktopId.length === 0)
            return;

        const favorites = dockFavorites();
        const index = favorites.indexOf(desktopId);
        if (index >= 0)
            favorites.splice(index, 1);
        else
            favorites.push(desktopId);
        values.pinnedDockApps = favorites.join("|");
    }

    function resetDefaults() {
        values.barEnabled = true;
        values.barStyle = "floating";
        values.dockEnabled = true;
        values.dockAutoHide = false;
        values.pinnedDockApps = "";
        values.dockAppOrder = "";
        values.dockPinHintShown = false;
        values.workspacesEnabled = true;
        values.activeWindowEnabled = true;
        values.clockEnabled = true;
        values.clockFormat = "24h";
        values.dashboardEnabled = true;
        values.quickSettingsEnabled = true;
        values.audioEnabled = true;
        values.networkEnabled = true;
        values.batteryEnabled = true;
        values.trayEnabled = true;
        values.showPassiveTrayItems = true;
        values.animationsEnabled = true;
        values.densityMode = "normal";
        values.dynamicColorsEnabled = true;
        values.dynamicColorMode = "automatic";
        values.dynamicColorWallpaper = "";
        values.dynamicColorStyle = "tonal";
        values.colorScheme = "light";
        values.blurEnabled = false;
        values.wallpaperTintEnabled = true;
        values.workspaceCount = 5;
        values.weatherEnabled = false;
        values.weatherLocationName = "";
        values.weatherLatitude = 0;
        values.weatherLongitude = 0;
        values.weatherTemperatureUnit = "celsius";
        values.notificationServerEnabled = false;
        values.doNotDisturb = false;
        values.clipboardHistoryEnabled = false;
        values.nightLightEnabled = false;
        values.nightLightTemperature = 4500;
        values.idleEnabled = false;
        values.idleTimeoutSeconds = 600;
        values.idleLockEnabled = true;
        values.onboardingCompleted = false;
        values.aiEnabled = false;
        values.aiProvider = "gemini";
        values.aiModel = "gemini-2.5-flash";
        values.aiBaseUrl = "";
        values.aiPersonality = "assistant";
        values.aiCustomPrompt = "";
        save();
    }

    property Timer saveTimer: Timer {
        interval: 150
        onTriggered: settingsFile.writeAdapter()
    }

    property FileView settingsFile: FileView {
        id: settingsFile
        path: Quickshell.dataDir + "/settings.json"
        preload: true
        watchChanges: true
        atomicWrites: true
        printErrors: false

        onLoaded: root.ready = true
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.ready = true;
            else
                console.error("Could not load Ayame settings:", FileViewError.toString(error));
        }

        onAdapterUpdated: root.save()

        JsonAdapter {
            id: values

            property bool barEnabled: true
            property string barStyle: "floating"
            property bool dockEnabled: true
            property bool dockAutoHide: false
            property string pinnedDockApps: ""
            property string dockAppOrder: ""
            property bool dockPinHintShown: false
            property bool workspacesEnabled: true
            property bool activeWindowEnabled: true
            property bool clockEnabled: true
            property string clockFormat: "24h"
            property bool dashboardEnabled: true
            property bool quickSettingsEnabled: true
            property bool audioEnabled: true
            property bool networkEnabled: true
            property bool batteryEnabled: true
            property bool trayEnabled: true
            property bool showPassiveTrayItems: true
            property bool animationsEnabled: true
            property string densityMode: "normal"
            property bool dynamicColorsEnabled: true
            property string dynamicColorMode: "automatic"
            property string dynamicColorWallpaper: ""
            property string dynamicColorStyle: "tonal"
            property string colorScheme: "light"
            property bool blurEnabled: false
            property bool wallpaperTintEnabled: true
            property int workspaceCount: 5
            property bool weatherEnabled: false
            property string weatherLocationName: ""
            property real weatherLatitude: 0
            property real weatherLongitude: 0
            property string weatherTemperatureUnit: "celsius"
            property bool notificationServerEnabled: false
            property bool doNotDisturb: false
            property bool clipboardHistoryEnabled: false
            property bool nightLightEnabled: false
            property int nightLightTemperature: 4500
            property bool idleEnabled: false
            property int idleTimeoutSeconds: 600
            property bool idleLockEnabled: true
            property bool onboardingCompleted: false
            property bool aiEnabled: false
            property string aiProvider: "gemini"
            property string aiModel: "gemini-2.5-flash"
            property string aiBaseUrl: ""
            property string aiPersonality: "assistant"
            property string aiCustomPrompt: ""
        }
    }
}
