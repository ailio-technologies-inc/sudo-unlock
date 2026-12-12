#!/bin/sh
# Build sudo-unlock, install it to /Applications, link the command and run the one-time setup.
set -eu
cd "$(dirname "$0")"
xcode-select -p >/dev/null 2>&1 || { echo "Install Apple's Command Line Tools first: xcode-select --install" >&2; exit 1; }

sh scripts/build.sh
osascript -e 'quit app "sudo-unlock"' >/dev/null 2>&1 || true
rm -rf /Applications/sudo-unlock.app
ditto build/sudo-unlock.app /Applications/sudo-unlock.app

bin="$HOME/.local/bin"
mkdir -p "$bin"
ln -sf /Applications/sudo-unlock.app/Contents/Resources/sudo-unlock "$bin/sudo-unlock"
ln -sf /Applications/sudo-unlock.app/Contents/Resources/sudo-unlock "$bin/sudo-lock"
case ":$PATH:" in *":$bin:"*) ;; *) echo "Add $bin to your PATH to use the sudo-unlock command." ;; esac

"$bin/sudo-unlock" setup
open /Applications/sudo-unlock.app
echo "sudo-unlock is in your menu bar."
