import Foundation
import CoreNFC
import Combine
import os.log

/// NFC 操作管理器 - 负责所有 NFC 读写核心逻辑
/// 使用 @MainActor 保证所有 UI 相关回调在主线程
@MainActor
class NFCManager: NSObject, ObservableObject {

    // MARK: - 发布属性（供 SwiftUI 绑定）

    @Published var isScanning: Bool = false
    @Published var isWriting: Bool = false
    @Published var lastError: String?
    @Published var tagInfo: NFCTagInfo?
    @Published var scanLogs: [String] = []

    /// 支持的标签类型掩码
    /// 包含：ISO 14443 Type A、Type B、ISO 15693、ISO 7816、NFC-F(JIS X 6319-4)、ISO 18092(Felic)
    private let supportedPollingOptions: NFCTagReaderSession.PollingOption = [
        .iso14443A,
        .iso14443B,
        .iso15693,
        .iso7816,
        .iso18092F
    ]

    // MARK: - 会话

    private var ndefSession: NFCNDEFReaderSession?
    private var tagSession: NFCTagReaderSession?

    // 用于写入的标签连接
    private var connectedTag: NFCNDEFTag?

    // MARK: - 日志

    private func log(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        scanLogs.insert("[\(timestamp)] \(message)", at: 0)
        if scanLogs.count > 50 { scanLogs.removeLast() }
    }

    // MARK: - 可用性检查

    /// 检查设备是否支持 NFC
    static var isAvailable: Bool {
        return NFCNDEFReaderSession.readingAvailable
    }

    // MARK: - 读取 NDEF 标签

    /// 开始扫描读取 NDEF 标签
    func startReading() {
        guard Self.isAvailable else {
            lastError = "当前设备不支持 NFC"
            log("❌ 设备不支持 NFC")
            return
        }

        // 先关闭已有会话
        stopSession()

        isScanning = true
        lastError = nil
        tagInfo = nil
        log("🔍 开始扫描 NDEF 标签...")

        // 创建 NDEF 读取会话
        ndefSession = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        ndefSession?.alertMessage = "请将 NFC 标签靠近手机背面"
        ndefSession?.begin()
    }

    // MARK: - 读取多种类型标签（使用 NFCTagReaderSession）

    /// 开始扫描，识别所有类型的 NFC 标签
    func startReadingAllTags() {
        guard Self.isAvailable else {
            lastError = "当前设备不支持 NFC"
            log("❌ 设备不支持 NFC")
            return
        }

        stopSession()

        isScanning = true
        lastError = nil
        tagInfo = nil
        log("🔍 开始扫描所有类型标签...")

        // 使用 NFCTagReaderSession 支持更多标签类型
        tagSession = NFCTagReaderSession(pollingOption: supportedPollingOptions, delegate: self, queue: nil)
        tagSession?.alertMessage = "请将 NFC 标签靠近手机背面"
        tagSession?.begin()
    }

    // MARK: - 写入 NDEF

    /// 向标签写入数据
    func startWriting(_ data: NFCWriteData) {
        guard Self.isAvailable else {
            lastError = "当前设备不支持 NFC"
            log("❌ 设备不支持 NFC")
            return
        }

        stopSession()

        isWriting = true
        lastError = nil
        connectedTag = nil
        log("📝 请将可写 NFC 标签靠近手机进行写入...")

        ndefSession = NFCNDEFReaderSession(delegate: self, queue: nil, invalidateAfterFirstRead: false)
        ndefSession?.alertMessage = "请将可写 NFC 标签靠近手机"
        ndefSession?.begin()

        // 保存待写入数据，在连接到标签后实际写入
        pendingWriteData = data
    }

    private var pendingWriteData: NFCWriteData?

    // MARK: - 停止

    func stopSession() {
        ndefSession?.invalidate()
        ndefSession = nil
        tagSession?.invalidate()
        tagSession = nil
        connectedTag = nil
        isScanning = false
        isWriting = false
    }

    deinit {
        stopSession()
    }
}

