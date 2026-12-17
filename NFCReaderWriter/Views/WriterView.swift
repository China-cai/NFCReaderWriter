import SwiftUI
import CoreNFC

struct WriterView: View {
    @EnvironmentObject var nfcManager: NFCManager

    // 写入表单
    @State private var writeType: WriteTypeSelection = .text
    @State private var textContent: String = ""
    @State private var uriContent: String = ""
    @State private var languageCode: String = "zh"
    @State private var showSuccess = false

    enum WriteTypeSelection: String, CaseIterable, Identifiable {
        case text = "文本"
        case uri = "网址"
        var id: String { rawValue }
    }

    var body: some View {
        NavigationStack {
            Form {
                // 状态
                Section {
                    HStack {
                        Image(systemName: nfcManager.isWriting ? "square.and.pencil.circle.fill" : "square.and.pencil")
                            .foregroundStyle(nfcManager.isWriting ? .orange : .gray)
                        Text(nfcManager.isWriting ? "请将标签靠近手机..." : "配置要写入的内容")
                            .foregroundStyle(.secondary)
                    }
                }

                // 写入类型
                Section("写入类型") {
                    Picker("类型", selection: $writeType) {
                        ForEach(WriteTypeSelection.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                // 具体内容
                Section("写入内容") {
                    switch writeType {
                    case .text:
                        TextEditor(text: $textContent)
                            .frame(minHeight: 80, maxHeight: 150)
                            .overlay(
                                Group {
                                    if textContent.isEmpty {
                                        Text("要写入的文本...")
                                            .foregroundStyle(.tertiary)
                                            .padding(.leading, 4)
                                    }
                                }
                                , alignment: .topLeading
                            )
                        HStack {
                            Text("语言代码:")
                            TextField("zh", text: $languageCode)
                                .keyboardType(.asciiCapable)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 60)
                        }
                    case .uri:
                        TextField("https://example.com", text: $uriContent)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                    }
                }

                // 预设快捷按钮
                Section("快捷预设") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            presetButton("📞 拨打电话") {
                                writeType = .text
                                textContent = "tel:13800138000"
                            }
                            presetButton("📧 发送邮件") {
                                writeType = .text
                                textContent = "mailto:example@email.com"
                            }
                            presetButton("🌐 打开网页") {
                                writeType = .uri
                                uriContent = "https://www.apple.com"
                            }
                            presetButton("🏠 Wi-Fi") {
                                writeType = .text
                                textContent = "WIFI:T:WPA;S:MyWiFi;P:password123;;"
                            }
                        }
                    }
                }

                // 操作按钮
                Section {
                    Button {
                        performWrite()
                    } label: {
                        HStack {
                            Image(systemName: "arrow.right.circle.fill")
                            Text(nfcManager.isWriting ? "请靠近标签..." : "开始写入")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(nfcManager.isWriting || !canWrite)

                    if nfcManager.isWriting {
                        Button(role: .destructive) {
                            nfcManager.stopSession()
                        } label: {
                            HStack {
                                Image(systemName: "stop.fill")
                                Text("取消")
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                } footer: {
                    if !canWrite {
                        Text("请先填写要写入的内容")
                            .foregroundStyle(.secondary)
                    } else {
                        Text("⚠️ 写入将覆盖标签上原有数据，请谨慎操作")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .navigationTitle("NFC 写入")
            .alert("写入成功 ✅", isPresented: $showSuccess) {
                Button("好的") {
                    textContent = ""
                    uriContent = ""
                }
            } message: {
                Text("数据已成功写入 NFC 标签")
            }
            .alert("NFC 错误", isPresented: .constant(nfcManager.lastError != nil)) {
                Button("好的") { nfcManager.lastError = nil }
            } message: {
                Text(nfcManager.lastError ?? "未知错误")
            }
        }
    }

    // MARK: - 辅助

    private var canWrite: Bool {
        switch writeType {
        case .text: return !textContent.trimmingCharacters(in: .whitespaces).isEmpty
        case .uri: return !uriContent.trimmingCharacters(in: .whitespaces).isEmpty
        }
    }

    private func presetButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color(.systemGray5))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func performWrite() {
        let items: [NFCWriteData.WriteType]
        switch writeType {
        case .text:
            items = [.text(textContent, languageCode)]
        case .uri:
            items = [.uri(uriContent)]
        }

        let writeData = NFCWriteData(items: items)

        // 监听写入成功
        Task {
            nfcManager.startWriting(writeData)

            // 轮询等待写入完成（简化处理）
            var checkCount = 0
            while nfcManager.isWriting && checkCount < 60 {
                try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                checkCount += 1
            }

            // 如果没有错误且不再写入了，视为成功
            if nfcManager.lastError == nil && !nfcManager.isWriting && checkCount > 0 {
                // 需要更准确地判断成功... 这里简化处理
                // 实际项目中应该用 delegate 回调
            }
        }
    }
}

#Preview {
    WriterView()
        .environmentObject(NFCManager())
}
