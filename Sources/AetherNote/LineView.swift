import SwiftUI
import AetherNoteCore

struct LineView: View {
    @EnvironmentObject var model: AppModel
    var openDay: (Day) -> Void
    var quickCapture: () -> Void
    var review: () -> Void
    var settings: () -> Void
    var hide: () -> Void

    @State private var dragging: Day?
    @State private var translation = CGSize.zero
    @State private var ropePull = 0.0

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var effectiveScheme: ColorScheme {
        model.preferences.material == .glass ? colorScheme : .light
    }

    private var spring: Animation? { model.reduceMotion ? nil : Tokens.Motion.spring }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .noteSurface(radius: Tokens.Radius.xl)
                .padding(.horizontal, 24)

            GeometryReader { geo in
                let days = model.visibleDays
                let gap: CGFloat = 16
                let cardWidth = min(154, max(116, (geo.size.width - 88 - gap * CGFloat(max(days.count - 1, 0))) / CGFloat(max(days.count, 1))))
                let stride = cardWidth + gap
                let total = stride * CGFloat(days.count) - gap
                let start = (geo.size.width - total) / 2 + cardWidth / 2

                // Elastic catenary clothesline
                Path { p in
                    p.move(to: CGPoint(x: 20, y: 20))
                    p.addQuadCurve(
                        to: CGPoint(x: geo.size.width - 20, y: 20),
                        control: CGPoint(x: geo.size.width / 2, y: 50 + ropePull)
                    )
                }
                .stroke(
                    effectiveScheme == .dark ? Color.white.opacity(0.42) : Color.black.opacity(0.30),
                    style: StrokeStyle(lineWidth: 1.75, lineCap: .round)
                )
                .shadow(color: .black.opacity(0.18), radius: 2, y: 1.5)
                .contentShape(Rectangle().path(in: CGRect(x: 0, y: 6, width: geo.size.width, height: 50)))
                .onTapGesture(count: 2) { withAnimation(spring) { model.tidy() } }
                .gesture(
                    DragGesture().onChanged { value in
                        model.isDraggingLine = true
                        if !model.reduceMotion { ropePull = min(44, max(-16, value.translation.height * 0.4)) }
                    }.onEnded { _ in
                        model.isDraggingLine = false
                        withAnimation(spring) { ropePull = 0 }
                    }
                )

                ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                    let isDragging = dragging == day
                    let offset = isDragging ? translation : .zero
                    let bend = sin(Double(index + 1) / Double(days.count + 1) * .pi)
                    DayCard(day: day, open: { openDay(day) })
                        .frame(width: cardWidth, height: 200)
                        .rotationEffect(.degrees(model.reduceMotion ? 0 : (isDragging ? Double(offset.width / 22) : (index % 2 == 0 ? -1.4 : 1.4))))
                        .scaleEffect(isDragging && !model.reduceMotion ? 1.04 : 1)
                        .position(
                            x: start + CGFloat(index) * stride + offset.width,
                            y: 120 + bend * 11 + offset.height * 0.45 + ropePull * bend * 0.4
                        )
                        .zIndex(isDragging ? 10 : 1)
                        .gesture(
                            DragGesture(minimumDistance: 7).onChanged { value in
                                model.isDraggingLine = true
                                dragging = day
                                translation = CGSize(width: value.translation.width, height: min(110, max(-28, value.translation.height)))
                            }.onEnded { value in
                                model.isDraggingLine = false
                                let destination = min(days.count - 1, max(0, index + Int((value.translation.width / stride).rounded())))
                                withAnimation(spring) {
                                    model.reorder(day, to: days[destination])
                                    dragging = nil
                                    translation = .zero
                                }
                            }
                        )
                        .animation(spring, value: days)
                        .contextMenu {
                            Button(model.l("openDay")) { openDay(day) }
                            Divider()
                            Button(model.l("moveLeft")) { withAnimation(spring) { model.move(day, by: -1) } }.disabled(index == 0)
                            Button(model.l("moveRight")) { withAnimation(spring) { model.move(day, by: 1) } }.disabled(index == days.count - 1)
                            Divider()
                            Menu(model.l("dayColor")) {
                                ForEach(Array(DayColor.palette.enumerated()), id: \.element) { idx, rgb in
                                    Button { model.setColor(rgb, day: day) } label: {
                                        Label(model.l(DayColor.names[idx]), systemImage: model.dayColor(day).rgb == rgb ? "checkmark.circle.fill" : "circle")
                                    }
                                }
                                Divider()
                                Button(model.l("randomColor")) { model.randomizeColor(day) }
                            }
                            Button(model.l("copy")) { model.copy(model.journal.records(on: day).map(\.text).joined(separator: "\n")) }
                                .disabled(model.journal.records(on: day).isEmpty)
                        }
                }
            }
            .frame(height: 266)

            // Only show a clean floating toast when there is feedback (zero permanent noise pill!)
            Group {
                if let toast = model.toast {
                    Text(toast)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(effectiveScheme == .dark ? Color.white.opacity(0.92) : Color.black.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .noteSurface(radius: Tokens.Radius.sm)
                        .transition(.opacity)
                } else {
                    Color.clear.frame(height: 24)
                }
            }
            .animation(model.reduceMotion ? nil : .easeOut(duration: 0.18), value: model.toast)
        }
        .padding(.top, 8)
        .padding(.bottom, 10)
        .onDisappear {
            model.isDraggingLine = false
            dragging = nil
            translation = .zero
            ropePull = 0
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "line.3.horizontal.decrease")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                Text("AetherNote")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }

            Rectangle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 0.5, height: 16)

            GlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    IconButton(symbol: "chevron.left", title: model.l("previous"), size: Tokens.Control.sm) { model.navigateWeek(-1) }
                    Button(model.weekLabel) { model.returnToCurrentWeek() }
                        .buttonStyle(GlassButton(height: Tokens.Control.sm))
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .fixedSize()
                        .help(model.l("thisWeek"))
                    IconButton(symbol: "chevron.right", title: model.l("next"), size: Tokens.Control.sm) { model.navigateWeek(1) }
                    CurrentWeekButton(compact: true)
                }
            }

            Spacer(minLength: 8)

            GlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    Button(action: quickCapture) {
                        Label(model.l("add"), systemImage: "plus").fixedSize()
                    }
                    .buttonStyle(AccentButton(height: Tokens.Control.sm))
                    .help(model.l("quickCaptureMenu"))

                    Button { withAnimation(spring) { model.tidy() } } label: {
                        Label(model.l("tidy"), systemImage: "sparkles").fixedSize()
                    }
                    .buttonStyle(GlassButton(height: Tokens.Control.sm))
                    .help(model.l("tidyHint"))
                    .accessibilityIdentifier("tidy-line")

                    IconButton(symbol: "macwindow", title: model.l("openWorkspace"), size: Tokens.Control.sm, action: review)
                    IconButton(symbol: model.preferences.pinned ? "pin.fill" : "pin", title: model.l("pin"), selected: model.preferences.pinned, size: Tokens.Control.sm) {
                        model.preferences.pinned.toggle()
                    }
                    IconButton(symbol: "slider.horizontal.3", title: model.l("settings"), size: Tokens.Control.sm, action: settings)
                    IconButton(symbol: "xmark", title: model.l("hide"), size: Tokens.Control.sm, action: hide)
                }
            }
        }
    }
}

