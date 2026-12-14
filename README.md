# waybar_conf

One Waybar config for all devices, cloned at `~/.config/waybar`.

- `modules.jsonc`: bar settings and the modules that work on every device.
- `hosts/<host>.jsonc`: one per device, named after `uname -n`. It sets the layout
  (`modules-left`, `modules-center`, `modules-right`), defines the modules only that device has
  (battery, backlight and dGPU on the laptop), and overrides shared ones where the hardware
  differs. It includes `modules.jsonc`, and its own keys win.
- `hosts/default.jsonc`: used on a device without its own file.
- `style.css`: shared. Style a device-only module here too; unused rules do nothing.
- `config.jsonc`: a symlink to this device's host file. Not tracked; `./install.sh` creates it.

## New device

Clone the repo to `~/.config/waybar` and run `./install.sh`. For a layout of its own, copy
`hosts/default.jsonc` to `hosts/$(uname -n).jsonc`, edit it, and run `./install.sh` again.

## Adding a module

Works everywhere: define it in `modules.jsonc` and list it in the hosts that should show it.
Device-only: define and list it in that device's host file.
