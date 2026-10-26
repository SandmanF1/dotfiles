function clear --description 'clear + fastfetch'
    # Limpiar el texto estándar
    command clear
    # Limpiar la memoria gráfica de Kitty si estamos en esa terminal
    if test "$TERM" = "xterm-kitty"
        kitty +kitten icat --clear 2>/dev/null
    end
    if not set -q INSIDE_CODE_OSS
        if test "$COLUMNS" -ge 80; and test "$LINES" -ge 20
            fastfetch
        end
    end
end
