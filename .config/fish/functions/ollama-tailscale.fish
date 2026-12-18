function ollama-tailscale --description "Alternar o gestionar exposición de Ollama en LAN y Tailscale"
    set -l accion $argv[1]
    test -z "$accion"; and set accion "toggle"

    set -l lan_ip (ip route get 1.1.1.1 2>/dev/null | awk '/src/ {print $7; exit}')
    set -l ts_ip (tailscale ip -4 2>/dev/null)

    switch $accion
        case status -s
            if systemctl --user is-active --quiet ollama-tailscale
                set_color green --bold
                echo "● Ollama está EXPUESTO en tu red"
                set_color normal
                if test -n "$lan_ip"
                    echo "  🌐 LAN (Wi-Fi / Termux): http://$lan_ip:11434"
                end
                if test -n "$ts_ip"
                    echo "  🔒 Tailscale (Remoto):   http://$ts_ip:11434"
                end
                echo ""
                set_color yellow
                echo "Para conectar desde Termux en tu teléfono (misma Wi-Fi):"
                set_color normal
                echo "  export OLLAMA_HOST=\"http://$lan_ip:11434\""
                echo "  ollama list"
                echo ""
                set_color yellow
                echo "Para conectar desde Tailscale (tu primo o datos móviles):"
                set_color normal
                echo "  export OLLAMA_HOST=\"http://$ts_ip:11434\""
            else
                set_color red --bold
                echo "○ Ollama NO está expuesto en la red"
                set_color normal
                echo "  (Actualmente solo escucha en local: 127.0.0.1:11434)"
            end

        case on start enable
            if test -z "$lan_ip" -a -z "$ts_ip"
                set_color red
                echo "❌ No se detectó ninguna interfaz de red activa (LAN ni Tailscale)."
                set_color normal
                return 1
            end
            systemctl --user start ollama-tailscale
            if systemctl --user is-active --quiet ollama-tailscale
                set_color green --bold
                echo "🟢 Ollama expuesto correctamente en la red:"
                set_color normal
                if test -n "$lan_ip"
                    echo "  🌐 LAN (Termux / Wi-Fi): http://$lan_ip:11434"
                end
                if test -n "$ts_ip"
                    echo "  🔒 Tailscale (Remoto):   http://$ts_ip:11434"
                end
                echo ""
                echo "📋 En Termux (teléfono):"
                set_color cyan
                echo "   export OLLAMA_HOST=\"http://$lan_ip:11434\""
                set_color normal
                notify-send -a "Ollama" "Ollama Red" "🟢 Expuesto en LAN ($lan_ip) y Tailscale ($ts_ip)" 2>/dev/null
            else
                set_color red
                echo "❌ Error al iniciar el servicio ollama-tailscale."
                set_color normal
                return 1
            end

        case off stop disable
            systemctl --user stop ollama-tailscale
            set_color yellow
            echo "🔒 Ollama ya NO está expuesto en la red."
            set_color normal
            notify-send -a "Ollama" "Ollama Red" "🔒 Exposición en red desactivada" 2>/dev/null

        case toggle
            if systemctl --user is-active --quiet ollama-tailscale
                ollama-tailscale off
            else
                ollama-tailscale on
            end

        case -h --help help
            set_color cyan --bold
            echo "=== GESTIÓN DE OLLAMA EN RED (LAN & TAILSCALE) ==="(set_color normal)
            echo "Uso: ollama-tailscale [on | off | toggle | status]"
            echo ""
            echo "Opciones:"
            echo "  (sin args) Alterna el estado (on -> off / off -> on)"
            echo "  status     Muestra el estado actual y las URLs (LAN / Tailscale)"
            echo "  on         Activa la exposición en LAN y Tailscale"
            echo "  off        Desactiva la exposición"
            return 0

        case '*'
            set_color red
            echo "Comando no reconocido: $accion"
            set_color normal
            echo "Uso: ollama-tailscale [on|off|toggle|status]"
            return 1
    end
end