// MARK: - NFCNDEFReaderSessionDelegate（NDEF 读写）

extension NFCManager: NFCNDEFReaderSessionDelegate {

    nonisolated func readerSessionDidBecomeActive(_ session: NFCNDEFReaderSession) {
        Task { @MainActor in
            log("📡 会话已激活")
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didFailWithError error: Error) {
        Task { @MainActor in
            let nsError = error as NSError
            // 2001 是用户取消，不算错误
            if nsError.domain == NFCErrorDomain && nsError.code == 2001 {
                log("ℹ️ 用户取消了操作")
            } else {
                lastError = error.localizedDescription
                log("❌ 会话错误: \(error.localizedDescription)")
            }
            isScanning = false
            isWriting = false
            connectedTag = nil
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        Task { @MainActor in
            let nsError = error as NSError
            if nsError.domain == NFCErrorDomain && nsError.code == 2001 {
                // 正常取消
            } else {
                lastError = error.localizedDescription
                log("❌ 会话终止: \(error.localizedDescription)")
            }
            isScanning = false
            isWriting = false
            connectedTag = nil
        }
    }

    nonisolated func readerSession(_ session: NFCNDEFReaderSession, detect tags: [NFCNDEFTag]) {
        Task { @MainActor in
            guard let tag = tags.first else { return }

            // 如果是写入模式
            if isWriting {
                log("📡 检测到标签，正在连接...")
                self.connectedTag = tag
                session.connect(to: tag) { [weak self] error in
                    Task { @MainActor in
                        if let error = error {
                            self?.log("❌ 连接失败: \(error.localizedDescription)")
                            self?.lastError = error.localizedDescription
                            return
                        }
                        self?.performWrite(session: session, tag: tag)
                    }
                }
            } else {
                // 读取模式
                log("📡 检测到 NDEF 标签，正在读取...")
                session.connect(to: tag) { [weak self] error in
                    Task { @MainActor in
                        if let error = error {
                            self?.log("❌ 连接失败: \(error.localizedDescription)")
                            self?.lastError = error.localizedDescription
                            return
                        }
                        self?.performRead(session: session, tag: tag)
                    }
                }
            }
        }
    }

    private func performRead(session: NFCNDEFReaderSession, tag: NFCNDEFTag) {
        tag.queryNDEFStatus { [weak self] status, capacity, error in
            Task { @MainActor in
                guard let self = self else { return }

                if let error = error {
                    self.log("❌ 查询状态失败: \(error.localizedDescription)")
                    self.lastError = error.localizedDescription
                    return
                }

                let isWritable = (status == .readWrite)
                self.log("📋 标签容量: \(capacity) 字节 | 可写: \(isWritable ? "是" : "否")")

                // 读取 NDEF 消息
                tag.readNDEF { [weak self] message, error in
                    Task { @MainActor in
                        guard let self = self else { return }

                        if let error = error {
                            if let nsError = error as NSError, nsError.code == 401 {
                                self.log("📭 标签为空，无 NDEF 数据")
                                self.tagInfo = NFCTagInfo(
                                    tagType: "NDEF 标签（空）",
                                    identifier: nil,
                                    records: [],
                                    isWritable: isWritable,
                                    message: nil
                                )
                            } else {
                                self.log("❌ 读取消息失败: \(error.localizedDescription)")
                                self.lastError = error.localizedDescription
                            }
                            session.alertMessage = self.lastError ?? "读取失败"
                            session.invalidate()
                            return
                        }

                        if let message = message {
                            let records = message.records.map { record in
                                NFCTagRecord(
                                    typeNameFormat: record.typeNameFormat,
                                    type: record.type,
                                    identifier: record.identifier,
                                    payload: record.payload
                                )
                            }
                            self.tagInfo = NFCTagInfo(
                                tagType: "NDEF 标签",
                                identifier: nil,
                                records: records,
                                isWritable: isWritable,
                                message: message
                            )
                            self.log("✅ 成功读取 \(records.count) 条记录")
                            session.alertMessage = "读取成功！"
                        }
                        session.invalidate()
                        self.isScanning = false
                    }
                }
            }
        }
    }

    private func performWrite(session: NFCNDEFReaderSession, tag: NFCNDEFTag) {
        tag.queryNDEFStatus { [weak self] status, capacity, error in
            Task { @MainActor in
                guard let self = self else { return }

                if let error = error {
                    self.log("❌ 查询状态失败: \(error.localizedDescription)")
                    self.lastError = error.localizedDescription
                    session.invalidate()
                    return
                }

                guard status == .readWrite else {
                    self.log("❌ 标签不可写（状态: \(status.rawValue)）")
                    self.lastError = "此 NFC 标签不可写入"
                    session.alertMessage = self.lastError!
                    session.invalidate()
                    self.isWriting = false
                    return
                }

                guard let writeData = self.pendingWriteData else {
                    self.log("❌ 无待写入数据")
                    self.lastError = "内部错误：没有待写入数据"
                    session.invalidate()
                    self.isWriting = false
                    return
                }

                let message = writeData.toNFCMessage()

                // 先清空旧内容再写入新内容
                tag.writeNDEF(message) { [weak self] error in
                    Task { @MainActor in
                        guard let self = self else { return }

                        if let error = error {
                            self.log("❌ 写入失败: \(error.localizedDescription)")
                            self.lastError = error.localizedDescription
                            session.alertMessage = "写入失败：\(error.localizedDescription)"
                        } else {
                            self.log("✅ 写入成功！")
                            session.alertMessage = "写入成功！请远离标签"
                        }
                        session.invalidate()
                        self.isWriting = false
                        self.pendingWriteData = nil
                    }
                }
            }
        }
    }
}

// MARK: - NFCTagReaderSessionDelegate（多类型标签识别）

extension NFCManager: NFCTagReaderSessionDelegate {

    nonisolated func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {
        Task { @MainActor in
            log("📡 多类型标签会话已激活")
        }
    }

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didFailWithError error: Error) {
        Task { @MainActor in
            let nsError = error as NSError
            if nsError.domain == NFCErrorDomain && nsError.code == 2001 {
                log("ℹ️ 用户取消")
            } else {
                lastError = error.localizedDescription
                log("❌ 会话错误: \(error.localizedDescription)")
            }
            isScanning = false
        }
    }

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        Task { @MainActor in
            let nsError = error as NSError
            if nsError.domain == NFCErrorDomain && nsError.code != 2001 {
                lastError = error.localizedDescription
                log("❌ 会话终止: \(error.localizedDescription)")
            }
            isScanning = false
        }
    }

