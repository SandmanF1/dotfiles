source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

starship init fish | source

# opencode
fish_add_path /home/sandman/.opencode/bin

# --- CONTROL DE IA LOCAL (OLLAMA & OPEN INTERPRETER) ---

function ia --description "Gestor unificado de Inteligencia Artificial local"
    set -l subcomando $argv[1]

    switch "$subcomando"
        case "-h" "--help" "help"
            echo (set_color cyan --bold)"=== GESTOR UNIFICADO DE IA (OLLAMA & OPEN INTERPRETER) ==="(set_color normal)
            echo ""
            echo (set_color yellow)"Uso:"(set_color normal)" ia [COMANDO/FLAG] [ARGUMENTOS...]"
            echo ""
            echo (set_color green)"Comandos de gestión y utilidades:"(set_color normal)
            echo "  "(set_color --bold)"ia -esperame"(set_color normal)" [modelo] [tiempo]   Fija el modelo en memoria VRAM/RAM (def: qwen3.6:35b-64k, 2h)."
            echo "  "(set_color --bold)"ia -libera"(set_color normal)"                     Expulsa todos los modelos de la memoria de inmediato."
            echo "  "(set_color --bold)"ia -captura"(set_color normal)"                    OCR y análisis del portapapeles con Qwen 2.5-VL 7B."
            echo "  "(set_color --bold)"ia -fisica"(set_color normal)" [-qwen] [-pdf] [txt] Transcribe problema con Qwen 2.5-VL y resuelve con DeepSeek-R1."
            echo "  "(set_color --bold)"ia -correo"(set_color normal)" [opciones...]       Gestión de correos automatizada (ia-correos.py)."
            echo "  "(set_color --bold)"ia -h"(set_color normal)", "(set_color --bold)"--help"(set_color normal)"                Muestra este instructivo de ayuda."
            echo ""
            echo (set_color green)"Open Interpreter (por defecto si no se pasa comando de gestión):"(set_color normal)
            echo "  "(set_color --bold)"ia"(set_color normal)"                             Lanza Open Interpreter con qwen3.6:35b-64k (por defecto)."
            echo "  "(set_color --bold)"ia -q36"(set_color normal)"                        Usa Qwen 3.6 35B MoE 64k (ollama/qwen3.6:35b-64k)."
            echo "  "(set_color --bold)"ia -q38"(set_color normal)"                        Usa Qwen 3.8 27B (ollama/qwen3.8:27b)."
            echo "  "(set_color --bold)"ia -ds"(set_color normal)"                         Usa DeepSeek-R1 32B (ollama/deepseek-r1:32b)."
            echo "  "(set_color --bold)"ia -q25"(set_color normal)"                        Usa Qwen 2.5 Coder 1.5B (ollama/qwen2.5-coder:1.5b)."
            echo "  "(set_color --bold)"ia -vl"(set_color normal)"                         Usa Qwen 2.5-VL 7B (ollama/qwen2.5vl:7b)."
            echo ""
            return 0

        case "-esperame"
            set -l modelo "qwen3.6:35b-64k"
            test (count $argv) -ge 2; and test -n "$argv[2]"; and set modelo $argv[2]
            set -l tiempo "2h"
            test (count $argv) -ge 3; and test -n "$argv[3]"; and set tiempo $argv[3]
            curl -s http://localhost:11434/api/generate -d "{\"model\": \"$modelo\", \"keep_alive\": \"$tiempo\"}" > /dev/null
            echo "🔒 Modelo $modelo fijado en memoria por: $tiempo"

        case "-libera"
            for m in (ollama ps | awk 'NR>1 {print $1}')
                curl -s http://localhost:11434/api/generate -d "{\"model\": \"$m\", \"keep_alive\": 0}" > /dev/null
                echo "🧹 Liberado de memoria: $m"
            end

        case "-captura"
            set -l img "/tmp/portapapeles_ia.png"
            if not wl-paste --type image/png > $img 2>/dev/null
                notify-send "IA Local" "❌ No hay ninguna imagen en el portapapeles."
                echo "❌ No hay ninguna imagen copiada en el portapapeles."
                return 1
            end
            notify-send "IA Local" "Analizando imagen con Qwen 2.5-VL (RX 7600)..."
            set -l resp (ollama run qwen2.5vl:7b "Extrae el texto, resume el aviso o transcribe las ecuaciones a LaTeX limpio de esta imagen: $img")
            echo "$resp" | wl-copy
            echo "$resp"
            notify-send "IA Local (Texto copiado)" "$resp"

        case "-fisica"
            set -l img "/tmp/problema_fisica.png"
            if not wl-paste --type image/png > $img 2>/dev/null
                echo "❌ Copia primero la imagen del problema al portapapeles."
                return 1
            end

            set -l flag_qwen 0
            set -l flag_pdf 0
            set -l instruccion ""

            for arg in $argv[2..]
                if test "$arg" = "-qwen"
                    set flag_qwen 1
                else if test "$arg" = "-pdf"
                    set flag_pdf 1
                else
                    set instruccion "$instruccion $arg"
                end
            end

            set instruccion (string trim "$instruccion")
            if test -z "$instruccion"
                set instruccion "Resuelve este problema físico/matemático paso a paso con rigor absoluto."
            end

            echo "⚙️  Transcribiendo enunciado y fórmulas con Qwen 2.5-VL..."
            set -l enunciado (ollama run qwen2.5vl:7b "Actúa como OCR científico exacto. Transcribe el texto y pasa las fórmulas a LaTeX limpio: $img")

            echo "⚙️  Resolviendo problema con modelo de razonamiento..."
            if test $flag_qwen -eq 1
                set -l resultado (ollama run qwen3.8:27b "$instruccion\n\nEnunciado:\n$enunciado")
            else
                set -l resultado (ollama run deepseek-r1:32b "$instruccion\n\nEnunciado:\n$enunciado")
            end

            if test $flag_pdf -eq 1
                set -l id_temporal (date +%s%N)
                set -l archivo_md "/tmp/resolucion_$id_temporal.md"
                set -l archivo_pdf "/tmp/Resolucion_Fisica_$id_temporal.pdf"
                
                set -l bucle_activo 1
                while test $bucle_activo -eq 1
                    echo "📄 Compilando código LaTeX a PDF..."
                    echo "$resultado" > $archivo_md
                    pandoc $archivo_md -o $archivo_pdf -V geometry:margin=1in
                    
                    xdg-open $archivo_pdf > /dev/null 2>&1 & disown
                    
                    echo ""
                    read -l -P "🤔 ¿Qué deseas hacer? [G]uardar / [C]orregir / [D]escartar: " accion
                    
                    if test "$accion" = "g" -o "$accion" = "G"
                        read -l -P "📁 Ingresa la ruta de destino (ej. ~/Documentos/tarea.pdf): " ruta_destino
                        set -l ruta_expandida (string replace -r '^~' "$HOME" "$ruta_destino")
                        mkdir -p (dirname "$ruta_expandida")
                        cp "$archivo_pdf" "$ruta_expandida"
                        echo "✅ PDF guardado exitosamente en: $ruta_expandida"
                        set bucle_activo 0
                    else if test "$accion" = "c" -o "$accion" = "C"
                        read -l -P "Tú (ej. 'Corrige la integral final') > " correccion
                        echo "⚙️  Regenerando resolución..."
                        set -l prompt_correccion "Esta fue tu respuesta anterior:\n$resultado\n\nEl usuario solicita esta corrección: $correccion\nReescribe la resolución completa y corregida en formato Markdown con ecuaciones LaTeX."
                        if test $flag_qwen -eq 1
                            set resultado (ollama run qwen3.8:27b "$prompt_correccion")
                        else
                            set resultado (ollama run deepseek-r1:32b "$prompt_correccion")
                        end
                    else
                        echo "🗑️  Descartado. Archivo temporal en $archivo_pdf se eliminará al reiniciar."
                        set bucle_activo 0
                    end
                end
            else
                echo -e "\n$resultado"
            end

        case "-correo"
            ~/.local/bin/ia-correos.py $argv[2..]

        case "*"
            # Modo Open Interpreter por defecto
            set -l modelo "ollama/qwen3.6:35b-64k"
            set -l flags_extra

            for arg in $argv
                if test "$arg" = "-ds"
                    set modelo "ollama/deepseek-r1:32b"
                else if test "$arg" = "-q36"
                    set modelo "ollama/qwen3.6:35b-64k"
                else if test "$arg" = "-q38"
                    set modelo "ollama/qwen3.8:27b"
                else if test "$arg" = "-q25"
                    set modelo "ollama/qwen2.5-coder:1.5b"
                else if test "$arg" = "-vl"
                    set modelo "ollama/qwen2.5vl:7b"
                else
                    set flags_extra $flags_extra $arg
                end
            end

            echo "🚀 Lanzando Open Interpreter con: $modelo"
            ~/.local/bin/interpreter --model $modelo --config ~/.memoria_agente.yaml $flags_extra
    end
end

# Alias de compatibilidad hacia atrás
function ia-esperame; ia -esperame $argv; end
function ia-libera; ia -libera $argv; end
function ia-captura; ia -captura $argv; end
function ia-fisica; ia -fisica $argv; end
function ia-correo; ia -correo $argv; end

# Added by Antigravity CLI installer
set -gx PATH "/home/sandman/.local/bin" $PATH
