import CircuitsCore
import SwiftUI

struct RootView: View {
    enum Screen: String, CaseIterable {
        case switches = "Switches"
        case blocks = "Blocks"
        var icon: String { self == .switches ? "switch.2" : "square.stack.3d.up.fill" }
    }

    @Environment(Controller.self) private var controller
    @Environment(Library.self) private var library
    @Environment(Assistant.self) private var assistant
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    /// More than on any iPhone, also an open iPhone Duo. On an iPad it's the window that counts.
    @State private var isLarge = false
    @State private var isOnItsSide = false
    @State private var showsGrownUps = false
    @State private var needsPasscode = false
    @SceneStorage("screen") private var screen = Screen.switches

    var body: some View {
        // The system's own tabs, which iPhone Duo puts at the side.
        TabView(selection: $screen) {
            ForEach(Screen.allCases, id: \.self) { screen in
                Tab(screen.rawValue, systemImage: screen.icon, value: screen) { page(screen) }
            }
        }
        .tint(Color.link)
        // More than twice the usual size.
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .background {
            // The keyboard makes the room smaller, but not the window.
            Color.clear
                .onGeometryChange(for: Bool.self) { max($0.size.width, $0.size.height) > 1000 } action: { isLarge = $0 }
                .onGeometryChange(for: Bool.self) { $0.size.width > $0.size.height } action: { isOnItsSide = $0 }
                .ignoresSafeArea(.keyboard)
        }
        .fullScreenCover(isPresented: $showsGrownUps) { GrownUpsView() }
        .alert("Turn on a passcode first", isPresented: $needsPasscode) {
        } message: {
            Text("AI help is set up behind this device’s passcode. You turn that on in the Settings app.")
        }
        .onChange(of: library.openID) { assistant.lookAway() }
        .environment(\.hasRoom, hasRoom)
    }

    private var hasRoom: Bool { isLarge && width == .regular && height == .regular }

    /// A small phone has no room for both, and a larger one hasn't beside the keyboard.
    private var hidesProgram: Bool {
        assistant.isOpen && (height == .compact && width == .compact || assistant.isTyping && (width == .compact || height == .compact))
    }

    private func page(_ screen: Screen) -> some View {
        VStack(spacing: 0) {
            let layout = isOnItsSide ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                if !hidesProgram {
                    Group {
                        switch screen {
                        case .switches: SwitchesView()
                        case .blocks: BlocksView()
                        }
                    }
                    .padding(.top, 8)
                    // Whatever doesn't fit is cut off here, and never pushes Stop away.
                    .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
                    .frame(maxWidth: .infinity)
                    .clipped()
                }
                if assistant.isOpen {
                    AskView()
                        .padding(.top, isOnItsSide ? 8 : 0)
                        .padding(.leading, isOnItsSide && !hidesProgram ? 0 : 16)
                        .padding(.trailing, 16)
                        .padding(.bottom, 12)
                        .frame(minHeight: 0, maxHeight: .infinity)
                        .frame(maxWidth: isOnItsSide && !hidesProgram ? 400 : .infinity)
                }
            }
            bottomBar(screen)
        }
        .foregroundStyle(Color.ink)
        .background { PegBoard() }
    }

    private var kind: Binding<Controller.Kind> {
        Binding { controller.kind } set: { controller.use($0) }
    }

    /// One row where it fits, and otherwise two. Stop is never squeezed.
    private func bottomBar(_ screen: Screen) -> some View {
        VStack(spacing: 8) {
            if controller.isLost { lost }
            ViewThatFits(in: .horizontal) {
                if hasRoom { row(screen, isWide: true, least: 128) }
                row(screen, isWide: true)
                row(screen, isWide: false)
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        ToyPanel(isWide: false)
                        askButton
                        kindMenu
                    }
                    HStack(spacing: 12) { buttons(screen, most: .infinity) }
                }
            }
            .lineLimit(1)
        }
        .labelStyle(.titleAndIcon)
        // On a phone on its side it has to stay one row, or it leaves too little of the screen above it.
        .dynamicTypeSize(...(height == .compact ? DynamicTypeSize.xLarge : .accessibility2))
        .padding(12)
        .background { Color.plate.ignoresSafeArea() }
    }

    private func row(_ screen: Screen, isWide: Bool, least: CGFloat? = nil) -> some View {
        HStack(spacing: 12) {
            ToyPanel(isWide: isWide)
            // The talk has its own way out.
            if !(assistant.isOpen && height == .compact) {
                kindMenu
                askButton
            }
            Spacer(minLength: 0)
            buttons(screen, least: least)
        }
    }

    private var lost: some View {
        let layout =
            textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            Label(
                "The toy may still be on. Turn it off with the green switch.",
                systemImage: "exclamationmark.triangle.fill"
            )
            .foregroundStyle(Color.warning)
            .fixedSize(horizontal: false, vertical: true)
            Button("It's off") { controller.isOff() }
                .foregroundStyle(Color.link)
                .frame(minHeight: 44)
        }
        .font(.rounded(.headline))
    }

    private var kindMenu: some View {
        Menu {
            Picker("Controller", selection: kind) {
                Text("Real controller").tag(Controller.Kind.real)
                Text("Pretend controller").tag(Controller.Kind.pretend)
            }
            Button("For grown-ups…", systemImage: "lock") { showGrownUps() }
                // The warning has to stay in sight.
                .disabled(controller.isLost)
        } label: {
            // Not three dots: those are Apple's sign for what didn't fit in a toolbar.
            Image(systemName: "chevron.up.chevron.down").font(.title3.bold())
                .frame(minWidth: 44, minHeight: 52).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Choose a controller")
    }

    /// Only a sign on a phone, where the words don't fit.
    @ViewBuilder private var askButton: some View {
        if assistant.isReady {
            Button {
                assistant.isOpen ? assistant.close() : assistant.open()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "questionmark.bubble.fill")
                    if width == .regular, !textSize.isAccessibilitySize { Text("Ask") }
                }
                .font(.rounded(.headline))
                .foregroundStyle(assistant.isOpen ? Color.white : Color.ink)
                .padding(.horizontal, 14)
                .frame(minWidth: 52, minHeight: 52)
                .background(assistant.isOpen ? Color.said : Color.base, in: .rect(cornerRadius: 20))
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ask AI help")
            .accessibilityAddTraits(assistant.isOpen ? .isSelected : [])
        }
    }

    /// That page covers Stop, and so does the question for the passcode, so everything goes off first.
    private func showGrownUps() {
        controller.stop()
        Task {
            let check = await assistant.checkGrownUp()
            controller.stop()
            needsPasscode = check == .noPasscode
            showsGrownUps = check == .passed && !controller.isLost
        }
    }

    @ViewBuilder private func buttons(
        _ screen: Screen, least: CGFloat? = nil, most: CGFloat? = nil
    ) -> some View {
        if screen == .blocks {
            Button {
                controller.play(library.program)
            } label: {
                Label("Play", systemImage: "play.fill").frame(minWidth: least, maxWidth: most)
            }
            .buttonStyle(Chunky(fill: .ink, text: .plate))
            .disabled(controller.status != .connected || library.program.steps.isEmpty)
        }
        Button {
            controller.stop()
        } label: {
            Label("Stop", systemImage: "octagon.fill").frame(minWidth: least, maxWidth: most)
        }
        .buttonStyle(Chunky(fill: .stop))
        .keyboardShortcut(.escape, modifiers: [])
        .accessibilityHint("Turns everything off")
    }
}

