import SwiftUI
import AetherNoteCore

/// Apple Photos-style offline visual memory gallery across the entire journal.
struct PhotosGalleryView: View {
    @EnvironmentObject var model: AppModel
    var onOpenDay: (Day) -> Void
    var onPreviewPhoto: (String, Day) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var palette: Tokens.Palette {
        model.palette(system: scheme, reduceTransparency: reduceTransparency, increasedContrast: contrast == .increased)
    }

    private struct PhotoItem: Identifiable {
        let filename: String
        let day: Day
        let caption: String
        var id: String { "\(day.rawValue)-\(filename)" }
    }

    private var items: [PhotoItem] {
        model.journal.timeline(query: model.searchQuery, photosOnly: true).flatMap { match in
            match.entries.flatMap { entry in
                entry.mediaFiles.map { file in
                    PhotoItem(filename: file, day: match.day, caption: entry.text)
                }
            }
        }
    }

    var body: some View {
        let photos = items

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(model.l("photosSection"))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryInk)
                    Text("\(photos.count) \(model.l("photosUnit"))")
                        .font(.system(size: 12.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.tertiaryInk)
                }
                Spacer()
            }
            .padding(.horizontal, 36)
            .padding(.top, 24)
            .padding(.bottom, 16)

            HairlineDivider(inset: 36)

            if photos.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(palette.tertiaryInk)
                    Text(model.l("noPhotosYet"))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.secondaryInk)
                    Text(model.l("photosHint"))
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiaryInk)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 156, maximum: 220), spacing: 14)], spacing: 14) {
                        ForEach(photos) { item in
                            photoTile(item)
                        }
                    }
                    .padding(.horizontal, 36)
                    .padding(.vertical, 20)
                }
            }
        }
    }

    private func photoTile(_ item: PhotoItem) -> some View {
        Button { onPreviewPhoto(item.filename, item.day) } label: {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    if let img = model.attachments.image(for: item.filename) {
                        Image(nsImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        palette.surface
                        Image(systemName: "photo").foregroundStyle(palette.tertiaryInk)
                    }
                }
                .frame(height: 128)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Tokens.Radius.md, style: .continuous)
                        .strokeBorder(palette.hairline, lineWidth: 0.5)
                )

                HStack {
                    Text(item.day.rawValue)
                        .font(.system(size: 10.5, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryInk)
                    Spacer()
                    Button { onOpenDay(item.day) } label: {
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(palette.tertiaryInk)
                    }
                    .buttonStyle(.plain)
                }

                if !item.caption.isEmpty {
                    Text(item.caption.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11.5))
                        .foregroundStyle(palette.primaryInk)
                        .lineLimit(1)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
