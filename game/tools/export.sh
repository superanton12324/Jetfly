#!/bin/bash
# Builds the game for others: tools/export.sh mac|windows|linux. The packed file lands in ../build, with the names core/updater.gd asks for.
# The shader baker stays off: without Xcode it cannot finish the work for Metal, and the app it made had 13 shader errors
# and did not start faster (30 Dec 2026). main/loading.gd covers the long first start.
cd "$(dirname "$0")/.." || exit 1
out() { lockf -k locks/gate lockf -k locks/a nice -n 15 tools/limit "${LIMIT:-540}" godot --headless --path . --export-release "$1" "$2"; }
case $1 in
	mac) mkdir -p ../build; out macOS ../build/Jetfly.app && cd ../build && ditto -c -k --keepParent Jetfly.app Jetfly-mac.zip.new && mv Jetfly-mac.zip.new Jetfly-mac.zip ;;
	windows) mkdir -p ../build/windows; out "Windows Desktop" ../build/windows/Jetfly.exe && cd ../build/windows && zip -q -X ../Jetfly-windows.zip.new Jetfly.exe Jetfly.pck && mv ../Jetfly-windows.zip.new ../Jetfly-windows.zip ;;
	linux) mkdir -p ../build/linux; out Linux ../build/linux/Jetfly.x86_64 && chmod +x ../build/linux/Jetfly.x86_64 && COPYFILE_DISABLE=1 tar --uid 0 --gid 0 --uname "" --gname "" -czf ../build/Jetfly-linux.tar.gz -C ../build/linux Jetfly.x86_64 Jetfly.pck ;;
	*) echo "mac, windows or linux"; exit 2 ;;
esac
