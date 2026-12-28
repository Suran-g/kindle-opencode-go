# kindle-opencode-go

English | [简体中文](README.zh-CN.md)

OpenCode Go quota + clock dashboard for a jailbroken **Kindle KT3** (Kindle 8th
generation, 600×800) running **KUAL 20240104**.

The dashboard is generated **on the Kindle itself**: it calls the official
OpenCode Go usage endpoint, draws an 800×600 bitmap with an 8×8 font, converts
it to an 8-bit PNG, and displays it with `eips`. No laptop, NAS, or OpenCode
database is required.

![NORMAL dashboard](docs/images/dashboard-normal.png)

![INVERT dashboard](docs/images/dashboard-invert.png)

> Screenshots use demo data. On the device the image is rotated 90° to
> 600×800; turn the Kindle sideways.

## Features

- Official OpenCode Go usage endpoint:
  `GET https://opencode.ai/inference/go/v1/usage`
- 5-hour / weekly / monthly remaining quota
- Large clock and date; battery / Wi-Fi status
- Landscape 800×600 CLI layout, rendered locally
- NORMAL / INVERT color modes
- CLI progress bar `[##########----------]` or the original solid bar
- Hidden settings page in the top-right corner (landscape)
- Kiosk mode: stops `lab126_gui`, keeps an independent dropbear on port 2223
- Partial e-ink refresh normally; full refresh after style/bar switches and
  periodically to clear ghosting
- Cached quota fallback with `STALE` status when the API is unavailable
- No API key in the dashboard image; no OpenCode local database

## Requirements

- Jailbroken Kindle KT3 / Kindle 8th generation
- KUAL 20240104 (Booklet build)
- KOReader installed (for its dropbear SSH server, used by kiosk mode)
- `n31_kte` KUAL extension (provides the ARM ImageMagick `convert` binary)
- Kindle system tools: `eips`, `awk`, `curl`, `evtest`, `script`
- The target Kindle is on the same LAN as your computer for installation

The tested environment:

```text
Kindle KT3, firmware 5.16.2.1.1
KUAL 20240104
KOReader dropbear SSH on 2222
ImageMagick 6.9.5 `convert` at /mnt/us/extensions/n31_kte/convert
```

## Install

Copy the extension directory to the Kindle:

```sh
scp -P 2222 -i ~/.ssh/id_ed25519 -r kindle-token/. \
  root@<KINDLE_IP>:/mnt/us/extensions/kindle-token/
ssh -p 2222 root@<KINDLE_IP> 'rm -f /var/tmp/KUAL.cache'
```

Then create the real configuration from the example:

```sh
ssh -p 2222 root@<KINDLE_IP>
cd /mnt/us/extensions/kindle-token
cp etc/config.env.example etc/config.env
cp etc/secrets.env.example etc/secrets.env
vi etc/config.env
vi etc/secrets.env
```

`etc/secrets.env` only contains:

```sh
OPENCODE_GO_API_KEY="<YOUR_GO_API_KEY>"
```

Use an OpenCode Go **personal** or **service-account** API key. Do not use an
organization Admin key or a long-lived OAuth token here.

`etc/config.env` defaults:

```sh
TZ_OFFSET="UTC-8"          # POSIX sign is inverted: UTC-8 = UTC+8
LOCAL_STYLE="normal"       # normal | invert
BAR_STYLE="cli"            # cli | solid
REFRESH_INTERVAL=60
FULL_REFRESH_EVERY=30
RUN_MINUTES=0              # 0 = permanent; 10 for a test
STOP_FRAMEWORK=1           # kiosk mode
KIOSK_SSH_PORT=2223
DROPBEAR_BIN="/mnt/us/koreader/dropbear"
```

Open KUAL and start **OpenCode Go → Start dashboard (kiosk)**. KUAL will close,
`lab126_gui` stops, the dashboard appears, and a separate dropbear starts on
**2223**.

## KUAL menu

```text
OpenCode Go
  Start dashboard (kiosk)
  Refresh now
  Stop / restore Kindle
  Show status
```

