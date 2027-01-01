# Actions-OpenWrt-RTL9617C

用 GitHub Actions 编译 **Realtek RTL9617C（Taurus）** 10G-PON 光猫的原生 OpenWrt 固件（Linux 6.18）。

默认使用 [`crysister/rtl9617c-immortalwrt`](https://github.com/crysister/rtl9617c-immortalwrt)（ImmortalWrt 树，默认分支 `master`）作为编译源码，同时兼容切换至上游 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（原生 OpenWrt，分支 `refactor`）；两者均已内置 [`crysister/rtl9617c-packages`](https://github.com/crysister/rtl9617c-packages) 聚合源。本仓库在保留 RTL9617C 全套原生硬件卸载的基础上，内置 frpc、UPnP、m-os 主题面板、OpenClash（Clash 透明代理）等常用组件与 IPTV 列表定制，并按机型硬件能力裁剪 WiFi / FXS / FTTR 功能包，与 Airoha AN758x 仓库（[`jsntit/Actions-OpenWrt-Pon`](https://github.com/jsntit/Actions-OpenWrt-Pon)）完全解耦，独立享有 10 GB Actions 缓存与独立 Release 管理。

一共三个 workflow，各管一件事：

| Workflow | 干什么 | 什么时候用 |
|---|---|---|
| **Toolchain Builder** | 只编工具链（约 20~40 分钟），结果存进缓存 | 上游升了 GCC / 改了 `toolchain/`，或者想提前把工具链准备好 |
| **RTL9617C OpenWrt Builder** | 编固件并上传 Artifacts（可选自动发布 `rtl9617c-*` Release） | **手动触发（`workflow_dispatch`）并指定参数** |
| **Update Checker** | 每 6 小时检查 `lyq1996/rtl9617c-openwrt@refactor` 与 `crysister/rtl9617c-immortalwrt@master` 新提交并提醒（不自动触发构建） | 自动巡检或手动检查上游更新 |

工具链编一次可以一直复用，固件构建会自动跳过那一段。两者通过**工具链指纹**（`.github/scripts/toolchain-fingerprint.sh`）对上同一份缓存。

> **fork 使用提示**：GitHub 默认不会运行 fork 里的 workflow；首次使用请到 **Actions** 页面点击启用（本仓库已启用）。`Update Checker` 在 fork 中若显示 Disabled，需要时可在 Actions 页面单独启用。

---

## r27-v1.3 变更（2027-01-01）

- 固件版本 `r27-v1.3`（源 `r0-0d78d9f6`）；主题 `luci-theme-m-os 1.2.3-r29`，静态资源缓存串 `20270101-r28`；Vantage 主题 `luci-theme-vantage 1.5.1-r2`；新增 `luci-app-vantage 1.5.2-r1` 与 `luci-i18n-vantage-zh-cn`。Actions run [53160382703](https://github.com/zxl8888888888/RTL9617C/actions/runs/53160382703)（build + publish）；提交 `493f5ec`。
- 主题显示名：UCI 主题键 `m_os` → `Apple`（`luci.themes.Apple`），`98-prune-themes` / `99-m-os` 自动迁移旧键；`/luci-static/m-os` 资源路径保持不变，系统 → 语言和界面 的主题下拉显示 Apple。
- 落地页按主题分配：m-os 主题下 Apple 首页 order 1（裸根落地 Apple）；Vantage 主题下 Apple 首页 order 2，而 Vantage 的 `admin/dashboard`（`vantage/overview`）order 1 严格胜出；两主题 `header.ut` 增加“已登录 + 裸根 + 落地页不是本主题首页 → JS 重定向”兜底。提交 `493f5ec` 修复守卫模板：用直接插值输出 `location.replace` URL，避免 `json()` 解析非 JSON 的 `build_url` 结果。
- 新增 `anothaDev/luci-app-vantage` 1.5.2：`admin/dashboard` 实时仪表盘、防火墙总览视图替换、rpcd ucode 插件、zh_Hans 简体中文翻译与独立 ACL；`diy-part1.sh`、`configs/rtl9617c.config`、`.github/required-packages.txt` 同步。
- Release：https://github.com/zxl8888888888/RTL9617C/releases/tag/r27-v1.3；固件别名 `mos-<profile>-openclash-Apple-r27-v1.3-{sysupgrade,initramfs}.itb`（20 个）与 `sha256sums-r27-v1.3`，共 47 个资产。
- 校验：10 个镜像均 `DISTRIB_RELEASE='r27-v1.3'`，主题 `1.2.3-r29`、`luci-app-vantage 1.5.2-r1`、`luci-theme-vantage 1.5.1-r2`；`sha256sums` 全部通过；18 个源码型关键文件与提交 `493f5ec` 的 SHA256 一致（`luci-app-vantage` 的 `overview.js`、`model.js` 为构建压缩产物）；10/10 镜像旧主文件（`myos_new.lua` / `myos_liquid.lua` / `myos_history.lua` / `myos_ping` / `myos-history` / `myos-weather`）不存在，v1.2 的旧 JS 兼容别名（`/admin/myos` API、`myos-sampling`、`MYOSLayout`）保留。

## r27-v1.2 变更（2027-01-01）

- 固件版本 `r27-v1.2`；主题 `luci-theme-m-os 1.2.3-r28`，缓存串 `20270101-r28`；Release：https://github.com/zxl8888888888/RTL9617C/releases/tag/r27-v1.2；Actions run [53135471966](https://github.com/zxl8888888888/RTL9617C/actions/runs/53135471966)；提交 `04588df`。
- 修复登录页居中：`.Apple-new .m-auth` → `.Apple-new.m-auth`（`.Apple-new` 与 `.m-auth` 在登录页同一 `<body>` 上，后代选择器不会命中）。
- 兼容旧缓存 JS：`/admin/myos/*` 补齐 12 个数据端点别名；`layout.js` 保留 `window.MYOSLayout=window.APPLELayout`；新增 `myos-sampling` rpcd 脚本与 ACL 别名，旧 JS 的请求不再返回 HTML 或 30s 挂起。
- 视图 JS 缓存防呆：m-os 与 Vantage 的 footer 设置 `L.env.resource_version='20270101-r28'`，此后 `L.require()` 加载的视图/类 JS 都带 `?v=`。
- 品牌收尾：标题、侧栏/登录页 logo、页脚、设备卡 alt、设备信息“主题”字段等显示 Apple；`/luci-static/m-os` 路径与 UCI 主题键 `m_os` 暂保持不变（r27-v1.3 再迁移）。

## r27-v1.1 变更（2027-01-01）

- 将主题与代码中的 `myos` 全部改为 `Apple`、`MYOS` 全部改为 `APPLE`：控制器 / 模型 / rpcd / ACL / 配置 / init 脚本 / 天气数据目录 / JS 全局对象 / localStorage 键 / CSS 类名一并重命名；受影响的 8 个路径同步改名。主路由为 `/admin/Apple`，并保留 `/admin/myos` 兼容入口（同一视图，Vantage 下同样加载 Apple 样式）。
- 首页样式按 zwrt 方案限定到 `.Apple-new` 作用域：`style.css` / `liquid.css` / `refine.css` 的按钮、输入框、弹窗与媒体查询规则均要求位于 `.Apple-new` 内；`layout.js` / `home-mos.js` 的弹窗与拖拽 Ghost 挂载到 `.vt-main`（Vantage）或 `body`（原生主题）。
- 新增 `anothaDev/luci-theme-vantage` **v1.5.1**（本地适配包释放号 2）并接入构建：`diy-part1.sh` 复制 `luci-theme-m-os` 与 `luci-theme-vantage`，`configs/rtl9617c.config` 启用 `luci-theme-vantage`。Vantage 仅在已登录且渲染 `m-os/home-mos` 视图时条件加载 `/luci-static/m-os/{style,liquid,refine}.css` 与 `layout.js`，同步 `data-darkmode` → `data-appearance`，并给该视图的 `<main class="vt-main Apple-new">` 加类；Vantage 自带侧栏与顶栏保留。
- Vantage 的 `30_luci-theme-vantage` 改为只注册、不修改默认主题；`98-prune-themes` / `99-m-os` 保留 `m_os` 与 `Vantage`，默认仍是 m-os。
- 主题升至 `luci-theme-m-os 1.2.3-r27`，静态资源缓存串统一为 `20270101-r27`；`VERSION=r27-v1.1`。
- 兼容例外：保留 `/admin/myos` 路由别名；主题在线更新服务的外部地址仍为 `https://mayebano.shop:8443/myos/`（服务端未迁移，保持更新检查可用）。

## r27-v1.0 变更（2026-12-31）

- 版本命名切换到新模式：**前缀固定 `r27`，首个版本 `r27-v1.0`**；后续升级按 `r27-v1.1`、`r27-v1.2` 递增。
- 移除 r20g-b32 及 r20d–f 的自定义天气搜索代码（`weather_city_search`、`weather_geocode`、`weather_place_rank`、本地 `china-districts.json`、`/etc/config/Apple_weather` 等）。
- **完全采用 `zxl8888888888/zwrt` v4.9 的天气代码**：`/etc/Apple-weather/china_admin_divisions.json`（3306 条，仅 `level=district` 参与搜索，按省/市/区县路径匹配，最多 40 条 + `total`）；保存到 `luci.main.weather_*` 七字段，UI 按省·市·区县显示，旧的市级记录会被忽略。
- 主题升至 `luci-theme-m-os 1.2.3-r26`，静态资源缓存串 `20261231-r26`；保留本主题已有安全缓存路径（不放回 `/tmp/Apple-weather-cache.json`）。

## r20g-b32 变更（2026-12-31）

- 修复 r20f-b31 的行政区划省属 bug：普通地级市（如珠海市）打包时 `province` 误为空串，导致区县结果的 `admin1` 为空。重新生成 `china-districts.json` 并确认 335 城市/2840 区县全部有正确省属（珠海市 3 区 → 广东省；北京 16 区）。
- 主题版本 `luci-theme-m-os 1.2.3-r25`，静态资源缓存串 `20261231-r25`，`VERSION=r20g-b32`。搜索/居中逻辑与 r20f-b31 相同。

## r20f-b31 变更（2026-12-31）

- 城市搜索现在带完整三级行政区：内嵌 `china-districts.json`（335 个城市、2840 个区县及中心坐标，来源 DataV areas_v3），搜索 `北京` 列出 16 个区，搜索 `珠海` 列出香洲区、斗门区、金湾区全部 3 个区；输入 `香洲区`、`北京市朝阳区` 也可直达区县。
- 区县候选排在普通城市候选前；结果上限 12 → 64。数据缺失或读取失败时自动回退到原 Open-Meteo 搜索。
- 主题 `luci-theme-m-os 1.2.3-r24`，静态资源缓存串 `20261231-r24`；`VERSION` 更新为 `r20f-b31`。同时更新搜索说明：输入城市名会列出全部区/县，也可直接输入区县名。

## r20e-b30 变更（2026-12-30）

- 天气手动城市搜索补全三级行政区：保存并使用 Open-Meteo Geocoding 的 `admin2`（地级市）与 `admin3`（区/县），结果候选与侧栏天气按“省 · 市 · 区/县”的层级显示。实测 `珠海市` 返回 `广东 / 珠海市 / 香洲区`；旧缓存若缺行政字段会刷新。
- 城市搜索弹窗显式居中，搜索表单改为居中纵向排列，输入框文字居中；桌面 1440px 与移动 390px 视口均验证。
- 主题 `luci-theme-m-os 1.2.3-r23`，静态资源缓存串 `20261230-r23`；`VERSION` 更新为 `r20e-b30`。

## r20d-b29 变更（2026-12-29）

- 修复天气城市搜索的中文后缀问题：原 `珠海` 只返回山东的村级“珠海”，找不到广东“珠海市”。现在一次搜索同时尝试 `珠海` 与 `珠海市`（有“市”则同时去掉），合并去重并按行政级别/人口排序；`北京市`→`北京` 这类反向也能找到。
- 搜索输入框提示更新为“珠海 / 珠海市”；主题升至 `luci-theme-m-os 1.2.3-r22`，静态资源缓存串 `20261229-r22`。
- `VERSION` 更新为 `r20d-b29`。

## r20c-b28 变更（2026-12-29）

- **天气改为手动选择城市**：已删除 `ipwho.is` / `ipapi.co` 自动定位链路。未保存城市时天气卡显示“请选择城市”，不会请求天气；点击“选择城市”后输入城市名，从 Open-Meteo Geocoding 搜索结果中手动选择具体地点。
- 城市选择保存到新增 UCI 配置 `/etc/config/Apple_weather`（随包 conffiles 保留），天气缓存按经纬度校验并在更换城市时主动失效；旧自动定位缓存不会被错当成新城市的数据。
- **无 Wi-Fi 版本**：继续使用 `has_wifi` 能力判定；PT1500-H01 / H10 不渲染无线网络卡片，“添加 / 隐藏卡片”的无线网络选项同步不列出，布局/拓扑/终端筛选也不再显示无线项。
- `VERSION` 更新为 `r20c-b28`；主题 `luci-theme-m-os 1.2.3-r21`，静态资源缓存串 `20261229-r21`。

## r20b-b27 变更（2026-12-27）

- 对照编译矩阵校验 r20a：7 个带 FXS 的机型均含 `rtl9617c-fxs-sip`（`fxs-sipd` 同一 md5）；3 个无电话口机型无 FXS 包；8 个 Wi-Fi 机型有 WiFi 包，PT1500-H01/H10 无 `wpad`/`rtw89`/`rtl9617c-wfo` 包；10 个机型均无旧 SIM/蜂窝包残留。
- 无 Wi-Fi 的 **PT1500-H01 / PT1500-H10**：主题后端按 board 判定 `has_wifi=false`，不再调用 `network.wireless status` / `iwinfo`，消除状态巡检里的 `network.wireless.status 未获取` 误报；前端同时隐藏无线网络卡片、拓扑无线分支、终端“无线关联”筛选选项和“无线管理”入口。Wi-Fi 机型原样保留。
- `VERSION` 更新为 `r20b-b27`；主题升到 `luci-theme-m-os 1.2.3-r20`（静态资源缓存串 `20261227-r20`）。
- 校验时发现 `89-voip-routes` 作为共享 files 也落在无电话口机型上，虽然只会在 `INTERFACE=voip` 时动作；已加 `fxs-sipd` 可执行文件守卫，避免无语音包机型被误触发。

## r20a 变更（2026-12-26）

- **带电话口的 7 个机型补齐 SIP 语音守护进程 `rtl9617c-fxs-sip`（fxs-sipd）**：PT1500-H10 / PT1570-H10-CU / PT1570-H10-CT / TYFZA1（2.5G·4GE·2.5G-ASIC·4GE-ASIC），在原有 FXS + H.248 包之外加入 rtl9617c-fxs-sip（带 LuCI SIP 配置页）
- 给 fxs-sipd 源码打两个补丁（`patches/rtl9617c-fxs-sip-early-update-ringback.patch`，diy-part2.sh 在 feeds 更新后自动应用）：
  - **early-update**：外呼 CALLING 早期对话收到 UPDATE 时回 200（以前回 481 → 网络回 480，一接通就挂断）
  - **ringback**：183 带 SDP 但 RTP 没来（rtp_rx 1.5s 不增长）→ 回退播放本地 450Hz 回铃音
- 新增 `/etc/hotplug.d/iface/89-voip-routes`：voip 接口 up 时按 DHCP 网关加 `192.168.200.1/32` 与 `119.146.103.0/24` 路由
- 版本号 `r20a`

## 快速开始

### 平时编固件

本分支默认由**手动触发**运行（不随 push 自动构建，避免重复烧缓存/时长）：

1. 打开仓库的 **Actions** 页面，左侧选 **RTL9617C OpenWrt Builder**
2. 点 **Run workflow**，核对参数（仓库默认分支 `build-pt1570`）：
   - **source**：默认 `crysister/rtl9617c-immortalwrt`（也可选 `lyq1996/rtl9617c-openwrt` 或 `fork`）
   - **source_repo**：可选的自定义源码仓库 URL；填了就覆盖 `source` 且自动按 `fork` 语义处理（`branch=auto` 取 `refactor`）。`fork` 留空时默认仍是 `https://github.com/jsntit/rtl9617c-openwrt`
   - **branch**：默认 `auto`（`crysister` → `master`，`lyq1996`/`fork` → `refactor`；填了 `source_repo` 按 fork 取 `refactor`），若自定义仓库默认分支不是 `refactor`，需手填覆盖
   - **soc**：`rtl9617c`
   - **profile**：下拉选机型；选 `all` = 所选源码支持的全部机型一起编
   - **profile_custom**：一般留空；需要临时覆盖上面的选择时填写，当前仍需属于 workflow 的 `ALLOWED` 列表（上游新增机型要同步更新 workflow 选项与 `ALLOWED`）
   - **config_file**：`auto`（自动加载 `configs/rtl9617c.config`）
   - **reuse_toolchain**：`true`（默认）= 命中缓存跳过工具链；`false` = 强制重编工具链
3. 跑完后在 **Releases** 里下载 `sysupgrade.itb` / `-recovery.itb`，或在本轮 Actions 页面底部下载 Artifacts

### 想单独先把工具链编好

1. Actions 页面左侧选 **Toolchain Builder**
2. 点 **Run workflow**（在默认分支 `build-pt1570` 上运行，缓存可被全仓库所有分支共享）：
   - **source_repo / source / branch**：与固件构建保持一致（`source_repo` 留空即可；`branch` 保持 `auto` 即可按 `source` 自动匹配）
   - **soc**：`rtl9617c`
   - **force_rebuild**：`false`（默认）= 已有缓存则跳过；`true` = 强制重编
3. 编完缓存就存好了，之后跑 **RTL9617C OpenWrt Builder** 会自动命中

---

## 支持机型表

均采用 `rtl9617c/generic` + `PER_DEVICE_ROOTFS=y`，构建系统会按机型自动合入 `target/linux/rtl9617c/image/Makefile` 中定义的专属驱动包：

| `profile` | 型号 | 硬件与专属包说明 |
|---|---|---|
| `youhua_pt1500_h10_2p5g` | 友华 Youhua PT1500-H10 (2.5G) | 10G PON + 2.5G 口 + **原生 ARM64 FXS 电话口**（`image/Makefile` + `diy-part1.sh` 按机型并入 `kmod-sound-core`、FXS 驱动/工具、LuCI 中文包与 H.248/SIP 语音网关；无 WiFi） |
| `youhua_pt1500_h01_2p5g` | 友华 Youhua PT1500-H01 (2.5G) | 10G PON + 2.5G 口，无电话口、无 WiFi 精简版 |
| `youhua_pt1570_h10_cu_2p5g` | 友华 Youhua PT1570-H10-CU (2.5G) | 10G PON + 2.5G 口 + **Wi-Fi 6 WFO 硬件加速** + **原生 ARM64 FXS 电话口**（WiFi 与 FXS 包由 `image/Makefile` 按机型并入） |
| `youhua_pt1570_h10_ct_2p5g` | 友华 Youhua PT1570-H10-CT (2.5G) | 10G PON + 2.5G 口 + **Wi-Fi 6 WFO 硬件加速** + **原生 ARM64 FXS 电话口**（WiFi 与 FXS 包由 `image/Makefile` 按机型并入） |
| `tianyi_tyfza1_2p5g` | 天邑 Tianyi TYFZA1 (2.5G) | 10G PON + 2.5G 口 + **Wi-Fi 6 WFO 硬件加速** + **原生 ARM64 FXS 电话口与 H.248/SIP 语音网关** + **FTTR**（WiFi/FXS/FTTR 包按机型并入；FXS 扩展包与 FTTR 包由 `diy-part1.sh` 注入；与复古 56k 拨号包互斥） |
| `tianyi_tyfca1_2p5g` | 天邑 Tianyi TYFCA1 (2.5G) | 2026-12 新增机型，RTL9607DM GPON ONT + 2.5G 口 + Wi-Fi 6；SPI-NAND 仅 IO0/IO1 接线、PON 激光使能走 switch GPIO 139 |
| `youhua_pt1570_r10_4ge` | 友华 Youhua PT1570-R10 (4GE) | 10G PON + 4 个千兆网口 + **Wi-Fi 6 WFO 硬件加速**，无电话口 |
| `tianyi_tyfza1_4ge` | 天邑 Tianyi TYFZA1 (4GE FPGA) | 4GE 版 TYFZA1，Wi-Fi 6 WFO + FXS/H.248/SIP + FTTR |
| `tianyi_tyfza1_2p5g_asic` | 天邑 Tianyi TYFZA1 (2.5G ASIC) | ASIC / UMM1001M 版 TYFZA1，Wi-Fi 6 WFO + FXS/H.248/SIP + FTTR |
| `tianyi_tyfza1_4ge_asic` | 天邑 Tianyi TYFZA1 (4GE ASIC) | 4GE ASIC / UMM1001M 版 TYFZA1，Wi-Fi 6 WFO + FXS/H.248/SIP + FTTR |
| `all` | 以上全部机型 | 一次编译所选源码支持的全部 RTL9617C 机型 |

> 注：2026-12 上游两边机型表已对齐，以上 10 款在 `lyq1996/rtl9617c-openwrt` 与 `crysister/rtl9617c-immortalwrt` 均有定义，不再区分源码限制。`fork` 源码不做机型限制，请自行确认设备表。

> **功能包按机型裁剪**：WiFi（`wpad-mbedtls` + `kmod-rtw89-*` + `kmod-rtl9617c-wfo`）只进带无线的机型；FXS 电话（`kmod-sound-core` + FXS 驱动/工具 + H.248 + SIP（`rtl9617c-fxs-sip`）+ LuCI）只进带电话口的机型；FTTR（`openwrt-fttr` + `luci-app-fttr` + `kmod-tyfza1-cane-fpga`）只进天邑 TYFZA1 四款机型。由 `image/Makefile` 的 `DEVICE_PACKAGES` 控制，`diy-part1.sh` 负责补齐 FXS 扩展包和 FTTR 包并做分组自检。

---

## 内置能力与插件

### 1. RTL9617C 原生硬件栈（来自主仓与 `feeds/rtl9617c`）

- **10G-PON 原生协议栈**：`rtl9617c-pon-control`（C11 + Rust OMCI/OAM）+ `luci-app-rtl9617c-pon`（光功率 DDMI 遥测、LOID/SN 认证、CPU 调频、IPTV & 组播页）
- **双核 800 MHz PE0/PE1 协处理器卸载**：`rtl9617c-pe-offload` + `luci-app-rtl9617c-pe`（FQ-CoDel / IPSec ESP / SRv6 / IPTV 组播硬件直发 / 闲时自动关钟省电）
- **智能硬件流控与首包 DPI（v2）**：`luci-app-rtl9617c-qos-v2`（TLS/QUIC SNI 首包识别、8-VoQ 硬件队列、POL2 硬件限速与流量审计；与 v1 `luci-app-rtl9617c-qos` 互斥）
- **硬件转发与网络基础**：L2/L3 FE 流表卸载（`kmod-nf-flow`、`kmod-nft-offload`、`kmod-nft-bridge`、`kmod-nft-tproxy`；由 `kmod-nft-offload` 打开 `CONFIG_NF_FLOW_TABLE_INET` / `CONFIG_NFT_FLOW_OFFLOAD`，内核 `CONFIG_NETFILTER_FAMILY_BRIDGE=y`）、`kmod-wireguard`、`kmod-tcp-bbr`、`kmod-sched-cake`
- **状态页温度挂件**：`luci-app-rtl9617c-status-temp`（来自 `rtl9617c_toys` feed），在 LuCI「状态 → 总览」插入 SoC 温度行；若 `autocore` / `tempinfo` 已显示温度会自动去重，无需给 `feeds/luci` 打补丁。上游已弃用旧的 `apply-luci-patches.sh` 方案。

### 2. 附加插件组合

| 组件 | 本体 / 关键依赖 | 来源说明 |
|---|---|---|
| `luci-theme-m-os` | `luci-base`、`luci-compat`、`rpcd-mod-luci`、`curl`、`flock` 等 | 本仓库 `package/luci-theme-m-os`，默认主题（显示名 Apple，路径仍为 m-os；bootstrap / argon 均禁用） |
| `luci-theme-vantage` | `luci-base` | 本仓库 `package/luci-theme-vantage`（`anothaDev/luci-theme-vantage` 1.5.1，本地释放号 2）；保留 Vantage 侧栏/顶栏，仅 Apple 首页按条件加载 Apple 样式与 `layout.js` |
| `luci-app-vantage` | `luci-base`、`rpcd`、`rpcd-mod-iwinfo`、`rpcd-mod-ucode`、`ucode-mod-*` | 本仓库 `package/luci-app-vantage`（`anothaDev/luci-app-vantage` 1.5.2）；Vantage 仪表盘、防火墙总览与中文翻译（`luci-i18n-vantage-zh-cn`） |
| `luci-app-openclash` | `dnsmasq-full`、`ruby`、`ruby-yaml`、`bash`、`unzip` | `vernesong/OpenClash`（`diy-part1.sh` 的 `ADD_OPENCLASH=true` 克隆到 `package/custom/`） |
| `luci-app-frpc` | `frpc` | 官方 OpenWrt `luci` / `packages` feed |
| `luci-app-upnp` | `miniupnpd` | 官方 OpenWrt `luci` / `packages` feed |

> ZeroTier 已从本分支移除（`required-packages.txt` 中显式要求 `!zerotier` / `!luci-app-zerotier` 防误装）。

> **r16c 已移除 OAF 家长控制**（`appfilter` / `kmod-oaf` / `luci-app-oaf` / `oaf-feature`）。实机取证确认 OAF 会破坏转发面：WAN1 优先时 `accept_to_wan` 链的 `ct state invalid` 丢包占转发包 57%，且 `lan1` 发包量是 `pon0` 收包量的 6~14 倍（内部重复发包）；卸载 OAF 后两项分别归 0 与 0.991。其 `fwx.config` 的 `disable_hnat=1` 还会每次开机把 `flow_offloading` / `flow_offloading_hw` / `fullcone` 写为 0，抹掉硬件流卸载。
>
> 同时新增 `files/etc/uci-defaults/97-rtl9617c-flow-offload`：上游 `firewall.config` 的 `config defaults` 里没有这三个选项，fw4 默认全为 0，故固件首次启动时显式开启。PT1500-H01 实测开启后 FE 引擎 `bindings=5 flows=226 installs=748 rejected=0`，60 秒 `invalid` 丢包 +1，下行比值 0.989，CPU 95% idle。

> **r16d 已用 OpenClash 替换 OpenWrt-nikki**。移除 `nikki` / `luci-app-nikki` / `luci-i18n-nikki-zh-cn` / `mihomo-meta` / `yq` 及 `nikkinikki-org/OpenWrt-nikki` feed，同时删除 `scripts/patch_nikki_load.py` 与 `diy-part2.sh` 里针对 `luci.nikki` 的版本查询加速补丁（该段是硬校验，保留会导致构建 `exit 1`）。新增 `vernesong/OpenClash`（`ADD_OPENCLASH=true`，克隆到 `package/custom/luci-app-openclash`）。
>
> **必须注意的依赖冲突**：`luci-app-openclash` 的 Makefile 硬依赖 `+dnsmasq-full`，而本仓库原先为规避上游 `9bde4ee` 的 dnsmasq-full / odhcpd IPv6 抢端口问题，显式 `# CONFIG_PACKAGE_dnsmasq-full is not set` 并用普通 `dnsmasq`。r16d 改为启用 `dnsmasq-full`（它声明 `PROVIDES:=dnsmasq`，会自动顶掉普通 dnsmasq，两者不能同时 `=y`），并开 `dnsmasq_full_nftset`（firewall4 下的推荐组合）。**若刷机后 IPv6 异常，把 odhcpd 的 dhcpv6/ra 关掉，改由 dnsmasq-full 承担。**
>
> OpenClash 另需 `ruby` / `ruby-yaml` / `bash` / `unzip`（r16c 固件里都没有，本次新增）。它**不随包内置 clash 内核**，首次在 LuCI 启用时由 `/usr/share/openclash/openclash_core.sh` 联网下载。

> **r16e 按评审意见整改**（主题 1.2.3-r17）：
> - 工具链缓存是否命中改由 `actions/cache/restore` 的 `cache-hit` 判断，不再用无 ref 的 REST 列表；`force_rebuild` 清理缓存时加 `ref=${GITHUB_REF}` 并精确匹配 key/ref，避免误删其他分支。
> - 主题缓存从可预测 `/tmp` 文件迁入 root 所有、0700 的 `/var/run/luci-theme-m-os/`，用 `lstat` 校验 owner/type 与 0600 临时文件原子替换；主题安装锁也迁至该目录。
> - 删除 SIM 云端名称查询的 RPC、缓存、首页自动/手动触发以及 `nradio_crypto` / `Apple_nradio_app_crypto` 调用，不再向第三方发送 ICCID；本地 SIM 槽位只读展示保留。
> - 删除不存在的产品图 / 登录视频映射及 `ultra-media.js`，产品区使用随包 `brand.png`。
> - 两个 workflow 新增 `source_repo` 输入作为自定义源码 URL；`fork` 留空时仍默认旧 jsntit 镜像。主题 README 按 1.2.3-r17 重写版本记录。
> - 随上游 target 改名，r16e 产物文件名为 `openwrt-taurus-generic-…`，不再用 `openwrt-rtl9617c-generic-…`。

> **r17 彻底删除主题蜂窝网络功能**：`home-mos.js` 不再创建 `modems` 卡片，`layout.js` 的默认布局、手机布局、迁移默认和 `labels` 都不再包含 `modems`，因此“布局与性能 → 添加 / 隐藏卡片”不会再出现“蜂窝网络”。同时移除蜂窝信号刷新、QModem/蜂窝缓存读取、`modem_refresh` 路由与 `Apple-sampling` 的 `signals` 方法及相关 ACL；主题版本 1.2.3-r18。

### 3. IPTV 与组播说明

- **已自带**：内核 `rtl9617c-fe` 硬件组播转发、PE 协处理器 IPTV 组播直发、`luci-app-rtl9617c-pon` 内置「IPTV & 组播」页面（查看 OLT 组播通道、开关网桥 IGMP snooping / querier），以及随 `files/` 打入固件的 `/www/iptv.m3u8`（访问 `http://192.168.1.1/iptv.m3u8`）。
- **IPTV v2 融合套件**：`luci-app-rtl9617c-iptv-v2`（上游 2026-12-10 新增）集成 PE 0-CPU M2U 多播保活 + `rtl9617c-iptv-msd`（FCC 快速换台 / RTSP 转 HTTP 单播）+ `rtp2httpd`（FCC/RTSP HTTP 单播后端）。r19 起恢复默认 `WITH_RTP2HTTPD=y`：`rtp2httpd` 已由两棵源码树共用的 `crysister/rtl9617c-packages` feed（`net/rtp2httpd`）提供，不再依赖 ImmortalWrt 专属 packages feed；`WITH_UDPXY` 显式关闭。
- **未默认预装**：不包含 `udpxy` / `luci-app-udpxy` 和 `igmpproxy`；如有需要可在 `configs/rtl9617c.config` 中追加对应包（官方 OpenWrt feeds 均有提供）。

---

## 目录说明

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | **固件构建**（拉源码 → `diy-part1.sh` → feeds 与 submodule → 配置 → 校验关键包 → 工具链/下载缓存 → 编译 → 发布 Release） |
| `.github/workflows/toolchain-builder.yml` | **工具链构建**（只编 `tools/` + 工具链并存缓存） |
| `.github/workflows/update-checker.yml` | 两个上游提交定时巡检（每 6 小时检查，只发 Summary 提醒，不自动触发构建） |
| `.github/actions/build-env/action.yml` | 宿主机编译环境准备（apt 依赖 + `clang`/`lld`/`llvm` + Rust `aarch64-unknown-linux-musl` + 时区 + `/workdir`） |
| `.github/scripts/toolchain-fingerprint.sh` | **工具链指纹算法**，两个构建 workflow 共用（含 GCC/binutils/libc/ARCH/CPU/SUFFIX 等） |
| `.github/scripts/repair-toolchain-timestamps.sh` | 恢复工具链缓存后的时间戳修正，两个构建 workflow 共用 |
| `.github/required-packages.txt` | `defconfig` 后的必选包与禁装包（`!` 前缀）硬校验清单 |
| `校验语音包覆盖 (profiles.json)`（`openwrt-builder.yml` 编译后 step） | 断言 7 个带电话口机型的 `device_packages` 含完整 FXS+SIP 包（含 `rtl9617c-fxs-sip`）、3 个无电话口机型不带 FXS 包（单机型构建只验当前机型） |
| `configs/rtl9617c.config` | RTL9617C 基准配置（公共套件 + 中文 LuCI + 附加插件组合） |
| `diy-part1.sh` | 复制本地 m-os、Vantage 主题与 Vantage 仪表盘包到 `package/`、克隆 OpenClash 到 `package/custom/`、追加 FTTR feeds；修正 `image/Makefile` 并按机型注入 FXS / FTTR 功能包 |
| `VERSION` | 固件版本号唯一来源（当前 `r27-v1.3`），workflow tag 与 `diy-part2.sh` 共同读取 |
| `diy-part2.sh` | 移除 bootstrap 依赖、映射 m-os 主题名、读取 `VERSION` 注入 `include/version.mk`、设置默认时区 `Asia/Shanghai`、校验 `files/www/iptv.m3u8` |
| `files/www/iptv.m3u8` | 自定义 IPTV 直播列表，打包至固件 `/www/iptv.m3u8` |

---

## 客制化与编译依赖注意点

### 1. 默认值策略（`diy-part2.sh`）

| 项目 | 行为 |
|---|---|
| 时区 | 修改 `config_generate` 的 `set system.@system[-1].timezone/zonename` 为 **Asia/Shanghai (`CST-8`)** 并强制校验 |
| IPTV 列表 | 校验并带入 `/www/iptv.m3u8` |
| 固件版本号 | 从仓库根 `VERSION` 读取，由 `diy-part2.sh` 注入 `include/version.mk`（当前 `DISTRIB_RELEASE='r27-v1.3'`，tag 也由该文件生成） |
| 默认 LAN / 主机名 | 保持上游默认（`192.168.1.1` / `OpenWrt`） |
| CPU 默认频率 | 遵循上游首启脚本默认锁定 **1000 MHz**（稳定性优先，可在 LuCI 中按需调整 OPP 档位） |

### 2. RTL9617C 专属宿主机工具链依赖（已在 `build-env` 自动配置）

- **Rust `cargo` + `aarch64-unknown-linux-musl`**：`rtl9617c-pon-control` 编译原生 Rust OMCI 库所需。
- **`clang` + `lld` + `llvm`**：`rtl9617c-wfo-firmware` 每次构建从源码实时编译 Taroko MIPS32 无线卸载固件 `pe-radio.bin` 所需。

### 3. 缓存机制

- **工具链缓存（`toolchain-v3-<fingerprint>`）**：缓存 `staging_dir/host`、`staging_dir/toolchain-*`、`build_dir/toolchain-*`、`build_dir/host` 四块目录，并在恢复后将戳记统一推进到未来 6 小时，确保命中后真正跳过 tools 与工具链编译（省 20~40 分钟）。
- **下载缓存（`dl-<hash>`）**：只对 `.config` 中非注释生效行做 `LC_ALL=C sort | md5sum` 计算 key，避免 feeds 包增删导致缓存频繁失效；清理残缺文件限定在 `dl/` 顶层，避免误删 `dl/go-mod-cache/`。

---

## 关联仓库

- [jsntit/Actions-OpenWrt-Pon](https://github.com/jsntit/Actions-OpenWrt-Pon) —— Airoha AN7581 / AN7583（`pbs05/ponwrt`）独立编译仓库

## 致谢

- [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt) —— RTL9617C 原生 Linux 6.18 OpenWrt 主树
- [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages) —— RTL9617C 全栈硬件卸载、PON/PE/QoS-v2/FXS（含 H.248/SIP 语音网关）/WFO/FTTR 软件包源
- [LazuliKao/openwrt-fttr](https://github.com/LazuliKao/openwrt-fttr/tree/main) —— TYFZA1 Rust FTTR 后端 + Cane 2.5G FPGA 驱动（`main`，TYFZA1 优化已合入）
- [crysister/luci-app-rtl9617c-fttr](https://github.com/crysister/luci-app-rtl9617c-fttr/tree/package) —— 配套 FTTR LuCI 控制中心
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions workflow 模板

## License

[MIT](./LICENSE)
