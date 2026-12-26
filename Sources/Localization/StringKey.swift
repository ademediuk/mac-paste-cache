/// Every interface text. Raw values are the keys in `Strings/<language>.json`.
/// A `%@` in a text is replaced with the argument passed to the localizer.
public enum StringKey: String, CaseIterable, Sendable {
    // Window
    case tabGeneral, tabHistory, tabAppearance, tabHelp, tabAbout

    // Commands
    case openHistory, pause, resume, settings, quit, closeWindow

    // Capture
    case captureToggle, captureOn, captureOff, captureTip, captureDenied

    // Shortcut
    case hotkeySection, hotkeyOpen, hotkeyHint, hotkeyRecording, hotkeyTip, hotkeyReset
    case pasteNotAllowed, hotkeyNotAllowed, hotkeyInUse, hotkeyFailed, keySpace

    // Startup
    case launchSection, launchAtLogin, launchUnavailable, launchApproval, launchOpenSettings
    case launchFailed, launchShowWindow

    // History
    case historyLimit, historyLimitHint, historyEntrySize, historyEntrySizeHint
    case historyCount, historyMemoryOnly, historyEmpty, writeFailed
    case clear, clearTitle, clearConfirm, cancel, clearMessage
    case unitKB, unitMB

    // Appearance
    case language, sameAsSystem, theme, themeLight, themeDark
    case fontSize, fontSmall, fontMedium, fontLarge
    case panelSection, placement, placementHint, placementPointer, placementCustom, visibleItems, visibleItemsHint
    case placeTopLeft, placeTop, placeTopRight
    case placeLeft, placeCenter, placeRight
    case placeBottomLeft, placeBottom, placeBottomRight

    // Help
    case helpPasteTitle, helpPasteBody
    case helpSkipTitle, helpSkipBody
    case helpMemoryTitle

    // About
    case aboutTagline, aboutVersion, aboutBuild, aboutDownload, aboutFeatures, aboutPrivacy
}
