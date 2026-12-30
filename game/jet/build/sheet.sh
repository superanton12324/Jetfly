#!/bin/bash
# jet/build/sheet.sh <out> <columns> <names...>  puts shots side by side for a quick look
o=$1; c=$2; shift 2; a=(); f=""; i=0
for n in "$@"; do a+=(-i shots/jet_$n.png); f+="[$i:v]scale=800:-2[v$i];"; i=$((i+1)); done
l=""; for k in $(seq 0 $((i-1))); do l+="[v$k]"; done
r=$(( (i + c - 1) / c )); lay=""; for k in $(seq 0 $((i-1))); do x=$((k % c)); y=$((k / c)); lay+="$((x*800))_$((y*450))|"; done
ffmpeg -loglevel error -y "${a[@]}" -filter_complex "$f${l}xstack=inputs=$i:layout=${lay%|}:fill=black" -frames:v 1 -update 1 shots/jet_$o.png
