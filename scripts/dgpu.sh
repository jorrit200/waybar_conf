#!/usr/bin/env bash
# Waybar custom module for a laptop's NVIDIA dGPU: asleep, idle (awake, nobody using it: the
# seconds before it sleeps) or busy with its usage %. Never wakes it or keeps it awake; see
# nvidia.sh. Tooltip when busy: usage, temperature, VRAM and the programs using it.
. "$(dirname "$(realpath "$0")")/nvidia.sh"
icon=$'\U000f08ae'
nvidia_find || { echo '{"text":"","class":"none"}'; exit 0; }
case $(nvidia_state) in
    asleep) printf '{"text":"%s","class":"asleep","alt":"asleep","tooltip":"dGPU asleep"}\n' "$icon" ;;
    idle) printf '{"text":"%s","class":"idle","alt":"idle","tooltip":"dGPU awake, idle: nothing is using it"}\n' "$icon" ;;
    busy)
        IFS=', ' read -r use temp used total < <(nvidia_query utilization.gpu,temperature.gpu,memory.used,memory.total)
        users=$(nvidia_users | paste -sd, - | sed 's/,/, /g')
        tip="dGPU ${use:-?}% used, $(printf '%.0f' "${temp:-0}")°C\\nVRAM ${used:-?} / ${total:-?} MiB"
        [ -n "$users" ] && tip+="\\nUsed by: $users"
        printf '{"text":"%s %s%%","class":"busy","alt":"busy","percentage":%s,"tooltip":"%s"}\n' \
            "$icon" "${use:-?}" "${use:-0}" "$tip" ;;
esac
