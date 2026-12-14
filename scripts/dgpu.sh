#!/usr/bin/env bash
# Waybar custom module for an NVIDIA GPU. Runs continuously, one JSON line per update.
#   Laptop dGPU (runtime PM): every 3 s, asleep, idle (awake, nobody using it: the seconds
#     before it sleeps) or busy with its usage %. Never wakes it or keeps it awake (nvidia.sh).
#   Always-on GPU (a desktop): usage % every second from one long-running nvidia-smi, with
#     class "on" and no state colours.
# Tooltip while in use: usage, temperature and VRAM; on the laptop also the programs using the
# dGPU, since any of them keeps it awake (on a desktop nearly everything uses the GPU).
. "$(dirname "$(realpath "$0")")/nvidia.sh"
icon="󰢮"
FIELDS=utilization.gpu,temperature.gpu,memory.used,memory.total
nvidia_find || { echo '{"text":"","class":"none"}'; exec sleep infinity; }

# busy_line <class> <name> <use> <temp> <used> <total> <users>
busy_line() {
    local tip="$2 $3% used, $(printf '%.0f' "${4:-0}")°C\\nVRAM $5 / $6 MiB"
    [ -n "$7" ] && tip+="\\nUsed by: $7"
    printf '{"text":"%s %s%%","class":"%s","alt":"%s","percentage":%s,"tooltip":"%s"}\n' \
        "$icon" "$3" "$1" "$1" "${3:-0}" "$tip"
}
# Our own nvidia-smi isn't a user worth listing.
users() { nvidia_users | grep -vx nvidia-smi | paste -sd, - | sed 's/,/, /g'; }

if [ "$(cat "$NV_DEV/power/control" 2>/dev/null)" != auto ]; then
    nvidia-smi -i "${NV_DEV##*/}" --query-gpu=$FIELDS --format=csv,noheader,nounits -lms 1000 |
    while IFS=', ' read -r use temp used total; do
        busy_line on GPU "$use" "$temp" "$used" "$total" ""
    done
    exit
fi

while :; do
    case $(nvidia_state) in
        asleep) printf '{"text":"%s","class":"asleep","alt":"asleep","tooltip":"dGPU asleep"}\n' "$icon" ;;
        idle) printf '{"text":"%s","class":"idle","alt":"idle","tooltip":"dGPU awake, idle: nothing is using it"}\n' "$icon" ;;
        busy)
            IFS=', ' read -r use temp used total < <(nvidia_query $FIELDS)
            busy_line busy dGPU "$use" "$temp" "$used" "$total" "$(users)" ;;
    esac
    sleep 3
done
