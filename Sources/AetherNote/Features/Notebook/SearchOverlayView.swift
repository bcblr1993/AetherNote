import SwiftUI
import AetherNoteCore

/// Command-palette style global search overlay (⌘F) over the notebook sheet.
struct SearchOverlayView: View {
    @EnvironmentObject var model: AppModel
    @Binding var query: String
    @Binding var isPresented: Bool
    var onPickDay: (Day) -> Void

    @FocusState private var fieldFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var matches: [Journal.SearchMatch] { model.journal.search(trimmed) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundStyle(palette.tertiaryInk)
                TextField(model.l("search"), text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14.5))
                    .focused($fieldFocused)
                    .accessibilityIdentifier("review-search")
                if !query.isEmpty {
                    GhostIconButton(symbol: "xmark.circle.fill", title: model.l("clearSearch"), size: 22) {
                        query = ""
                    }
                }
                Button(model.l("done")) {
                    query = ""
                    isPresented = false
                }
                .buttonStyle(SubtleButton(height: 24))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            HairlineDivider()

            if trimmed.isEmpty {
                Text(model.l("searchHint"))
                    .font(.system(size: 12.5))
                    .foregroundStyle(palette.tertiaryInk)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
            } else if matches.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(palette.tertiaryInk)
                    Text(model.l("noSearchResults"))
                        .font(.system(size: 13))
                        .foregroundStyle(palette.secondaryInk)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(matches.enumerated()), id: \.element.id) { idx, match in
                            Button {
                                onPickDay(match.day)
                                isPresented = false
                            } label: {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack(spacing: 6) {
                                        Circle().fill(model.dayColor(match.day).tint).frame(width: 6, height: 6)
                                        Text(match.day.rawValue)
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .monospacedDigit()
                                            .foregroundStyle(palette.primaryInk)
                                        Text(model.weekday(match.day))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(palette.secondaryInk)
                                        Spacer()
                                        Text(model.entryCount(match.entries.count))
                                            .font(.system(size: 11))
                                            .monospacedDigit()
                                            .foregroundStyle(palette.tertiaryInk)
                                    }
                                    ForEach(match.entries.prefix(2)) { entry in
                                        Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                                            .font(.system(size: 13))
                                            .foregroundStyle(palette.secondaryInk)
                                            .lineLimit(1)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if idx < matches.count - 1 {
                                HairlineDivider(inset: 16)
                            }
                        }
                    }
                }
                .frame(maxHeight: 280)
            }
        }
        .background(palette.elevated, in: RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Tokens.Radius.lg, style: .continuous)
                .strokeBorder(palette.strongBorder, lineWidth: contrast == .increased ? 1.5 : 0.75)
        )
        .shadow(color: .black.opacity(effectiveScheme == .dark ? 0.45 : 0.14), radius: 24, y: 12)
        .onAppear { fieldFocused = true }
    }
}
