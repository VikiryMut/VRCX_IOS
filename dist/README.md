# VRCXApp-unsigned.ipa

## v2（User-Agent 修复版，推荐）

- 文件：`VRCXApp-unsigned-v2.ipa`
- 大小：474,513 字节
- SHA-256：`4E9641764A4768441E0B0822831F041B8F3BCD22E64E857615D72C1761FC4A58`
- 来源：在 v1 IPA 的 `VRCXApp` 二进制中把 User-Agent 字符串替换为合法值（等长替换，功能代码不变）；源码修复见提交 `5a2d74a`
- 修复内容：VRChat API 拒绝 `contact@example.com` 占位联系方式，换成仓库地址 `VRCX-iOS/0.1.0 (https://github.com/VikiryMut/VRCX_IOS)` 后返回 200

## v1

- 构建：Codemagic / macOS M2，2026-12-23 16:35
- 提交：`5cc26b9`
- 架构：arm64
- 最低系统：iOS 16.0
- 设备族：iPhone-only
- Bundle ID：`com.example.vrcxios`
- 大小：473,127 字节
- SHA-256：`7DDD0E582DE6F7D76306749DA2F9647A9D943AFBD4FEBBB515AC5282DF9C7D02`
- 状态：**未签名**，需要 Sideloadly / AltStore 用 Apple ID 签名后安装

免费 Apple ID 签名有效期为 7 天；付费开发者账号为 1 年。
