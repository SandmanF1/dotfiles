#!/bin/sh

STATE_FILE_CPU="/tmp/waybar_cpu_prev"
STATE_FILE_GPU="/tmp/waybar_gpu_prev"

# 1. Proceso que más CPU consume
top_cpu_proc=$(ps -eo comm,%cpu --sort=-%cpu 2>/dev/null | grep -v -E "^(COMMAND|ps|grep|awk|head|sed|sh|bash)" | head -n 1 | awk '{print $1}')
[ -z "$top_cpu_proc" ] && top_cpu_proc="idle"

# 2. Proceso que más GPU consume (a través de fdinfo de amdgpu)
curr_gpu_data=$(
    for pid in $(grep -sl "drm-driver:.*amdgpu" /proc/[0-9]*/fdinfo/* 2>/dev/null | cut -d/ -f3 | sort -u); do
        comm=$(cat /proc/$pid/comm 2>/dev/null)
        [ -z "$comm" ] && continue
        total_gfx=$(awk '/drm-engine-gfx:/ { sum += $2 } END { printf "%.0f", sum }' /proc/$pid/fdinfo/* 2>/dev/null)
        total_vram=$(awk '/drm-total-vram:/ { val=$2; unit=$3; if (unit == "MiB") val*=1024; else if (unit == "GiB") val*=1048576; sum+=val } END { printf "%.0f", sum }' /proc/$pid/fdinfo/* 2>/dev/null)
        echo "$pid $comm $total_gfx $total_vram"
    done
)
prev_gpu_data=$(cat "$STATE_FILE_GPU" 2>/dev/null)
echo "$curr_gpu_data" > "$STATE_FILE_GPU"

top_gpu_proc=$(awk -v prev="$prev_gpu_data" -v curr="$curr_gpu_data" '
BEGIN {
    n1 = split(prev, lines1, "\n")
    for (i = 1; i <= n1; i++) {
        split(lines1[i], p)
        if (p[1] != "") prev_gfx[p[1]] = p[3]
    }

    n2 = split(curr, lines2, "\n")
    max_d = 0
    top_active = ""
    max_vram = 0
    top_vram = ""

    for (i = 1; i <= n2; i++) {
        split(lines2[i], p)
        pid = p[1]; comm = p[2]; gfx = p[3]; vram = p[4]
        if (pid == "") continue

        # Identificar app activa por delta de render 3D
        if (pid in prev_gfx) {
            d = gfx - prev_gfx[pid]
            if (d > max_d && comm != "Hyprland") {
                max_d = d
                top_active = comm
            }
        }
        # Identificar app por mayor asignación de VRAM
        if (vram > max_vram && comm != "Hyprland") {
            max_vram = vram
            top_vram = comm
        }
    }

    if (max_d > 0) {
        print top_active
    } else if (top_vram != "") {
        print top_vram
    } else {
        print "idle"
    }
}
')
[ -z "$top_gpu_proc" ] && top_gpu_proc="idle"

# 3. Uso total de GPU (%)
gpu_busy=$(cat /sys/class/drm/card*/device/gpu_busy_percent 2>/dev/null || echo 0)

# 4. Uso total de CPU (%) y generación de JSON para Waybar
awk -v sf="$STATE_FILE_CPU" -v top_cpu="$top_cpu_proc" -v top_gpu="$top_gpu_proc" -v gpu="$gpu_busy" '
BEGIN {
    if ((getline line < sf) > 0) {
        split(line, p)
        close(sf)
    }

    while ((getline < "/proc/stat") > 0) {
        if ($1 == "cpu") {
            idle = $5 + $6
            non_idle = $2 + $3 + $4 + $7 + $8 + $9
            total = idle + non_idle
            break
        }
    }
    close("/proc/stat")

    printf "%.0f %.0f\n", total, idle > sf
    close(sf)

    if (length(p) >= 2) {
        total_d = total - p[1]
        idle_d = idle - p[2]

        if (total_d > 0) {
            usage = int(((total_d - idle_d) * 100.0) / total_d)
        } else {
            usage = 0
        }
    } else {
        usage = 0
    }

    text = sprintf("%d", usage)
    tooltip = sprintf("CPU: %d%% | %s\\nGPU: %d%% | %s", usage, top_cpu, gpu, top_gpu)

    printf "{\"text\": \"%s\", \"tooltip\": \"%s\"}\n", text, tooltip
}
'
