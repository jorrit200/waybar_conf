# Shared by temperature.sh and dgpu.sh (source it). Reads an NVIDIA GPU without waking it or
# keeping it awake. Laptop dGPUs (runtime PM, power/control = auto) are queried with nvidia-smi
# only while another process has the GPU open: every nvidia-smi call resets the driver's idle
# timer, so polling an otherwise unused dGPU keeps it awake (measured on victus: asleep 21 s
# after use without polling, never with it; with this rule, asleep 10 s after the last user).

# nvidia_find: sets NV_DEV (PCI sysfs dir) and NV_MINOR (/dev/nvidiaN); returns 1 without one.
nvidia_find() {
    local d
    for d in /sys/bus/pci/devices/*; do
        [ "$(cat "$d/vendor")" = 0x10de ] && [[ "$(cat "$d/class")" == 0x03* ]] || continue
        NV_DEV=$d
        NV_MINOR=$(awk '/Device Minor/ {print $3}' /proc/driver/nvidia/gpus/"${d##*/}"/information 2>/dev/null)
        return 0
    done
    return 1
}

# nvidia_state: prints asleep, idle (awake, nobody has it open) or busy. Desktop GPUs without
# runtime PM are always busy, so they are always queried.
nvidia_state() {
    if [ "$(cat "$NV_DEV/power/control" 2>/dev/null)" != auto ]; then echo busy; return; fi
    if [ "$(cat "$NV_DEV/power/runtime_status")" = suspended ]; then echo asleep; return; fi
    [ -n "$NV_MINOR" ] && [ -n "$(nvidia_users)" ] && echo busy || echo idle
}

# nvidia_users: names of the processes that have /dev/nvidiaN open, one per line, sorted.
nvidia_users() {
    find /proc/[0-9]*/fd -lname "/dev/nvidia$NV_MINOR" -printf '%h\n' 2>/dev/null |
        cut -d/ -f3 | sort -u | while read -r p; do cat "/proc/$p/comm" 2>/dev/null; done | sort -u
}

# nvidia_query <fields>: nvidia-smi --query-gpu for this GPU, CSV without units. Only call it
# when nvidia_state says busy.
nvidia_query() {
    nvidia-smi -i "${NV_DEV##*/}" --query-gpu="$1" --format=csv,noheader,nounits 2>/dev/null
}
