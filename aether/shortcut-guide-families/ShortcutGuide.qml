pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Windows as Win
import qs.services
import "shortcut-guide-families/ShortcutIndex.js" as Index
import "shortcut-guide-families/ShortcutFamilies.js" as Families
import "shortcut-guide-families/WindowsShortcuts.js" as WindowsIndex
import "shortcut-guide-families" as Grid

Scope {
    id: guide

    property ShellScreen targetScreen: null
    property bool shown: false
    property bool mounted: false
    property var wmBinds: []
    property bool wmReported: false
    property int wmSourceCount: 0
    readonly property var nativeBinds: Win.Hotkeys.binds
    readonly property var configuredBinds: wmReported ? wmBinds : HyprConf.binds.map(b => HyprConf.bindJson(b))
    readonly property var aetherRows: Index.build(wmReported ? wmBinds : [], nativeBinds, tags.value)
    readonly property var configured: wmReported || HyprConf.enabled ? []
        : Families.collapse(Index.build({binds: configuredBinds, enabled: false}, [], tags.value))
    readonly property var windowsRows: WindowsIndex.rows(
        aetherRows.reduce((keys, row) => keys.concat(row.claimKeys), []), tags.value)
    readonly property var aetherCards: Families.collapse(aetherRows)
    readonly property var windowsCards: Families.collapse(windowsRows)
    readonly property var installed: Index.withWorkspaceHelp(aetherCards).concat(windowsCards)

    Component.onCompleted: refresh()

    function open(): void {
        if (shown) return;
        if (!mounted) {
            targetScreen = Quickshell.screens.find(s => Hypr.monitorFor(s) === Hypr.focusedMonitor)
                ?? Quickshell.screens[0] ?? null;
        }
        shown = targetScreen !== null;
        mounted = shown;
        refresh();
    }

    function refresh(): void {
        if (!wmQuery.running && WinSettings.packageDir) wmQuery.running = true;
    }

    function close(): void {
        shown = false;
    }

    function retire(): void {
        if (shown) return;
        mounted = false;
        targetScreen = null;
    }

    Process {
        id: wmQuery
        command: [WinSettings.packageDir + "/qs/hyprctl.exe", "-j", "binds"]
        stdout: StdioCollector { id: wmStdout }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) { guide.wmReported = false; return; }
            try {
                const raw = JSON.parse(wmStdout.text);
                // The shell CLI fallback has a different schema from the separate AetherWM process.
                if (!Array.isArray(raw) || !raw.length || !raw.every(b => b && Number.isInteger(b.modmask)
                    && typeof b.key === "string" && typeof b.dispatcher === "string")) { guide.wmReported = false; return; }
                const next = Index.wmVariants(raw, WinSettings.hyprlandWm && WinSettings.hyprlandAlt).map(Index.fromWm);
                if (JSON.stringify(next) !== JSON.stringify(guide.wmBinds)) guide.wmBinds = next;
                guide.wmSourceCount = raw.length;
                guide.wmReported = true;
            } catch (_) { guide.wmReported = false; } // Keep the configuration view if AetherWM is unavailable.
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged(): void {
            if (guide.mounted && !Quickshell.screens.includes(guide.targetScreen)) {
                guide.close();
                guide.retire();
            }
        }
    }

    FileView {
        id: tags
        path: Qt.resolvedUrl("shortcut-guide/tags.json")
        watchChanges: true
        printErrors: false
        property var value: ({})
        function refresh(): void {
            try {
                const data = JSON.parse(text());
                if (data && typeof data === "object" && !Array.isArray(data)) value = data;
            } catch (_) {} // Missing/invalid optional tags cannot break search or dispatch.
        }
        onLoaded: refresh()
        onFileChanged: reload()
    }

    IpcHandler {
        target: "shortcutguide"
        function open(): void { guide.open(); }
        function close(): void { guide.close(); }
        function refresh(): void { guide.refresh(); }
        function find(query: string): string {
            const row = Index.search(guide.installed, query)[0];
            return JSON.stringify(row ? { title: row.title, keys: row.keys, source: Index.rowSource(row) } : null);
        }
        function catalogue(source: string): string {
            return JSON.stringify(Index.scoped(guide.installed, source).map(row => ({
                title: row.title, group: row.group, source: Index.rowSource(row), keys: row.keys, wmKeys: row.wmKeys ?? [],
                keyDisplay: row.keyDisplay ?? null, variants: row.members?.map(v => ({title:v.title, keys:v.keys})) ?? []
            })));
        }
        function status(): string {
            return JSON.stringify({ shown: guide.shown, mounted: guide.mounted, layout: "masonry-families", display: guide.targetScreen?.name ?? "",
                focused: panel.item?.searchFocus ?? false,
                matches: panel.item?.count ?? 0,
                columns: panel.item?.columns ?? 0,
                installed: guide.installed.length, configured: guide.configured.length,
                wmReported: guide.wmReported, wmCount: guide.wmReported ? guide.wmSourceCount : 0,
                aetherEntries: guide.aetherCards.length, windowsEntries: guide.windowsCards.length,
                actionEntries: guide.aetherRows.length + guide.windowsRows.length,
                sourceCounts: Index.sourceOrder.map(source => [source, Index.scoped(guide.installed, source).length]),
                wmChords: guide.wmReported ? guide.wmBinds.length : 0,
                bound: guide.nativeBinds.some(b => b.target === "shortcutguide" && b.function === "open" && b.mechanism === "hook") });
        }
    }

    LazyLoader {
        id: panel
        active: guide.mounted

        PanelWindow {
            id: window
            readonly property bool searchFocus: surface.searchFocus
            readonly property int count: surface.matches.length
            readonly property int columns: surface.columns
            screen: guide.targetScreen
            contentItem.Tokens.screen: screen?.name ?? ""
            visible: guide.mounted
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            WlrLayershell.namespace: "aether-shortcut-guide"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Grid.GuideGrid {
                id: surface
                anchors.fill: parent
                opened: guide.shown
                installed: guide.installed
                configured: guide.configured
                onDismiss: guide.close()
                onRetired: Qt.callLater(guide.retire)
            }
        }
    }

}
