import SwiftUI
import Observation
import UIKit

nonisolated struct CPost: Codable, Sendable, Identifiable, Hashable {
    let id: Int
    let channel: String
    let userId: String
    let name: String
    let title: String
    let body: String
    let imageId: String?
    let created: Double
    var score: Int
    var myVote: Bool
    var commentCount: Int
}

nonisolated struct CComment: Codable, Sendable, Identifiable, Hashable {
    let id: Int
    let postId: Int
    let userId: String
    let name: String
    let text: String
    let deleted: Bool
    let parentId: Int?
    let replyName: String?
    let created: Double
    var score: Int
    var myVote: Bool
}

nonisolated struct ChatMsg: Codable, Sendable, Identifiable, Hashable {
    let id: Int
    let userId: String
    let name: String
    let text: String
    let imageId: String?
    let created: Double
}
nonisolated private struct ChatResponse: Codable, Sendable { let messages: [ChatMsg]; let active: Int }
nonisolated private struct ChatBody: Encodable, Sendable { let channel: String; let text: String; let imageId: String? }
nonisolated private struct ChatReportBody: Encodable, Sendable { let messageId: Int; let reason: String }
nonisolated private struct PostsResponse: Codable, Sendable { let posts: [CPost] }
nonisolated private struct DetailResponse: Codable, Sendable { let post: CPost; let comments: [CComment] }
nonisolated struct LockedMember: Codable, Sendable, Identifiable, Hashable {
    let userId: String
    let name: String
    let day: Int
    let done: Int
    let total: Int
    var id: String { userId }
    var isLocked: Bool { total > 0 && done >= total }
}
nonisolated private struct LockedResponse: Codable, Sendable { let members: [LockedMember] }
nonisolated private struct LockBody: Encodable, Sendable { let date: String; let day: Int; let done: Int; let total: Int }
nonisolated struct SquadMember: Codable, Sendable, Identifiable, Hashable {
    let userId: String
    let name: String
    let day: Int
    let done: Int
    let total: Int
    let lockedDays: Int
    var id: String { userId }
    var isLocked: Bool { total > 0 && done >= total }
}
nonisolated struct SquadGroup: Codable, Sendable, Identifiable, Hashable {
    let code: String
    let name: String
    let kind: String
    let owner: String
    let members: [SquadMember]
    var id: String { code }
    var isDuo: Bool { kind == "duo" }
}
nonisolated private struct SquadsResponse: Codable, Sendable { let groups: [SquadGroup] }
nonisolated private struct SquadCreateBody: Encodable, Sendable { let name: String; let kind: String }
nonisolated private struct SquadCodeBody: Codable, Sendable { let code: String }
nonisolated private struct ImageResponse: Codable, Sendable { let id: String }
nonisolated private struct ErrorBody: Codable, Sendable { let error: String? }
nonisolated private struct PostBody: Encodable, Sendable { let channel: String; let title: String; let body: String; let imageId: String? }
nonisolated private struct CommentBody: Encodable, Sendable { let postId: Int; let text: String; let parentId: Int? }
nonisolated private struct VoteBody: Encodable, Sendable { let kind: String; let id: Int }
nonisolated private struct ReportBody: Encodable, Sendable { let kind: String; let id: Int; let reason: String }
nonisolated private struct BlockBody: Encodable, Sendable { let userId: String }

struct CommunityChannel: Identifiable, Hashable {
    let id: String
    let title: String
    let icon: String

    static let all: [CommunityChannel] = [
        .init(id: "general", title: "General", icon: "bubble.left.and.bubble.right.fill"),
        .init(id: "gym", title: "Gym", icon: "dumbbell.fill"),
        .init(id: "food", title: "Food", icon: "fork.knife"),
        .init(id: "wins", title: "Wins", icon: "trophy.fill"),
    ]
}

@Observable
final class CommunityService {
    var sortTop = true
    var channel = ""          // empty = all
    var query = ""
    var posts: [CPost] = []
    var chat: [ChatMsg] = []
    var active = 0
    var detail: CPost?
    var comments: [CComment] = []
    var locked: [LockedMember] = []
    var groups: [SquadGroup] = []
    var myProgress: (day: Int, done: Int, total: Int)?
    var isLoading = false
    var isSending = false
    var notice: String?

