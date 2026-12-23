import SwiftUI

extension Store {
    // chỉ tên thật của thành viên, không dùng biệt danh
    func mentionNames(_ c: Chat) -> [String] { participants(c).compactMap { person($0)?.name } }

    func react(_ chatID: UUID, reactor: UUID, emoji: String, target: UUID?) {
        guard let c = chat(chatID),
              let m = c.messages.last(where: { $0.senderID == target && $0.system != true && $0.senderID != reactor })
        else { return }
        setReaction(chatID, messageID: m.id, reactor: reactor, emoji: emoji)
    }

    func setReaction(_ chatID: UUID, messageID: UUID, reactor: UUID, emoji: String) {
        guard let i = data.chats.firstIndex(where: { $0.id == chatID }),
              let j = data.chats[i].messages.firstIndex(where: { $0.id == messageID }) else { return }
        var all = data.chats[i].messages[j].reactions ?? [:]
        all[reactor.uuidString] = emoji
        data.chats[i].messages[j].reactions = all
    }
}

func mentionText(_ text: String, names: [String]) -> AttributedString {
    var result = AttributedString(text)
    for name in names {
        var from = result.startIndex
        while let r = result[from...].range(of: "@" + name) {
            result[r].inlinePresentationIntent = .stronglyEmphasized
            from = r.upperBound
        }
    }
    return result
}

struct MentionBar: View {
    @EnvironmentObject var store: Store
    let chat: Chat?
    @Binding var text: String

    private var matches: [String] {
        guard let chat, chat.kind == .group, let at = text.lastIndex(of: "@") else { return [] }
        let names = store.mentionNames(chat)
        if names.contains(where: { text.hasSuffix("@\($0) ") }) { return [] }
        let query = String(text[text.index(after: at)...])
        if query.contains("\n") { return [] }
        if query.isEmpty { return names }
        return names.filter { $0.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
    }

    var body: some View {
        if !matches.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(matches, id: \.self) { name in
                        Button {
                            if let at = text.lastIndex(of: "@") { text = String(text[..<at]) + "@" + name + " " }
                        } label: {
                            Text(name).foregroundColor(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 16).padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: min(CGFloat(matches.count) * 42, 168))
            .background(Color(white: 0.14))
        }
    }
}

struct ReactionRuleSection: View {
    @EnvironmentObject var store: Store
    @Binding var emoji: String?
    @Binding var target: UUID?

    var body: some View {
        Picker("Thả cảm xúc", selection: $emoji) {
            Text("Không").tag(nil as String?)
            ForEach(["❤️", "😆", "😮", "😢", "😡", "👍"], id: \.self) { Text($0).tag($0 as String?) }
        }
        if emoji != nil {
            Picker("Vào tin mới nhất của", selection: $target) {
                Text("Tôi").tag(nil as UUID?)
                ForEach(store.data.people) { p in Text(p.name).tag(p.id as UUID?) }
            }
        }
    }
}
