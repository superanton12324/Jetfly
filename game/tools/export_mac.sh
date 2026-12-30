#!/bin/bash
# Builds ../build/Jetfly.app. The shader baker stays off: without Xcode it cannot finish the work for Metal, and the
# app it made had 13 shader errors and did not start faster (30 Dec 2026). main/loading.gd covers the long first start.
cd "$(dirname "$0")/.." || exit 1
mkdir -p ../build
exec lockf -k locks/gate lockf -k locks/a nice -n 15 tools/limit "${LIMIT:-540}" godot --headless --path . --export-release macOS ../build/Jetfly.app
