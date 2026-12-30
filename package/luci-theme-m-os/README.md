# m-os

m-os（**luci-theme-m-os**）是面向 RTL9617C / OpenWrt LuCI ucode 的通用主题，当前包版本为 **1.2.3-r23**（`PKG_VERSION:=1.2.3`，`PKG_RELEASE:=23`，2026-12-30）。主题只提供界面、只读状态展示与自身缓存；不修改系统网络、拨号或 SIM 配置。

## 当前能力

- LuCI ucode 主题：m-os 品牌、透明材质、侧栏搜索、移动端导航、布局卡片、深浅外观及减少动态 / 减少透明度偏好。
- 首页：CPU / 内存 / 温度 / 存储、端口、WAN、终端、无线、PON / FXS 状态、流量曲线与主题更新检查。
- 侧栏时钟 / 公历农历、天气卡片（Open-Meteo，**手动选择城市**，30 分钟刷新，可手动刷新）。
- 仅安装一个主题包；不启用 7Dollar 等其他主题。主题缺省选择 / 清理由 `98-prune-themes`、`99-m-os` 负责。
- 随包静态资源只有顶层 `*.css`、`*.js`、`*.png`；不再映射缺失的 `products/*.png` 或 `media/*.mp4`。

## 1.2.3-r23（2026-12-30）

- 手动城市搜索返回并保存 Open-Meteo 的 `admin2`（地级市）与 `admin3`（区/县），搜索候选与侧栏天气按省、市、区/县三级行政区展示（数据可用时）；换城市仍会按行政字段过期缓存。
- 城市搜索弹窗显式居中，搜索输入框与搜索按钮改为居中排列，输入提示文字居中。

## 1.2.3-r22（2026-12-29）

- 修复中文城市搜索：同时搜索用户输入与补/去一个“市”字的等价词（`珠海` ↔ `珠海市`），合并、去重后按行政级别（PPLC / PPLA / PPLA2…）和人口排序，避免 `珠海` 只搜到“山东·珠海”的村级结果而找不到“广东·珠海市”。
- `北京市` 这类加了“市”反而无结果的输入也能回退到 `北京` 并显示正确候选。
- 结果最多 12 条；输入框提示同时支持“珠海 / 珠海市”。

## 1.2.3-r21（2026-12-29）

- 天气卡移除 IP 自动定位（`ipwho.is` / `ipapi.co`）：未手动选择城市时不请求天气，也不使用服务器出口 IP 推断位置。
- 左下角天气卡新增“选择城市”手动入口：按城市名搜索 Open-Meteo Geocoding，选择具体地点后保存到 `/etc/config/myos_weather`（`city` / `admin1` / `country` / `latitude` / `longitude`）；城市变更会失效旧天气缓存。
- 天气请求只使用已保存城市坐标；旧自动定位缓存缺少坐标时也不会继续展示。
- 无 Wi-Fi 机型（PT1500-H01 / PT1500-H10）的无线网络卡片及“添加 / 隐藏卡片”中的无线网络选项继续按 `has_wifi` 能力隐藏。

## 1.2.3-r20（2026-12-27）

- 无 Wi-Fi 机型（PT1500-H01 / PT1500-H10）：状态巡检不再调用 `network.wireless status` / `iwinfo`，避免出现 `network.wireless.status 未获取` 这类无意义的“部分采集源暂不可用”告警；`has_wifi=false` 由板卡型号判断。
- 同一能力开关还会隐藏无 Wi-Fi 机型的无线网络卡片、拓扑里的无线分支、终端筛选中的“无线关联”选项及“无线管理”入口；有 Wi-Fi 机型保持原行为。
- 版本串与静态资源缓存查询串升到 20261227-r20。

## 1.2.3-r19（2026-12-26）

- 清理 r18 删除蜂窝网络后遗留的 CSS：移除仅服务已删卡片的 `.m-slot-modems`、`.m-cell-head` / `.m-cell-title` / `.m-cell-subtitle`、`.m-signal`、`.m-contract*`、`.m-cell-nbcpe` 选择器；保留通用 `.m-cell-age` 等样式。

## 1.2.3-r18（2026-12-25）

- 彻底移除主题的蜂窝网络 / SIM 卡功能：删除首页“蜂窝网络”卡片、布局管理器的 `modems` 条目（默认布局、手机布局、旧布局迁移和“添加 / 隐藏卡片”选项）、蜂窝信号定时刷新、QModem / 蜂窝缓存读取、`modem_refresh` 路由、`myos-sampling` 的 `signals` 方法及相关 ACL。
- “布局与性能 → 添加 / 隐藏卡片”不再出现“蜂窝网络”选项，旧浏览器布局中残留的 `modems` 槽位会被 `load()` 按 `parts` 过滤掉。

## 1.2.3-r17（2026-12-25）

- 首页天气缓存从可预测的 `/tmp/myos-weather-cache.json` 移入 root 所有、0700 的 `/var/run/luci-theme-m-os/`，使用 `myos_liquid` 的 `lstat` 类型 / 所有者校验、0600 临时文件与原子 rename；主题安装锁也移入同一安全目录。
- 完全移除主题的 SIM 云端名称查询：删除 `sim_names` RPC、ICCID 缓存与首页自动 / 手动查询，不再调用 `nradio_crypto` / `myos_nradio_app_crypto` 或向第三方服务发送 ICCID。设备本地 SIM 槽位只读展示在 r17 时保留，已在 r18 随蜂窝网络卡片一并删除。
- 删除不存在的产品图片映射（统一使用随包的 `brand.png`）和登录视频映射 / `ultra-media.js`，不再请求缺失的 `products/`、`media/` 资源。

## 1.2.3-r16（2026-12-22）

- 同步 an7581-Mos 新版主题：侧栏时钟 / 农历、天气卡片 30 分钟刷新 / 手动刷新、`home-mos.js`、Apple 图标回退、通用多 thermal zone CPU 温度读取、`98-prune-themes`。
- 保留 m-os 单一主题（`luci.themes.m_os` 显示名映射）与首屏立即渲染优化。

## 更早版本

- 1.2.3-r15、r13、r12、r11：随 RTL9617C 固件构建同步版本；r11 起改为 m-os-only 主题并加入 CPU 温度管理，r12 加入天气卡片，r15/r16 接入 CT 机型与全机型构建。
- 1.2.2-r2（2026-11-04）：早期 66.1 / C2000 设备主题的材质与视频适配记录，已不适用于当前 RTL9617C 的 1.2.3 包。
- 1.0.4-r5 / r4 / r2：早期 C2000MAX / Ultra QModem 适配记录（含历史 SIM 云端名称与视频相关改动）；这些功能在 1.2.3-r17/r18 中已按安全评审移除或不再随包提供，不再作为当前主题功能说明。

## 安装

将本目录放入 OpenWrt 源码 `package/luci-theme-m-os`，选中 `CONFIG_PACKAGE_luci-theme-m-os=y` 后随固件构建；也可以单独编译软件包：

```sh
make package/luci-theme-m-os/compile CONFIG_PACKAGE_luci-theme-m-os=m
```

安装规则会安装顶层 CSS / JS / PNG、模板、控制器和 uci-defaults；安装后由 `99-m-os` 注册并选用 m-os 主题。
