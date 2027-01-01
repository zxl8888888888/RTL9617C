# m-os

m-os（**luci-theme-m-os**）是面向 RTL9617C / OpenWrt LuCI ucode 的通用主题，当前包版本为 **1.2.3-r27**（`PKG_VERSION:=1.2.3`，`PKG_RELEASE:=27`，2027-01-01）。主题只提供界面、只读状态展示与自身缓存；不修改系统网络、拨号或 SIM 配置。

## 当前能力

- LuCI ucode 主题：m-os 品牌、透明材质、侧栏搜索、移动端导航、布局卡片、深浅外观及减少动态 / 减少透明度偏好。
- 代码与样式命名由 `myos` 切换为 `Apple`（路由主地址 `/admin/Apple`，保留 `/admin/myos` 兼容入口；静态类 `Apple-new`）。所有 Apple 按钮 / 输入框 / 布局规则限定在 `.Apple-new` 作用域；原生 m-os 主题为 `<body class="Apple-new">`，Vantage 下仅为 Apple 首页的 `<main class="vt-main Apple-new">`。
- 首页：CPU / 内存 / 温度 / 存储、端口、WAN、终端、无线、PON / FXS 状态、流量曲线与主题更新检查。
- 侧栏时钟 / 公历农历、天气卡片（Open-Meteo，**内置中国行政区数据，手动选到省 / 市 / 区县**，30 分钟刷新，可手动刷新）。
- 仅安装 m-os 与 Vantage 两个主题包；默认仍为 m-os，管理员可在“系统 → 语言和界面”切换到 Vantage。主题条目清理由 `98-prune-themes`、`99-m-os` 负责（保留 m-os 与 Vantage）。
- 随包静态资源只有顶层 `*.css`、`*.js`、`*.png`；不再映射缺失的 `products/*.png` 或 `media/*.mp4`。

## 1.2.3-r27（2027-01-01）

- 全量重命名：`myos` → `Apple`、`MYOS` → `APPLE`；控制器、模型、rpcd、ACL、配置、init 脚本、天气数据目录、JS 全局对象（`APPLELayout`）与本地存储键一并更新。主路由 `/admin/Apple`，保留 `/admin/myos` 兼容入口。
- 将 zwrt 的内容作用域方案合入本主题：`style.css` / `liquid.css` / `refine.css` 的按钮、输入框、弹窗、媒体查询等规则全部限定到 `.Apple-new` 之下（`style.css` 仅保留 `:root` 变量、隐藏属性、`#maincontent` 等与宿主共用的基础规则）；`layout.js` 与 `home-mos.js` 把拖拽 Ghost、布局选择器和客户端弹窗挂到 `.vt-main`（Vantage）或 `body`（原生主题）。
- 新增 `anothaDev/luci-theme-vantage` v1.5.1 本地包并适配：Vantage 的 `header.ut` 仅在渲染 `m-os/home-mos` 视图且已登录时，按条件加载 `/luci-static/m-os/{style,liquid,refine}.css` 与 `layout.js`；同步 `data-darkmode` → `data-appearance`；该视图的 `<main>` 带 `Apple-new`，Vantage 自带侧栏、顶栏与导航保留不变。
- Vantage 的 `30_luci-theme-vantage` 改为只注册主题、不抢默认；`98-prune-themes` / `99-m-os` 在清理时保留 `m_os` 与 `Vantage`，默认主题仍为 m-os。`diy-part1.sh` 复制两个本地包，固件配置启用 `luci-theme-vantage`。
- 兼容例外：保留 `/admin/myos` 路由别名（主路由 `/admin/Apple`）；主题在线更新服务的外部地址仍为 `https://mayebano.shop:8443/myos/`，未随本地改名迁移。

## 1.2.3-r26（2026-12-31）

- 移除 r20g-b32 的自定义城市搜索：删除 `china-districts.json`、`weather_city_search`、`weather_geocode` / `weather_place_rank` 等 r20d–g 搜索代码和 `/etc/config/Apple_weather`。
- 完全改用 **zwrt 仓库 v4.9 天气实现**：内置 `china_admin_divisions.json`（34 省级 / 365 地级 / 2907 县级，3306 条，MIT；路径 `/etc/Apple-weather/`），`/admin/Apple/weather_search` 仅按本地省/市/区县数据匹配，最多返回 40 条并带 `total`。
- 天气选择保存到 `luci.main.weather_city/region/district/country/adcode/lat/lon`，必须选到区县级；旧市级/未带 `weather_district` 的记录会被忽略并提示重新选择。侧栏显示 `省 · 市 · 区县`。
- 采用 zwrt 的 `weather.js`（选择城市弹框、区县搜索、更换城市按钮、错误/刷新状态）与对应 CSS；保留本主题既有的 root-only 安全缓存，不退回 `/tmp/Apple-weather-cache.json`。
- 静态资源缓存串升至 `20261231-r26`。

## 1.2.3-r25（2026-12-31）

