import SwiftUI
import AetherNoteCore

/// Minimalist playful weekly clothesline: drag to reorder, pull the rope, double-click rope to tidy, click any card to write.
struct LineView: View {
    @EnvironmentObject var model: AppModel
    var openDay: (Day) -> Void
    var quickCapture: () -> Void
    var openNotebook: () -> Void
    var settings: () -> Void
    var hide: () -> Void

    @State private var dragging: Day?
    @State private var translation = CGSize.zero
    @State private var ropePull = 0.0

    @Environment(\.colorScheme) private var colorScheme
    private var effectiveScheme: ColorScheme { model.preferences.material == .glass ? colorScheme : .light }
    private var spring: Animation? { model.reduceMotion ? nil : Tokens.Motion.spring }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .noteSurface(radius: Tokens.Radius.xl)
                .padding(.horizontal, 28)

            GeometryReader { geo in
                let days = model.visibleDays
                let gap: CGFloat = 16
                let cardWidth = min(152, max(116, (geo.size.width - 96 - gap * CGFloat(max(days.count - 1, 0))) / CGFloat(max(days.count, 1))))
                let stride = cardWidth + gap
                let total = stride * CGFloat(days.count) - gap
                let start = (geo.size.width - total) / 2 + cardWidth / 2

                Path { p in
                    p.move(to: CGPoint(x: 24, y: 20))
                    p.addQuadCurve(
                        to: CGPoint(x: geo.size.width - 24, y: 20),
                        control: CGPoint(x: geo.size.width / 2, y: 48 + ropePull)
                    )
                }
                .stroke(
                    effectiveScheme == .dark ? Color.white.opacity(0.36) : Color.black.opacity(0.24),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                )
                .contentShape(Rectangle().path(in: CGRect(x: 0, y: 6, width: geo.size.width, height: 48)))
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
                    DayCardView(day: day, open: { openDay(day) })
                        .frame(width: cardWidth, height: 196)
                        .rotationEffect(.degrees(model.reduceMotion ? 0 : (isDragging ? Double(offset.width / 22) : (index % 2 == 0 ? -1.3 : 1.3))))
                        .scaleEffect(isDragging && !model.reduceMotion ? 1.04 : 1)
                        .position(
                            x: start + CGFloat(index) * stride + offset.width,
                            y: 118 + bend * 10 + offset.height * 0.45 + ropePull * bend * 0.4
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
            .frame(height: 262)

            Group {
                if let toast = model.toast {
                    Text(toast)
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .noteSurface(radius: Tokens.Radius.sm)
                        .transition(.opacity)
                } else {
                    Color.clear.frame(height: 22)
                }
            }
            .animation(model.reduceMotion ? nil : .easeOut(duration: 0.18), value: model.toast)
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
        .onDisappear {
            model.isDraggingLine = false
            dragging = nil
            translation = .zero
            ropePull = 0
        }
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            GhostIconButton(symbol: "chevron.left", title: model.l("previous"), size: 26) { model.navigateWeek(-1) }
            Button(model.weekLabel) { model.returnToCurrentWeek() }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .monospacedDigit()
                .padding(.horizontal, 6)
                .help(model.l("thisWeek"))
            GhostIconButton(symbol: "chevron.right", title: model.l("next"), size: 26) { model.navigateWeek(1) }
            CurrentWeekButton()

            Spacer(minLength: 8)

            GlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    Button(action: quickCapture) {
                        Label(model.l("add"), systemImage: "plus").fixedSize()
                    }
                    .buttonStyle(SubtleButton(primary: true, height: Tokens.Control.sm))

                    Button { withAnimation(spring) { model.tidy() } } label: {
                        Label(model.l("tidy"), systemImage: "sparkles").fixedSize()
                    }
                    .buttonStyle(SubtleButton(height: Tokens.Control.sm))
                    .help(model.l("tidyHint"))
                    .accessibilityIdentifier("tidy-line")

                    GhostIconButton(symbol: "macwindow", title: model.l("openWorkspace"), size: 28, action: openNotebook)
                    GhostIconButton(symbol: model.preferences.pinned ? "pin.fill" : "pin", title: model.l("pin"), active: model.preferences.pinned, size: 28) {
                        model.preferences.pinned.toggle()
                    }
                    GhostIconButton(symbol: "gearshape", title: model.l("settings"), size: 28, action: settings)
                    GhostIconButton(symbol: "xmark", title: model.l("hide"), size: 28, action: hide)
                }
            }
        }
    }
}
