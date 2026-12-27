import BradipoCore
import SwiftUI

/// One cycle of work and breaks to scale, at the top of Rhythm, with a line under it that says what the block under
/// the pointer is.
struct BreakCycleStrip: View {
    @AppStorage(DefaultsKey.workSeconds) private var work = 0
    @AppStorage(DefaultsKey.breakSeconds) private var shortBreak = 0
    @AppStorage(DefaultsKey.longBreaksEnabled) private var longBreaksEnabled = false
    @AppStorage(DefaultsKey.longBreakSeconds) private var longBreak = 0
    @AppStorage(DefaultsKey.shortBreaksBeforeLongBreak) private var shortBreaks = 0
    @AppStorage(DefaultsKey.accentColor) private var accent = BreakAccent.mistBlue
    /// The part under the pointer, in the cycle it was pointed at in. Once a setting changes the cycle, the pointer can
    /// be over another part, which SwiftUI says only as the pointer moves again, so until then it counts as over none.
    @ViewState private var pointer: (part: BreakCycle.Part, cycle: BreakCycle)?

    private static let blockHeight: CGFloat = 28
    private static let gap: CGFloat = 3

    var body: some View {
        let cycle = BreakCycle(workSeconds: work, shortBreakSeconds: shortBreak,
                               longBreakSeconds: longBreaksEnabled ? longBreak : nil,
                               shortBreaksBeforeLongBreak: shortBreaks)
        let pointed = pointer?.cycle == cycle ? pointer?.part : nil
        VStack(alignment: .leading, spacing: 8) {
            ScaledRow(gap: Self.gap) {
                ForEach(cycle.parts, id: \.self) { part in
                    column(part, of: cycle, isPointed: part == pointed)
                        // The gap is part of the columns beside it, so that the pointer is always over one of them on
                        // its way along the strip.
                        .padding(.horizontal, Self.gap / 2)
                        .contentShape(.rect)
                        .onContinuousHover { phase in
                            switch phase {
                            case .active: pointer = (part, cycle)
                            // The next part may hear that the pointer came before this one hears that it left.
                            case .ended: if pointer?.part == part { pointer = nil }
                            }
                        }
                        .opacity(pointed == nil || part == pointed ? 1 : 0.4)
                        .layoutValue(key: LengthKey.self, value: cycle.seconds(of: part) ?? 0)
                }
            }
            .padding(.horizontal, -Self.gap / 2)
            // The line is always there, so nothing moves as the pointer comes.
            Text(pointed.map { cycle.caption(of: $0) } ?? cycle.summary())
                .font(.subheadline)
                .foregroundStyle(pointed == nil ? .secondary : .primary)
                .lineLimit(1)
        }
        .accessibilityElement()
        .accessibilityLabel(cycle.spoken())
        .accessibilityAddTraits(.isStaticText)
    }

    /// A part's block, with its length under it. The count of short breaks takes the place of a block, with nothing
    /// under it.
    private func column(_ part: BreakCycle.Part, of cycle: BreakCycle, isPointed: Bool) -> some View {
        let isBreak = switch part {
        case .shortBreak, .longBreak: true
        case .work, .shortBreakCount: false
        }
        let label = Text(cycle.label(of: part)).font(.subheadline).monospacedDigit().fixedSize()
            .foregroundStyle(isBreak || isPointed ? .primary : .secondary)
        return VStack(spacing: 4) {
            if part == .shortBreakCount {
                label.frame(height: Self.blockHeight)
                label.hidden()
            } else {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(isBreak ? AnyShapeStyle(accent.glow) : AnyShapeStyle(.quaternary))
                    // The accent can be any color, also that of the box behind it.
                    .strokeBorder(.primary.opacity(isBreak ? 0.2 : 0))
                    // Wide enough to see, however short the break.
                    .frame(minWidth: 6)
                    .frame(height: Self.blockHeight)
                label
            }
        }
    }
}

/// How long a part of the strip lasts, or 0 for one that isn't a length and so takes only the width of its text.
struct LengthKey: LayoutValueKey {
    static let defaultValue = 0
}

/// A row that fills its width with its views, each as wide as its length at one scale. A view too short for its text
/// gets the width of the text, so that texts never overlap, and is still told the width of its length, which its block
/// takes. Stretched to the text instead, a block of 20 seconds could pass for one of 5 minutes.
struct ScaledRow: Layout {
    /// The space around each view's block that's part of the view, half on either side, and isn't to scale.
    let gap: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let height = subviews.map { $0.sizeThatFits(.zero).height }.max() ?? 0
        return CGSize(width: proposal.replacingUnspecifiedDimensions().width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lengths = subviews.map { CGFloat($0[LengthKey.self]) }
        let narrowest = subviews.map { $0.sizeThatFits(.zero).width - gap }
        let scale = Self.scale(of: lengths, atLeast: narrowest,
                               filling: bounds.width - gap * CGFloat(subviews.count))
        var x = bounds.minX
        for index in subviews.indices {
            let scaled = lengths[index] * scale + gap
            let width = max(scaled, narrowest[index] + gap)
            subviews[index].place(at: CGPoint(x: x + width / 2, y: bounds.minY), anchor: .top,
                                  proposal: .init(width: scaled, height: bounds.height))
            x += width
        }
    }

    /// The width of a second at which the views fill `width`, or 0 where there's room only for their texts.
    private static func scale(of lengths: [CGFloat], atLeast narrowest: [CGFloat], filling width: CGFloat) -> CGFloat {
        var width = width, total = lengths.reduce(0, +)
        // Those that need the largest scale for their text come first, and keep its width if they don't reach it.
        for (length, text) in zip(lengths, narrowest).sorted(by: { $0.1 * $1.0 > $1.1 * $0.0 }) {
            if length * width >= text * total { return width / total }
            width -= text
            total -= length
        }
        return 0
    }
}
