# NFCReaderWriter - iOS NFC 读写 App

个人使用的 iPhone NFC 标签读写工具，基于 SwiftUI + CoreNFC。

## 功能

### 📖 读取
- **扫描 NDEF 标签**：标准 NFC 标签读取，解析文本、URL、自定义数据
- **扫描所有标签类型**：识别 ISO 14443 Type A / B、ISO 15693、ISO 7816 等多种标签
- 解析 Text / URI / Custom NDEF 记录
- 显示 UID、原始数据、十六进制查看

### ✏️ 写入
- 向可写 NFC 标签写入文本（支持语言代码）
- 写入 URL / URI（自动压缩前缀如 `https://`）
- 快捷预设：电话、邮件、Wi-Fi、网页

## ⚠️ iOS NFC 限制（必读）

1. **必须真机运行**：iOS 模拟器不支持 NFC，必须在 iPhone 上测试
2. **iPhone 7+**：需要 iPhone 7 或更新机型（iOS 11+）
3. **免费开发者账号可签名**：Apple 免费开发者账号（个人的）即可使用 CoreNFC
4. **不能后台扫描**：App 必须在前台才能扫描
5. **写入需标签支持**：不是所有 NFC 标签都可写（大部分 NTAG213/215/216 支持）

## 目录结构

```
NFCReaderWriter/
├── NFCReaderWriter/
│   ├── App/
│   │   └── NFCReaderWriterApp.swift       # App 入口
│   ├── Views/
│   │   ├── ContentView.swift              # 主界面 (TabView)
│   │   ├── ReaderView.swift               # 读取界面
│   │   ├── WriterView.swift               # 写入界面
│   │   └── TagDetailView.swift            # 标签详情展示
│   ├── Models/
│   │   └── NFCMessage.swift               # 数据模型 + NDEF 编解码
│   ├── Services/
│   │   └── NFCManager.swift               # CoreNFC 封装（核心逻辑）
│   └── Resources/
│       └── Info.plist                     # 权限配置
```

## 如何在 Xcode 中编译运行

### 步骤 1：创建 Xcode 项目

1. 打开 Xcode → File → New → Project...
2. 选择 **iOS → App**
3. 填写：
   - Product Name: `NFCReaderWriter`
   - Interface: **SwiftUI**
   - Language: **Swift**
   - 不选 Core Data / Testing / Storage
4. 选择保存位置 → Create

### 步骤 2：添加 CoreNFC Framework

1. 在 Xcode 左侧点击项目（蓝色图标）→ 选择 Target（不是 Project）
2. 点击 **General** 标签 → 往下找到 **Frameworks, Libraries, and Embedded Content**
3. 点击 **+** 按钮 → 搜索 `CoreNFC` → 添加
4. 嵌入设置为 **Do Not Embed**（系统框架不需要嵌入）

### 步骤 3：替换源文件

删除 Xcode 自动生成的以下文件：
- `ContentView.swift`
- `NFCReaderWriterApp.swift`

然后把本仓库 `NFCReaderWriter/` 目录下的所有 Swift 文件拖入 Xcode 项目中，确保：
- 勾选了你的 Target
- 文件按子目录组织（App / Views / Models / Services / Resources）

### 步骤 4：配置 Info.plist

1. Xcode → 项目 → Target → Info
2. 找到 **Custom iOS Target Properties**
3. 添加以下 key（可以直接右键 Add Row，或者编辑源码）：

| Key | Type | Value |
|-----|------|-------|
| `NFCReaderUsageDescription` | String | `需要使用 NFC 读取和写入 NFC 标签内容。请将 NFC 标签靠近手机背面。` |
| `NFCTagReaderUsageDescription` | String | `需要识别多种类型的 NFC 标签，包括 ISO 14443 Type A/B、ISO 15693、ISO 7816 等。` |
| `UIRequiredDeviceCapabilities` | Array | 添加 item: `nfc` |

**或者**：直接把本项目的 `Resources/Info.plist` 内容复制到你项目的 Info.plist 源文件中。

### 步骤 5：设置签名

1. Xcode → 项目 → Target → Signing & Capabilities
2. 选择你的 Apple ID（免费开发者账号即可）
3. 勾选 **Automatically manage signing**
4. Team 选择你的个人 Team
5. Bundle Identifier 设置为唯一值（如 `com.yourname.nfcreaderwriter`）

### 步骤 6：真机运行

1. 用数据线连接 iPhone 到 Mac
2. iPhone 上：设置 → 通用 → VPN与设备管理 → 信任开发者证书
3. Xcode 顶部选择你的 iPhone 作为运行目标
4. 按 **▶ Run** 按钮（或 Cmd+R）
5. App 会安装到 iPhone 上
6. 打开 App，把 NFC 标签靠近 iPhone 顶部（不是背面！iPhone NFC 在顶部）

> 💡 **NFC 感应位置**：iPhone 的 NFC 天线在顶部刘海/灵动岛区域，标签要贴紧手机顶部边框！

## 没有 Mac 怎么办？

如果你没有 Mac 电脑，以下是可行的替代方案：

### 方案 A：快捷指令（最简单，推荐）
iPhone 自带「快捷指令」App，可以：
- 自动化 → 创建个人自动化 → NFC → 扫描标签 → 添加操作
- 但只能**触发操作**，不能**读写原始 NDEF 数据**

### 方案 B：云编译服务
- **MacinCloud**（https://www.macincloud.com）：$1/小时起的远程 Mac
- **Codemagic**（https://codemagic.io）：Flutter/React Native 云构建

### 方案 C：找朋友帮忙
让有 Mac + Xcode 的朋友用 TestFlight 把 App 发给你。

### 方案 D：付费 App
App Store 有现成的 NFC 读写 App：
- **NFC Tools**（免费 + 付费版）
- **Decode NFC**（免费）
- **Smart NFC**

## 技术说明

### NDEF 消息结构
```
NDEF Message
  └── NDEF Record(s)
        ├── typeNameFormat (3 bit)
        ├── typeLength
        ├── payloadLength
        ├── idLength (可选)
        ├── type
        ├── id (可选)
        └── payload
```

### 常见标签类型
| 标签 | NDEF 支持 | 可写 | 容量 |
|------|-----------|------|------|
| NTAG210 | ✅ | ❌ | 48 字节 |
| NTAG213 | ✅ | ✅ | 144 字节 |
| NTAG215 | ✅ | ✅ | 504 字节 |
| NTAG216 | ✅ | ✅ | 888 字节 |
| MIFARE Classic | ❌* | ✅ | — |
| ISO 15693 (ICODE) | ✅ | ✅ | — |

*MIFARE Classic 在 iOS 上不支持 NDEF 直接读写（Android 可以）

## 许可证

MIT License - 个人使用随意，商用请联系
