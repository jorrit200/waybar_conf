#!/usr/bin/env bash
# Points config.jsonc at this device's layout: hosts/<uname -n>.jsonc, else hosts/default.jsonc.
# Run once after cloning on a device, and again after adding its host file. Restarts Waybar.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
host=$(uname -n)
target=hosts/$host.jsonc
[ -f "$target" ] || { echo "no $target, using hosts/default.jsonc"; target=hosts/default.jsonc; }
[ -e config ] && { echo "remove the old 'config' file first: Waybar reads it before config.jsonc" >&2; exit 1; }
ln -sfn "$target" config.jsonc
echo "config.jsonc -> $target"
if pgrep -x waybar >/dev/null; then pkill -x waybar; sleep 0.5; fi
setsid -f waybar >/dev/null 2>&1
