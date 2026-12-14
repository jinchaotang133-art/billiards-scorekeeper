# 台球计分器（Billiards Scorekeeper）

原生 SwiftUI iOS 应用，离线可用，无第三方依赖、无账号、无网络请求。中文界面，大字比分，支持横竖屏，适合球房快速点按。

## 功能

- **中式八球（两人）**：局分、目标局数可调；炸清 / 接清 / 普胜（黑8胜）分别统计；犯规计数；达到目标局数有获胜提示。
- **追分两人**：普胜 / 小金 / 大金 / 黄金九 / 犯规，默认分值 4 / 7 / 10 / 4 / 1，可在设置中修改。
- **追分三人**：按常见 14710 口径——普胜上家 -4、赢家 +4；小金上家 -7、赢家 +7；大金另外两家各 -10、赢家 +20；黄金九另外两家各 -4、赢家 +8；犯规本人 -1、上家 +1。分值可调；可点选赢家/犯规者，自动计算上家；可调整出杆顺序与开球者。
- **通用记分**：2–4 人手动加减分（±1 / ±5）。
- **名字可改**：4 个玩家名字在设置里修改，自动持久保存；比分、设置、历史流水也会保存，关掉 App 不丢失。
- **撤销 / 重置 / 重开整场**，历史流水可查看与清空。
- **音效**：小金、大金有明显不同的程序合成提示音，并中文语音播报「恭喜小金 / 恭喜大金」；黄金九、普胜、犯规、撤销也有轻音效；声音、语音、震动可在设置里开关。音效为代码合成，无版权音频。

## 规则说明

各地、各球房规则不同，本应用只是记分工具，开打前请先确认口径，分值都可调。应用内「规则说明」页附公开参考来源链接：

- 台球追分规则与民间玩法：https://aimgeometry.com/zh/blog/billiards-folk-games/
- 中式八球规则说明：https://aimgeometry.com/blog/heyball-rules/
- 台球规则大全：https://hi8.com/g/billiards/guize

## 拿到未签名 IPA（GitHub Actions 构建）

本项目在 Linux 环境开发，没有 Xcode，无法本地编译 iOS 应用；仓库已带 GitHub Actions workflow，用 macOS runner 构建并打包**未签名 IPA**，你下载后用自己的工具签名安装。

步骤：

1. 在 GitHub 新建一个仓库（私有仓库也可以）。
2. 把本文件夹（`billiards-scorekeeper/`）里的**全部内容**上传到仓库根目录。注意 `.github/workflows/build-unsigned-ipa.yml` 必须在仓库根目录的 `.github/workflows/` 下。如果拿到的是 zip 源码包，先解压，再把解压出的文件上传（不要把 zip 本身传上去当源码）。
   - 网页上传：仓库页面 `Add file → Upload files`，把文件拖进去提交。注意网页上传可能会漏掉 `.github` 这类隐藏文件夹，上传后请检查仓库里确实有 `.github/workflows/build-unsigned-ipa.yml`；如果没有，用 Git 命令行推送，或在网页上 `Add file → Create new file` 手动新建该路径并粘贴内容。
   - 命令行：`git init && git add . && git commit -m init && git branch -M main && git remote add origin <你的仓库地址> && git push -u origin main`
3. 打开仓库的 **Actions** 页签。如果提示启用 workflows，点确认启用。
4. 选择 **Build unsigned IPA** workflow，点 **Run workflow**（推送到 `main` 分支也会自动触发）。
5. 等构建变绿（一般几分钟），点进这次运行记录，在页面底部 **Artifacts** 里下载 `BilliardsScorekeeper-unsigned-ipa`，解压得到 `BilliardsScorekeeper-unsigned.ipa`。
6. 用你自己的签名工具（如 AltStore / SideStore / Sideloadly / 爱思助手等，按你平时的流程）对 IPA 签名后安装到 iPhone。未签名 IPA 不能直接安装，必须先签名；免费 Apple ID 签名一般 7 天过期，需要定期重签。

## 本地用 Xcode 构建（如果你有 Mac）

用 Xcode 打开 `BilliardsScorekeeper.xcodeproj`，选择自己的 Team 后直接运行到手机；或命令行：

```bash
xcodebuild -project BilliardsScorekeeper.xcodeproj -scheme BilliardsScorekeeper \
  -configuration Release -sdk iphoneos -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build
mkdir Payload && cp -R build/Build/Products/Release-iphoneos/BilliardsScorekeeper.app Payload/
zip -r BilliardsScorekeeper-unsigned.ipa Payload
```

## 工程信息

- Bundle ID：`com.xiaotang.billiardsscorekeeper`（签名工具如需改包名，可在工程设置里修改）
- 最低系统：iOS 16.0，仅 iPhone，支持竖屏与横屏
- 源码：`BilliardsScorekeeper/`（App 入口、Models、ScoreStore 计分逻辑、SoundManager 音效、ContentView 界面）
- 计分逻辑镜像测试：`tests/test_scoring_logic.py`（`python3 tests/test_scoring_logic.py`）
