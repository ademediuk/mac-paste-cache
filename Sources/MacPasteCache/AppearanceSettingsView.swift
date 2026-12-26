import Core
import Localization
import SwiftUI

struct AppearanceSettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        let text = model.localizer
        Form {
            Section {
                Picker(text(.language), selection: model.binding(\.language)) {
                    Text(text(.sameAsSystem)).tag(AppLanguage?.none)
                    Divider()
                    ForEach(AppLanguage.allCases, id: \.self) { language in
                        Text(language.nativeName).tag(AppLanguage?.some(language))
                    }
                }
                Picker(text(.theme), selection: model.binding(\.theme)) {
                    Text(text(.sameAsSystem)).tag(AppTheme.system)
                    Text(text(.themeLight)).tag(AppTheme.light)
                    Text(text(.themeDark)).tag(AppTheme.dark)
                }
            }

            Section {
                LabeledContent(text(.fontSize)) {
                    Picker(text(.fontSize), selection: model.binding(\.fontSize)) {
                        Text(text(.fontSmall)).tag(AppFontSize.small)
                        Text(text(.fontMedium)).tag(AppFontSize.medium)
                        Text(text(.fontLarge)).tag(AppFontSize.large)
                    }
                    .pickerStyle(.radioGroup)
                    .horizontalRadioGroupLayout()
                    .labelsHidden()
                    .fixedSize()
                }
                LabeledContent {
                    PlacementPicker(selection: model.binding(\.panelPlacement))
                } label: {
                    Text(text(.placement))
                    Hint(text(.placementHint))
                }
                LabeledContent {
                    HStack(spacing: 6) {
                        Text(String(model.settings.visibleItemCount)).monospacedDigit()
                        Stepper(
                            text(.visibleItems),
                            value: model.binding(\.visibleItemCount),
                            in: AppSettings.visibleItemRange
                        )
                        .labelsHidden()
                    }
                } label: {
                    Text(text(.visibleItems))
                    Hint(text(.visibleItemsHint))
                }
            } header: {
                SectionTitle(text(.panelSection))
            }
        }
        .formStyle(.grouped)
    }
}

/// A miniature screen with nine places for the panel, and a button for the mouse pointer.
/// A place chosen by dragging the panel is only shown, it cannot be set here.
private struct PlacementPicker: View {
    @Environment(\.localizer) private var text
    @Binding var selection: PanelPlacement

    private static let grid: [[(PanelPlacement, StringKey)]] = [
        [(.topLeft, .placeTopLeft), (.top, .placeTop), (.topRight, .placeTopRight)],
        [(.left, .placeLeft), (.center, .placeCenter), (.right, .placeRight)],
        [(.bottomLeft, .placeBottomLeft), (.bottom, .placeBottom), (.bottomRight, .placeBottomRight)],
    ]

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            VStack(spacing: 4) {
                ForEach(Self.grid.indices, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(Self.grid[row], id: \.0) { placement, name in
                            cell(placement, name: text(name)) {
                                Color.clear.frame(width: 44, height: 24)
                            }
                        }
                    }
                }
            }
            // Left stays left, also in right-to-left languages.
            .environment(\.layoutDirection, .leftToRight)

            button(.pointer, .placementPointer, symbol: "cursorarrow")
            if selection == .custom {
                button(.custom, .placementCustom, symbol: "hand.draw")
            }
        }
    }

    private func button(_ placement: PanelPlacement, _ name: StringKey, symbol: String) -> some View {
        cell(placement, name: text(name)) {
            Label(text(name), systemImage: symbol)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
        }
    }

    private func cell<Content: View>(
        _ placement: PanelPlacement,
        name: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isSelected = selection == placement
        return Button { selection = placement } label: {
            content()
                .foregroundColor(isSelected ? .white : .primary)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.1))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
