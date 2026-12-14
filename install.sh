#!/usr/bin/env bash
# Points config.jsonc at this device's layout: hosts/<uname -n>.jsonc, else hosts/default.jsonc.
# Run once after cloning on a device, and again after adding its host file. Reloads Waybar.
set -euo pipefail
cd "$(dirname "$(realpath "$0")")"
host=$(uname -n)
target=hosts/$host.jsonc
[ -f "$target" ] || { echo "no $target, using hosts/default.jsonc"; target=hosts/default.jsonc; }
[ -e config ] && { echo "remove the old 'config' file first: Waybar reads it before config.jsonc" >&2; exit 1; }
ln -sfn "$target" config.jsonc
echo "config.jsonc -> $target"
# SIGUSR2 makes a running Waybar reload its config and style.
pkill -USR2 -x waybar || echo "waybar isn't running; start it to see the change"
