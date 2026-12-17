import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            ReaderView()
                .tabItem {
                    Image(systemName: "radio.waves")
                    Text("读取")
                }

            WriterView()
                .tabItem {
                    Image(systemName: "square.and.pencil")
                    Text("写入")
                }
        }
        .tint(.blue)
    }
}

#Preview {
    ContentView()
        .environmentObject(NFCManager())
}
