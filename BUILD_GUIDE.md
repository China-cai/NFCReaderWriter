# 🔧 从零到 IPA：Windows 用户的 iOS 构建完整指南

> 没有 Mac？没关系！用 **GitHub Actions 的 macOS 免费云端构建**，15 分钟搞定。

---

## 📋 目录

1. [你需要准备什么](#1-你需要准备什么)
2. [第一步：在 GitHub 创建仓库](#2-第一步在-github-创建仓库)
3. [第二步：配置签名（二选一）](#3-第二步配置签名二选一)
4. [第三步：推送代码触发构建](#4-第三步推送代码触发构建)
5. [第四步：下载 IPA 装到手机](#5-第四步下载-ipa-装到手机)
6. [常见问题](#6-常见问题)

---

## 1. 你需要准备什么

| 物品 | 说明 | 费用 |
|------|------|------|
| ✅ GitHub 账号 | https://github.com | **免费** |
| ✅ Apple ID | 你的个人 Apple 账号（开启免费开发者） | **免费** |
| ✅ iPhone | iPhone 7+，iOS 11+ | 你已有的 |
| ✅ USB 数据线 | 连接 iPhone 到电脑 | 你已有的 |

> 💡 **Apple 免费开发者账号**：Apple ID 默认就是免费开发者，不需要交钱。免费账号的 IPA 签名有效期 **7 天**，到期后用同样流程重新构建安装即可。

---

## 2. 第一步：在 GitHub 创建仓库

```bash
# 在项目根目录执行（Windows PowerShell）
cd C:\Users\Wt\Documents\Trae-CN\temp_20261217_02\NFCReaderWriter

git init
git add .
git commit -m "feat: init NFC reader/writer app"

# 在 GitHub 网页上创建一个空仓库（例如 nfc-reader），然后：
git remote add origin https://github.com/你的用户名/nfc-reader.git
git branch -M main
git push -u origin main
```

推送后，等待 GitHub Actions 自动触发——**但会先失败，因为还没配签名证书**。继续往下。

---

## 3. 第二步：配置签名（二选一）

### 方案 A：App Store Connect API Key（⭐ 推荐）

**最简单、最稳**，免费账号也能用，GitHub Actions 全自动更新 provisioning profile。

#### 3A-1. 创建 App Store Connect API Key

1. 打开 https://appstoreconnect.apple.com
2. 登录你的 Apple ID
3. 点击右下角 **[用户和访问] (Users and Access)**
4. 进入 **集成 (Integrations)** → **App Store Connect API**
5. 点击 **团队密钥 (Team Keys)** 旁边的 **+**
6. Key Access: 选择 **App Manager** 或 **Admin**
7. 下载生成的 `.p8` 文件（**这个文件只显示一次，记得保存！**）
8. 记下这三个信息：
   - **Key ID**（文件上方显示）
   - **Issuer ID**（页面顶部显示）
   - **Team ID**（在"用户和访问" → "团队"里能看到）

#### 3A-2. 配置 GitHub Secrets

在 GitHub 仓库 → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**，逐个添加：

| Secret Name | 值 |
|-------------|-----|
| `APPLE_API_KEY` | 刚才下载的 `.p8` 文件**全部内容**（用记事本打开，复制粘贴全部） |
| `APPLE_API_KEY_ID` | Key ID（10 位字母数字） |
| `APPLE_API_ISSUER_ID` | Issuer ID（UUID 格式） |
| `DEVELOPMENT_TEAM` | Team ID（10 位字母数字） |

---

### 方案 B：手动 p12 证书 + Provisioning Profile

如果 API Key 创建失败，用这个传统方案（稍麻烦）。

#### 3B-1. 在 iPhone 上免费签名（本地方法）

最简单的方式：**Xcodegen 让 GitHub Actions 自动用免费开发者账号构建**。

其实有个更简单的套路——直接让 Actions 用你 App Store Connect 的 API Key，就像方案 A 那样。**建议尽量用方案 A**。

如果一定要用 p12：
1. 在 App Store Connect 创建 Development Certificate 和 Provisioning Profile
2. 从 Mac 导出 p12（需要一台 Mac 或虚拟机）
3. 把 p12 转成 base64：
   ```bash
   # 在任何能运行 openssl 的环境
   base64 -i certificate.p12 | pbcopy
   ```
4. 在 GitHub Secrets 添加：
   - `P12_BASE64`：上面复制的内容
   - `P12_PASSWORD`：导出 p12 时设的密码
   - `PROV_BASE64`：mobileprovision 文件的 base64

---

## 4. 第三步：推送代码触发构建

配置好 Secrets 后，随便做一个小改动推送（或者手动触发）：

```bash
# 手动触发（在 Actions 页面）
# GitHub 仓库 → Actions → Build iOS IPA → Run workflow
```

**构建过程**（约 5-10 分钟）：
1. GitHub 启动 macOS Sonoma 服务器
2. 安装 Xcode 15、XcodeGen、Fastlane
3. 用 project.yml 生成 .xcodeproj
4. 用你的 API Key 自动签名 + 创建 provisioning profile
5. Archive → Export IPA
6. 上传到 **Artifacts**

---

## 5. 第四步：下载 IPA 装到手机

### 5-1. 下载 IPA

1. 打开 GitHub 仓库 → **Actions** 标签
2. 点进去刚才成功的 workflow run
3. 滚到最下面的 **Artifacts**
4. 下载 `NFCReaderWriter-IPA.zip`

### 5-2. 侧载到 iPhone

**方式 A：AltStore（免费，7 天重签）**
1. 电脑下载 [AltStore](https://altstore.io)（需要 .NET Framework 4.7.2）
2. 连接 iPhone，在 iTunes 里勾选"信任此电脑"
3. AltStore 里 Sign in with Apple ID
4. Sideload .ipa 即可

**方式 B：直接在 iPhone 上打开**
1. 把 ipa 放到 iCloud Drive 或发到自己邮件
2. 用 Safari 下载到"文件" App
3. 用某些开发者工具安装

**方式 C：TestFlight（推荐长期用）**
- 如果以后有钱交 $99/年的开发者费，可以把 App 上传到 TestFlight，任何 iPhone 用户都能装

---

## 6. 常见问题

### Q: 免费 Apple 账号的 IPA 为什么 7 天后失效？
A: Apple 对免费开发者的限制。解决办法：**再跑一次 GitHub Actions 重新导出一个新的 IPA 覆盖安装**（不会丢失数据）。

### Q: 构建报错 `CodeSign ... no signing certificate`？
A: Secrets 配置错了。检查：
- 方案 A：确保四个 Secret 都填了，特别是 API Key 要是**完整文件内容**
- 方案 B：确保 p12 和 prov 匹配同一个 Team ID

### Q: GitHub Actions 多久可以用一次？
A: **公开仓库完全免费 + 无限**。私有仓库每月 2000 分钟（够用很多次）。

### Q: 能不能不配置签名直接构建？
A: 不行。Apple 强制要求所有 iOS App 必须签名才能安装。

### Q: 为什么我的 Bundle Identifier 冲突？
A: 每个 App 需要唯一的 Bundle ID。打开 `project.yml`，把 `PRODUCT_BUNDLE_IDENTIFIER` 改成自己的，例如 `com.yourname.nfcreaderwriter`。

### Q: IPA 能不能上传到 App Store？
A: 免费账号不行，需要 $99/年的 Developer Program。但个人使用完全够用。

---

## 📌 项目文件速查

```
NFCReaderWriter/
├── project.yml                    # ⭐ XcodeGen 配置（相当于 .xcodeproj）
├── .github/workflows/build-ios.yml # ⭐ GitHub Actions 自动构建脚本
├── NFCReaderWriter/               # 所有源码
│   ├── App/NFCReaderWriterApp.swift
│   ├── Views/*.swift
│   ├── Models/NFCMessage.swift
│   ├── Services/NFCManager.swift
│   └── Resources/Info.plist
├── README.md
└── BUILD_GUIDE.md                 # 你正在读的这个文件
```
