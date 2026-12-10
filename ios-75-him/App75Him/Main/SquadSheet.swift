import SwiftUI

/// Duos (1 vs 1 with a friend) and squads (a crew), both joined with a 6-letter code. Everyone is the open board.
struct SquadSheet<Everyone: View>: View {
    @Environment(AuthManager.self) private var auth
    @Environment(AppStore.self) private var store
    @Environment(CommunityService.self) private var community
    @ViewBuilder var everyone: () -> Everyone

    private enum Tab: String, CaseIterable { case duo = "Duo", squads = "Squads", everyone = "Everyone" }
    @State private var tab: Tab = .duo
    @State private var joinText = ""
    @State private var nameText = ""
    @State private var showJoin = false
    @State private var showCreate = false
    @State private var leaving: SquadGroup?

    private var myId: String { "d_" + DeviceIdentity.id }
    private var duos: [SquadGroup] { community.groups.filter(\.isDuo) }
    private var squads: [SquadGroup] { community.groups.filter { !$0.isDuo } }

    var body: some View {
        VStack(spacing: 0) {
            Text("Squad").font(.serif(26)).foregroundStyle(Theme.ink).padding(.top, 24).padding(.bottom, 12)
            tabs.padding(.horizontal, 20).padding(.bottom, 12)
            switch tab {
            case .duo: groupList(duos, duo: true)
            case .squads: groupList(squads, duo: false)
            case .everyone: everyone()
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .presentationDetents([.large])
        .task {
            while !Task.isCancelled {
                await community.refreshGroups(auth: auth)
                try? await Task.sleep(for: .seconds(5))
            }
        }
        .alert("Join with a code", isPresented: $showJoin) {
            TextField("Code", text: $joinText).textInputAutocapitalization(.characters).autocorrectionDisabled()
            Button("Cancel", role: .cancel) { joinText = "" }
            Button("Join") {
                let c = joinText; joinText = ""
                Task { _ = await community.joinGroup(code: c, auth: auth) }
            }
        } message: { Text("Enter the 6-letter code your friend shared.") }
        .alert(tab == .duo ? "Start a duo" : "Start a squad", isPresented: $showCreate) {
            TextField(tab == .duo ? "Duo name (optional)" : "Squad name", text: $nameText)
            Button("Cancel", role: .cancel) { nameText = "" }
            Button("Create") {
                let n = nameText; nameText = ""
                let duo = tab == .duo
                Task { _ = await community.createGroup(name: n, duo: duo, auth: auth) }
            }
        } message: { Text(tab == .duo ? "You'll get a code to send to one friend." : "You'll get a code to send to your crew.") }
        .confirmationDialog("Leave \(leaving?.name ?? "this group")?", isPresented: Binding(get: { leaving != nil }, set: { if !$0 { leaving = nil } }), titleVisibility: .visible) {
            Button("Leave", role: .destructive) { if let g = leaving { Task { await community.leaveGroup(code: g.code, auth: auth) } } }
        }
    }

    private var tabs: some View {
        HStack(spacing: 6) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button { Haptics.select(); withAnimation(.snappy) { tab = t } } label: {
                    Text(t.rawValue).font(.serif(14, weight: .medium))
                        .foregroundStyle(tab == t ? Theme.onInk : Theme.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 9)
                        .background(Capsule().fill(tab == t ? Theme.ink : Theme.card))
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    // MARK: Lists

    private func groupList(_ list: [SquadGroup], duo: Bool) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                if list.isEmpty {
                    VStack(spacing: 8) {
                        Text(duo ? "Go head to head." : "Build your crew.").font(.serif(24)).foregroundStyle(Theme.ink)
                        Text(duo ? "Start a duo, send one friend your code, and see who locks in more days."
                                 : "Start a squad, share the code, and watch everyone's day fill in live.")
                            .font(.serif(14, italic: true)).foregroundStyle(Theme.muted).multilineTextAlignment(.center)
                    }
                    .padding(.vertical, 36).padding(.horizontal, 20)
                }
                ForEach(list) { g in
                    if g.isDuo { duoCard(g) } else { squadCard(g) }
                }
                HStack(spacing: 10) {
                    actionButton(duo ? "Start a duo" : "Start a squad", filled: true) { showCreate = true }
                    actionButton("Join with code", filled: false) { showJoin = true }
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .refreshable { await community.refreshGroups(auth: auth) }
    }

    private func actionButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button { Haptics.tap(); action() } label: {
            Text(title).font(.serif(15, weight: .medium))
                .foregroundStyle(filled ? Theme.onInk : Theme.ink)
                .frame(maxWidth: .infinity).padding(.vertical, 14)
                .background(Capsule().fill(filled ? Theme.ink : Theme.card))
        }
        .buttonStyle(PressableStyle())
    }

    // MARK: Code

    private func codeRow(_ g: SquadGroup) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("INVITE CODE").font(.serif(10, weight: .medium)).tracking(1.4).foregroundStyle(Theme.muted)
                Text(g.code).font(.serif(26, weight: .medium)).tracking(5).foregroundStyle(Theme.ink)
            }
            Spacer()
            ShareLink(item: "Join my \(g.isDuo ? "duo" : "squad") on 75 Him. Code: \(g.code)") {
                Image(systemName: "square.and.arrow.up").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40).background(Circle().fill(Color.white.opacity(0.08)))
            }
            Button {
                UIPasteboard.general.string = g.code; Haptics.success()
            } label: {
                Image(systemName: "doc.on.doc").font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                    .frame(width: 40, height: 40).background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(PressableStyle())
        }
    }