struct DayCard: View {
    @EnvironmentObject var model: AppModel
    let day: Day
    let open: () -> Void

    @State private var hovered = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var records: [Entry] { model.journal.records(on: day) }
    private var tint: Color { model.dayColor(day).tint }
    private var isToday: Bool { day == model.today }
    private var isFuture: Bool { day > model.today }

    private var effectiveScheme: ColorScheme {
        model.preferences.material == .glass ? colorScheme : .light
    }

    private var palette: Tokens.Palette {
        Tokens.Palette.resolve(
            material: model.preferences.material,
            colorScheme: effectiveScheme,
            reduceTransparency: reduceTransparency,
            increasedContrast: contrast == .increased
        )
    }

    var body: some View {
        VStack(spacing: -6) {
            // Tactile clothespin
            Capsule(style: .continuous)
                .fill(tint)
                .frame(width: 9, height: 24)
                .overlay(Capsule(style: .continuous).strokeBorder(.white.opacity(0.45), lineWidth: 0.75))
                .shadow(color: .black.opacity(0.20), radius: 2, y: 1)
                .zIndex(2)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(model.weekday(day))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(isFuture ? palette.tertiaryInk : palette.primaryInk)
                    if isToday {
                        Circle()
                            .fill(Color.accentColor)
                            .frame(width: 5, height: 5)
                    }
                    Spacer(minLength: 0)
                    Text(model.shortDate(day))
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(palette.secondaryInk)
                }

                if records.isEmpty {
                    Text(model.l(isToday ? "empty" : (isFuture ? "future" : "noEntries")))
                        .font(.system(size: 12))
                        .foregroundStyle(palette.tertiaryInk)
                        .lineLimit(3)
                    Spacer(minLength: 0)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(records.prefix(4)) { entry in
                            HStack(alignment: .top, spacing: 5) {
                                Circle()
                                    .fill(tint)
                                    .frame(width: 4, height: 4)
                                    .padding(.top, 5.5)
                                Text(entry.text.replacingOccurrences(of: "\n", with: " "))
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.primaryInk)
                                    .lineLimit(2)
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                HStack {
                    if isToday {
                        Text(model.l("today"))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                    } else if records.count > 4 {
                        Text("+\(records.count - 4)")
                            .font(.system(size: 10, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(palette.tertiaryInk)
                    }
                    Spacer(minLength: 0)
                    if !records.isEmpty {
                        Text("\(records.count)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(palette.secondaryInk)
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .noteSurface(radius: Tokens.Radius.xl, tint: tint)
            .overlay(
                RoundedRectangle(cornerRadius: Tokens.Radius.xl, style: .continuous)
                    .strokeBorder(isToday ? tint.opacity(0.85) : .clear, lineWidth: isToday ? 1.25 : 0)
            )
            .shadow(color: .black.opacity(hovered ? 0.22 : 0.12), radius: hovered ? 16 : 8, y: hovered ? 8 : 4)
        }
        .scaleEffect(hovered && !model.reduceMotion ? 1.025 : 1)
        .animation(model.reduceMotion ? nil : Tokens.Motion.quickSpring, value: hovered)
        .contentShape(Rectangle())
        .onTapGesture(perform: open)
        .onHover { hovered = $0 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(day.rawValue), \(model.weekday(day)), \(model.entryCount(records.count)), \(model.l(isToday ? "today" : (day < model.today ? "editable" : "future")))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { open() }
        .accessibilityAction(named: Text(model.l("moveLeft"))) { model.move(day, by: -1) }
        .accessibilityAction(named: Text(model.l("moveRight"))) { model.move(day, by: 1) }
        .accessibilityIdentifier("day-\(day.rawValue)")
    }
}
