#!/bin/bash
# Build rustyfiles (bản macOS 15) và cài vào ~/Applications.
# Dùng: scripts/install-mac15.sh        (DEST=/thư/mục/khác để cài chỗ khác)
set -euo pipefail
cd "$(dirname "$0")/.."

command -v cargo >/dev/null || { echo "Thiếu Rust: cài tại https://rustup.rs"; exit 1; }
command -v swift >/dev/null || { echo "Thiếu Swift: chạy xcode-select --install"; exit 1; }
sdk="$(xcrun --show-sdk-version)"
[ "${sdk%%.*}" -ge 26 ] || { echo "Cần SDK macOS 26 trở lên (đang là $sdk): cập nhật Command Line Tools."; exit 1; }

bash macos/build.sh release

DEST="${DEST:-$HOME/Applications}"
mkdir -p "$DEST"
# bản đang cài được giữ lại một lần, phòng khi bản mới lỗi
if [ -e "$DEST/rustyfiles.app" ]; then
    rm -rf "$DEST/rustyfiles-ban-truoc.app"
    mv "$DEST/rustyfiles.app" "$DEST/rustyfiles-ban-truoc.app"
fi
cp -R macos/build/rustyfiles.app "$DEST/rustyfiles.app"
echo "Đã cài: $DEST/rustyfiles.app (thoát ứng dụng đang mở rồi mở lại)"
