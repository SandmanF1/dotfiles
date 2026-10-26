function fish_greeting
    # Comprobar si estamos en Code - OSS / VS Code
    if test "$TERM_PROGRAM" = "vscode" -o "$TERM_PROGRAM" = "code-oss"; or set -q VSCODE_PID; or set -q INSIDE_CODE_OSS
        # Mensaje para la terminal integrada de Code - OSS
        echo (set_color blue)"[Arch]" (set_color red)"[Ryzen 9 5900XT]" (set_color green)"[4x16Gb CL18 3200Mhz]" (set_color white)"[RX7600]" (set_color fab387)"[250Gb SSD] [6Tb HDD]" (set_color cyan)"[btrfs]"
    else
        # Mensaje habitual para Kitty o terminales externas
        
    end
end
