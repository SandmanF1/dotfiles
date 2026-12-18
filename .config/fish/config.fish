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
            set_color cyan --bold
            echo "=== GESTOR UNIFICADO DE IA (OLLAMA & OPEN INTERPRETER) ==="
            set_color normal
            echo ""
            set_color yellow
            echo "Uso:"
            set_color normal
            echo "  ia [COMANDO/FLAG] [ARGUMENTOS...]"
            echo ""
            set_color green
            echo "Comandos de gestión y utilidades:"
            set_color normal
            echo "  ia -esperame [modelo] [tiempo]   Fija el modelo en memoria VRAM/RAM (def: tiel-coder:35b)."
            echo "  ia -stop (o -libera)           Descarga y libera modelos Ollama de VRAM/RAM."
            echo "  ia -captura                    OCR y análisis del portapapeles con Qwen4 35B-A3B Instruct."
            echo "  ia -fisica [-tiel|-q4i] [-pdf] [txt] Transcribe con Qwen4 Instruct y resuelve con Qwen4 Thinking."
            echo "  ia -correo [opciones...]       Gestión de correos automatizada (ia-correos.py)."
            echo "  ia -sobre [pregunta...]        Consulta o interactúa sobre la última respuesta archivada."
            echo "  ia -tailscale [on|off|status]  Alterna o gestiona exposición en Tailscale (-ts)."
            echo "  ia -h, --help                  Muestra este instructivo de ayuda."
            echo ""
            set_color green
            echo "Open Interpreter (por defecto si no se pasa comando de gestión):"
            set_color normal
            echo "  ia                             Lanza Open Interpreter con Tiel-Coder 35B (ollama/tiel-coder:35b)."
            echo "  ia -tiel                       Usa Tiel-Coder 35B (ollama/tiel-coder:35b)."
            echo "  ia -q4 (o -q4t)                Usa Qwen4 35B-A3B Thinking (ollama/qwen4:35b-a3b-thinking)."
            echo "  ia -q4i (o -instruct)          Usa Qwen4 35B-A3B Instruct (ollama/qwen4:35b-a3b-instruct)."
            echo "  ia -mellum                     Usa Mellum 2.1 12B CPU (ollama/mellum-2.1:12b)."
            echo "  ia -q25                        Usa Qwen 2.5 Coder 1.5B (ollama/qwen2.5-coder:1.5b)."
            echo ""
            return 0

        case "-esperame"
            if contains -- "$argv[2]" -h --help help
                set_color yellow
                echo "Uso:"
                set_color normal
                echo "  ia -esperame [modelo] [tiempo]  (o: ia-esperame [modelo] [tiempo])"
                echo ""
                echo "Fija un modelo en Ollama para evitar descargas tras inactividad."
                echo ""
                echo "Parámetros:"
                echo "  modelo   Nombre del modelo (por defecto: tiel-coder:35b)"
                echo "  tiempo   Tiempo de permanencia para Ollama (ej. 30m, 2h, -1 para indefinido; por defecto: 2h)"
                return 0
            end
            set -l modelo "tiel-coder:35b"
            test (count $argv) -ge 2; and test -n "$argv[2]"; and set modelo $argv[2]
            set -l tiempo "2h"
            test (count $argv) -ge 3; and test -n "$argv[3]"; and set tiempo $argv[3]
            curl -s http://localhost:11434/api/generate -d "{\"model\": \"$modelo\", \"keep_alive\": \"$tiempo\"}" > /dev/null
            echo "🔒 Modelo Ollama $modelo fijado en memoria por: $tiempo"

        case "-stop" "--stop" "-libera" "--libera"
            if contains -- "$argv[2]" -h --help help
                set_color yellow
                echo "Uso:"
                set_color normal
                echo "  ia -stop  (o: ia-stop, ia -libera)"
                echo ""
                echo "Descarga los modelos activos de VRAM y RAM en Ollama."
                return 0
            end
            for m in (ollama ps | awk 'NR>1 {print $1}')
                curl -s http://localhost:11434/api/generate -d "{\"model\": \"$m\", \"keep_alive\": 0}" > /dev/null
                echo "🧹 Ollama: Modelo $m descargado de memoria."
            end

        case "-captura"
            if contains -- "$argv[2]" -h --help help
                set_color yellow
                echo "Uso:"
                set_color normal
                echo "  ia -captura  (o: ia-captura)"
                echo ""
                echo "Toma la imagen del portapapeles (Wayland), realiza OCR/análisis con Qwen4 Instruct y copia el texto al portapapeles."
                return 0
            end
            set -l img "/tmp/portapapeles_ia.png"
            if not wl-paste --type image/png > $img 2>/dev/null
                notify-send "IA Local" "❌ No hay ninguna imagen en el portapapeles."
                echo "❌ No hay ninguna imagen copiada en el portapapeles."
                return 1
            end
            notify-send "IA Local" "Analizando imagen con Qwen4 35B-A3B Instruct (RX 7600)..."
            set -l resp (ollama run qwen4:35b-a3b-instruct "Extrae el texto, resume el aviso o transcribe las ecuaciones a LaTeX limpio de esta imagen: $img")
            echo "$resp" | wl-copy
            echo "$resp"
            notify-send "IA Local (Texto copiado)" "$resp"

        case "-fisica"
            if contains -- "-h" $argv[2..]; or contains -- "--help" $argv[2..]; or contains -- "help" $argv[2..]
                set_color yellow
                echo "Uso:"
                set_color normal
                echo "  ia -fisica [-tiel|-q4i] [-pdf] [instrucción extra...]"
                echo "  (o: ia-fisica [-tiel|-q4i] [-pdf] [instrucción])"
                echo ""
                echo "Transcribe enunciados/fórmulas de una imagen en el portapapeles con Qwen4 Instruct y resuelve con rigor analítico."
                echo ""
                echo "Opciones:"
                echo "  -tiel     Usa Tiel-Coder 35B en lugar de Qwen4 Thinking"
                echo "  -q4i      Usa Qwen4 Instruct en lugar de Qwen4 Thinking"
                echo "  -pdf      Modo interactivo: compila en LaTeX a PDF (Pandoc) con opción de corregir o guardar"
                echo "  [texto]   Instrucción específica o enfoque guiado para la resolución"
                return 0
            end
            set -l img "/tmp/problema_fisica.png"
            if not wl-paste --type image/png > $img 2>/dev/null
                echo "❌ Copia primero la imagen del problema al portapapeles."
                return 1
            end

            set -l modelo_fisica "qwen4:35b-a3b-thinking"
            set -l flag_pdf 0
            set -l instruccion ""

            for arg in $argv[2..]
                if test "$arg" = "-tiel"
                    set modelo_fisica "tiel-coder:35b"
                else if test "$arg" = "-q4i" -o "$arg" = "-instruct"
                    set modelo_fisica "qwen4:35b-a3b-instruct"
                else if test "$arg" = "-q4" -o "$arg" = "-q4t"
                    set modelo_fisica "qwen4:35b-a3b-thinking"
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

            echo "⚙️  Transcribiendo enunciado y fórmulas con Qwen4 Instruct..."
            set -l enunciado (ollama run qwen4:35b-a3b-instruct "Actúa como OCR científico exacto. Transcribe el texto y pasa las fórmulas a LaTeX limpio: $img")

            echo "⚙️  Resolviendo problema con $modelo_fisica..."
            set -l resultado (ollama run $modelo_fisica "$instruccion\n\nEnunciado:\n$enunciado")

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
                        echo "⚙️  Regenerando resolución con $modelo_fisica..."
                        set -l prompt_correccion "Esta fue tu respuesta anterior:\n$resultado\n\nEl usuario solicita esta corrección: $correccion\nReescribe la resolución completa y corregida en formato Markdown con ecuaciones LaTeX."
                        set resultado (ollama run $modelo_fisica "$prompt_correccion")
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

        case "-sobre" "-previa"
            if contains -- "$argv[2]" -h --help help
                set_color yellow
                echo "Uso:"
                set_color normal
                echo "  ia -sobre [pregunta...]  (o: ia -previa [pregunta...])"
                echo ""
                echo "Interactúa o formula preguntas sobre la última respuesta archivada en xOllama."
                echo ""
                echo "Opciones:"
                echo "  (sin args)  Muestra en pantalla el contenido exacto de la última respuesta guardada."
                echo "  [pregunta]  Envía la consulta junto con el contexto previo a Qwen4 Thinking."
                return 0
            end
            set -l archivo "$HOME/.local/state/xollama_history/ultima_respuesta.md"
            if not test -f "$archivo"
                echo "❌ No hay ninguna respuesta previa registrada en $archivo."
                return 1
            end
            set -l pregunta "$argv[2..]"
            if test -z "$pregunta"
                echo "ℹ️  Contenido de la última respuesta guardada:"
                cat "$archivo"
                return 0
            end
            echo "🔍 Consultando sobre la respuesta previa..."
            set -l contexto (cat "$archivo")
            ollama run qwen4:35b-a3b-thinking "Basándote en el siguiente resultado o deducción previa:\n\n$contexto\n\nResponde a la siguiente consulta del usuario sobre lo realizado:\n$pregunta"

        case "-tailscale" "-ts" "-red"
            ollama-tailscale $argv[2..]

        case "*"
            # Modo Open Interpreter por defecto (Ollama con Tiel-Coder 35B)
            set -l modelo "ollama/tiel-coder:35b"
            set -l flags_extra

            for arg in $argv
                if test "$arg" = "-tiel"
                    set modelo "ollama/tiel-coder:35b"
                else if test "$arg" = "-q4" -o "$arg" = "-q4t" -o "$arg" = "-thinking"
                    set modelo "ollama/qwen4:35b-a3b-thinking"
                else if test "$arg" = "-q4i" -o "$arg" = "-instruct"
                    set modelo "ollama/qwen4:35b-a3b-instruct"
                else if test "$arg" = "-mellum"
                    set modelo "ollama/mellum-2.1:12b"
                else if test "$arg" = "-q25"
                    set modelo "ollama/qwen2.5-coder:1.5b"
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
function ia-stop; ia -stop $argv; end
function ia-libera; ia -stop $argv; end
function ia-captura; ia -captura $argv; end
function ia-fisica; ia -fisica $argv; end
function ia-correo; ia -correo $argv; end
function ia-tailscale; ollama-tailscale $argv; end
function ia-red; ollama-tailscale $argv; end
function ollama-red; ollama-tailscale $argv; end

# Added by Antigravity CLI installer
set -gx PATH "/home/sandman/.local/bin" $PATH
