import CircuitsCore
import SwiftUI

/// The talk with AI help. It's part of the screen and not a sheet, because a sheet would cover Stop.
struct AskView: View {
    @Environment(Assistant.self) private var assistant
    @Environment(Controller.self) private var controller
    @Environment(Library.self) private var library
    @Environment(\.horizontalSizeClass) private var width
    @Environment(\.verticalSizeClass) private var height
    @State private var words = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 0) {
            if !(isTyping && height == .compact) { header }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        bubble("Hi! I’m an AI, a computer program. I see your blocks and lights, but I can’t change them, and I can be wrong. What are you wondering about?")
                        ForEach(assistant.talk) { line in
                            bubble(line.text, isChild: line.isChild).id(line.id)
                        }
                        if assistant.isThinking { ProgressView().padding(12).accessibilityLabel("Thinking") } else { questions }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 10)
                }
                .onChange(of: assistant.talk.count) {
                    // The question stays in sight above its answer.
                    guard let last = assistant.talk.last(where: \.isChild) else { return }
                    withAnimation { scroll.scrollTo(last.id, anchor: .top) }
                }
            }
            if width == .compact, height == .compact {
                // The keyboard would cover the field.
                Text("Turn your phone upright to type a question.")
                    .font(.rounded(.footnote, .medium)).foregroundStyle(Color.quiet)
                    .padding(10)
            } else {
                field
            }
        }
        .background(Color.plate, in: .rect(cornerRadius: 28))
        .onChange(of: isTyping) { assistant.isTyping = isTyping }
    }

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Text("AI help").font(.rounded(.title3, .heavy))
                Text(assistant.setup.provider == .pretend ? "Pretend. Nothing is sent." : "Answers from \(assistant.setup.provider.company)")
                    .font(.rounded(.footnote, .medium)).foregroundStyle(Color.quiet)
            }
            Spacer(minLength: 0)
            Button("Close", systemImage: "xmark") { assistant.close() }
                .labelStyle(.iconOnly)
                .font(.rounded(.headline))
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
                .buttonStyle(.plain)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(.leading, 18)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
    }

    private func bubble(_ text: String, isChild: Bool = false) -> some View {
        Text(text)
            .font(.rounded(.body, .medium))
            .foregroundStyle(isChild ? Color.white : Color.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(isChild ? Color.said : Color.base, in: .rect(cornerRadius: 18))
            .frame(maxWidth: .infinity, alignment: isChild ? .trailing : .leading)
            .accessibilityLabel(isChild ? "You: \(text)" : "AI: \(text)")
    }

    private var questions: some View {
        FlowLayout(spacing: 8) {
            ForEach(firstQuestions(program: library.program), id: \.self) { question in
                Button(question) { ask(question) }
                    .font(.rounded(.subheadline))
                    .foregroundStyle(Color.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .overlay { Capsule().strokeBorder(Color.link, lineWidth: 2) }
                    .contentShape(.capsule)
                    .buttonStyle(.plain)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var field: some View {
        HStack(spacing: 8) {
            TextField("Your question", text: $words)
                .font(.rounded(.body, .medium))
                .focused($isTyping)
                .submitLabel(.send)
                .onSubmit(send)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Color.base, in: .capsule)
            Button("Send", systemImage: "arrow.up", action: send)
                .labelStyle(.iconOnly)
                .font(.rounded(.headline))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.said, in: .circle)
                .buttonStyle(.plain)
                .disabled(words.isEmpty || assistant.isThinking)
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(10)
    }

    private func send() {
        guard !words.isEmpty, !assistant.isThinking else { return }
        ask(words)
        words = ""
        isTyping = false
    }

    private func ask(_ question: String) {
        assistant.ask(
            question,
            about: Sight(
                program: library.program, outputs: controller.lamps, isConnected: controller.status == .connected,
                playing: controller.playing))
    }
}
