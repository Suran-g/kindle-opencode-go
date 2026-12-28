# kindle-opencode-go

[English](README.md) | 简体中文

一个在越狱 **Kindle KT3**（Kindle 8th generation，600×800）上运行
**KUAL 20240104** 的 **OpenCode Go 额度 + 时钟** 横向看板。

看板**完全在 Kindle 本机生成**：直接请求 OpenCode Go 官方额度接口，用 8×8
点阵字绘制 800×600 位图，转成 8-bit PNG，再用 `eips` 显示。不需要笔记本、
NAS、软路由或 OpenCode 本地数据库。

![NORMAL 看板](docs/images/dashboard-normal.png)

![INVERT 看板](docs/images/dashboard-invert.png)

> 截图使用 demo 数据。设备上图像会旋转 90° 成 600×800；使用时把 Kindle
> 横过来。

## 功能

- 官方 OpenCode Go 额度接口：
  `GET https://opencode.ai/inference/go/v1/usage`
- 5 小时 / 每周 / 每月剩余额度
- 大号时钟、日期、电量 / Wi-Fi 状态
- 800×600 横屏 CLI 布局，本机渲染
- NORMAL / INVERT 两种颜色模式
- CLI 进度条 `[##########----------]` 或原来的实心进度条
- 右上角隐藏设置页（横屏）
- kiosk 模式：停掉 `lab126_gui`，另起独立 dropbear，占用 2223 端口
- 平时局部刷新；切换样式/进度条后全刷；定期全刷清残影
- 接口失败时使用缓存额度并显示 `STALE`
- 图片里不含 API key；不读 OpenCode 本地数据库

## 环境要求

- 已越狱的 Kindle KT3 / Kindle 8th generation
- KUAL 20240104（Booklet 版）
- 已安装 KOReader（使用它的 dropbear SSH，kiosk 模式需要）
- `n31_kte` KUAL 扩展（提供 ARM ImageMagick `convert`）
- Kindle 系统工具：`eips`、`awk`、`curl`、`evtest`、`script`
- 安装时 Kindle 和电脑在同一局域网

实测环境：

```text
Kindle KT3, firmware 5.16.2.1.1
KUAL 20240104
KOReader dropbear SSH on 2222
ImageMagick 6.9.5 `convert` at /mnt/us/extensions/n31_kte/convert
```

## 安装

把扩展目录复制到 Kindle：

```sh
scp -P 2222 -i ~/.ssh/id_ed25519 -r kindle-token/. \
  root@<KINDLE_IP>:/mnt/us/extensions/kindle-token/
ssh -p 2222 root@<KINDLE_IP> 'rm -f /var/tmp/KUAL.cache'
```

然后从示例创建真实配置：

```sh
ssh -p 2222 root@<KINDLE_IP>
cd /mnt/us/extensions/kindle-token
cp etc/config.env.example etc/config.env
cp etc/secrets.env.example etc/secrets.env
vi etc/config.env
vi etc/secrets.env
```

`etc/secrets.env` 只放：

```sh
OPENCODE_GO_API_KEY="<YOUR_GO_API_KEY>"
```

请使用 OpenCode Go 的 **personal** 或 **service-account** API key。不要把组织
Admin key 或长期 OAuth token 放在这里。

`etc/config.env` 默认值：

```sh
TZ_OFFSET="UTC-8"          # POSIX 符号相反：UTC-8 = UTC+8
LOCAL_STYLE="normal"       # normal | invert
BAR_STYLE="cli"            # cli | solid
REFRESH_INTERVAL=60
FULL_REFRESH_EVERY=30
RUN_MINUTES=0              # 0 = 常亮；10 = 测试
STOP_FRAMEWORK=1           # kiosk 模式
KIOSK_SSH_PORT=2223
DROPBEAR_BIN="/mnt/us/koreader/dropbear"
```

打开 KUAL，点 **OpenCode Go → Start dashboard (kiosk)**。KUAL 会退出，
`lab126_gui` 会停止，看板出现，并另起一个独立 dropbear 监听 **2223**。

## KUAL 菜单

```text
OpenCode Go
  Start dashboard (kiosk)
  Refresh now
  Stop / restore Kindle
  Show status
```

`Start dashboard (kiosk)` 默认使用 `RUN_MINUTES=0` 常亮。要短时间测试，把
`etc/config.env` 的 `RUN_MINUTES` 改成 `10`。

## 使用

### 隐藏设置页

看板显示时，把 Kindle 保持**横屏**，点**右上角**。隐藏设置页会打开：

```text
EXIT DASHBOARD
STYLE NORMAL      STYLE INVERT
BAR: CLI          BAR: SOLID
CLOSE
```

