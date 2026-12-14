#!/usr/bin/env bash
# Waybar custom module: CPU temperature in the bar; CPU, GPU and ambient in the tooltip.
# Finds the sensors itself, so it works on every device:
#   CPU      coretemp "Package id 0" (else the x86_pkg_temp thermal zone)
#   ambient  the Super I/O chip's SYSTIN (nct67xx boards); else the ACPI thermal zone, labelled
#            as a board reading (laptops usually have no ambient sensor)
#   GPU      NVIDIA through nvidia-smi. A GPU with runtime PM (laptop dGPU) is queried only while
#            another process has it open, so the query never wakes it or keeps it awake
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
for d in /sys/bus/pci/devices/*; do
    [ "$(cat "$d/vendor")" = 0x10de ] && [[ "$(cat "$d/class")" == 0x03* ]] || continue
    if [ "$(cat "$d/power/control" 2>/dev/null)" = auto ]; then
        # Runtime PM (a laptop dGPU): every nvidia-smi call resets the driver's idle timer, so
        # polling an otherwise unused GPU keeps it awake (measured on victus: asleep 21 s after
        # use without polling, never with it). So query only while some other process has the
        # GPU open; it is awake for that process anyway, and once it closes the GPU can sleep.
        minor=$(awk '/Device Minor/ {print $3}' /proc/driver/nvidia/gpus/"${d##*/}"/information 2>/dev/null)
        if [ "$(cat "$d/power/runtime_status")" = suspended ]; then
            gpu="asleep"
        elif [ -n "$minor" ] && [ -n "$(find /proc/[0-9]*/fd -lname "/dev/nvidia$minor" -print -quit 2>/dev/null)" ]; then
            t=$(nvidia-smi -i "${d##*/}" --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null)
            gpu=${t:+$(printf '%.0f' "$t")°C}
            gpu=${gpu:-awake}
        else
            gpu="awake, idle"
        fi
    else
        t=$(nvidia-smi -i "${d##*/}" --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null)
        [ -n "$t" ] && gpu="$(printf '%.0f' "$t")°C"
    fi
    break
done

row() { printf '%-13s %s' "$1" "$2"; }
lines=("$(row CPU "${cpu:-?}°C")")
[ -n "$gpu" ] && lines+=("$(row GPU "$gpu")")
[ -n "$ambient" ] && lines+=("$(row "$ambient_label" "${ambient}°C")")
tooltip=$(printf '%s\\n' "${lines[@]}"); tooltip=${tooltip%\\n}

c=${cpu:-0}
if (( c < LOW )); then alt=low; elif (( c < HIGH )); then alt=normal; else alt=high; fi
class=$alt; (( c >= CRITICAL )) && class="$alt critical"
printf '{"text":"%s°C","alt":"%s","class":"%s","tooltip":"%s"}\n' "${cpu:-?}" "$alt" "$class" "$tooltip"
