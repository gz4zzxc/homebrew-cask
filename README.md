# 个人 Homebrew Cask Tap

收录个人常用、官方未收录或需要特定配置的 macOS 应用。维护以个人需求为主，不保证更新和支持时效。

## 使用

使用完全限定名安装，只需信任所选 cask。以 QuickOutline 为例：

```bash
brew install --cask gz4zzxc/cask/quick-outline
brew upgrade --cask gz4zzxc/cask/quick-outline
```

如需信任整个 tap，可运行 `brew tap gz4zzxc/cask` 和 `brew trust gz4zzxc/cask`，详见 [Homebrew Tap Trust](https://docs.brew.sh/Tap-Trust)。系统要求以各 [cask 定义](Casks/)的 `depends_on` 为准，架构支持见下表。

## 包含的应用

| 应用名称 | Cask 名称 | 当前版本 | 架构支持 | 官网/项目 |
| --- | --- | --- | --- | --- |
| 长桥 Pro 新版 | `longbridge-desktop` | 1.3.2 | ARM64 + Intel | [官网](https://longbridge.com/desktop/) |
| 欧路词典 | `eudic` | 26.12.1 | Universal | [官网](https://www.eudic.net/) |
| Adobe Downloader | `adobe-downloader` | 3.2.0 | Universal | [GitHub](https://github.com/X1a0He/Adobe-Downloader) |
| Sony Catalyst Browse | `catalyst-browse` | 2026.1.1 | Universal | [官网](https://www.sony.net/catalyst) |
| QuickOutline | `quick-outline` | 2.3.0 | ARM64 | [GitHub](https://github.com/ririv/QuickOutline) |

长桥 Pro 新版为原生重写版，可与经典版共存。

### 长桥 Pro 新版同版本重建说明

上游自 1.2.0 起在安装包文件名中加入构建哈希，Cask 将其作为 `version` 的第二段（如 `1.2.0,g7595e75`）。若上游以相同语义版本重新构建，`Longbridge.app` 的 `CFBundleShortVersionString` 仍是 `1.2.0`，构建时间只记录在 `CFBundleVersion`，Homebrew 默认的 `auto_updates` 判断不会把它视为过期。遇到这种情况需要强制升级：

```bash
brew upgrade --cask --greedy-auto-updates gz4zzxc/cask/longbridge-desktop
```

### 欧路词典下载说明

本 tap 保留欧路词典以跟进[欧路更新源](https://static.eudic.net/pkg/eudic_mac.xml)。2026-12-04 复核[官方 cask](https://github.com/Homebrew/homebrew-cask/blob/HEAD/Casks/e/eudic.rb) 仍返回旧版（`26.5.0`），而更新源已提供 `26.9.1`，详见 [#33](https://github.com/gz4zzxc/homebrew-cask/issues/33)。请使用完全限定名 `gz4zzxc/cask/eudic` 安装或升级，避免被官方同名 cask 遮蔽；因上游下载地址不固定版本（原地覆盖更新），本 cask 使用 `sha256 :no_check`（依赖 HTTPS 传输与 Apple 签名 / Gatekeeper 校验），以避免发版后的校验失配。

### 已移至官方仓库

本 tap 不再维护阿里云盘、富途牛牛和长桥 Pro 经典版：

```bash
brew install --cask homebrew/cask/adrive
brew install --cask homebrew/cask/futubull
brew install --cask homebrew/cask/longbridge-pro
```

富途牛牛官方 cask 安装为 `Futubull.app`，Dock 或登录项可能需要重新指向。

## 维护

所有 cask 均有定时更新 workflow，自动更新版本、SHA256 和本页版本表，并运行语法检查、`brew style` 和严格审计。检查周期以 [workflow 配置](.github/workflows/)为准；需要立即检查时，在 [Actions](https://github.com/gz4zzxc/homebrew-cask/actions) 中选择对应 workflow，点击 "Run workflow"。

手动更新或新增 cask 时，同步本页版本表及对应的自动更新配置。编写规则、验证命令和提交约定见 [AGENTS.md](AGENTS.md)；通用格式参考 [Cask Cookbook](https://docs.brew.sh/Cask-Cookbook)。
