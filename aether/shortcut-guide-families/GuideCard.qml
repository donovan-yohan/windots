pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import qs.components
import qs.services
import "ShortcutIndex.js" as Index
import "ShortcutFamilies.js" as Families

StyledRect {
    id: card
    required property var entry
    property bool exposed: true
    readonly property string chordText: entry.keyDisplay ?? Families.formatKeys(entry.keys)
    readonly property bool hasChord: chordText.length > 0
    readonly property bool multiLine: chordText.indexOf("\n") >= 0
    readonly property string source: Index.rowSource(entry)
    readonly property string categoryText: entry.id ? (source === "windows" ? entry.group
        : Index.sourceLabel(source) + " · " + (entry.group === "Windows" ? "Window control" : entry.group)) : ""
    readonly property font titleFont: Tokens.font.title.builders.small.weight(Font.DemiBold).build()
    readonly property font detailFont: Tokens.font.body.medium
    readonly property font chordFont: Tokens.font.label.medium
    readonly property font categoryFont: Tokens.font.label.small
    readonly property real inset: Tokens.padding.large
    readonly property real gap: Tokens.spacing.small
    readonly property real padX: Tokens.padding.medium
    readonly property real padY: Tokens.padding.extraSmall
    readonly property bool stacked: hasChord && (multiLine || chord.implicitWidth + category.implicitWidth + 4 * padX + gap > contents.width)
    GuideSource { id: palette; source: card.source }

    signal metricsChanged
    onTitleFontChanged: metricsChanged()
    onDetailFontChanged: metricsChanged()
    onChordFontChanged: metricsChanged()
    onCategoryFontChanged: metricsChanged()
    onInsetChanged: metricsChanged()
    onGapChanged: metricsChanged()
    onPadXChanged: metricsChanged()
    onPadYChanged: metricsChanged()

    // Use the same wrapped text, anchors and footer for the measuring card and the painted tiles.
    function measuredHeight(row: var): real {
        entry = row;
        title.forceLayout();
        detail.forceLayout();
        chord.forceLayout();
        category.forceLayout();
        return implicitHeight;
    }

    implicitHeight: Math.ceil(footer.y + footer.height + 2 * inset)
    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.extraLarge
    Accessible.ignored: !exposed
    Accessible.role: Accessible.StaticText
    Accessible.name: entry.title + (hasChord ? ", " + chordText : "") + ". " + entry.detail + " " + categoryText

    Item {
        id: contents
        anchors { top: parent.top; left: parent.left; right: parent.right; margins: card.inset }
        StyledText {
            id: title
            objectName: "shortcut-card-title"
            width: parent.width
            height: contentHeight
            text: card.entry.title
            font: card.titleFont
            color: palette.accent
            wrapMode: Text.Wrap
        }
        StyledText {
            id: detail
            readonly property bool hasDetail: text.length > 0
            anchors { top: title.bottom; topMargin: hasDetail ? card.gap : 0 }
            width: parent.width
            height: hasDetail ? contentHeight : 0
            visible: hasDetail
            text: card.entry.detail
            font: card.detailFont
            color: Colours.palette.m3onSurfaceVariant
            wrapMode: Text.Wrap
        }
        Item {
            id: footer
            anchors { top: detail.bottom; topMargin: card.gap }
            width: parent.width
            height: card.stacked ? keycap.height + card.gap + pill.height : Math.max(keycap.height, pill.height)

            StyledRect {
                id: keycap
                objectName: "shortcut-keycap"
                visible: card.hasChord
                y: card.stacked ? 0 : parent.height - height
                width: Math.min(parent.width, chord.implicitWidth + 2 * card.padX)
                height: card.hasChord ? chord.contentHeight + 2 * card.padY : 0
                radius: Tokens.rounding.medium
                color: Colours.tPalette.m3surfaceContainerHighest
                StyledText {
                    id: chord
                    anchors { fill: parent; leftMargin: card.padX; rightMargin: card.padX }
                    verticalAlignment: Text.AlignVCenter
                    text: card.chordText
                    textFormat: Text.PlainText
                    font: card.chordFont
                    wrapMode: Text.Wrap
                }
            }
            StyledRect {
                id: pill
                objectName: "shortcut-category-pill"
                anchors { right: parent.right; bottom: parent.bottom }
                width: Math.min(parent.width, category.implicitWidth + 2 * card.padX)
                height: category.contentHeight + 2 * card.padY
                radius: Tokens.rounding.full
                color: palette.fill
                StyledText {
                    id: category
                    anchors { fill: parent; leftMargin: card.padX; rightMargin: card.padX }
                    text: card.categoryText
                    font: card.categoryFont
                    color: palette.ink
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
