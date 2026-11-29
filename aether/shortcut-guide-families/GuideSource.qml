import QtQuick
import qs.services

QtObject {
    required property string source
    readonly property color fill: {
        switch (source) {
        case "wm": return Colours.palette.m3primaryContainer;
        case "caelestia": return Colours.palette.m3tertiaryContainer;
        case "aether": return Colours.palette.m3secondaryContainer;
        default: return Colours.palette.m3surfaceContainerHighest;
        }
    }
    readonly property color ink: {
        switch (source) {
        case "wm": return Colours.palette.m3onPrimaryContainer;
        case "caelestia": return Colours.palette.m3onTertiaryContainer;
        case "aether": return Colours.palette.m3onSecondaryContainer;
        default: return Colours.palette.m3onSurface;
        }
    }
    readonly property color accent: {
        switch (source) {
        case "wm": return Colours.palette.m3primary;
        case "caelestia": return Colours.palette.m3tertiary;
        case "aether": return Colours.palette.m3secondary;
        default: return Colours.palette.m3onSurfaceVariant;
        }
    }
}
