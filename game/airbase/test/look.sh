#!/bin/bash
# test/look.sh <tag> <views, comma separated> : takes the pictures and tiles them into shots/baseground_<tag>.png
cd "$(dirname "$0")/../.."
RES=${RES:-960x540} tools/gd run res://airbase/test/test.tscn -- --views=$2 --tag=$1 $EXTRA 2>&1 | grep -E "ERROR|error|at:|WARN" | sort | uniq -c | sort -rn | head -${ERR:-14}
f=(); for v in ${2//,/ }; do v=${v//@/_}; f+=("$PWD/shots/baseground_$1_${v//./}.png"); done
tools/gd blender -P airbase/test/sheet.py -- "$PWD/shots/baseground_$1.png" ${COLS:-2} ${W:-960} "${f[@]}" 2>&1 | grep -i error
