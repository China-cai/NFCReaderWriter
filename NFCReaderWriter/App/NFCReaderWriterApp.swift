import SwiftUI

@main
struct NFCReaderWriterApp: App {
    @StateObject private var nfcManager = NFCManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(nfcManager)
        }
    }
}
