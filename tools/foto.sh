#!/bin/bash
# Screenshot del gioco: tools/foto.sh <prova> <larghezza>x<altezza> <file.png>
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 ${2}x24" godot --path . --rendering-driver opengl3 --resolution $2 -- prova=$1 foto=$(realpath -m $3) 2>&1 | grep -E "ERROR|SCRIPT" | head -20