- `EXIT DASHBOARD`：停止 loop，恢复 `lab126_gui`
- `STYLE ...`：切换黑底/白底，并触发 3 次全屏 GC16 清理
- `BAR ...`：切换终端字符条/实心条，同样触发清理
- `CLOSE`：返回看板

设置会写回 `etc/config.env`。

### 停止 / 重启

在设置页点 `EXIT DASHBOARD`。

或者 SSH：

```sh
ssh -p 2223 root@<KINDLE_IP> \
  '/bin/sh /mnt/us/extensions/kindle-token/bin/stop.sh'
```

`stop.sh` 会杀掉 loop、清屏、恢复 `lab126_gui`，并保留 2223 的 dropbear
供下次管理。

重新启动：

- KUAL → `OpenCode Go → Start dashboard (kiosk)`，或
- SSH 2223：

```sh
ssh -p 2223 root@<KINDLE_IP> \
  '/bin/sh /mnt/us/extensions/kindle-token/bin/start.sh'
```

看板没运行时 2223 不在；用 KOReader 的 2222 SSH 或 KUAL。

## 刷新逻辑

- 平时每 **60 秒** 更新一次，使用 **GL16 局部刷新**（不闪、不全屏 GC16），
  时钟会正常走，额度变化也会更新。
- 每 **30 次**局部刷新（默认节奏下约 30 分钟），执行一次 **GC16 全刷**
  清残影。
- 切换 `STYLE` 或 `BAR` 后，连续做 **3 次全屏 GC16** 刷新。
- KT3 上一次本地渲染约 **15–18 秒**；loop 按开始时间计间隔，所以实际约每
  一分钟一次。
- 接口失败时，复用上一次成功的额度，时钟仍更新，状态显示 `STALE`；看板
  不会停止。

时间来自额度接口响应的 HTTP `Date` 头。接口长时间不可用时，Kindle 时钟
可能漂移。

## API key 安全

- key 放在 Kindle 的
  `/mnt/us/extensions/kindle-token/etc/secrets.env`。
- `/mnt/us` 是 FAT，Unix 权限基本无效。请使用可撤销的 Go key，设备丢失时
  及时撤销。
- key 不会进入 PNG、日志或本仓库。
- `etc/config.env`、`etc/secrets.env` 已在 `.gitignore`。
- 不要在 `secrets.env` 里放组织 Admin key 或 OAuth access/refresh token；
  Go key 足够调用额度接口。

## 工作原理

```text
OpenCode Go 官方额度接口
  GET https://opencode.ai/inference/go/v1/usage
  Authorization: Bearer <OPENCODE_GO_API_KEY>
        │
        ▼
local_render.sh
  ├─ curl + HTTP Date 校准时钟
  ├─ 解析已用百分比 -> 剩余百分比
  ├─ dash.awk -> 800×600 PBM
  └─ n31_kte/convert -> 600×800 8-bit PNG
        │
        ▼
eips -g /tmp/kindle-token-dash.png
  ├─ 平时 gl16 局部刷新
  ├─ 每第 30 次 gc16 -f 全刷
  └─ 设置切换后 gc16 -f ×3
```

看板是纯位图，没有 HTML、CSS 或浏览器。

## 项目结构

```text
.
├── README.md
├── README.zh-CN.md
├── LICENSE
├── THIRD_PARTY.md
├── .gitignore
├── docs/
│   └── images/
│       ├── dashboard-normal.png
│       ├── dashboard-invert.png
│       └── settings.png
└── kindle-token/
    ├── config.xml
    ├── menu.json
    ├── bin/
    │   ├── dash.awk
    │   ├── settings.awk
    │   ├── touch.awk
    │   ├── pidutil.sh
    │   ├── local_render.sh
    │   ├── start.sh
    │   ├── stop.sh
    │   ├── loop.sh
    │   ├── refresh.sh
    │   ├── show_settings.sh
    │   ├── settings_action.sh
    │   ├── touchd.sh
    │   └── status.sh
    ├── etc/
    │   ├── config.env.example
    │   └── secrets.env.example
    └── fonts/
        └── font8x8.txt
```

`kindle-token/` 是设备上的目录名，KUAL 和所有绝对路径都用它。GitHub 仓库名
是 `kindle-opencode-go`；设备路径保持
`/mnt/us/extensions/kindle-token/`。

## 自定义

布局是 `kindle-token/bin/dash.awk` 里的普通像素坐标：

```awk
text(26, 64, time, 14, 1)       # 大时间
text(28, 190, date, 2, 1)
label_value(250, "5-HOUR", roll_left, roll_reset)
label_value(330, "WEEKLY", week_left, week_reset)
label_value(410, "MONTHLY", month_left, month_reset)
```

