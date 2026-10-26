#!/bin/sh

# RAM (MemTotal, MemAvailable en kB)
mem_total_kb=$(awk '/MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
mem_avail_kb=$(awk '/MemAvailable:/ {print $2}' /proc/meminfo 2>/dev/null || echo 0)
mem_used_kb=$((mem_total_kb - mem_avail_kb))

# VRAM (amdgpu sysfs en bytes)
vram_used_bytes=$(cat /sys/class/drm/card*/device/mem_info_vram_used 2>/dev/null || echo 0)
vram_total_bytes=$(cat /sys/class/drm/card*/device/mem_info_vram_total 2>/dev/null || echo 0)

awk -v mu="$mem_used_kb" -v mt="$mem_total_kb" -v vu="$vram_used_bytes" -v vt="$vram_total_bytes" '
BEGIN {
    ram_used = mu / 1024 / 1024
    ram_total = mt / 1024 / 1024
    vram_used = vu / 1024 / 1024 / 1024
    vram_total = vt / 1024 / 1024 / 1024

    text = sprintf("%.1fG/%.1fG", ram_used, ram_total)
    tooltip = sprintf("RAM: %.2fG/%.2fG\\nVRAM: %.2fG/%.2fG", ram_used, ram_total, vram_used, vram_total)

    printf "{\"text\": \"%s\", \"tooltip\": \"%s\"}\n", text, tooltip
}
'