    static func imageURL(_ id: String) -> URL? { URL(string: Backend.url + "/c/images/" + id) }

    private func request(_ path: String, method: String = "GET", body: (any Encodable & Sendable)? = nil,
                         raw: Data? = nil, contentType: String? = nil, auth: AuthManager) async -> (Data, Int)? {
        guard let url = URL(string: Backend.url + path) else { return nil }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 30
        req.setValue(DeviceIdentity.id, forHTTPHeaderField: "X-Device-Id")
        req.setValue(DeviceIdentity.name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "", forHTTPHeaderField: "X-Device-Name")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try? JSONEncoder().encode(body)
        } else if let raw {
            req.setValue(contentType, forHTTPHeaderField: "Content-Type")
            req.httpBody = raw
        }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let code = (resp as? HTTPURLResponse)?.statusCode else { return nil }
        return (data, code)
    }

    private func errorText(_ data: Data) -> String {
        (try? JSONDecoder().decode(ErrorBody.self, from: data))?.error ?? "Something went wrong."
    }

    func reset() { posts = []; chat = []; detail = nil; comments = []; notice = nil }

    // MARK: Group chat

    /// First call loads the latest 100; later calls fetch only what is new.
    func loadChat(auth: AuthManager) async {
        let after = chat.last?.id ?? 0
        var path = "/c/messages?channel=general&limit=100"
        if after > 0 { path += "&after=\(after)" }
        guard let r = await request(path, auth: auth), r.1 == 200,
              let res = try? JSONDecoder().decode(ChatResponse.self, from: r.0) else { return }
        if active != res.active { active = res.active }
        if after == 0 {
            if res.messages != chat { chat = res.messages }
        } else {
            let known = Set(chat.map(\.id))
            let fresh = res.messages.filter { !known.contains($0.id) }
            if !fresh.isEmpty { chat.append(contentsOf: fresh) }
        }
    }

    func sendChat(text: String, imageJPEG: Data?, auth: AuthManager) async -> Bool {
        isSending = true; defer { isSending = false }
        var imageId: String?
        if let imageJPEG {
            guard let r = await request("/c/images", method: "POST", raw: imageJPEG, contentType: "image/jpeg", auth: auth) else {
                notice = "Couldn't upload the photo. Check your connection."; return false
            }
            guard r.1 == 200, let img = try? JSONDecoder().decode(ImageResponse.self, from: r.0) else {
                notice = errorText(r.0); return false
            }
            imageId = img.id
        }
        guard let r = await request("/c/messages", method: "POST", body: ChatBody(channel: "general", text: text, imageId: imageId), auth: auth) else {
            notice = "Couldn't send. Check your connection."; return false
        }
        guard r.1 == 200 else { notice = errorText(r.0); return false }
        Haptics.tap()
        await loadChat(auth: auth)
        return true
    }

    func deleteChat(_ id: Int, auth: AuthManager) async {
        chat.removeAll { $0.id == id }
        _ = await request("/c/messages/\(id)", method: "DELETE", auth: auth)
    }

    func reportChat(_ id: Int, reason: String, auth: AuthManager) async {
        _ = await request("/c/report", method: "POST", body: ChatReportBody(messageId: id, reason: reason), auth: auth)
        notice = "Thanks. We'll review it. Enough reports hide it automatically."
    }

    func blockChat(userId: String, name: String, auth: AuthManager) async {
        chat.removeAll { $0.userId == userId }
        _ = await request("/c/block", method: "POST", body: BlockBody(userId: userId), auth: auth)
        notice = "\(name) is blocked. You won't see their messages."
        chat = []
        await loadChat(auth: auth)
    }

    func unblockEveryone(auth: AuthManager) async {
        _ = await request("/c/blocks", method: "DELETE", auth: auth)
        notice = "Everyone is unblocked."
        chat = []
        await loadChat(auth: auth)
    }

    // MARK: Feed

    func refresh(auth: AuthManager) async {
        isLoading = posts.isEmpty
        defer { isLoading = false }
        var items = [URLQueryItem(name: "sort", value: sortTop ? "top" : "new"),
                     URLQueryItem(name: "channel", value: channel),
                     URLQueryItem(name: "q", value: query)]
        items = items.filter { !($0.value ?? "").isEmpty }
        var comps = URLComponents(); comps.queryItems = items
        let qs = comps.percentEncodedQuery ?? ""
        let sig = "\(sortTop)\(channel)\(query)"
        guard let r = await request("/c/posts?" + qs, auth: auth), r.1 == 200,
              let res = try? JSONDecoder().decode(PostsResponse.self, from: r.0),
              sig == "\(sortTop)\(channel)\(query)" else { return }
        if res.posts != posts { posts = res.posts }
    }

    func openPost(_ id: Int, auth: AuthManager) async {
        guard let r = await request("/c/posts/\(id)", auth: auth) else { return }
        if r.1 == 200, let res = try? JSONDecoder().decode(DetailResponse.self, from: r.0) {
            detail = res.post; comments = res.comments
        } else if r.1 == 404 {
            notice = "That post is gone."
            posts.removeAll { $0.id == id }
        }
    }

    // MARK: Squad

    func syncLock(day: Int, done: Int, total: Int, auth: AuthManager) async {
        myProgress = (day, done, total)
        _ = await request("/c/lock", method: "POST", body: LockBody(date: AppStore.key(for: .now), day: day, done: done, total: total), auth: auth)
        await refreshLocked(auth: auth)
        await refreshGroups(auth: auth)
    }

    func refreshLocked(auth: AuthManager) async {
        guard let r = await request("/c/locked?date=\(AppStore.key(for: .now))", auth: auth), r.1 == 200,
              let res = try? JSONDecoder().decode(LockedResponse.self, from: r.0) else { return }
        if res.members != locked { locked = res.members }
    }

    func refreshGroups(auth: AuthManager) async {
        guard let r = await request("/c/squads?date=\(AppStore.key(for: .now))", auth: auth), r.1 == 200,
              let res = try? JSONDecoder().decode(SquadsResponse.self, from: r.0) else { return }
        if res.groups != groups { groups = res.groups }
    }

    /// Returns the new code, or nil with `notice` set.
    func createGroup(name: String, duo: Bool, auth: AuthManager) async -> String? {
        isSending = true; defer { isSending = false }
        guard let r = await request("/c/squads", method: "POST", body: SquadCreateBody(name: name, kind: duo ? "duo" : "squad"), auth: auth) else {
            notice = "Couldn't reach the server. Try again."; return nil
        }
        guard r.1 == 200, let res = try? JSONDecoder().decode(SquadCodeBody.self, from: r.0) else { notice = errorText(r.0); return nil }
        Haptics.success()
        await refreshGroups(auth: auth)
        return res.code
    }

    func joinGroup(code: String, auth: AuthManager) async -> Bool {
        isSending = true; defer { isSending = false }
        guard let r = await request("/c/squads/join", method: "POST", body: SquadCodeBody(code: code), auth: auth) else {
            notice = "Couldn't reach the server. Try again."; return false
        }
        guard r.1 == 200 else { notice = errorText(r.0); return false }
        Haptics.success()
        await refreshGroups(auth: auth)
        return true
    }

    func leaveGroup(code: String, auth: AuthManager) async {
        groups.removeAll { $0.code == code }
        _ = await request("/c/squads/leave", method: "POST", body: SquadCodeBody(code: code), auth: auth)
        await refreshGroups(auth: auth)
    }

    // MARK: Actions

    func createPost(title: String, body: String, channel: String, imageJPEG: Data?, auth: AuthManager) async -> Bool {
        isSending = true; defer { isSending = false }
        var imageId: String?
        if let imageJPEG {
            guard let r = await request("/c/images", method: "POST", raw: imageJPEG, contentType: "image/jpeg", auth: auth) else {
                notice = "Couldn't upload the photo. Check your connection."; return false
            }
            guard r.1 == 200, let img = try? JSONDecoder().decode(ImageResponse.self, from: r.0) else {
                notice = errorText(r.0); return false
            }
            imageId = img.id
        }
        guard let r = await request("/c/posts", method: "POST", body: PostBody(channel: channel, title: title, body: body, imageId: imageId), auth: auth) else {
            notice = "Couldn't post. Check your connection."; return false
        }
        guard r.1 == 200 else { notice = errorText(r.0); return false }
        Haptics.tap()
        await refresh(auth: auth)
        return true
    }

    func addComment(postId: Int, text: String, parentId: Int?, auth: AuthManager) async -> Bool {
        isSending = true; defer { isSending = false }
        guard let r = await request("/c/comments", method: "POST", body: CommentBody(postId: postId, text: text, parentId: parentId), auth: auth) else {
            notice = "Couldn't send. Check your connection."; return false
        }
        guard r.1 == 200 else { notice = errorText(r.0); return false }
        Haptics.tap()
        await openPost(postId, auth: auth)
        if let i = posts.firstIndex(where: { $0.id == postId }), let d = detail { posts[i] = d }
        return true
    }

    func votePost(_ id: Int, auth: AuthManager) async {
        func flip(_ p: inout CPost) { p.myVote.toggle(); p.score += p.myVote ? 1 : -1 }
        if let i = posts.firstIndex(where: { $0.id == id }) { flip(&posts[i]) }
        if detail?.id == id, var d = detail { flip(&d); detail = d }
        Haptics.select()
        _ = await request("/c/vote", method: "POST", body: VoteBody(kind: "p", id: id), auth: auth)
    }

    func voteComment(_ id: Int, auth: AuthManager) async {
        if let i = comments.firstIndex(where: { $0.id == id }) {
            comments[i].myVote.toggle(); comments[i].score += comments[i].myVote ? 1 : -1
        }
        Haptics.select()
        _ = await request("/c/vote", method: "POST", body: VoteBody(kind: "c", id: id), auth: auth)
    }

    func deletePost(_ id: Int, auth: AuthManager) async {
        posts.removeAll { $0.id == id }
        _ = await request("/c/posts/\(id)", method: "DELETE", auth: auth)
    }

    func deleteComment(_ id: Int, auth: AuthManager) async {
        comments.removeAll { $0.id == id }
        _ = await request("/c/comments/\(id)", method: "DELETE", auth: auth)
    }

    func report(kind: String, id: Int, reason: String, auth: AuthManager) async {
        _ = await request("/c/report-item", method: "POST", body: ReportBody(kind: kind, id: id, reason: reason), auth: auth)
        notice = "Thanks. We'll review it. Enough reports hide it automatically."
    }

    func block(userId: String, name: String, auth: AuthManager) async {
        posts.removeAll { $0.userId == userId }
        comments.removeAll { $0.userId == userId }
        _ = await request("/c/block", method: "POST", body: BlockBody(userId: userId), auth: auth)
        notice = "\(name) is blocked. You won't see their posts."
        await refresh(auth: auth)
    }

    func unblockAll(auth: AuthManager) async {
        _ = await request("/c/blocks", method: "DELETE", auth: auth)
        notice = "Everyone is unblocked."
        await refresh(auth: auth)
    }

    func deleteAccount(auth: AuthManager) async {
        _ = await request("/c/me", method: "DELETE", auth: auth)
        reset()
    }
}

extension UIImage {
    /// Scales down so the longest side is at most `maxSide`, to keep uploads small.
    func resized(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let scale = maxSide / longest
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

/// Anonymous identity for the community: a random id made once on this phone. No account or sign-in.
enum DeviceIdentity {
    static var name = ""
    static var id: String {
        if let v = UserDefaults.standard.string(forKey: "communityDeviceId") { return v }
        let v = (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "").lowercased()
        UserDefaults.standard.set(v, forKey: "communityDeviceId")
        return v
    }
}
