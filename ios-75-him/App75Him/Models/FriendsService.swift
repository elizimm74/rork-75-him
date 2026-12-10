import SwiftUI
import Observation

enum Backend {
    #if DEBUG
    static let url = "https://h57qe9359pbhcbt5sh61e-web-him75-api.rork.live"
    #else
    static let url = "https://75-him-fiqa6y5.rork.app"
    #endif
}

nonisolated struct FriendSnapshot: Codable, Sendable, Hashable {
    var done: [String] = []
    var total: Int = 0
    var score: Int = 0
    var streak: Int = 0
    var day: Int = 0
    var dayKey: String = ""
}

nonisolated struct Friend: Codable, Sendable, Identifiable, Hashable {
    let id: String
    let name: String
    let updated: Double
    let snapshot: FriendSnapshot

    /// Ticks only count when the friend's snapshot is from today.
    var doneToday: [String] {
        snapshot.dayKey == FriendsService.todayKey ? snapshot.done : []
    }
}

nonisolated private struct MeResponse: Codable, Sendable { let code: String }
nonisolated private struct FriendsResponse: Codable, Sendable { let friends: [Friend] }
nonisolated private struct ErrorBody: Codable, Sendable { let error: String? }

@Observable
final class FriendsService {
    var code: String?
    var friends: [Friend] = []
    var message: String?
    var isBusy = false
    private var pollTask: Task<Void, Never>?
    private var pushTask: Task<Void, Never>?
    private var latest: FriendSnapshot?

    nonisolated static var todayKey: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: .now)
    }

    private func request(_ path: String, method: String = "GET", body: (any Encodable & Sendable)? = nil, auth: AuthManager) async -> (Data, Int)? {
        guard let token = await auth.accessToken(), let url = URL(string: Backend.url + path) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONEncoder().encode(body)
        }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let code = (resp as? HTTPURLResponse)?.statusCode else { return nil }
        return (data, code)
    }

    /// Registers the user, uploads the latest progress, then polls friends every few seconds.
    func start(auth: AuthManager) {
        guard auth.user != nil, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            guard let self else { return }
            struct Reg: Encodable, Sendable { let name: String }
            if let r = await self.request("/me", method: "POST", body: Reg(name: auth.user?.name ?? auth.user?.email ?? "Friend"), auth: auth),
               let me = try? JSONDecoder().decode(MeResponse.self, from: r.0) {
                self.code = me.code
            }
            if let snap = self.latest { await self.push(snap, auth: auth) }
            while !Task.isCancelled {
                await self.refresh(auth: auth)
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    func stop() {
        pollTask?.cancel(); pollTask = nil
    }

    func reset() {
        stop(); code = nil; friends = []; message = nil
    }

    func refresh(auth: AuthManager) async {
        if let r = await request("/friends", auth: auth), r.1 == 200,
           let list = try? JSONDecoder().decode(FriendsResponse.self, from: r.0) {
            friends = list.friends.sorted { $0.snapshot.score > $1.snapshot.score }
        }
    }

    func add(code input: String, auth: AuthManager) async {
        let c = input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !c.isEmpty else { return }
        isBusy = true; defer { isBusy = false }
        struct B: Encodable, Sendable { let code: String }
        guard let r = await request("/friends", method: "POST", body: B(code: c), auth: auth) else {
            message = "Couldn't reach the server. Try again."; return
        }
        if r.1 == 200 {
            message = "Connected."
            Haptics.success()
            await refresh(auth: auth)
        } else {
            message = (try? JSONDecoder().decode(ErrorBody.self, from: r.0))?.error ?? "Something went wrong."
        }
    }

    func deleteAccount(auth: AuthManager) async {
        _ = await request("/me", method: "DELETE", auth: auth)
        reset()
    }

    /// Called whenever habits change; sends a snapshot shortly after.
    func publish(_ snap: FriendSnapshot, auth: AuthManager) {
        latest = snap
        guard auth.user != nil else { return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled, let self else { return }
            await self.push(snap, auth: auth)
        }
    }

    private func push(_ snap: FriendSnapshot, auth: AuthManager) async {
        struct B: Encodable, Sendable { let snapshot: FriendSnapshot }
        _ = await request("/snapshot", method: "POST", body: B(snapshot: snap), auth: auth)
    }
}
