#!/bin/bash
# From the laptop: copy the source to the Ubuntu VM (ssh ubuntuvm), build libGMWindow.so there, bring it back.
set -e
cd "$(dirname "$0")/.."
tar cf - --exclude=.git --exclude=out --exclude='*.dll' --exclude='*.dylib' --exclude='*.so' . \
  | ssh -o BatchMode=yes ubuntuvm 'mkdir -p ~/Github/GMWindow && cd ~/Github/GMWindow && tar xf -'
ssh -o BatchMode=yes ubuntuvm "bash ~/Github/GMWindow/tools/linux/gw_build_linux.sh $1 </dev/null > /tmp/gww_build.log 2>&1; r=\$?; grep -E 'warning|error' -A4 /tmp/gww_build.log | head -60; tail -4 /tmp/gww_build.log; exit \$r"
scp -q -o BatchMode=yes ubuntuvm:Github/GMWindow/source/GMWindow_gml/extensions/GMWindow/libGMWindow.so source/GMWindow_gml/extensions/GMWindow/
ls -la source/GMWindow_gml/extensions/GMWindow/libGMWindow.so
