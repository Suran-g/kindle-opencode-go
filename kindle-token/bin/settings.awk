# 800x600 settings page, rendered with the same 8x8 font as the dashboard.
BEGIN {
    W = 800
    H = 600
    if (normal_selected == "") normal_selected = 0
    if (bar_cli_selected == "") bar_cli_selected = 1

    ASCII = " !\"#$%&'()*+,-./0123456789:;<=>?@ABCDEFGHIJKLMNOPQRSTUVWXYZ[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~"
    for (i = 1; i <= length(ASCII); i++) ord[substr(ASCII, i, 1)] = i + 31

    while ((getline line < fontfile) > 0) {
        if (line ~ /^# /) {
            code = substr(line, 3) + 0
            gy = 0
            continue
        }
        g[code, gy] = line
        gy++
    }
    close(fontfile)

    draw()
    emit()
}

function fill(x, y, w, h, v,   xx, yy) {
    for (yy = y; yy < y + h; yy++) {
        if (yy < 0 || yy >= H) continue
        for (xx = x; xx < x + w; xx++) {
            if (xx < 0 || xx >= W) continue
            px[yy, xx] = v
        }
    }
}

function text(x, y, s, scale, color,   i, ch, code, gy, gx, row) {
    for (i = 1; i <= length(s); i++) {
        ch = substr(s, i, 1)
        code = ord[ch]
        if (code == "") code = 32
        for (gy = 0; gy < 8; gy++) {
            row = g[code, gy]
            for (gx = 0; gx < 8; gx++) {
                if (substr(row, gx + 1, 1) == "#") {
                    fill(x + (i - 1) * 8 * scale + gx * scale,
                         y + gy * scale, scale, scale, color)
                }
            }
        }
    }
}

function button(x, y, w, h, label, scale, selected,   tw, tx, ty) {
    fill(x, y, w, 2, 1)
    fill(x, y + h - 2, w, 2, 1)
    fill(x, y, 2, h, 1)
    fill(x + w - 2, y, 2, h, 1)
    if (selected) fill(x + 2, y + 2, w - 4, h - 4, 1)
    tw = length(label) * 8 * scale
    tx = x + int((w - tw) / 2)
    ty = y + int((h - 8 * scale) / 2)
    text(tx, ty, label, scale, selected ? 0 : 1)
}

function draw() {
    fill(8, 8, 784, 2, 1)
    fill(8, 590, 784, 2, 1)
    fill(8, 8, 2, 584, 1)
    fill(790, 8, 2, 584, 1)
    fill(8, 50, 784, 2, 1)
    fill(8, 558, 784, 2, 1)

    text(24, 14, "SETTINGS", 4, 1)
    text(24, 58, "HIDDEN CONTROL PANEL", 1, 1)
    d = length("OPENCODE GO / KINDLE") * 16
    text(784 - d, 18, "OPENCODE GO / KINDLE", 2, 1)

    button(80, 100, 640, 70, "EXIT DASHBOARD", 3, 0)
    button(80, 210, 300, 70, "STYLE NORMAL", 2, normal_selected)
    button(420, 210, 300, 70, "STYLE INVERT", 2, 1 - normal_selected)
    button(80, 300, 300, 70, "BAR: CLI", 2, bar_cli_selected)
    button(420, 300, 300, 70, "BAR: SOLID", 2, 1 - bar_cli_selected)
    button(80, 400, 640, 70, "CLOSE", 3, 0)

    text(24, 490, "CURRENT: " (normal_selected ? "NORMAL" : "INVERT") " / " (bar_cli_selected ? "CLI" : "SOLID"), 2, 1)
    text(24, 522, "TAP TOP-RIGHT AGAIN WHEN DASHBOARD IS VISIBLE", 1, 1)
    text(24, 538, "EXIT RESTORES THE KINDLE UI", 1, 1)

    text(24, 570, "> SETTINGS / LOCAL / NO SERVER", 1, 1)
}

function emit(   y, x, line) {
    print "P1"
    print W " " H
    for (y = 0; y < H; y++) {
        line = ""
        for (x = 0; x < W; x++) {
            line = line (px[y, x] ? "1 " : "0 ")
        }
        print line
    }
}
