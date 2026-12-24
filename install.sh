#!/bin/sh
# Install underscan borders: scripts, autostart entry, default margins.
set -e
HERE=$(cd "$(dirname "$0")" && pwd)

mkdir -p "$HOME/.local/bin" "$HOME/.config/autostart"
install -m 0755 "$HERE/bin/underscan-borders" "$HERE/bin/fix-underscan" "$HOME/.local/bin/"
sed "s|/home/grapes|$HOME|g" "$HERE/autostart/underscan.desktop" \
  > "$HOME/.config/autostart/underscan.desktop"

if ! python3 -c 'import Xlib' 2>/dev/null; then
  echo "python-xlib missing; install one of:" >&2
  echo "  sudo apt install python3-xlib" >&2
  echo "  pip install --user python-xlib" >&2
  exit 1
fi

[ -f "$HOME/.config/underscan-borders.conf" ] || printf '46 25\n' > "$HOME/.config/underscan-borders.conf"

mkdir -p "$HOME/.agents/skills"
cp -R "$HERE/skills/xserver-video-bezel-underscan" "$HOME/.agents/skills/"

echo "Installed. Next login starts the borders, or run now:"
echo "  $HOME/.local/bin/fix-underscan &"