    private func header(_ g: SquadGroup, subtitle: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(g.name).font(.serif(22)).foregroundStyle(Theme.ink)
                Text(subtitle).font(.serif(12, italic: true)).foregroundStyle(Theme.muted)
            }
            Spacer()
            Menu {
                Button(role: .destructive) { leaving = g } label: { Label("Leave", systemImage: "rectangle.portrait.and.arrow.right") }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.muted)
                    .frame(width: 32, height: 32)
            }
        }
    }

    // MARK: Duo

    private func duoCard(_ g: SquadGroup) -> some View {
        let me = g.members.first { $0.userId == myId }
        let other = g.members.first { $0.userId != myId }
        return VStack(alignment: .leading, spacing: 18) {
            header(g, subtitle: other == nil ? "waiting for your friend" : "head to head · day \(store.dayNumber)")
            if let me, let other {
                HStack(alignment: .top, spacing: 0) {
                    side(me, label: "You", leading: leads(me, other))
                    VStack {
                        Text("VS").font(.serif(15, weight: .semibold)).tracking(2).foregroundStyle(Theme.muted)
                            .padding(.top, 34)
                    }
                    .frame(width: 44)
                    side(other, label: other.name, leading: leads(other, me))
                }
                Text(verdict(me, other)).font(.serif(14, italic: true)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .center)
            } else {
                Text("Send this code to one friend. The moment they join, you're head to head.")
                    .font(.serif(14, italic: true)).foregroundStyle(Theme.muted)
                codeRow(g)
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card))
    }

    private func leads(_ a: SquadMember, _ b: SquadMember) -> Bool {
        a.lockedDays != b.lockedDays ? a.lockedDays > b.lockedDays : a.done > b.done
    }

    private func verdict(_ me: SquadMember, _ other: SquadMember) -> String {
        if me.lockedDays == other.lockedDays && me.done == other.done { return "Dead even. Someone has to move first." }
        if leads(me, other) {
            let d = me.lockedDays - other.lockedDays
            return d > 0 ? "You're \(d) locked-in \(d == 1 ? "day" : "days") ahead." : "You're ahead today. Keep it."
        }
        let d = other.lockedDays - me.lockedDays
        return d > 0 ? "\(other.name) is \(d) \(d == 1 ? "day" : "days") ahead. Catch up." : "\(other.name) is ahead today. Your move."
    }

    private func side(_ m: SquadMember, label: String, leading: Bool) -> some View {
        VStack(spacing: 8) {
            ring(m, size: 74)
            Text(label).font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1)
            Text("\(m.done)/\(max(m.total, 1)) today").font(.serif(12, italic: true)).foregroundStyle(Theme.muted)
            VStack(spacing: 0) {
                Text("\(m.lockedDays)").font(.serif(34)).foregroundStyle(leading ? Theme.ink : Theme.muted)
                Text("days locked in").font(.serif(11, italic: true)).foregroundStyle(Theme.muted)
            }
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity)
    }

    private func ring(_ m: SquadMember, size: CGFloat) -> some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.06))
            Text(String(m.name.prefix(1)).uppercased()).font(.serif(size * 0.38)).foregroundStyle(Theme.ink)
            Circle().stroke(Color.white.opacity(0.1), lineWidth: 2)
            Circle().trim(from: 0, to: m.total > 0 ? CGFloat(m.done) / CGFloat(m.total) : 0)
                .stroke(Theme.ink, style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }

    // MARK: Squad

    private func squadCard(_ g: SquadGroup) -> some View {
        let locked = g.members.filter(\.isLocked).count
        let sorted = g.members.sorted { $0.isLocked != $1.isLocked ? $0.isLocked : ($0.done != $1.done ? $0.done > $1.done : $0.lockedDays > $1.lockedDays) }
        return VStack(alignment: .leading, spacing: 16) {
            header(g, subtitle: "\(g.members.count) \(g.members.count == 1 ? "member" : "members") · \(locked) locked in today")
            HStack(spacing: 5) {
                ForEach(Array(g.members.enumerated()), id: \.offset) { _, m in
                    Capsule().fill(m.isLocked ? Theme.ink : Color.white.opacity(0.12)).frame(height: 3)
                }
            }
            VStack(spacing: 0) {
                ForEach(sorted) { m in
                    HStack(spacing: 14) {
                        ring(m, size: 38)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(m.userId == myId ? "You" : m.name).font(.serif(15, weight: .medium)).foregroundStyle(Theme.ink)
                            Text("\(m.lockedDays) days locked in").font(.serif(11, italic: true)).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        Text(m.isLocked ? "locked in" : "\(m.done)/\(max(m.total, 1))")
                            .font(.serif(13, italic: true)).foregroundStyle(m.isLocked ? Theme.ink : Theme.muted)
                    }
                    .padding(.vertical, 10)
                    if m.id != sorted.last?.id { Rectangle().fill(Theme.hairline).frame(height: 0.5) }
                }
            }
            Rectangle().fill(Theme.hairline).frame(height: 0.5)
            codeRow(g)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.card))
    }
}
