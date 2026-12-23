import SwiftUI

/// Where the app starts. It opens one screen: HomeScreen.
@main
struct VinyylApp: App {
    var body: some Scene {
        WindowGroup {
            HomeScreen()
        }
    }
}
