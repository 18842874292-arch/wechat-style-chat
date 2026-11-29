# 用「自己的 Apple ID」把聊天 App 装到 iPhone 上（不用买 Mac）

## 先说原理（30 秒看懂）

- iPhone 只认 **签名过** 的 App。签名分两种：苹果官方上架（要 688 元/年开发者账号）、**免费个人签名**（用你自己的 Apple ID，7 天有效，最多同时装 3 个 App）。
- 免费个人签名完全可行，你只要准备一个「**未签名的 ipa 文件**」，再用 **Sideloadly** 在 Windows 上签一次名就能装。
- 未签名 ipa 必须先由 macOS 上的 Xcode 编译出来。这份文件夹就是解决方案：把代码丢到 GitHub，**让 GitHub 免费提供的 macOS 机器替你编译**，产出未签名 ipa，你下载回来自己签。

一句话：**编译交给 GitHub 的免费 Mac，签名用你自己的 Apple ID。**

---

## 你需要的三样东西

1. 一个 GitHub 账号（免费，github.com 注册）
2. Windows 电脑 + 一根能连 iPhone 的数据线
3. Sideloadly（免费签名工具，sideloadly.io 下载）

---

## 第一步：把文件传到 GitHub

### 方法 A：网页上传（推荐，不用装软件）

1. 登录 GitHub，右上角 `+` → **New repository**
2. Repository name 随便填，比如 `wechat-chat`；选 **Public**（公开仓库 Actions 完全免费）；不要勾 Add README → Create
3. 进入仓库，点 **Add file → Upload files**
4. 把本文件夹里的 **`Sources` 文件夹**和 **`project.yml`** 拖进去（Windows 资源管理器直接拖文件夹，路径会保留），点 Commit changes
5. 再点 **Add file → Create new file**，文件名输入框里填：

```
.github/workflows/build.yml
```

（输入 `/` 会自动变成文件夹，这是 GitHub 的路径写法）

6. 把本文件夹里 `.github/workflows/build.yml` 的内容**全部复制粘贴**进去，Commit changes

> 说明：Windows 资源管理器默认隐藏 `.github` 这种以点开头的文件夹，网页新建最省事。

### 方法 B：GitHub Desktop

装 GitHub Desktop → 把这个文件夹拖进去 → Publish repository（勾 public）。

---

## 第二步：让 GitHub 帮你编译（约 3~5 分钟）

1. 打开仓库顶部的 **Actions** 标签
2. 左边能看到 **Build Unsigned IPA**
3. 点右边 **Run workflow** → 绿色按钮 **Run workflow**
4. 等 1 分钟刷新，会出现一条运行记录，点进去能看到每一步日志
5. 全绿（✓）后，页面底部 **Artifacts** 区域有 **WeChatStyleChat-unsigned-ipa**，点它下载（是个 zip）
6. 解压出来就是 **WeChatStyleChat-unsigned.ipa**

如果某一步红了，把红色的报错日志发我，我改。

---

## 第三步：用你的 Apple ID 签名并安装

1. 电脑装 **iTunes**（去苹果官网下 Windows 版，**不要**用微软商店那个，驱动不全）
2. 装 **Sideloadly**（sideloadly.io）
3. iPhone 用数据线连电脑，手机上点「信任此电脑」
4. 打开 Sideloadly：
   - **IPA 文件**：把 `WeChatStyleChat-unsigned.ipa` 拖进窗口
   - **Apple ID**：填你自己的 Apple ID（就是登录 App Store 那个邮箱）
   - **Device**：选你的 iPhone
5. 点 **Start**，第一次会要求输入 Apple ID 密码，可能要你输验证码，按提示走
6. 出现 `Done` 就装好了

## 第四步：手机上打开

1. 设置 → 通用 → **VPN与设备管理** → 找到你的 Apple ID → **信任**
2. iOS 16 以上还要开 **开发者模式**：设置 → 隐私与安全性 → 开发者模式 → 打开 → 重启手机
3. 回到桌面，打开 App

---

## 必须知道的限制（免费签名的代价）

| 项目 | 免费 Apple ID |
| --- | --- |
| 有效期 | **7 天**，到期 App 打不开，需要重新用 Sideloadly 签一次 |
| 同时安装数量 | 最多 **3 个** 自签 App |
| 自动续签 | 可以用 **AltStore**（同样免费），电脑和手机在同一 WiFi 时会自动重签 |
| 上架 App Store | 不行，要 688 元/年开发者账号 |

## 常见报错

- **`bundle identifier 已被占用`**：改 `project.yml` 里这一行，随便换成你自己的，比如 `com.xushubao.chat01`，然后重新跑 Action：
  ```
  PRODUCT_BUNDLE_IDENTIFIER: "com.example.wechatstylechat"
  ```
- **Action 报 `xcodegen: command not found`**：重新跑一次就行，brew 偶尔抽风
- **Sideloadly 报 `Unable to connect to device`**：重装苹果官网版 iTunes，换根数据线或换 USB 口
- **装上打开闪退**：一般是没点「信任」或没开开发者模式，回去看第四步

## 文件说明

```
iOS自动打包/
├─ Sources/ChatApp.swift          ← App 的全部代码（SwiftUI，界面照微信做的）
├─ project.yml                    ← 告诉 XcodeGen 怎么生成 Xcode 工程
├─ .github/workflows/build.yml    ← GitHub 自动编译脚本（产出未签名 ipa）
└─ README.md                      ← 本说明
```

想改 App 名字/包名/图标，改 `project.yml` 后重跑 Action 即可。
