#!/bin/bash
set -euo pipefail
script_dir="$(cd "$(dirname "$0")" && pwd)"
repo_dir="$(cd "$script_dir/../.." && pwd)"
macos_dir="$repo_dir/macos"
if [[ "$(uname -m)" != arm64 ]]; then
  echo "This build currently supports Apple Silicon and /opt/homebrew/bin/openfortivpn." >&2
  exit 1
fi
export MACOSX_DEPLOYMENT_TARGET=13.0
swift build --package-path "$macos_dir" --configuration release --product fortivpntray
binary_dir="$(swift build --package-path "$macos_dir" --configuration release --show-bin-path)"
cargo build --manifest-path "$macos_dir/helper/Cargo.toml" --locked --release -p openvpngui-helper
python3 "$macos_dir/scripts/generate-notices.py" --check
rust_sysroot="$(rustc --print sysroot)"
rust_notices="$rust_sysroot/share/doc/rust/COPYRIGHT-library.html"
if [[ ! -f "$rust_notices" ]]; then
  echo "Rust standard-library notices are missing. Run: rustup component add rust-docs" >&2
  exit 1
fi
output_dir="${FORTIVPNTRAY_OUTPUT_DIR:-$macos_dir/dist}"
app_path="$output_dir/fortivpntray.app"
mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
cp "$binary_dir/fortivpntray" "$app_path/Contents/MacOS/fortivpntray"
cp "$macos_dir/helper/target/release/openvpngui-helper" "$app_path/Contents/Resources/openvpngui-helper"
cp "$macos_dir/Resources/Info.plist" "$app_path/Contents/Info.plist"
cp "$macos_dir/Resources/icon.icns" "$app_path/Contents/Resources/icon.icns"
cp "$macos_dir/Resources/install-openfortivpn.command" "$app_path/Contents/Resources/install-openfortivpn.command"
chmod 755 "$app_path/Contents/Resources/install-openfortivpn.command"
cp "$repo_dir/LICENSE" "$app_path/Contents/Resources/LICENSE"
cp "$repo_dir/THIRD_PARTY_NOTICES.md" "$app_path/Contents/Resources/THIRD_PARTY_NOTICES.md"
cp "$rust_notices" "$app_path/Contents/Resources/Rust-Standard-Library-Notices.html"
rustc --version > "$app_path/Contents/Resources/RUST_TOOLCHAIN.txt"
codesign --force --sign - "$app_path/Contents/Resources/openvpngui-helper"
codesign --force --sign - "$app_path"
codesign --verify --deep --strict "$app_path"
ditto -c -k --sequesterRsrc --keepParent "$app_path" "$output_dir/fortivpntray-macos-arm64.zip"
echo "Built: $app_path"
