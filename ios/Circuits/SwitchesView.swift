import CircuitsCore
import SwiftUI

/// The controller as it lies on the board: every output is where its snap is. Drawn by us, without anyone's logo.
struct SwitchesView: View {
    @Environment(Controller.self) private var controller
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.hasRoom) private var hasRoom

    var body: some View {
        GeometryReader { space in
            // Two columns where there's room for them, or where one above the other doesn't fit.
            let isWide = (width == .regular || height == .compact) && space.size.width > space.size.height * 1.25
            // In a compact width, Apple's split view leaves out its second half without a word.
            let canFold = width == .regular
            if isWide || canFold && space.isFolded {
                Halves(isWide: isWide, canFold: canFold) { fitting(board) } second: { fitting(levels(beside: !hasRoom)) }
            } else {
                fitting(stack).padding(.horizontal, 16).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(.bottom, 12)
        .disabled(controller.status != .connected)
        .opacity(controller.status == .connected ? 1 : 0.5)
        .animation(.easeOut(duration: 0.2), value: controller.status)
    }

    /// It scrolls only where it doesn't fit, as with large text on a small screen.
    private func fitting(_ part: some View) -> some View {
        ViewThatFits(in: .vertical) {
            part
            ScrollView { part }
        }
    }

    private var stack: some View {
        VStack(spacing: 12) {
            board
            levels(beside: true)
        }
    }

    private func levels(beside: Bool) -> some View {
        let layout = beside ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 24))
        return layout {
            level(.d1d2)
            level(.d3d4)
        }
        .frame(maxWidth: widest)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private var board: some View {
        VStack(spacing: 8) {
            HStack {
                PowerSnap(name: "+")
                Spacer()
                PowerSnap(name: "GND").environment(\.layoutDirection, .rightToLeft)
            }
            HStack(spacing: 8) {
                OutputSnap(output: .d1)
                Lamp(color: .link, on: controller.status == .connected, size: 26)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.onBlock.opacity(0.25), in: .rect(cornerRadius: 18))
                    .accessibilityHidden(true)
                OutputSnap(output: .d3)
            }
            HStack(spacing: 8) {
                OutputSnap(output: .d2)
                OutputSnap(output: .a)
                OutputSnap(output: .d4)
            }
        }
        .padding(height == .compact ? 10 : 14)
        .background(Color.board, in: .rect(cornerRadius: 28))
        .overlay { RoundedRectangle(cornerRadius: 28).strokeBorder(Color.onBlock.opacity(0.35), lineWidth: 2) }
        .frame(maxWidth: widest, maxHeight: widest)
    }

    /// Larger than this, a switch isn't easier to hit.
    private var widest: CGFloat { hasRoom ? 760 : 560 }

    /// Each pair of outputs shares one level. A has none.
    private func level(_ pair: Pair) -> some View {
        VStack(spacing: 6) {
            Text(pair.name).font(.rounded(hasRoom ? .title3 : .subheadline)).foregroundStyle(Color.quiet)
            LevelSwitch(level: controller.outputs[pair], name: pair.name) { controller.set(pair, to: $0) }
        }
        .padding(10)
        .background(Color.plate, in: .rect(cornerRadius: 24))
    }
}

extension GeometryProxy {
    /// An iPhone Duo that is partly closed, with its fold in this view.
    fileprivate var isFolded: Bool {
        // Xcode 26 doesn't know the fold.
        #if compiler(>=6.4)
            if #available(iOS 27.1, *) { return !reservedRegions(kind: .division).isEmpty }
        #endif
        return false
    }
}

/// Two parts beside each other, or else above each other, with nothing to tap in the fold of an iPhone Duo.
private struct Halves<First: View, Second: View>: View {
    let isWide: Bool
    let canFold: Bool
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        #if compiler(>=6.4)
            if #available(iOS 27.1, *), canFold {
                ArrangementView { centered(first) } secondary: { centered(second) }.arrangementViewStyle(.split)
            } else {
                plain
            }
        #else
            plain
        #endif
    }

    private var plain: some View {
        let layout = isWide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        return layout {
            centered(first)
            centered(second)
        }
    }

    private func centered(_ part: some View) -> some View {
        part.padding(.horizontal, 16).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Where the batteries connect. Only drawn, to tell which way around the controller is.
private struct PowerSnap: View {
    let name: String

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.plate)
                .overlay { Circle().strokeBorder(Color.onBlock.opacity(0.6), lineWidth: 3) }
                .overlay { Circle().fill(Color.onBlock.opacity(0.6)).padding(9) }
                .frame(width: 28, height: 28)
            Text(name).font(.rounded(.headline, .heavy)).foregroundStyle(Color.onBlock)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.horizontal, 8)
        .accessibilityHidden(true)
    }
}

private struct OutputSnap: View {
    let output: Output
    @Environment(Controller.self) private var controller
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.hasRoom) private var hasRoom
    @ScaledMetric(relativeTo: .largeTitle) private var large = 58

    /// Where this doesn't fit, the screen scrolls.
    private var least: CGFloat { textSize.isAccessibilitySize ? 100 : 68 }

    var body: some View {
        let on = controller.outputs[output]
        Button {
            controller.set(output, on: !on)
        } label: {
            VStack(spacing: 0) {
                Text(output.name)
                    .font(hasRoom ? .system(size: large, weight: .black, design: .rounded) : .rounded(.largeTitle, .black))
                Text(on ? "ON" : "OFF").font(.rounded(hasRoom ? .title2 : .headline))
            }
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .padding(12)
            .foregroundStyle(on ? Color.onBlock : Color.ink)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { Circle().fill(on ? output.color : Color.plate) }
            .overlay { Circle().strokeBorder(output.color, lineWidth: 8) }
            .overlay { Circle().strokeBorder(Color.onBlock.opacity(0.6), lineWidth: 2) }
            .aspectRatio(1, contentMode: .fit)
            .shadow(color: .white.opacity(on ? 0.9 : 0), radius: 12)
            .contentShape(.circle)
            .frame(minHeight: least, idealHeight: least)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(Press())
        .sensoryFeedback(.impact, trigger: on)
        .accessibilityLabel(output.name)
        .accessibilityValue(on ? "On" : "Off")
        .accessibilityAddTraits(.isToggle)
    }

    private struct Press: ButtonStyle {
        func makeBody(configuration: Configuration) -> some View {
            configuration.label
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .animation(.snappy(duration: 0.12), value: configuration.isPressed)
        }
    }
}

/// A slide switch with two places, because the controller has two levels and nothing in between.
struct LevelSwitch: View {
    let level: Level
    let name: String
    let set: (Level) -> Void
    @Environment(\.hasRoom) private var hasRoom
    @Namespace private var knob

    var body: some View {
        HStack(spacing: 0) {
            place("L", .low)
            place("H", .high)
        }
        .padding(5)
        .background(Color.base, in: .capsule)
        .animation(.snappy(duration: 0.2), value: level)
    }

    private func place(_ letter: String, _ place: Level) -> some View {
        Button {
            set(place)
        } label: {
            Text(letter)
                .font(.rounded(hasRoom ? .title : .title3, .heavy))
                .foregroundStyle(level == place ? Color.plate : Color.quiet)
                .frame(maxWidth: .infinity, minHeight: hasRoom ? 68 : 46)
                .background {
                    if level == place { Capsule().fill(Color.ink).matchedGeometryEffect(id: "knob", in: knob) }
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name): \(place == .high ? "high" : "low") level")
        .accessibilityAddTraits(level == place ? .isSelected : [])
    }
}
