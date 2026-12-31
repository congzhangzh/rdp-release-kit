#!/bin/bash
# On the laptop of the hub's film (test/demo-groups/hub.sh):
#   laptop.sh display    an X display of 1920x1080 that the other two computers' terminals may use too
#   laptop.sh film       records it and works the three terminals, then the remote desktop, as a person does
set -uo pipefail
export DISPLAY=:73 LANG=C.UTF-8
T=/tmp/film PASSWORD=kit-test-pw LINE=${LINE:-typed}   # synthetic, the bed's
if [ "$1" = display ]; then
    mkdir -p $T
    Xvfb :73 -screen 0 1920x1080x24 -listen tcp -ac > $T/xvfb.log 2>&1 &
    for _ in $(seq 50); do xdotool getdisplaygeometry > /dev/null 2>&1 && break; sleep 0.1; done
    openbox > /dev/null 2>&1 &
    pulseaudio --start --exit-idle-time=-1 > /dev/null 2>&1
    sleep 1
    xsetroot -solid '#101418'
    exit
fi
say() { echo "$(date +%T) $*" | tee -a $T/driver.txt; }
die() { say "STOP: $*"; ffmpeg -loglevel error -y -f x11grab -video_size 1920x1080 -i :73 -frames:v 1 $T/desktop.failed.png; [ -z "${REC:-}" ] || { kill -INT "$REC"; wait "$REC"; }; exit 1; }
window() { xdotool search --name "$1" 2> /dev/null | head -1; }
until_window() { for _ in $(seq "${2:-120}"); do [ -n "$(window "$1")" ] && return 0; sleep 0.25; done; return 1; }
for n in '^1 ' '^2 ' '^3 '; do until_window "$n" || die "no terminal $n"; done
HUB=$(window '^1 ') OFFICE=$(window '^2 ') LAPTOP=$(window '^3 ')
# where a window's inside begins (xdotool's own answer counts the title bar twice under Openbox)
corner() { X=$(xwininfo -id "$1" | sed -n 's/.*Absolute upper-left X: *//p') Y=$(xwininfo -id "$1" | sed -n 's/.*Absolute upper-left Y: *//p'); }
in_window() { xdotool windowactivate --sync "$1"; sleep 0.35; }
typed() { in_window "$1"; xdotool type --delay 28 "$2"; sleep 0.25; }
enter() { xdotool key Return; }
# the word under the second line of a terminal that was cleared: the code; a double click copies it
copy_code() {
    local x y
    corner "$1"; x=$((X + 300)) y=$((Y + 33))
    xdotool mousemove $x $y; sleep 0.4; xdotool click --repeat 2 --delay 90 1; sleep 0.5
    CODE=$(xclip -o -selection primary 2> /dev/null)
    [[ $CODE =~ ^[0-9a-z]{60,}$ ]] || die "no code under the pointer: '${CODE:0:20}'"
}
paste_into() {
    in_window "$1"; corner "$1"
    xdotool mousemove $((X + 700)) $((Y + 150)); sleep 0.3; xdotool click 2; sleep 0.6
}
# the text of a window's terminal is not readable from here: what comes next is waited for by the picture being still
still() { local a b=; for _ in $(seq "${1:-40}"); do a=$b; b=$(xwd -silent -root 2> /dev/null | md5sum); [ "$a" = "$b" ] && return 0; sleep 0.5; done; return 0; }

ffmpeg -hide_banner -loglevel error -y -f x11grab -draw_mouse 1 -framerate 30 -video_size 1920x1080 -i :73 \
    -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p $T/raw.mp4 &
REC=$!
sleep 1.5
say "the hub"
typed "$HUB" "uvx rdp-kit-server hub &"; enter; sleep 3; xdotool key Return; sleep 1.5
typed "$HUB" "clear"; enter; sleep 0.3
typed "$HUB" "uvx rdp-kit-server hub invite computer"; enter; sleep 1; still
copy_code "$HUB"
say "the computer joins"
typed "$OFFICE" "uvx rdp-kit-server hub join hub.example "; paste_into "$OFFICE"; enter; sleep 3; still; sleep 2
say "the laptop joins"
typed "$HUB" "clear"; enter; sleep 0.3
typed "$HUB" "uvx rdp-kit-server hub invite app"; enter; sleep 1; still
copy_code "$HUB"
typed "$LAPTOP" "uvx rdp-kit-client hub join hub.example "; paste_into "$LAPTOP"; enter; sleep 2; still
typed "$LAPTOP" "clear"; enter; sleep 0.3
typed "$LAPTOP" "uvx rdp-kit-client hub list"; enter; sleep 1.5; still
# the ID as the list shows it, copied like a person: read from this computer's own terminal
ID=$(sed 's/\x1b\[[0-9;?]*[a-zA-Z]//g' /tmp/terminal.txt | grep -oE '\b[0-9]{3} [0-9]{3} [0-9]{3}\b.*office|office.*\b[0-9]{3} [0-9]{3} [0-9]{3}\b' | grep -oE '[0-9]{3} [0-9]{3} [0-9]{3}' | tail -1)
[ -n "$ID" ] || die "no ID in the list"
say "connect to $ID"
typed "$LAPTOP" "uvx rdp-kit-client hub connect $ID /u:tester"; enter; sleep 3; still
sleep 3   # the key here and the key at office: the same
xdotool type --delay 60 "yes"; sleep 0.4; enter
say "the session"
# the app's own windows, each worked once: the password, the question about the certificate; then the desktop
shot() { ffmpeg -loglevel error -y -f x11grab -video_size 1920x1080 -i :73 -frames:v 1 "$T/$1.png"; }
click_in() { corner "$1"; xdotool mousemove --sync $((X + $2)) $((Y + $3)); sleep 0.35; xdotool click 1; sleep 0.3; }
SESSION='^office \('
seen=
for _ in $(seq 160); do
    w=$(window '^Credentials required')
    if [ -n "$w" ] && [[ $seen != *password* ]]; then
        seen+=" password"; xdotool windowmove "$w" 660 380; sleep 0.8
        click_in "$w" 440 138; xdotool type --delay 70 "$PASSWORD"; sleep 0.4; shot login; click_in "$w" 150 200
    fi
    w=$(window '[Cc]ertificate')
    if [ -n "$w" ] && [[ $seen != *certificate* ]]; then
        seen+=" certificate"; xdotool windowmove "$w" 510 300; sleep 2.5; shot certificate
        click_in "$w" 450 310   # Trust once
    fi
    [ -z "$(window "$SESSION")" ] || break
    sleep 0.25
done
say "asked for:$seen"
w=$(window "$SESSION"); [ -n "$w" ] || die "no desktop"
xdotool windowmove "$w" 160 60; sleep 4; shot arrived
# a little real use: a line typed into the text (a spot inside its window, tiled beside the video or in the middle)
click_in "$w" 1000 380; xdotool key --clearmodifiers ctrl+End; sleep 0.4; xdotool type --delay 45 " $LINE"
sleep 1.5; shot desktop; xdotool key --clearmodifiers ctrl+s; sleep 2.5   # saved there: hub.sh reads it on office
say "done"
kill -INT "$REC"; wait "$REC"
exit 0