进度条：

```awk
bar(160, y, 380, 28, left)
```

`BAR_STYLE=cli` 输出 `[##########----------]`；`BAR_STYLE=solid` 输出原来的
实心矩形。

设置页在 `settings.awk`，触摸热区在 `touch.awk`。移动设置页按钮时必须**同时**
修改这两个文件，否则点不准。

不接 Kindle 的本地预览：

```sh
awk -v fontfile=kindle-token/fonts/font8x8.txt \
    -v time='12:34' -v date='2026-12-08 TUE' \
    -v roll_left=72 -v week_left=45 -v month_left=30 \
    -v roll_reset='12-08 18:00' -v week_reset='12-14 00:00' \
    -v month_reset='12-21 09:00' -v status='OK' \
    -v lat='0.8s' -v batt='100%' -v wifi='OK' \
    -v invert=0 -v bar_style=cli \
    -f kindle-token/bin/dash.awk > /tmp/dash.pbm

python3 -c "from PIL import Image; Image.open('/tmp/dash.pbm').save('/tmp/dash.png')"
```

## 故障排查

**KUAL 里没有 OpenCode Go**

- 检查 `config.xml`、`menu.json` 是 LF/UTF-8。
- 删掉 `/var/tmp/KUAL.cache`，关闭再打开 KUAL。
- 确认扩展在 `/mnt/us/extensions/kindle-token/`。

**点 Start dashboard 没反应**

- 看 `/mnt/us/extensions/kindle-token/var/dashboard.log`。
- 看 `/var/tmp/KUAL.log` 里 KUAL action 的错误。
- 确认 `/bin/sh`、`awk`、`curl`、`evtest`、`script`、`eips`、
  `n31_kte/convert` 都存在。
- 如果 `/mnt/us/koreader/settings/SSH/authorized_keys` 不存在，`start.sh`
  会故意保持 `lab126_gui` 运行，避免把设备锁死。先加公钥再启动。

**2223 拒绝连接**

- 看板没运行，或没进入 kiosk 模式。
- 用 KOReader 的 2222，或从 KUAL 重新启动。
- `stop.sh` 会恢复 Kindle 界面并保留 2223；`start.sh` 会重新启动它。

**看板显示 `STALE`**

- 官方接口失败；上次额度被缓存，时钟仍更新。
- 检查 Wi-Fi 和 key。`401` = key 错误；`403` = 没有 Go 订阅/权限。
- 确认 `secrets.env` 变量名严格是 `OPENCODE_GO_API_KEY`。

**样式/进度条切换不生效**

- 设置页会写 `LOCAL_STYLE` / `BAR_STYLE` 到 `etc/config.env`。
- 切换会重新渲染并做 3 次 GC16 清理，等约 20 秒。
- 检查 `var/dashboard.log` 的 `settings style=...` / `settings bar=...`。

**残影**

- 默认每 30 次局部刷新做一次 GC16 全刷。
- 可以把 `FULL_REFRESH_EVERY` 调小（例如 15）增加全刷频率。
- 每次样式/进度条切换已做 3 次全刷。

**设置页点不准**

- 保持横屏；触摸映射按横屏布局。
- `touch.awk` 的坐标必须和 `settings.awk` 按钮一致。
- `var/touch-taps.log` 会记录每次点击的 `mode lx ly`。

**图片转换失败**

- 确认 `/mnt/us/extensions/n31_kte/convert` 存在且可执行。
- 设备需要 `n31_kte` 扩展；`eips` 只接受 8-bit PNG。
- 看 `var/dashboard.log` 的 `convert failed`。

## 限制

- KT3 的 FBInk 不能用 framebuffer 旋转（`canRotate=0`）；横屏靠软件旋转图片，
  需要把设备横过来。
- kiosk 模式会停 `lab126_gui`，看板运行时 Kindle 不能当阅读器使用。
- KT3 本地渲染 CPU 开销较大，一次约 15–18 秒。
- 只有一种 FULL 布局；没有 HUD/MINIMAL。可切换的是颜色（NORMAL/INVERT）和
  进度条（CLI/SOLID）。
- OpenCode Go 额度接口是官方接口，但返回结构可能变化；失败时缓存会保留上次
  数值。
- API key 在 FAT 分区，物理接触设备可能读到；请使用可撤销的 key。

## 致谢

- 8×8 点阵字体：`font8x8` by Daniel Hepper，public domain，基于
  Marcel Sondaar / IBM VGA。
- KUAL、KOReader、`n31_kte`、ImageMagick、`eips`、`evtest`、`script` 是外部
  项目；见 `THIRD_PARTY.md`。

## License

MIT。见 [LICENSE](LICENSE)。
