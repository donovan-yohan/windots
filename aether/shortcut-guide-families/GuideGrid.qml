pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import "ShortcutIndex.js" as Index

FocusScope {
    id: root

    required property var installed
    required property var configured
    required property bool opened
    readonly property bool reducedMotion: WinSettings.distroReduceMotion
    readonly property string query: search.text
    readonly property bool searchFocus: search.activeFocus
    readonly property var activeMatches: Index.search(Index.scoped(installed, selectedSource), query)
    readonly property var configuredMatches: Index.search(Index.scoped(configured, selectedSource), query)
    readonly property bool fallback: !viewConfigured && query.trim().length > 0
        && activeMatches.length === 0 && configuredMatches.length > 0
    readonly property var matches: viewConfigured || fallback ? configuredMatches : activeMatches

    readonly property int outer: Tokens.padding.extraLarge * (width >= 900 ? 2 : 1)
    readonly property int gap: Tokens.spacing.large
    // A card must fit two text roles and keycaps; use the theme's title em for the floor.
    readonly property int minCardWidth: Math.max(224, Math.ceil(titleMetrics.averageCharacterWidth * 30) + Tokens.padding.large * 2)
    readonly property int columns: Math.max(1, Math.floor((board.width + gap) / (minCardWidth + gap)))
    readonly property real cardWidth: Math.max(1, (board.width - gap * (columns - 1)) / columns)
    property bool viewConfigured: false
    property string selectedSource: "all"
    property bool ready: false
    signal dismiss
    signal retired

    onOpenedChanged: {
        if (opened) search.forceActiveFocus(Qt.PopupFocusReason);
        else if (reducedMotion) Qt.callLater(finishDismissal);
    }
    onReducedMotionChanged: { if (reducedMotion && !opened) Qt.callLater(finishDismissal); }
    onConfiguredChanged: { if (!configured.length) viewConfigured = false; }
    onQueryChanged: board.resetScroll()
    onViewConfiguredChanged: board.resetScroll()
    onSelectedSourceChanged: { viewConfigured = false; board.resetScroll(); }
    Component.onCompleted: {
        search.forceActiveFocus(Qt.PopupFocusReason);
        Qt.callLater(() => { root.ready = true; });
    }
    function finishDismissal(): void {
        if (!opened) retired();
    }
    Keys.onEscapePressed: event => { event.accepted = true; root.dismiss(); }

    FontMetrics { id: titleMetrics; font: Tokens.font.title.builders.small.weight(Font.DemiBold).build() }

    Rectangle {
        anchors.fill: parent
        color: Colours.palette.m3scrim
        opacity: root.opened && (root.ready || root.reducedMotion) ? 0.5 : 0
        Behavior on opacity {
            enabled: !root.reducedMotion
            Anim { type: Anim.SlowEffects }
        }
        MouseArea { anchors.fill: parent; enabled: root.opened; onClicked: root.dismiss() }
    }

    Item {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: root.outer }
        height: headerContents.implicitHeight
        opacity: root.opened && (root.ready || root.reducedMotion) ? 1 : 0
        Behavior on opacity {
            enabled: !root.reducedMotion
            Anim { type: Anim.DefaultEffects }
        }
        transform: Translate {
            y: root.reducedMotion || root.opened && root.ready ? 0 : -Tokens.padding.large
            Behavior on y {
                enabled: !root.reducedMotion
                Anim { type: Anim.DefaultSpatial }
            }
        }

        Column {
            id: headerContents
            width: parent.width
            spacing: Tokens.spacing.medium
            Item {
                height: Math.max(heading.implicitHeight, exitButton.implicitHeight)
                width: parent.width
                StyledText {
                    id: heading
                    objectName: "shortcut-heading"
                    anchors.centerIn: parent
                    width: Math.max(1, parent.width - 2 * (exitButton.width + Tokens.spacing.medium))
                    text: "Keyboard shortcuts"
                    horizontalAlignment: Text.AlignHCenter
                    font: Tokens.font.title.large
                    elide: Text.ElideRight
                }
                TextButton {
                    id: exitButton
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: "Esc"
                    type: TextButton.Tonal
                    Accessible.name: "Close keyboard shortcuts"
                    onClicked: root.dismiss()
                }
            }
            SearchBar {
                id: search
                objectName: "shortcut-search"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, root.minCardWidth * 2 + root.gap)
                focus: true
                enabled: root.opened
                placeholderText: "Search shortcuts"
                Accessible.name: "Search keyboard shortcuts"
                Keys.priority: Keys.BeforeItem
                Keys.onReturnPressed: event => { event.accepted = true; }
                Keys.onEnterPressed: event => { event.accepted = true; }
                Keys.onDownPressed: event => { root.scroll(1); event.accepted = true; }
                Keys.onUpPressed: event => { root.scroll(-1); event.accepted = true; }
                Keys.onEscapePressed: event => { event.accepted = true; root.dismiss(); }
            }
            Item {
                width: parent.width
                height: filters.implicitHeight
                Flow {
                    id: filters
                    objectName: "shortcut-source-filters"
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, idealWidth)
                    spacing: Tokens.spacing.small
                    property int mountedChips: 0
                    readonly property real idealWidth: {
                        let sum = Math.max(0, mountedChips - 1) * spacing;
                        for (let i = 0; i < mountedChips; ++i) sum += sources.itemAt(i)?.implicitWidth ?? 0;
                        return sum;
                    }
                    Repeater {
                        id: sources
                        model: ["all"].concat(Index.sourceOrder)
                        onItemAdded: Qt.callLater(() => { filters.mountedChips = count; })
                        delegate: TextButton {
                            id: chip
                            required property string modelData
                            readonly property bool selected: root.selectedSource === modelData
                            objectName: "shortcut-source-" + modelData
                            text: Index.sourceLabel(modelData)
                            type: TextButton.Tonal
                            isRound: true
                            checked: selected
                            activeColour: tone.fill
                            activeOnColour: tone.ink
                            inactiveColour: Colours.tPalette.m3surfaceContainer
                            inactiveOnColour: tone.accent
                            Accessible.selected: selected
                            Accessible.name: modelData === "all" ? "All shortcut sources" : text
                            onClicked: { root.selectedSource = modelData; search.forceActiveFocus(); }
                            GuideSource { id: tone; source: chip.modelData }
                        }
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Index.scoped(root.configured, root.selectedSource).length > 0
                spacing: Tokens.spacing.small
                TextButton {
                    text: "Shortcuts"
                    type: root.viewConfigured ? TextButton.Text : TextButton.Tonal
                    onClicked: { root.viewConfigured = false; search.forceActiveFocus(); }
                }
                TextButton {
                    text: "Hyprland config"
                    type: root.viewConfigured ? TextButton.Tonal : TextButton.Text
                    onClicked: { root.viewConfigured = true; search.forceActiveFocus(); }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.fallback
                    text: "From WM config"
                    font: Tokens.font.label.medium
                    color: Colours.palette.m3onSurfaceVariant
                }
            }
        }
    }

    function scroll(direction: int): void {
        board.contentY = Math.max(board.originY, Math.min(board.originY + board.contentHeight - board.height,
            board.contentY + direction * Math.max(titleMetrics.lineSpacing * 4, board.height / 4)));
    }

    // Keep one inset scroll clip below the header without painting a backing panel.
    Item {
        id: pane
        objectName: "shortcut-pane"
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: root.outer; topMargin: Tokens.padding.extraLarge }
        opacity: root.opened && (root.ready || root.reducedMotion) ? 1 : 0
        Behavior on opacity {
            enabled: !root.reducedMotion
            Anim { type: Anim.DefaultEffects }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        GuideBoard {
            id: board
            anchors { fill: parent; margins: Tokens.padding.large; rightMargin: Tokens.padding.large + Tokens.padding.extraSmall + Tokens.spacing.small }
            entries: root.matches
            columns: root.columns
            cardWidth: root.cardWidth
            gap: root.gap
            reducedMotion: root.reducedMotion
            armed: root.ready || root.reducedMotion
            opened: root.opened
            launchDistance: root.height
        }
        StyledText {
            anchors { top: board.top; left: board.left }
            visible: root.matches.length === 0 && root.opened
            text: "No matching shortcuts"
            font: Tokens.font.body.large
            color: Colours.palette.m3onSurfaceVariant
        }
    }

    // Let the same shell animation primitive own retirement, including mid-close re-entry.
    SequentialAnimation {
        running: !root.opened && !root.reducedMotion
        PauseAnimation { duration: Math.max(Tokens.anim.durations.expressiveSlowEffects, Tokens.anim.durations.expressiveFastSpatial) }
        ScriptAction { script: root.finishDismissal() }
    }
}
