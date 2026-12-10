import SwiftUI
import PhotosUI
import UIKit

private struct ViewedPhoto: Identifiable { let id: String; let url: URL }

private func clockTime(_ ms: Double) -> String {
    let d = Date(timeIntervalSince1970: ms / 1000)
    return d.formatted(date: Calendar.current.isDateInToday(d) ? .omitted : .abbreviated, time: .shortened)
}

private struct NameAvatar: View {
    let name: String
    var size: CGFloat = 28
    var body: some View {
        Text(String(name.prefix(1)).uppercased())
            .font(.serif(size * 0.5)).foregroundStyle(Theme.ink)
            .frame(width: size, height: size).background(Circle().fill(Color.white.opacity(0.1)))
    }
}

struct CommunityView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(AppStore.self) private var store
    @Environment(CommunityService.self) private var community
    @AppStorage("communityRulesAccepted") private var accepted = false

    @State private var showRules = false
    @State private var sendAfterRules = false
    @State private var showNotice = false
    @State private var showSquad = false
    @State private var draft = ""
    @State private var pickerItem: PhotosPickerItem?
    @State private var attached: UIImage?
    @State private var viewing: ViewedPhoto?
    @State private var modMsg: ChatMsg?
    @FocusState private var focused: Bool

    private var canSend: Bool {
        (!draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attached != nil) && !community.isSending
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            messagesList
            if let attached { attachmentStrip(attached) }
            composer
        }
        .background(VibeBackdrop())
        .alert("Community", isPresented: $showNotice) { Button("OK") { community.notice = nil } } message: { Text(community.notice ?? "") }
        .onChange(of: community.notice) { _, n in showNotice = n != nil }
        .onAppear {
            DeviceIdentity.name = store.data.profile.name
            syncMine()
        }
        .task {
            while !Task.isCancelled {
                await community.loadChat(auth: auth)
                try? await Task.sleep(for: .seconds(3))
            }
        }
        .onChange(of: store.completedToday) { _, _ in syncMine() }
        .onChange(of: pickerItem) { _, item in
            Task {
                if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) { attached = ui }
            }
        }
        .sheet(isPresented: $showRules, onDismiss: {
            if sendAfterRules && accepted { send() }
            sendAfterRules = false
        }) { RulesSheet { accepted = true; showRules = false } }
        .sheet(isPresented: $showSquad) {
            SquadSheet { squadView }
        }
        .fullScreenCover(item: $viewing) { PhotoViewer(photo: $0) }
        .confirmationDialog("Report or block", isPresented: Binding(get: { modMsg != nil }, set: { if !$0 { modMsg = nil } }), titleVisibility: .visible) {
            ForEach(["Spam", "Harassment or hate", "Inappropriate content"], id: \.self) { reason in
                Button("Report: \(reason)") {
                    if let m = modMsg { Task { await community.reportChat(m.id, reason: reason, auth: auth) } }
                }
            }
            Button("Block \(modMsg?.name ?? "member")", role: .destructive) {
                if let m = modMsg { Task { await community.blockChat(userId: m.userId, name: m.name, auth: auth) } }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Community").font(.serif(32)).foregroundStyle(Theme.ink)
                Text(community.active > 0 ? "\(community.active) active" : "everyone, one chat")
                    .font(.serif(13, italic: true)).foregroundStyle(Theme.muted)
            }
            Spacer()
            PhotosPicker(selection: $pickerItem, matching: .images) {
                Image(systemName: "plus").font(.serif(16, weight: .semibold)).foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40).background(Circle().fill(Theme.card))
            }
            iconButton("person.2.fill") { showSquad = true }
            Menu {
                Button { showRules = true } label: { Label("Community rules", systemImage: "book.closed") }
                Button { Task { await community.unblockEveryone(auth: auth) } } label: { Label("Unblock everyone", systemImage: "person.crop.circle.badge.checkmark") }
            } label: {
                Image(systemName: "ellipsis").font(.serif(15, weight: .semibold)).foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40).background(Circle().fill(Theme.card))
            }
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 10)
    }

    private func iconButton(_ name: String, action: @escaping () -> Void) -> some View {
        Button { Haptics.select(); action() } label: {
            Image(systemName: name).font(.serif(15, weight: .semibold)).foregroundStyle(Theme.ink)
                .frame(width: 40, height: 40).background(Circle().fill(Theme.card))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Chat

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(Array(community.chat.enumerated()), id: \.element.id) { i, m in
                        let first = i == 0 || community.chat[i - 1].userId != m.userId
                        bubble(m, showHeader: first).padding(.top, first ? 12 : 0).id(m.id)
                    }
                    if community.chat.isEmpty {
                        Text("No messages yet.\nSay something.")
                            .font(.serif(18, italic: true)).foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center).padding(.top, 80)
                    }
                    Color.clear.frame(height: 6).id("bottom")
                }
                .padding(.horizontal, 16)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: community.chat.last?.id) { _, _ in
                withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            .onChange(of: focused) { _, f in
                if f { withAnimation { proxy.scrollTo("bottom", anchor: .bottom) } }
            }
        }
    }

    @ViewBuilder private func bubble(_ m: ChatMsg, showHeader: Bool) -> some View {
        let mine = m.userId == myId
        HStack(alignment: .bottom, spacing: 8) {
            if mine { Spacer(minLength: 56) }
            else if showHeader { NameAvatar(name: m.name, size: 28) }
            else { Color.clear.frame(width: 28, height: 1) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if showHeader && !mine {
                    Text(m.name).font(.serif(12, weight: .medium)).foregroundStyle(Theme.muted).padding(.leading, 6)
                }
                VStack(alignment: .leading, spacing: 6) {
                    if let id = m.imageId, let url = CommunityService.imageURL(id) {
                        Button { viewing = ViewedPhoto(id: id, url: url) } label: {
                            AsyncImage(url: url) { ph in
                                if let img = ph.image { img.resizable().scaledToFill() } else { Rectangle().fill(Color.white.opacity(0.08)) }
                            }
                            .frame(width: 210, height: 210).clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    if !m.text.isEmpty {
                        Text(m.text).font(.serif(16)).foregroundStyle(mine ? Theme.onInk : Theme.ink)
                    }
                }
                .padding(.horizontal, m.text.isEmpty ? 4 : 14).padding(.vertical, m.text.isEmpty ? 4 : 9)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(mine ? Theme.ink : Theme.card))
                .contextMenu {
                    Button { UIPasteboard.general.string = m.text } label: { Label("Copy", systemImage: "doc.on.doc") }
                    if mine {
                        Button(role: .destructive) { Task { await community.deleteChat(m.id, auth: auth) } } label: { Label("Delete", systemImage: "trash") }
                    } else {
                        Button { modMsg = m } label: { Label("Report or block", systemImage: "flag") }
                    }
                }
            }
            if !mine { Spacer(minLength: 56) }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
    }

    private func attachmentStrip(_ img: UIImage) -> some View {
        HStack {
            Image(uiImage: img).resizable().scaledToFill().frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text("Photo attached").font(.serif(14, italic: true)).foregroundStyle(Theme.muted)
            Spacer()
            Button { attached = nil; pickerItem = nil } label: {
                Image(systemName: "xmark").font(.serif(12, weight: .bold)).foregroundStyle(Theme.ink)
                    .frame(width: 30, height: 30).background(Circle().fill(Theme.card))
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 8).background(Theme.canvas)
    }

    private var composer: some View {
        HStack(spacing: 10) {
            TextField("Message", text: $draft, axis: .vertical)
                .lineLimit(1...4).focused($focused).foregroundStyle(Theme.ink)
                .padding(.horizontal, 16).padding(.vertical, 11)
                .background(Capsule().fill(Theme.card))
            Button { send() } label: {
                Image(systemName: "arrow.up").font(.serif(16, weight: .bold)).foregroundStyle(Theme.onInk)
                    .frame(width: 42, height: 42).background(Circle().fill(Theme.ink))
                    .opacity(canSend ? 1 : 0.35)
            }
            .disabled(!canSend)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Theme.canvas)
    }

    private func send() {
        guard accepted else { sendAfterRules = true; showRules = true; return }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let data = attached?.resized(maxSide: 1400).jpegData(compressionQuality: 0.75)
        guard !text.isEmpty || data != nil else { return }
        Task {
            if await community.sendChat(text: text, imageJPEG: data, auth: auth) {
                draft = ""; attached = nil; pickerItem = nil
            }
        }
    }

    private var myId: String { "d_" + DeviceIdentity.id }

    private func ringAvatar(_ name: String, done: Int, total: Int, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Theme.card)
            Text(String(name.prefix(1)).uppercased()).font(.serif(size * 0.38)).foregroundStyle(Theme.ink)
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 1.5)
            Circle().trim(from: 0, to: total > 0 ? CGFloat(done) / CGFloat(total) : 0)
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }

    private func firstName(_ m: LockedMember) -> String { m.userId == myId ? "You" : m.name }

    /// Everyone locked in today, with me always included from my own progress.
    private var members: [LockedMember] {
        var list = community.locked
        if let p = community.myProgress, !list.contains(where: { $0.userId == myId }) {
            list.insert(LockedMember(userId: myId, name: store.data.profile.name.isEmpty ? "You" : store.data.profile.name, day: p.day, done: p.done, total: p.total), at: 0)
        }
        return list
    }

    private func syncMine() {
        Task { await community.syncLock(day: store.dayNumber, done: store.completedToday, total: store.data.tasks.count, auth: auth) }
    }

    // MARK: Squad

    private var squadView: some View {
        let list = members
        let lockedCount = list.filter(\.isLocked).count
        return ScrollView {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("DAY \(store.dayNumber) · TOGETHER").font(.serif(11, weight: .medium)).tracking(1.4).foregroundStyle(Theme.muted)
                    HStack(alignment: .lastTextBaseline, spacing: 6) {
                        Text("\(lockedCount)").font(.serif(44)).foregroundStyle(Theme.ink)
                        Text("of \(max(list.count, 1)) locked in").font(.serif(22, italic: true)).foregroundStyle(Theme.muted)
                    }
                    HStack(spacing: 5) {
                        ForEach(Array(list.prefix(10).enumerated()), id: \.offset) { _, m in
                            Capsule().fill(m.isLocked ? Theme.ink : Color.white.opacity(0.12)).frame(height: 3)
                        }
                    }
                    Text("Anyone doing the challenge today shows here. Finish all your habits to lock in.")
                        .font(.serif(12)).foregroundStyle(Theme.muted)
                }
                .padding(18).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card))

                VStack(spacing: 0) {
                    ForEach(list) { m in
                        HStack(spacing: 14) {
                            ringAvatar(m.name, done: m.done, total: m.total, size: 36)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(firstName(m)).font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink)
                                HStack(spacing: 3) {
                                    ForEach(0..<max(m.total, 1), id: \.self) { i in
                                        Capsule().fill(i < m.done ? Theme.ink : Color.white.opacity(0.14)).frame(width: 13, height: 2.5)
                                    }
                                }
                            }
                            Spacer()
                            Text(m.isLocked ? "locked in" : "day \(m.day) · \(m.done)/\(m.total)")
                                .font(.serif(13, italic: true)).foregroundStyle(m.isLocked ? Theme.ink : Theme.muted)
                        }
                        .padding(.vertical, 12)
                        Rectangle().fill(Theme.hairline).frame(height: 0.5)
                    }
                    if list.isEmpty {
                        Text("Open the app after you tick a habit and you'll show up here.")
                            .font(.serif(14, italic: true)).foregroundStyle(Theme.muted).padding(.vertical, 24)
                    }
                }
                .padding(.horizontal, 6)

                Text("a reset costs you the streak, not the brotherhood.")
                    .font(.serif(13, italic: true)).foregroundStyle(Theme.muted).padding(.top, 10)
            }
            .padding(.horizontal, 20).padding(.bottom, 24)
        }
        .refreshable { syncMine() }
    }

}

