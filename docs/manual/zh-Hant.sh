#!/bin/sh
# zh-Hant.sh: solution-*.zh-Hant.tex from the Simplified text, by OpenCC (Taiwan's words) and the corrections below; run it after every change of a solution-*.zh.tex, before build.sh
cd "$(dirname "$0")" || exit 1
for f in solution-*.zh.tex; do o=${f%.zh.tex}.zh-Hant.tex
  uvx -q --from opencc-python-reimplemented==0.1.7 python -X utf8 -c 'import sys, opencc; sys.stdout.write(opencc.OpenCC("s2twp").convert(open(sys.argv[1], encoding="utf-8").read()))' "$f" |
    sed -e 's/\\cjk{SC}{Chinese Simplified}/\\cjk{TC}{Chinese Traditional}/; s/chinese-simplified/chinese-traditional/' -e 's/“/「/g; s/”/」/g' -e 's/賬戶/帳戶/g; s/賬號/帳號/g; s/許可權/權限/g; s/終端機*/終端機/g; s/螢幕快照/截圖/g' \
        -e 's/臺/台/g; s/筆記本/筆電/g; s/我們的應用，/我們的應用程式，/g; s/{我們的應用}/{我們的應用程式}/; s/：我們的應用$/：我們的應用程式/; s/在應用裡/在應用程式裡/; s/^\(.item \)應用會/\1應用程式會/; s/開啟應用/開啟應用程式/; s/用應用的視窗/用應用程式的視窗/' \
        -e 's/連線埠/連接埠/g; s/\([^接]\)埠/\1連接埠/g; s/地址/位址/g; s/會話/連線/g; s/運營商/電信業者/g; s/重啟/重新啟動/g; s/能從外面訪問到/能從外面連到/; s/從家裡訪問/從家裡連到/; s/它的訪問立刻結束/它立刻就不能再連/; s/連線辦公室/連到辦公室/; s/連線自己家裡/連到自己家裡/; s/連線手機的熱點/連上手機的熱點/; s/刪除/移除/g' > "$o"; echo "$o"; done