- 修复 r24 区县数据的省属字段：普通地级市（如珠海市）的 `province` 误写成空串，导致区县候选的 `admin1` 为空；重新生成后 335 城市 2840 区县全部有正确省属。北京 16 区、珠海 3 区数量与坐标不变。
- 其余 r24 的三级区县搜索与居中样式不变。

## 1.2.3-r24（2026-12-31）

- 修复城市区划不完整：新增离线中国城市→区县数据 `china-districts.json`（DataV areas_v3，335 城市 / 2840 区县，含区县中心坐标），搜索 `北京` 展开 16 个市辖区、`珠海`/`珠海市` 展开香洲区/斗门区/金湾区等全部区县，再合并 Open-Meteo 城市候选。
- 支持区县直达：输入 `香洲区` 或 `北京市朝阳区` 也会返回对应区县；候选上限从 12 提到 64，区县候选排在普通城市候选之前。
- 搜索提示改为“输入城市名（如北京或珠海市），会列出其全部区/县；也可直接输入区县名”。

## 1.2.3-r23（2026-12-30）

- 手动城市搜索返回并保存 Open-Meteo 的 `admin2`（地级市）与 `admin3`（区/县），搜索候选与侧栏天气按省、市、区/县三级行政区展示（数据可用时）；换城市仍会按行政字段过期缓存。
- 城市搜索弹窗显式居中，搜索输入框与搜索按钮改为居中排列，输入提示文字居中。

## 1.2.3-r22（2026-12-29）

- 修复中文城市搜索：同时搜索用户输入与补/去一个“市”字的等价词（`珠海` ↔ `珠海市`），合并、去重后按行政级别（PPLC / PPLA / PPLA2…）和人口排序，避免 `珠海` 只搜到“山东·珠海”的村级结果而找不到“广东·珠海市”。
- `北京市` 这类加了“市”反而无结果的输入也能回退到 `北京` 并显示正确候选。
- 结果最多 12 条；输入框提示同时支持“珠海 / 珠海市”。

## 1.2.3-r21（2026-12-29）

- 天气卡移除 IP 自动定位（`ipwho.is` / `ipapi.co`）：未手动选择城市时不请求天气，也不使用服务器出口 IP 推断位置。
- 左下角天气卡新增“选择城市”手动入口：按城市名搜索 Open-Meteo Geocoding，选择具体地点后保存到 `/etc/config/Apple_weather`（`city` / `admin1` / `country` / `latitude` / `longitude`）；城市变更会失效旧天气缓存。
- 天气请求只使用已保存城市坐标；旧自动定位缓存缺少坐标时也不会继续展示。
- 无 Wi-Fi 机型（PT1500-H01 / PT1500-H10）的无线网络卡片及“添加 / 隐藏卡片”中的无线网络选项继续按 `has_wifi` 能力隐藏。

## 1.2.3-r20（2026-12-27）

- 无 Wi-Fi 机型（PT1500-H01 / PT1500-H10）：状态巡检不再调用 `network.wireless status` / `iwinfo`，避免出现 `network.wireless.status 未获取` 这类无意义的“部分采集源暂不可用”告警；`has_wifi=false` 由板卡型号判断。
- 同一能力开关还会隐藏无 Wi-Fi 机型的无线网络卡片、拓扑里的无线分支、终端筛选中的“无线关联”选项及“无线管理”入口；有 Wi-Fi 机型保持原行为。
- 版本串与静态资源缓存查询串升到 20261227-r20。

## 1.2.3-r19（2026-12-26）

- 清理 r18 删除蜂窝网络后遗留的 CSS：移除仅服务已删卡片的 `.m-slot-modems`、`.m-cell-head` / `.m-cell-title` / `.m-cell-subtitle`、`.m-signal`、`.m-contract*`、`.m-cell-nbcpe` 选择器；保留通用 `.m-cell-age` 等样式。

## 1.2.3-r18（2026-12-25）

- 彻底移除主题的蜂窝网络 / SIM 卡功能：删除首页“蜂窝网络”卡片、布局管理器的 `modems` 条目（默认布局、手机布局、旧布局迁移和“添加 / 隐藏卡片”选项）、蜂窝信号定时刷新、QModem / 蜂窝缓存读取、`modem_refresh` 路由、`Apple-sampling` 的 `signals` 方法及相关 ACL。
- “布局与性能 → 添加 / 隐藏卡片”不再出现“蜂窝网络”选项，旧浏览器布局中残留的 `modems` 槽位会被 `load()` 按 `parts` 过滤掉。

## 1.2.3-r17（2026-12-25）

- 首页天气缓存从可预测的 `/tmp/Apple-weather-cache.json` 移入 root 所有、0700 的 `/var/run/luci-theme-m-os/`，使用 `Apple_liquid` 的 `lstat` 类型 / 所有者校验、0600 临时文件与原子 rename；主题安装锁也移入同一安全目录。
- 完全移除主题的 SIM 云端名称查询：删除 `sim_names` RPC、ICCID 缓存与首页自动 / 手动查询，不再调用 `nradio_crypto` / `Apple_nradio_app_crypto` 或向第三方服务发送 ICCID。设备本地 SIM 槽位只读展示在 r17 时保留，已在 r18 随蜂窝网络卡片一并删除。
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
