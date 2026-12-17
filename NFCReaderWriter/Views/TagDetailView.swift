import SwiftUI

struct TagDetailView: View {
    let tagInfo: NFCTagInfo

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // 标题
            HStack {
                Image(systemName: "tag.fill")
                    .foregroundStyle(.blue)
                Text("标签详情")
                    .font(.headline)
                Spacer()
                if tagInfo.isWritable {
                    Label("可写", systemImage: "pencil.circle")
                        .font(.caption)
                        .foregroundStyle(.green)
                } else {
                    Label("只读", systemImage: "lock")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }

            // 基本信息
            VStack(alignment: .leading, spacing: 8) {
                InfoRow(label: "标签类型", value: tagInfo.tagType)
                if tagInfo.identifier != nil {
                    InfoRow(label: "UID", value: tagInfo.identifierHex)
                }
                InfoRow(label: "记录数", value: "\(tagInfo.recordsCount)")
            }
            .padding()
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            // 记录列表
            if !tagInfo.records.isEmpty {
                Text("NDEF 记录")
                    .font(.subheadline.weight(.semibold))

                ForEach(tagInfo.records) { record in
                    recordCard(record)
                }
            } else {
                HStack {
                    Image(systemName: "info.circle")
                    Text("此标签没有可读的 NDEF 记录")
                    Spacer()
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding()
                .background(Color(.systemGray6))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    // MARK: - 组件

    private func InfoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(.footnote, design: .monospaced))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }

    private func recordCard(_ record: NFCTagRecord) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(record.typeNameFormatDescription, systemImage: "doc.text")
                    .font(.caption)
                    .foregroundStyle(.blue)
                Spacer()
                Text(record.payloadHex.prefix(16) + "...")
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
            }

            if let stringValue = record.payloadString {
                Text(stringValue)
                    .font(.body)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // 展开显示更多
            DisclosureGroup("原始数据 (\(record.payload.count) 字节)") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("类型:")
                            .foregroundStyle(.secondary)
                        Text(record.type.map { String(format: "%02X", $0) }.joined())
                            .monospaced()
                    }
                    HStack {
                        Text("ID:")
                            .foregroundStyle(.secondary)
                        Text(record.identifier.map { String(format: "%02X", $0) }.joined())
                            .monospaced()
                    }
                    Divider()
                    Text(record.payloadHex)
                        .monospaced()
                        .font(.footnote)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    TagDetailView(tagInfo: NFCTagInfo(
        tagType: "NDEF 标签",
        identifier: Data([0x04, 0x12, 0x34, 0x56, 0x78, 0x90, 0xAB]),
        records: [
            NFCTagRecord(
                typeNameFormat: .nfcWellKnown,
                type: Data([0x54]),
                identifier: Data(),
                payload: Data([0x02, 0x65, 0x6E, 0x48, 0x65, 0x6C, 0x6C, 0x6F])
            )
        ],
        isWritable: true,
        message: nil
    ))
}
