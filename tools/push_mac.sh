#!/bin/bash
# Copies the repo (without .git and build output) to the Mac mini: ~/Github/GMWindow
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
tar cf - --exclude=.git --exclude=out --exclude='*.dll' --exclude='*.dylib' --exclude='*.zip' . |
    ssh -o BatchMode=yes macmini 'mkdir -p ~/Github/GMWindow && cd ~/Github/GMWindow && tar xf - 2>/dev/null'
