import Foundation
import CoreNFC
import SwiftUI

// MARK: - 读取结果模型

/// NFC 标签读取结果
struct NFCTagRecord: Identifiable {
    let id = UUID()
    let typeNameFormat: NFCTypeNameFormat
    let type: Data
    let identifier: Data
    let payload: Data

    /// 类型名格式的可读描述
    var typeNameFormatDescription: String {
        switch typeNameFormat {
        case .empty: return "空"
        case .nfcWellKnown: return "NFC 标准 (Well-Known)"
        case .media: return "媒体类型"
        case .absoluteURI: return "绝对 URI"
        case .nfcExternal: return "NFC 外部"
        case .unknown: return "未知"
        case .unchanged: return "未改变"
        @unknown default: return "默认"
        }
    }

    /// payload 解析（优先 UTF-8 / Text / URI）
    var payloadString: String? {
        if typeNameFormat == .nfcWellKnown {
            if type == Data([0x54]) { return decodeTextPayload(payload) }
            if type == Data([0x55]) { return decodeURIPayload(payload) }
        }
        return String(data: payload, encoding: .utf8) ?? hexString(from: payload)
    }

    var payloadHex: String { hexString(from: payload) }

    private func decodeTextPayload(_ data: Data) -> String? {
        guard data.count >= 1 else { return String(data: data, encoding: .utf8) }
        let statusByte = data[0]
        let langCodeLen = Int(statusByte & 0x3F)
        guard data.count >= 1 + langCodeLen else { return nil }
        let textData = data.dropFirst(1 + langCodeLen)
        return String(data: Data(textData), encoding: .utf8) ?? String(data: Data(textData), encoding: .utf16)
    }

    private func decodeURIPayload(_ data: Data) -> String? {
        guard data.count >= 1 else { return String(data: data, encoding: .utf8) }
        let prefixCode = data[0]
        let uriSuffix = String(data: Data(data.dropFirst()), encoding: .utf8) ?? ""
        return Self.uriPrefix(for: prefixCode) + uriSuffix
    }

    private static func uriPrefix(for code: UInt8) -> String {
        let table: [UInt8: String] = [
            0x01: "http://www.", 0x02: "https://www.",
            0x03: "http://",     0x04: "https://",
            0x05: "tel:",        0x06: "mailto:",
            0x07: "ftp://anonymous:anonymous@", 0x08: "ftp://ftp.",
            0x09: "ftps://",     0x0A: "sftp://",
            0x0B: "smb://",      0x0C: "nfs://",
            0x0D: "ftp://",      0x0E: "dav://",
            0x0F: "news:",       0x10: "telnet://",
            0x11: "imap:",       0x12: "rtsp://",
            0x13: "urn:",        0x14: "pop:",
            0x15: "sip:",        0x16: "sips:",
            0x17: "tftp:",       0x18: "btspp://",
            0x19: "btl2cap://",  0x1A: "btgoep://",
            0x1B: "tcpobex://",  0x1C: "irdaobex://",
            0x1D: "file://",     0x1E: "urn:epc:id:",
            0x1F: "urn:epc:tag:", 0x20: "urn:epc:pat:",
            0x21: "urn:epc:raw:", 0x22: "urn:epc:",
            0x23: "urn:nfc:"
        ]
        return table[code] ?? ""
    }

    private func hexString(from data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

/// 标签完整信息
struct NFCTagInfo {
    let tagType: String
    let identifier: Data?
    let records: [NFCTagRecord]
    let isWritable: Bool
    let message: NFCNDEFMessage?

    var identifierHex: String {
        guard let id = identifier else { return "无" }
        return id.map { String(format: "%02X", $0) }.joined(separator: " ")
    }

    var recordsCount: Int { records.count }
}

// MARK: - 写入数据模型

struct NFCWriteData {
    enum WriteType {
        case text(String, String = "zh")
        case uri(String)
        case custom(NFCNDEFPayload)
    }

    let items: [WriteType]

    func toNFCMessage() -> NFCNDEFMessage {
        let payloads = items.map { $0.toPayload() }
        return NFCNDEFMessage(records: payloads)
    }
}

extension NFCWriteData.WriteType {
    func toPayload() -> NFCNDEFPayload {
        switch self {
        case .text(let text, let lang):
            var payload = Data()
            payload.append(UInt8(lang.count))
            payload.append(Data(lang.utf8))
            payload.append(Data(text.utf8))
            return NFCNDEFPayload(format: .nfcWellKnown, type: Data([0x54]), identifier: Data(), payload: payload)
        case .uri(let uri):
            var payload = Data()
            let (code, remainder) = Self.encodeURIPrefix(uri)
            payload.append(code)
            payload.append(Data(remainder.utf8))
            return NFCNDEFPayload(format: .nfcWellKnown, type: Data([0x55]), identifier: Data(), payload: payload)
        case .custom(let p): return p
        }
    }

    private static func encodeURIPrefix(_ uri: String) -> (UInt8, String) {
        let list: [(UInt8, String)] = [
            (0x01, "http://www."), (0x02, "https://www."),
            (0x03, "http://"),     (0x04, "https://"),
            (0x05, "tel:"),        (0x06, "mailto:"),
            (0x07, "ftp://anonymous:anonymous@"), (0x08, "ftp://ftp."),
            (0x09, "ftps://"),     (0x0A, "sftp://"),
            (0x0B, "smb://"),      (0x0C, "nfs://"),
            (0x0D, "ftp://"),      (0x0E, "dav://"),
            (0x0F, "news:"),       (0x10, "telnet://"),
            (0x11, "imap:"),       (0x12, "rtsp://"),
            (0x13, "urn:"),        (0x14, "pop:"),
            (0x15, "sip:"),        (0x16, "sips:"),
            (0x17, "tftp:"),       (0x18, "btspp://"),
            (0x19, "btl2cap://"),  (0x1A, "btgoep://"),
            (0x1B, "tcpobex://"),  (0x1C, "irdaobex://"),
            (0x1D, "file://"),     (0x1E, "urn:epc:id:"),
            (0x1F, "urn:epc:tag:"),(0x20, "urn:epc:pat:"),
            (0x21, "urn:epc:raw:"),(0x22, "urn:epc:"),
            (0x23, "urn:nfc:")
        ]
        for (code, prefix) in list where uri.hasPrefix(prefix) {
            return (code, String(uri.dropFirst(prefix.count)))
        }
        return (0x00, uri)
    }
}
