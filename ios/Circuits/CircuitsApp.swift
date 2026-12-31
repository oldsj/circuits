import SwiftUI

@main
struct CircuitsApp: App {
    @State private var controller = Controller()
    @State private var library = Library()
    @State private var assistant = Assistant()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(controller)
                .environment(library)
                .environment(assistant)
        }
        .onChange(of: phase, initial: true) { _, phase in
            switch phase {
            case .active:
                controller.connect()
                library.saveUnsaved()
            case .background:
                controller.leave()
                library.saveUnsaved()
            default: break
            }
        }
    }
}
