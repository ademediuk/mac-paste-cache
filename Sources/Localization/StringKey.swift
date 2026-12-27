/// Every interface text. Raw values are the keys in `Strings/<language>.json`.
/// A `%@` in a text is replaced with the argument passed to the localizer.
public enum StringKey: String, CaseIterable, Sendable {
    case tabGeneral, tabHistory, tabAppearance, tabHelp, tabAbout

    case openHistory, pause, resume, settings, quit, closeWindow

    case quitTitle, quitMessage, quitDoNotAsk

    case captureToggle, captureOn, captureOff, captureTip, captureDenied

    case hotkeySection, hotkeyOpen, hotkeyHint, hotkeyRecording, hotkeyTip, hotkeyReset
    case pasteNotAllowed, hotkeyNotAllowed, hotkeyInUse, hotkeyFailed, keySpace

    case launchSection, launchAtLogin, launchUnavailable, launchApproval, launchOpenSettings
    case launchFailed, launchShowWindow

    case historyLimit, historyLimitHint, historyEntrySize, historyEntrySizeHint
    case historyCount, historyMemoryOnly, historyEmpty, writeFailed
    case clear, clearTitle, clearConfirm, cancel, clearMessage
    case unitKB, unitMB

    case language, sameAsSystem, theme, themeLight, themeDark
    case fontSize, fontSmall, fontMedium, fontLarge
    case panelSection, placement, placementHint, placementPointer, placementCustom, visibleItems, visibleItemsHint
    case placeTopLeft, placeTop, placeTopRight
    case placeLeft, placeCenter, placeRight
    case placeBottomLeft, placeBottom, placeBottomRight

    case helpPasteTitle, helpPasteBody
    case helpSkipTitle, helpSkipBody
    case helpMemoryTitle

    case aboutTagline, aboutVersion, aboutBuild, aboutDownload, aboutFeatures, aboutPrivacy
}