// MARK: Rules and photo viewer

private struct RulesSheet: View {
    var onAccept: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Headline("Community **rules**", size: 28, alignment: .leading).padding(.top, 28)
            VStack(alignment: .leading, spacing: 14) {
                rule("hand.raised.fill", "Be respectful. No harassment, hate or bullying.")
                rule("eye.slash.fill", "No nudity, sexual content or graphic violence.")
                rule("pills.fill", "No selling, spam, or advice on steroids or dangerous crash diets.")
                rule("flag.fill", "Report anything that breaks the rules. Press and hold a message to report or block.")
            }
            Text("Members who break these rules can be removed. Messages that get reported by several people are hidden automatically.")
                .font(.serif(13)).foregroundStyle(Theme.muted)
            Spacer()
            Button("I agree", action: onAccept).buttonStyle(PrimaryButtonStyle())
        }
        .padding(.horizontal, 24).padding(.bottom, 20)
        .background(Theme.canvas.ignoresSafeArea())
        .presentationDetents([.medium, .large])
    }

    private func rule(_ icon: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon).font(.serif(15)).foregroundStyle(Theme.ink).frame(width: 24)
            Text(text).font(.serif(15)).foregroundStyle(Theme.ink)
        }
    }
}

private struct PhotoViewer: View {
    let photo: ViewedPhoto
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()
            AsyncImage(url: photo.url) { phase in
                if let img = phase.image { img.resizable().scaledToFit() } else { ProgressView().tint(.white) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button { dismiss() } label: {
                Image(systemName: "xmark").font(.serif(15, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 40, height: 40).background(Circle().fill(.white.opacity(0.18)))
            }
            .padding(16)
        }
        .onTapGesture { dismiss() }
    }
}
