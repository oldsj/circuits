import CircuitsCore
import Foundation
import LocalAuthentication
import Observation
import Security

/// AI help: what a grown-up has set, and the talk on the screen. The checks, the limit and the asking are in the Rust core.
@MainActor
@Observable
final class Assistant {
    struct Line: Identifiable {
        let id = UUID()
        let isChild: Bool
        let text: String
    }

    var setup: Setup {
        didSet {
            guard setup != oldValue else { return }
            save()
            if !setup.isOn || setup.provider != oldValue.provider { close() }
        }
    }
    private(set) var hasKey = false
    private(set) var isOpen = false
    private(set) var isThinking = false
    private(set) var talk: [Line] = []
    /// Blocks the last answer was about, by id.
    private(set) var look: [UInt32] = []
    /// The keyboard needs the room of the program on a phone.
    var isTyping = false

    /// Off, there is nothing about it on a child's screen.
    var isReady: Bool { setup.isOn && (hasKey || setup.provider == .pretend || setup.provider == .own) }

    @ObservationIgnored private var looks = 0
    @ObservationIgnored private let helper: Helper
    @ObservationIgnored private var question: Task<Void, Never>?
    @ObservationIgnored private let store = UserDefaults.standard

    init() {
        if !store.bool(forKey: "ai.known") {
            // Keys stay in the Keychain when an app is deleted.
            Key.removeAll()
            store.set(true, forKey: "ai.known")
        }
        let provider = store.string(forKey: "ai.provider")
        setup = Setup(
            isOn: store.bool(forKey: "ai.on"),
            provider: Provider.all.first { $0.id == provider } ?? .pretend,
            model: store.string(forKey: "ai.model") ?? "", address: store.string(forKey: "ai.address") ?? "")
        helper = Helper(
            asked: Asked(
                day: UInt32(clamping: store.integer(forKey: "ai.day")), count: UInt32(clamping: store.integer(forKey: "ai.count"))
            ))
        hasKey = Key.read(for: setup) != nil
    }

    private func save() {
        store.set(setup.isOn, forKey: "ai.on")
        store.set(setup.provider.id, forKey: "ai.provider")
        store.set(setup.model, forKey: "ai.model")
        store.set(setup.address, forKey: "ai.address")
        hasKey = Key.read(for: setup) != nil
    }

    // MARK: Asking

    func open() { isOpen = true }

    /// Nothing of the talk is kept.
    func close() {
        question?.cancel()
        helper.forget()
        (isOpen, isThinking, isTyping, talk, look) = (false, false, false, [], [])
    }

    /// Another program has other blocks, also for an answer that is still on its way.
    func lookAway() { (look, looks) = ([], looks + 1) }

    func ask(_ words: String, about sight: Sight) {
        let words = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isReady, !isThinking, !words.isEmpty else { return }
        talk.append(Line(isChild: true, text: words))
        (isThinking, look) = (true, [])
        // From midnight to midnight where the child is.
        let start = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 0))
        let days = Calendar.current.dateComponents([.day], from: start, to: .now).day ?? 0
        question = Task { [helper, setup, looks] in
            let answer = await helper.ask(
                question: words, sight: sight, setup: setup, key: Key.read(for: setup) ?? "", day: UInt32(clamping: days))
            let asked = helper.asked()
            store.set(Int(asked.day), forKey: "ai.day")
            store.set(Int(asked.count), forKey: "ai.count")
            guard !Task.isCancelled else { return }
            talk.append(Line(isChild: false, text: answer.text))
            isThinking = false
            if looks == self.looks { look = answer.look }
        }
    }

    // MARK: For grown-ups

    /// False if the device has no passcode, without which the key can't be kept.
    func saveKey(_ key: String) -> Bool {
        let key = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return true }
        hasKey = Key.save(key, for: setup)
        return hasKey
    }

    func removeKey() {
        Key.removeAll()
        close()
        hasKey = false
    }

    enum Check { case passed, failed, noPasscode }

    /// Face ID, Touch ID or the passcode of the device.
    func checkGrownUp() async -> Check {
        do {
            let reason = "AI help is for a grown-up to set up."
            return try await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? .passed : .failed
        } catch LAError.passcodeNotSet {
            // Nobody could turn it off again.
            setup.isOn = false
            return .noPasscode
        } catch {
            return .failed
        }
    }
}

/// The key, in the Keychain of this device only: not in backups, and gone when its passcode is turned off.
private enum Key {
    private static var kind: [CFString: Any] { [kSecClass: kSecClassGenericPassword, kSecAttrService: "AI help"] }

    /// A key belongs to where it was meant for, so that choosing another provider never sends it there.
    private static func item(_ setup: Setup) -> [CFString: Any] {
        let account = setup.provider == .own ? "own \(setup.address)" : setup.provider.id
        return kind.merging([kSecAttrAccount: account]) { $1 }
    }

    static func read(for setup: Setup) -> String? {
        var found: CFTypeRef?
        let query = item(setup).merging([kSecReturnData: true]) { $1 }
        guard SecItemCopyMatching(query as CFDictionary, &found) == errSecSuccess else { return nil }
        return (found as? Data).flatMap { String(data: $0, encoding: .utf8) }
    }

    static func save(_ key: String, for setup: Setup) -> Bool {
        SecItemDelete(item(setup) as CFDictionary)
        let new: [CFString: Any] = [
            kSecValueData: Data(key.utf8), kSecAttrAccessible: kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
        ]
        return SecItemAdd(item(setup).merging(new) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    static func removeAll() { SecItemDelete(kind as CFDictionary) }
}

extension Provider {
    static let all: [Provider] = [.pretend, .anthropic, .openAi, .gemini, .own]

    var id: String {
        switch self {
        case .pretend: "pretend"
        case .anthropic: "anthropic"
        case .openAi: "openai"
        case .gemini: "gemini"
        case .own: "own"
        }
    }

    var title: String {
        switch self {
        case .pretend: "Pretend, to try it"
        case .anthropic: "Claude, from Anthropic"
        case .openAi: "OpenAI"
        case .gemini: "Gemini, from Google"
        case .own: "Your own server"
        }
    }

    /// Who gets the questions.
    var company: String {
        switch self {
        case .pretend: "nobody"
        case .anthropic: "Anthropic"
        case .openAi: "OpenAI"
        case .gemini: "Google"
        case .own: "your own server"
        }
    }

    /// The small one, which is enough for short answers.
    var usualModel: String { self == .anthropic ? "claude-haiku-5-5" : "" }
}
