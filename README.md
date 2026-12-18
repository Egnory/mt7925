# mt7925

OpenWrt 25.12.6 x86_64 的 MT7925（Filogic 360）补丁版 mt76 驱动构建仓库。

## 内容

- `patches/`：0301–0313 号本地补丁，用于 MT7925 的 EHT / AP 稳定性修复（含关闭 TX ENCAP/RX DECAP offload、AP 启动时启用 sniffer、AP 模式禁用 runtime PM/deep sleep 等）。
- `scripts/setup-sdk.sh`：下载并校验 OpenWrt SDK 25.12.6，更新 `base` feed，生成最小 `.config`（只选 `kmod-mt7925e` 及其依赖）。
- `scripts/build.sh`：把仓库补丁复制进 SDK 的 mt76 包，清理后重新编译，并导出 5 个 mt76 apk 到 `dist/`。
- `.github/workflows/build.yml`：GitHub Actions 自动构建。

## 增量构建

- **SDK 与依赖缓存**：`actions/cache` 缓存整个 `sdk/` 目录（工具链、feeds、已编译的 mac80211/内核模块等），首次构建后后续运行直接恢复。
- **ccache**：`CONFIG_CCACHE=y`，缓存目录为仓库工作区的 `.ccache/`，由 `actions/cache` 单独缓存并以 `patches/**` 哈希作为 key；修改补丁后只重新编译变更的源文件。
- 每次运行只执行 mt76 包的 `clean` + `compile`，不会重新编译工具链和依赖。

## 触发与产物

- push 到 `main`（涉及 `patches/`、`scripts/` 或 workflow）、PR 或手动 `workflow_dispatch` 触发。
- 在 Actions 运行的 Artifacts 中下载 `kmod-mt7925-apk-<run_number>`，包含：
  - `kmod-mt76-core-*.apk`
  - `kmod-mt76-connac-*.apk`
  - `kmod-mt792x-common-*.apk`
  - `kmod-mt7925-common-*.apk`
  - `kmod-mt7925e-*.apk`
  - `sha256sums.txt`

固件包 `kmod-mt7925-firmware` 不参与构建和替换，路由器上继续使用当前的 2026-08-13 固件。

## 路由器安装示例

把 `dist/*.apk` 传到路由器后：

```sh
wifi down
rmmod mt7925e
rmmod mt7925_common
rmmod mt792x_lib
rmmod mt76_connac_lib
rmmod mt76
apk add --allow-untrusted /tmp/mt76-apk/*.apk
modprobe mt7925e
wifi up
```