`Start dashboard (kiosk)` uses `RUN_MINUTES=0` by default. Set
`RUN_MINUTES=10` in `etc/config.env` for a temporary test.

## Using the dashboard

### Hidden settings

With the dashboard visible and the Kindle in **landscape**, tap the
**top-right corner**. The hidden settings page opens:

```text
EXIT DASHBOARD
STYLE NORMAL      STYLE INVERT
BAR: CLI          BAR: SOLID
CLOSE
```

- `EXIT DASHBOARD` stops the loop and restores `lab126_gui`
- `STYLE ...` switches black-on-white / white-on-black and triggers three
  full-screen GC16 cleans
- `BAR ...` switches the terminal bar / solid bar and also triggers the cleans
- `CLOSE` returns to the dashboard

Settings are written back to `etc/config.env`.

### Stop / restart

From the settings page: `EXIT DASHBOARD`.

Or over SSH:

```sh
ssh -p 2223 root@<KINDLE_IP> \
  '/bin/sh /mnt/us/extensions/kindle-token/bin/stop.sh'
```

`stop.sh` kills the loop, clears the panel, restores `lab126_gui`, and leaves
the 2223 dropbear alive for the next management session.

Restart:

- KUAL → `OpenCode Go → Start dashboard (kiosk)`, or
- SSH 2223:

```sh
ssh -p 2223 root@<KINDLE_IP> \
  '/bin/sh /mnt/us/extensions/kindle-token/bin/start.sh'
```

When the dashboard is not running, 2223 is not available. Use KOReader's 2222
SSH or KUAL instead.

## Refresh behavior

- Normally every **60 seconds**, using a **GL16 partial update** (no full-screen
  flash), so the clock moves and quota changes are picked up.
- Every **30** partial updates (about 30 minutes at the default cadence), one
  **GC16 full refresh** clears e-ink ghosting.
- After a `STYLE` or `BAR` switch, **3 full-screen GC16 refreshes** run.
- One local render takes about **15–18 seconds** on a KT3; the interval is
  measured from the start of the loop, so updates are roughly every minute.
- If the quota API fails, the last successful quota is reused, the clock is
  still refreshed, and the status shows `STALE`; the dashboard does not stop.

The time is synced from the HTTP `Date` header of the quota response. If the
API is unavailable for a long time, the Kindle clock may drift.

## API key security

- The key is stored on the Kindle at
  `/mnt/us/extensions/kindle-token/etc/secrets.env`.
- `/mnt/us` is FAT; Unix permissions are not meaningful there. Use a revocable
  Go key and revoke it if the device is lost.
- The key is never embedded in the PNG, logs, or this repository.
- `etc/config.env` and `etc/secrets.env` are listed in `.gitignore`.
- Do not use an organization Admin key or an OAuth refresh/access token in
  `secrets.env`; a Go key is sufficient for the usage endpoint.

## How it works

```text
official OpenCode Go usage API
  GET https://opencode.ai/inference/go/v1/usage
  Authorization: Bearer <OPENCODE_GO_API_KEY>
        │
        ▼
local_render.sh
  ├─ curl + HTTP Date clock sync
  ├─ parse used percent -> left percent
  ├─ dash.awk -> 800×600 PBM
  └─ n31_kte/convert -> 600×800 8-bit PNG
        │
        ▼
eips -g /tmp/kindle-token-dash.png
  ├─ gl16 partial normally
  ├─ gc16 -f every 30th render
  └─ gc16 -f ×3 after settings style/bar changes
```

The dashboard is a bitmap; there is no HTML, CSS, or browser involved.

## Project layout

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

`kindle-token/` is the on-device directory name used by KUAL and by all
absolute paths. The GitHub repository name is `kindle-opencode-go`; the device
path stays `/mnt/us/extensions/kindle-token/`.

## Customization

The layout is plain pixel coordinates in `kindle-token/bin/dash.awk`:

```awk
text(26, 64, time, 14, 1)       # big clock
text(28, 190, date, 2, 1)
label_value(250, "5-HOUR", roll_left, roll_reset)
label_value(330, "WEEKLY", week_left, week_reset)
label_value(410, "MONTHLY", month_left, month_reset)
```

