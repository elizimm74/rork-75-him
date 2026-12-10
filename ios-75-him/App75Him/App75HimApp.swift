import SwiftUI

@main
struct App75HimApp: App {
    @State private var store = AppStore()
    @State private var auth = AuthManager()
    @State private var friends = FriendsService()
    @State private var community = CommunityService()
    @State private var foods = FoodStore()

    init() {
        Theme.registerFonts()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(auth)
                .environment(friends)
                .environment(community)
                .environment(foods)
                .preferredColorScheme(.dark)
        }
    }
}