/// The controller, as it is right now. Tap it to connect or disconnect.
struct ToyPanel: View {
    let isWide: Bool
    @Environment(Controller.self) private var controller
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button {
            controller.status == .disconnected ? controller.connect() : controller.disconnect()
        } label: {
            HStack(spacing: 14) {
                statusLight
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.rounded(.headline))
                    HStack(spacing: 8) {
                        Text(status).font(.rounded(.subheadline, .medium)).foregroundStyle(Color.quiet)
                        if isTall, controller.status == .connected { lamps }
                    }
                }
                .minimumScaleFactor(0.7)
                if !isWide { Spacer(minLength: 0) }
                if !isTall { lamps }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, isTall ? 8 : 0)
            .frame(minHeight: isWide ? 64 : 52)
            .background(Color.base, in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityValue(controller.status == .connected ? "\(status), \(whatIsOn)" : status)
        .accessibilityHint(controller.status == .disconnected ? "Connects" : "Disconnects")
    }

    /// The name in large text needs the whole width, so the lamps go under it.
    private var isTall: Bool { !isWide && textSize.isAccessibilitySize }

    private var lamps: some View {
        HStack(spacing: isWide ? 10 : 5) {
            ForEach(Output.all, id: \.self) { output in
                let lamps = controller.lamps
                VStack(spacing: 4) {
                    Lamp(
                        color: output.color, on: lamps[output], level: lamps.level(of: output), size: isWide ? 24 : 16)
                    if isWide {
                        Text(output.name).font(.rounded(.caption2)).foregroundStyle(Color.quiet).fixedSize()
                    }
                }
            }
        }
    }

    private var whatIsOn: String {
        let on = Output.all.filter { controller.lamps[$0] }.map(\.name)
        return on.isEmpty ? "everything off" : "\(on.formatted()) on"
    }

    private var name: String { controller.kind == .real ? "My controller" : "Pretend controller" }

    private var status: String {
        switch controller.link.obstacle {
        case .bluetoothOff: return "Turn on Bluetooth"
        case .notAllowed: return "Allow Bluetooth in Settings"
        case .noBluetooth: return "No Bluetooth here"
        case nil: break
        }
        return switch controller.status {
        case .disconnected: "Tap to connect"
        case .connecting: controller.kind == .real ? "Looking for it…" : "Connecting…"
        case .connected: "Connected"
        }
    }

    /// Flashes while it waits and stays on once connected, as on a real one.
    private var statusLight: some View {
        TimelineView(.periodic(from: .now, by: 0.45)) { time in
            let flash = Int(time.date.timeIntervalSinceReferenceDate / 0.45).isMultiple(of: 2)
            let on = controller.status == .connected || controller.status == .connecting && (flash || reduceMotion)
            Lamp(color: .link, on: on, size: 18)
        }
    }
}

extension Outputs {
    func level(of output: Output) -> Level {
        switch output {
        case .d1, .d2: levelD1d2
        case .d3, .d4: levelD3d4
        case .a: .high
        }
    }
}
