import SwiftUI
import CoreNFC

struct ReaderView: View {
    @EnvironmentObject var nfcManager: NFCManager

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // 状态卡片
                    statusCard

                    // 扫描按钮
                    scanButtons

                    Divider()

                    // 标签详情
                    if let tagInfo = nfcManager.tagInfo {
                        TagDetailView(tagInfo: tagInfo)
                    }

                    // 日志
                    if !nfcManager.scanLogs.isEmpty {
                        scanLogSection
                    }
                }
                .padding()
            }
            .navigationTitle("NFC 读取")
            .alert("NFC 错误", isPresented: .constant(nfcManager.lastError != nil)) {
                Button("好的") { nfcManager.lastError = nil }
            } message: {
                Text(nfcManager.lastError ?? "未知错误")
            }
        }
    }

    // MARK: - 子视图

    private var statusCard: some View {
        VStack(spacing: 12) {
            Image(systemName: nfcManager.isScanning ? "radio.waves" : "nfc")
                .font(.system(size: 50))
                .foregroundStyle(nfcManager.isScanning ? .blue : .gray)

            Text(nfcManager.isScanning ? "正在扫描..." : "点击下方按钮开始")
                .font(.headline)
                .foregroundStyle(.secondary)

            if !NFCManager.isAvailable {
                Text("⚠️ 当前设备不支持 NFC")
                    .foregroundStyle(.red)
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var scanButtons: some View {
        VStack(spacing: 12) {
            Button {
                nfcManager.startReading()
            } label: {
                HStack {
                    Image(systemName: "nfc")
                    Text("扫描 NDEF 标签")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.blue)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(nfcManager.isScanning)

            Button {
                nfcManager.startReadingAllTags()
            } label: {
                HStack {
                    Image(systemName: "sensor.tag.radiowaves.forward")
                    Text("扫描所有标签类型")
                }
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green)
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .disabled(nfcManager.isScanning)

            if nfcManager.isScanning {
                Button(role: .destructive) {
                    nfcManager.stopSession()
                } label: {
                    HStack {
                        Image(systemName: "stop.fill")
                        Text("停止扫描")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding()
                }
            }
        }
    }

    private var scanLogSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("扫描日志")
                    .font(.headline)
                Spacer()
                Button("清空") {
                    nfcManager.scanLogs.removeAll()
                }
                .font(.caption)
            }

            VStack(alignment: .leading, spacing: 4) {
                ForEach(nfcManager.scanLogs.prefix(10), id: \.self) { log in
                    Text(log)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}

#Preview {
    ReaderView()
        .environmentObject(NFCManager())
}