    nonisolated func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        Task { @MainActor in
            guard let tag = tags.first else { return }

            // 识别标签类型
            let typeName = describeTagType(tag)
            log("📡 检测到标签类型: \(typeName)")

            // 保存基础信息
            self.tagInfo = NFCTagInfo(
                tagType: typeName,
                identifier: nil,
                records: [],
                isWritable: false,
                message: nil
            )

            session.connect(to: tag) { [weak self] error in
                Task { @MainActor in
                    guard let self = self else { return }

                    if let error = error {
                        self.log("❌ 连接标签失败: \(error.localizedDescription)")
                        self.lastError = error.localizedDescription
                        session.invalidate()
                        return
                    }

                    // 根据标签类型尝试读取 NDEF 数据
                    self.readMultiTypeTag(tag: tag, session: session)
                }
            }
        }
    }

    /// 描述标签类型
    private func describeTagType(_ tag: NFCTag) -> String {
        switch tag {
        case let .iso14443A(typeA):
            return "ISO 14443 Type A (UID: \(typeA.identifierHex))"
        case let .iso14443B(typeB):
            return "ISO 14443 Type B (UID: \(typeB.identifierHex))"
        case let .iso15693(tag15693):
            return "ISO 15693 (UID: \(tag15693.identifierHex))"
        case let .iso7816(tag7816):
            return "ISO 7816 / FeliCa (ID: \(tag7816.identifierHex))"
        case let .iso18092(tag18092):
            return "ISO 18092 / NFCIP-1 (ID: \(tag18092.identifierHex))"
        @unknown default:
            return "未知类型"
        }
    }

    /// 读取多类型标签
    private func readMultiTypeTag(tag: NFCTag, session: NFCTagReaderSession) {
        // 如果标签支持 NDEF（CommonMode V），可以用 NFCDualInterfaceMode 协议
        if case let .iso14443A(typeA) = tag, let ndefTag = try? typeA.asNFCNDEFTag() {
            log("📖 Type A 标签支持 NDEF，尝试读取...")
            readNDEFFromMultiType(ndefTag: ndefTag, session: session, baseType: self.tagInfo?.tagType ?? "")
            return
        }

        // 其他类型可能也支持 NDEF
        if case let .iso14443B(typeB) = tag, let ndefTag = try? typeB.asNFCNDEFTag() {
            log("📖 Type B 标签支持 NDEF，尝试读取...")
            readNDEFFromMultiType(ndefTag: ndefTag, session: session, baseType: self.tagInfo?.tagType ?? "")
            return
        }

        if case let .iso15693(tag15693) = tag, let ndefTag = try? tag15693.asNFCNDEFTag() {
            log("📖 ISO 15693 标签支持 NDEF，尝试读取...")
            readNDEFFromMultiType(ndefTag: ndefTag, session: session, baseType: self.tagInfo?.tagType ?? "")
            return
        }

        // 没有 NDEF 支持，只能返回基础标签信息
        log("ℹ️ 此标签不支持直接 NDEF 读取，已记录类型信息")
        self.tagInfo = NFCTagInfo(
            tagType: self.tagInfo?.tagType ?? "未知",
            identifier: tag.identifier,
            records: [],
            isWritable: false,
            message: nil
        )
        session.alertMessage = "检测到标签类型: \(self.tagInfo?.tagType ?? "未知")"
        session.invalidate()
        self.isScanning = false
    }

    private func readNDEFFromMultiType(ndefTag: NFCNDEFTag, session: NFCTagReaderSession, baseType: String) {
        ndefTag.queryNDEFStatus { [weak self] status, capacity, error in
            Task { @MainActor in
                guard let self = self else { return }

                if let error = error {
                    self.log("❌ 查询 NDEF 状态失败: \(error.localizedDescription)")
                    self.lastError = error.localizedDescription
                    session.invalidate()
                    self.isScanning = false
                    return
                }

                let isWritable = (status == .readWrite)
                self.log("📋 容量: \(capacity) 字节 | 可写: \(isWritable ? "是" : "否")")

                ndefTag.readNDEF { [weak self] message, error in
                    Task { @MainActor in
                        guard let self = self else { return }

                        if let message = message {
                            let records = message.records.map { record in
                                NFCTagRecord(
                                    typeNameFormat: record.typeNameFormat,
                                    type: record.type,
                                    identifier: record.identifier,
                                    payload: record.payload
                                )
                            }
                            self.tagInfo = NFCTagInfo(
                                tagType: baseType,
                                identifier: ndefTag.identifier,
                                records: records,
                                isWritable: isWritable,
                                message: message
                            )
                            self.log("✅ 成功读取 \(records.count) 条 NDEF 记录")
                            session.alertMessage = "读取成功！"
                        } else if let error = error {
                            self.log("ℹ️ 标签无 NDEF 数据: \(error.localizedDescription)")
                            self.tagInfo = NFCTagInfo(
                                tagType: baseType + "（无 NDEF）",
                                identifier: ndefTag.identifier,
                                records: [],
                                isWritable: isWritable,
                                message: nil
                            )
                        }
                        session.invalidate()
                        self.isScanning = false
                    }
                }
            }
        }
    }
}

// MARK: - NFCTag 的 identifier hex 辅助

private extension NFCTag {
    var identifierHex: String {
        return identifier.map { String(format: "%02X", $0) }.joined(separator: "")
    }
}
