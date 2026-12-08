# 800x600 landscape PBM renderer for the Kindle.
# Inputs are passed with awk -v: time, date, roll_left, week_left,
# month_left, roll_reset, week_reset, month_reset, status, lat, batt,
# wifi, fontfile.
BEGIN {
    W = 800
    H = 600
    if (invert == "") invert = 0
    if (bar_style == "") bar_style = "cli"

    # ASCII 32..126 -> code lookup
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
    if (w <= 0 || h <= 0) return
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

function bar(x, y, w, h, left,   scale, cells, filled, s, i, ty, inner, fw) {
    # CLI/terminal progress bar: [##########----------]
    # Keep the same x/y/w/h slot; only the bar artwork changes.
    if (bar_style == "solid") {
        fill(x, y, w, 2, 1)
        fill(x, y + h - 2, w, 2, 1)
        fill(x, y, 2, h, 1)
        fill(x + w - 2, y, 2, h, 1)
        inner = w - 4
        fw = int(inner * left / 100)
        if (fw > 0) fill(x + 2, y + 2, fw, h - 4, 1)
        return
    }
    scale = 2
    cells = int(w / (8 * scale)) - 2
    if (cells < 10) cells = 10
    filled = int(cells * left / 100 + 0.5)
    if (filled < 0) filled = 0
    if (filled > cells) filled = cells
    s = "["
    for (i = 0; i < cells; i++) {
        s = s (i < filled ? "#" : "-")
    }
    s = s "]"
    ty = y + int((h - 8 * scale) / 2)
    text(x, ty, s, scale, 1)
}

function label_value(y, label, left, reset) {
    text(24, y, label, 2, 1)
    bar(159, y - 5, 380, 28, left)
    text(570, y + 1, left "% LEFT", 2, 1)
    text(160, y + 25, "resets " reset, 2, 1)
}

function draw(   d) {
    # outer frame and header/footer rules
    fill(8, 8, 784, 2, 1)
    fill(8, 590, 784, 2, 1)
    fill(8, 8, 2, 584, 1)
    fill(790, 8, 2, 584, 1)
    fill(8, 50, 784, 2, 1)
    fill(8, 558, 784, 2, 1)

    text(20, 14, "OPENCODE GO :: QUOTA MONITOR", 2, 1)
    d = length(date) * 16
    text(784 - d, 14, date, 2, 1)

    text(25, 64, time, 14, 1)
    text(25, 190, date, 2, 1)
    text(24, 220, "QUOTA LEFT", 2, 1)

    label_value(260, "5-HOUR", roll_left, roll_reset)
    label_value(330, "WEEKLY", week_left, week_reset)
    label_value(410, "MONTHLY", month_left, month_reset)

    text(604, 64, "> API " status, 2, 1)
    text(604, 92, "> LAT " lat, 2, 1)
    text(604, 120, "> PLAN GO", 2, 1)
    text(604, 148, "> BATT " batt, 2, 1)
    text(604, 176, "> WIFI " wifi, 2, 1)

    text(24, 490, "SIGNAL [||||||||..]", 2, 1)
    text(24, 520, "MODE LOCAL // NO SERVER", 1, 1)

    text(24, 570, "> updated " time "  |  kindle " batt "  |  wifi " wifi "  |  api " lat, 1, 1)
}

function emit(   y, x, line) {
    print "P1"
    print W " " H
    for (y = 0; y < H; y++) {
        line = ""
        for (x = 0; x < W; x++) {
            bit = px[y, x] ? 1 : 0
            if (invert) bit = 1 - bit
            line = line (bit ? "1 " : "0 ")
        }
        print line
    }
}