Progress bars:

```awk
bar(160, y, 380, 28, left)
```

`BAR_STYLE=cli` produces `[##########----------]`; `BAR_STYLE=solid` produces
the original filled rectangle.

The settings page is in `settings.awk`; its touch hotspots are in `touch.awk`.
If you move a settings button, update **both** files or the tap will miss.

Local preview without a Kindle:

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

## Troubleshooting

**KUAL does not show OpenCode Go**

- Check `config.xml` and `menu.json` are LF/UTF-8.
- Remove `/var/tmp/KUAL.cache`, close and reopen KUAL.
- Check the extension is at `/mnt/us/extensions/kindle-token/`.

**Start dashboard does nothing**

- Check `/mnt/us/extensions/kindle-token/var/dashboard.log`.
- Check `/var/tmp/KUAL.log` for the KUAL action error.
- Verify `/bin/sh`, `awk`, `curl`, `evtest`, `script`, `eips`, and the
  `n31_kte/convert` binary exist.
- If `AUTHORIZED_KEYS` is missing, `start.sh` intentionally leaves
  `lab126_gui` running to avoid locking you out. Add a public key to
  `/mnt/us/koreader/settings/SSH/authorized_keys` and restart.

**2223 refused**

- Dashboard is not in kiosk mode or not running.
- Use 2222 via KOReader, or start from KUAL.
- `stop.sh` restores the Kindle UI and leaves 2223 alive; `start.sh` starts it.

**Dashboard shows `STALE`**

- The official endpoint failed; the last quota is cached and the clock still
  updates.
- Check Wi-Fi and the key. `401` = bad key; `403` = no Go subscription/entitlement.
- Check the variable name is exactly `OPENCODE_GO_API_KEY` in `secrets.env`.

**Progress bar/Style switch does not apply**

- The settings page writes `LOCAL_STYLE` / `BAR_STYLE` to `etc/config.env`.
- A switch performs a full render and three GC16 cleans; allow ~20 seconds.
- If it still does not apply, check `var/dashboard.log` for
  `settings style=...` / `settings bar=...`.

**Ghosting**

- The default is 30 partial updates before a GC16 full clean.
- Lower `FULL_REFRESH_EVERY` (e.g., 15) for more frequent cleans.
- Each style/bar switch already performs 3 full cleans.

**Settings taps are wrong**

- Use the Kindle in landscape; the touch mapping assumes the landscape layout.
- `touch.awk` coordinates must match `settings.awk` buttons.
- `var/touch-taps.log` records mapped `mode lx ly` for each tap.

**Image conversion fails**

- Verify `/mnt/us/extensions/n31_kte/convert` exists and is executable.
- The device needs the `n31_kte` extension; `eips` only accepts 8-bit PNGs.
- Check `var/dashboard.log` for `convert failed`.

## Limitations

- KT3 has no usable framebuffer rotation through FBInk (`canRotate=0`); the
  landscape image is rotated in software and you turn the device.
- Kiosk mode stops `lab126_gui`; the Kindle is not usable as a reader while the
  dashboard runs.
- Local rendering is CPU-heavy on a KT3: about 15–18 seconds per update.
- The dashboard layout is a single FULL-style bitmap; HUD/MINIMAL layouts are
  not included. Only colors (NORMAL/INVERT) and bar style (CLI/SOLID) are
  switchable.
- The OpenCode Go usage endpoint is official but its response shape may change;
  the cached fallback keeps the last known values visible.
- The API key is on a FAT partition; physical access to the device can expose
  it. Use a revocable key.

## Credits

- 8×8 bitmap font: `font8x8` by Daniel Hepper, public domain, based on
  Marcel Sondaar / IBM VGA.
- KUAL, KOReader, `n31_kte`, ImageMagick, `eips`, `evtest`, and `script` are
  external projects; see `THIRD_PARTY.md`.

## License

MIT. See [LICENSE](LICENSE).
