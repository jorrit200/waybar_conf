#!/usr/bin/env bash
# Waybar custom module: CPU temperature in the bar; CPU, GPU and ambient in the tooltip.
# Finds the sensors itself, so it works on every device:
#   CPU      coretemp "Package id 0" (else the x86_pkg_temp thermal zone)
#   ambient  the Super I/O chip's SYSTIN (nct67xx boards); else the ACPI thermal zone, labelled
#            as a board reading (laptops usually have no ambient sensor)
#   GPU      NVIDIA through nvidia-smi, never waking a laptop dGPU or keeping it awake (nvidia.sh)
# "alt" is low, normal or high (icon); class "critical" from CRITICAL °C.
LOW=35 HIGH=60 CRITICAL=80

hwmon() { # <hwmon name regex> [label]: prints °C, or nothing
    local h t
    for h in /sys/class/hwmon/hwmon*; do
        grep -qE "^($1)\$" "$h/name" 2>/dev/null || continue
        for t in "$h"/temp*_input; do
            if [ -z "${2:-}" ] || [ "$(cat "${t%_input}_label" 2>/dev/null)" = "$2" ]; then
                echo $(( $(cat "$t") / 1000 )); return
            fi
        done
    done
}
zone() { # <thermal zone type>
    local z
    for z in /sys/class/thermal/thermal_zone*; do
        [ "$(cat "$z/type")" = "$1" ] && { echo $(( $(cat "$z/temp") / 1000 )); return; }
    done
}

cpu=$(hwmon coretemp "Package id 0"); cpu=${cpu:-$(zone x86_pkg_temp)}
ambient=$(hwmon 'nct6[0-9]+' SYSTIN); ambient_label=Ambient
if [ -z "$ambient" ]; then ambient=$(zone acpitz); ambient_label="Board (ACPI)"; fi

gpu=""
. "$(dirname "$(realpath "$0")")/nvidia.sh"
if nvidia_find; then
    case $(nvidia_state) in
        asleep) gpu="asleep" ;;
        idle) gpu="awake, idle" ;;
        busy) t=$(nvidia_query temperature.gpu); gpu=${t:+$(printf '%.0f' "$t")°C}; gpu=${gpu:-awake} ;;
    esac
fi

row() { printf '%-13s %s' "$1" "$2"; }
lines=("$(row CPU "${cpu:-?}°C")")
[ -n "$gpu" ] && lines+=("$(row GPU "$gpu")")
[ -n "$ambient" ] && lines+=("$(row "$ambient_label" "${ambient}°C")")
tooltip=$(printf '%s\\n' "${lines[@]}"); tooltip=${tooltip%\\n}

c=${cpu:-0}
if (( c < LOW )); then alt=low; elif (( c < HIGH )); then alt=normal; else alt=high; fi
class=$alt; (( c >= CRITICAL )) && class="$alt critical"
printf '{"text":"%s°C","alt":"%s","class":"%s","tooltip":"%s"}\n' "${cpu:-?}" "$alt" "$class" "$tooltip"
