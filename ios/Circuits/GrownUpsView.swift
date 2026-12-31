import CircuitsCore
import SwiftUI

/// The one page for grown-ups: what AI help is, and turning it on.
struct GrownUpsView: View {
    @Environment(Assistant.self) private var assistant
    @Environment(Controller.self) private var controller
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var needsPasscode = false

    var body: some View {
        @Bindable var assistant = assistant
        let provider = assistant.setup.provider
        NavigationStack {
            Form {
                Section {
                    Toggle("AI help", isOn: $assistant.setup.isOn).font(.headline)
                } footer: {
                    Text("Children can ask about their program and the lights. An AI explains, asks back and gives a hint. It doesn’t build programs, can’t switch anything, and can be wrong. The app works fully without it.")
                }
                Section {
                    Picker("Provider", selection: $assistant.setup.provider) {
                        ForEach(Provider.all, id: \.self) { Text($0.title) }
                    }
                    if provider == .own {
                        TextField("Address, like http://192.168.1.20:11434", text: $assistant.setup.address)
                            .keyboardType(.URL)
                    }
                    if provider != .pretend {
                        TextField("Model", text: $assistant.setup.model)
                        if assistant.hasKey {
                            Button("Remove the key", role: .destructive) { assistant.removeKey() }
                        } else {
                            SecureField(provider == .own ? "Key, if it needs one" : "Your API key", text: $key)
                            Button("Save the key") {
                                needsPasscode = !assistant.saveKey(key)
                                key = ""
                            }
                            .disabled(key.isEmpty)
                        }
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        if provider == .own, !assistant.setup.address.isEmpty, !isGoodAddress(address: assistant.setup.address) {
                            Text("This address can’t be used. Without https it has to be at home.").foregroundStyle(Color.warning)
                        }
                        if needsPasscode {
                            Text("Turn on a passcode for this device first. The key is kept behind it.").foregroundStyle(Color.warning)
                        }
                        Text(about(provider))
                    }
                }
                Section("What is sent") {
                    Text("Only when somebody asks: the question, the last few before it, the blocks, which one is playing, what is on, and whether the toy is connected. Not the program’s name. The app forgets the talk when it’s closed.")
                    Text("Personal details, danger, and a child who writes about being hurt are caught in the app, as far as it can tell. That isn’t sent, and the child is told to go to a grown-up.")
                }
                .font(.subheadline)
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
            .navigationTitle("For grown-ups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Stop", systemImage: "octagon.fill") { controller.stop() }
                        .labelStyle(.titleAndIcon)
                        .tint(Color.warning)
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            // Its warning is on the screen below.
            .onChange(of: controller.isLost) { if controller.isLost { dismiss() } }
            .onChange(of: provider) {
                assistant.setup.model = provider.usualModel
                (key, needsPasscode) = ("", false)
            }
        }
    }

    private func about(_ provider: Provider) -> String {
        switch provider {
        case .pretend: "A few fixed sentences in this app. Nothing is sent."
        case .own: "Questions go to this server and to nobody else. It has to speak like OpenAI’s, as Ollama does. On somebody else’s Wi-Fi, the same address can be another computer."
        default:
            "Questions go straight from this device to \(provider.company), which may keep them for a while under its own rules. You pay \(provider.company) for them: set a limit there. The key stays in this device’s Keychain and isn’t shown again."
        }
    }
}
