import MarketplaceKit
import SwiftUI
import UIKit

extension View {
    /// For the app's first screen. Covers the app when the server needs a newer build, and says when a TestFlight build
    /// is about to stop. It keeps and deletes nothing. ../README.md says what it reads.
    func asksForUpdate() -> some View { modifier(AsksForUpdate()) }
}

private struct AsksForUpdate: ViewModifier {
    @Environment(\.scenePhase) private var phase
    @State private var oldest: Int?
    @State private var testFlight = false
    @State private var now = Date.now

    func body(content: Content) -> some View {
        let current = age(testFlight: testFlight)
        content
            .safeAreaInset(edge: .top, spacing: 0) {
                if case .daysLeft(let days) = current { DaysLeft(days: days) }
            }
            .background { Cover(shown: current == .tooOld) }
            // At the start, and each time the app comes back to the front.
            .task(id: phase) {
                guard phase == .active else { return }
                now = .now
                let answer = await Self.oldestBuild()
                if Task.isCancelled { return }
                oldest = answer
                // Only asked when the answer matters. Without one, the app says nothing.
                if !testFlight, case .daysLeft = age(testFlight: true) {
                    testFlight = await Self.isFromTestFlight()
                }
            }
    }

    private func age(testFlight: Bool) -> BuildAge {
        BuildAge(build: setting("CFBundleVersion"), oldest: oldest, testFlight: testFlight, now: now)
    }

    /// Nil when there is no server address, no network, a sign-in page, or anything else but the number.
    private static func oldestBuild() async -> Int? {
        struct Answer: Decodable {
            let oldest: Int
            enum CodingKeys: String, CodingKey { case oldest = "oldest_build" }
        }
        let server = setting("ServerURL")
        guard !server.isEmpty, let url = URL(string: server)?.appending(path: "iphone.json") else {
            return nil
        }
        // Ephemeral: no cookies, and no old answer.
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        guard let (data, response) = try? await session.data(for: URLRequest(url: url, timeoutInterval: 10)),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return try? JSONDecoder().decode(Answer.self, from: data).oldest
    }

    private nonisolated static func isFromTestFlight() async -> Bool {
        if case .testFlight? = try? await AppDistributor.current { true } else { false }
    }
}

private func setting(_ key: String) -> String {
    Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
}

private struct UpdateButton: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button("Update") {
            // Without an address of its own, TestFlight.
            let address = setting("UpdateURL")
            if let url = URL(string: address.isEmpty ? "itms-beta://" : address) { openURL(url) }
        }
    }
}

private struct DaysLeft: View {
    let days: Int

    private var when: String {
        switch days {
        case 0: "today"
        case 1: "tomorrow"
        default: "in \(days) days"
        }
    }

    var body: some View {
        HStack {
            Text(verbatim: "This version stops \(when).")
                .foregroundStyle(.secondary)
            Spacer()
            UpdateButton()
        }
        .font(.footnote)
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(.bar)
    }
}

private struct UpdateScreen: View {
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text(
                    "Update \(setting("CFBundleDisplayName")) to keep using it: nothing on this device is lost."
                )
                .font(.title3)
                .multilineTextAlignment(.center)
                UpdateButton()
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .scrollBounceBehavior(.basedOnSize)
        .background(.background)
    }
}

/// The update screen in a window of its own, because a sheet that is open would lie on top of anything in the app's.
/// What is under it stays as it was.
private struct Cover: UIViewRepresentable {
    let shown: Bool

    func makeUIView(context: Context) -> Anchor { Anchor() }
    func updateUIView(_ anchor: Anchor, context: Context) { anchor.shown = shown }
    static func dismantleUIView(_ anchor: Anchor, coordinator: ()) { anchor.shown = false }

    final class Anchor: UIView {
        var shown = false { didSet { update() } }
        private weak var home: UIWindow?
        private var cover: UIWindow?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            // Nil while something else fills the screen: the last one still counts.
            if let window { home = window }
            update()
        }

        private func update() {
            if shown, cover == nil, let home, let scene = home.windowScene {
                home.endEditing(true)
                let window = UIWindow(windowScene: scene)
                window.windowLevel = .alert + 1
                window.rootViewController = UIHostingController(rootView: UpdateScreen())
                window.makeKeyAndVisible()
                cover = window
            } else if !shown, let window = cover {
                window.isHidden = true
                cover = nil
                home?.makeKey()
            }
        }
    }
}
