# Parse evtest's human-readable output and turn taps into actions.
BEGIN {
    BASE = "/mnt/us/extensions/kindle-token/bin"
    MODE_FILE = "/tmp/kindle-token-ui.mode"
    TAP_LOG = "/mnt/us/extensions/kindle-token/var/touch-taps.log"
}

/code 53 \(MT X\)/ { x = $NF }
/code 54 \(MT Y\)/ { y = $NF }
/code 330 \(Touch\), value 1/ { down = 1 }

/Report Sync/ {
    if (!down || x == "" || y == "") next

    # Raw portrait -> displayed landscape:
    # raw bottom-right is the landscape top-right.
    lx = y
    ly = 600 - x

    mode = "dash"
    while ((getline m < MODE_FILE) > 0) mode = m
    close(MODE_FILE)

    print mode, lx, ly >> TAP_LOG
    close(TAP_LOG)

    if (mode == "settings") {
        if (lx >= 80 && lx <= 720 && ly >= 100 && ly <= 170) {
            system(BASE "/settings_action.sh exit")
        } else if (lx >= 80 && lx <= 380 && ly >= 210 && ly <= 280) {
            system(BASE "/settings_action.sh normal")
        } else if (lx >= 420 && lx <= 720 && ly >= 210 && ly <= 280) {
            system(BASE "/settings_action.sh invert")
        } else if (lx >= 80 && lx <= 380 && ly >= 300 && ly <= 370) {
            system(BASE "/settings_action.sh bar_cli")
        } else if (lx >= 420 && lx <= 720 && ly >= 300 && ly <= 370) {
            system(BASE "/settings_action.sh bar_solid")
        } else if (lx >= 80 && lx <= 720 && ly >= 400 && ly <= 470) {
            system(BASE "/settings_action.sh close")
        }
    } else {
        # Hidden top-right hotspot on the landscape dashboard.
        if (lx >= 680 && ly <= 120) {
            system(BASE "/show_settings.sh")
        }
    }

    down = 0
    x = ""
    y = ""
}
