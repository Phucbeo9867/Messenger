import SwiftUI

struct PhotoTarget: Identifiable { let id: UUID }

struct PhotoViewer: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let chatID: UUID
    let reactor: String
    let onReply: (UUID) -> Void
    @State var current: UUID
    @State private var showBars = true

    private var photos: [Message] {
        store.chat(chatID)?.messages.filter { $0.imageFile != nil && $0.removed != true } ?? []
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { dismiss() } label: { icon("chevron.left") }
                Spacer()
                icon("pencil")               // chỉ để trưng
                icon("arrow.down.to.line")
                icon("ellipsis")
            }
            .padding(.horizontal, 8)
            .padding(.top, 8)
            .opacity(showBars ? 1 : 0)
            .allowsHitTesting(showBars)

            TabView(selection: $current) {
                ForEach(photos) { m in
                    Group {
                        if let v = m.videoFile {
                            VideoPage(file: v)
                        } else if let f = m.imageFile, let img = ImageStore.load(f) {
                            Image(uiImage: img).resizable().scaledToFit()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture { showBars.toggle() }
                    .tag(m.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack {
                Button("Trả lời") { onReply(current); dismiss() }
                    .frame(height: 48)
                Spacer()
                Menu {
                    ForEach(["❤️", "😆", "😮", "😢", "😡", "👍"], id: \.self) { e in
                        Button(e) {
                            store.toggleReaction(chatID, messageID: current, reactor: reactor, emoji: e)
                        }
                    }
                } label: { icon("face.smiling") }
            }
            .padding(.horizontal, 18)
            .opacity(showBars ? 1 : 0)
            .allowsHitTesting(showBars)
        }
        .foregroundColor(.white)
        .background(Color.black.ignoresSafeArea())
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .font(.system(size: 21))
            .frame(width: 48, height: 48)
            .contentShape(Rectangle())
    }
}

struct ForwardSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let files: [String]
    @State private var search = ""
    @State private var sent: [UUID: [UUID]] = [:]   // chatID → các tin đã gửi

    var body: some View {
        NavigationStack {
            List(store.orderedChats(search: search)) { c in
                HStack(spacing: 12) {
                    ChatAvatar(chat: c, size: 40)
                    Text(store.title(c))
                    Spacer()
                    Button(sent[c.id] == nil ? "Gửi" : "Hoàn tác") {
                        if let ids = sent[c.id] {
                            ids.forEach { store.removeForwarded(c.id, messageID: $0) }
                            sent[c.id] = nil
                        } else {
                            let g: UUID? = files.count > 1 ? UUID() : nil
                            sent[c.id] = files.map { store.forwardImage(c.id, file: $0, group: g) }
                        }
                    }
                    .buttonStyle(.bordered)
                }
            }
            .searchable(text: $search, prompt: "Tìm kiếm")
            .navigationTitle("Chuyển tiếp")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Xong") { dismiss() } }
            }
        }
    }
}

struct CallLogSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let chatID: UUID
    @State var video: Bool
    @State private var date = Date()
    @State private var minutes = 1
    @State private var seconds = 0
    @State private var missed = false
    @State private var mine = true

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Gọi video", isOn: $video)
                Toggle("Cuộc gọi nhỡ", isOn: $missed)
                Toggle("Tôi là người gọi", isOn: $mine)
                DatePicker("Thời điểm gọi", selection: $date)
                if !missed {
                    Stepper("Số phút: \(minutes)", value: $minutes, in: 0...600)
                    Stepper("Số giây: \(seconds)", value: $seconds, in: 0...59)
                }
            }
            .navigationTitle("Lịch sử cuộc gọi")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Hủy") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Lưu") { save(); dismiss() } }
            }
        }
    }

    private func save() {
        let kind = video ? "video" : "thoại"
        let length = minutes > 0 ? "\(minutes) phút \(seconds) giây" : "\(seconds) giây"
        var m = Message(senderID: nil, text: "📞 Cuộc gọi \(kind)", date: date, system: true)
        m.callDetail = missed ? "Đã nhỡ" : length
        m.callVideo = video
        m.callMine = mine
        store.appendMessage(chatID, m)
    }
}

struct PhotoStack: View {
    let photos: [Message]
    let onOpen: (UUID) -> Void
    let onList: () -> Void
    let onLove: () -> Void

    @ViewBuilder
    private func picture(_ m: Message) -> some View {
        if let f = m.imageFile, let img = ImageStore.load(f) {
            let k = min(170 / img.size.width, 200 / img.size.height)
            Image(uiImage: img).resizable()
                .frame(width: img.size.width * k, height: img.size.height * k)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .shadow(radius: 4)
        }
    }

    var body: some View {
        stack.overlay(alignment: .bottomTrailing) {
            let all = Set(photos.flatMap { Array(($0.reactions ?? [:]).values) })
            if !all.isEmpty {
                Text(all.sorted().joined())
                    .font(.system(size: 14)).padding(4)
                    .background(Capsule().fill(Color(white: 0.2)))
            }
        }
    }

    @ViewBuilder
    private var stack: some View {
        if photos.count < 4 {
            VStack(spacing: -45) {
                ForEach(Array(photos.enumerated()), id: \.element.id) { i, m in
                    picture(m)
                        .offset(x: i % 2 == 0 ? 22 : -22)
                        .onTapGesture(count: 2) { onLove() }
                        .onTapGesture { onOpen(m.id) }
                }
            }
            .padding(.horizontal, 22)
        } else {
            VStack(alignment: .trailing, spacing: 8) {
                Label("\(photos.count) ảnh", systemImage: "square.grid.2x2.fill")
                    .font(.system(size: 13)).foregroundColor(.gray)
                ZStack {
                    picture(photos[2]).rotationEffect(.degrees(7))
                    picture(photos[1]).rotationEffect(.degrees(-6))
                    picture(photos[0])
                }
                .padding(12)
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { onLove() }
            .onTapGesture { onList() }
        }
    }
}

struct PhotoGrid: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    let chatID: UUID
    let group: UUID
    let reactor: String
    let onReply: (UUID) -> Void
    @State private var viewing: PhotoTarget?

    private var photos: [Message] {
        store.chat(chatID)?.messages.filter { $0.group == group && $0.imageFile != nil && $0.removed != true } ?? []
    }

    var body: some View {
        VStack {
            HStack(spacing: 24) {
                Button { dismiss() } label: { Image(systemName: "xmark") }
                Spacer()
                Image(systemName: "arrow.down.to.line")      // chỉ để trưng
                Image(systemName: "ellipsis.circle")
            }
            .font(.system(size: 21))
            .padding(18)
            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                    ForEach(photos) { m in
                        if let f = m.imageFile, let img = ImageStore.load(f) {
                            Image(uiImage: img).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .onTapGesture { viewing = PhotoTarget(id: m.id) }
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .fullScreenCover(item: $viewing) { t in
            PhotoViewer(chatID: chatID, reactor: reactor, onReply: onReply, current: t.id)
        }
    }
}
