# Third-party notices

This repository contains original shell/AWK code. It does not bundle the
Kindle system tools or the `n31_kte` extension.

## 8x8 bitmap font

`kindle-token/fonts/font8x8.txt` is derived from:

- **font8x8** by Daniel Hepper — Public Domain
  <https://github.com/dhepper/font8x8>
- Based on the public-domain VGA font work by Marcel Sondaar / IBM.

The file is a plain-text conversion of the 8x8 glyph table used by the local
PBM renderer.

## External tools (not bundled)

- **KUAL** — Kindle launcher; installed separately.
- **KOReader / Dropbear** — provides the optional SSH server used to manage
  the device and the kiosk dropbear at `/mnt/us/koreader/dropbear`.
- **n31_kte** — provides the ARM ImageMagick `convert` binary used only for
  PBM → 8-bit PNG conversion at `/mnt/us/extensions/n31_kte/convert`.
- **eips**, **evtest**, **script**, **curl**, **awk** — Kindle firmware/system
  utilities.

Refer to each project's own license for those components.
