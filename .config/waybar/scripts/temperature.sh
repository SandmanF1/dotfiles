#!/bin/sh
sensors | awk '
/^Tctl:/ { cpu = int($2) }
/^edge:/ { if (!gpu) gpu = int($2) }
END {
    printf "{\"text\": \"%d\", \"tooltip\": \"CPU: %d°C\\nGPU: %d°C\"}\n", cpu, cpu, gpu
}
'
