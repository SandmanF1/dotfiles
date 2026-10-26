source /usr/share/cachyos-fish-config/cachyos-config.fish

# overwrite greeting
# potentially disabling fastfetch
#function fish_greeting
#    # smth smth
#end

starship init fish | source

# opencode
fish_add_path /home/sandman/.opencode/bin

# --- CONTROL DE IA LOCAL (OLLAMA) ---

# "Espérame": Mantiene el modelo cargado en memoria sin cerrarse a los 5 min (por defecto 2 horas o -1 infinito)
function ia-esperame
    set modelo $argv[1]; or set modelo "qwen3.5:9b"
    set tiempo $argv[2]; or set tiempo "2h"
    curl -s http://localhost:11434/api/generate -d "{\"model\": \"$modelo\", \"keep_alive\": \"$tiempo\"}" > /dev/null
    echo "🔒 Modelo $modelo fijado en memoria por: $tiempo"
end

# "Libera": Expulsa todos los modelos de la VRAM y RAM al instante para jugar o compilar
function ia-libera
    for m in (ollama ps | awk 'NR>1 {print $1}')
        curl -s http://localhost:11434/api/generate -d "{\"model\": \"$m\", \"keep_alive\": 0}" > /dev/null
        echo "🧹 Liberado de memoria: $m"
    end
end

# Analizar la imagen que YA está en tu portapapeles con Qwen 3.5 (RX 7600)
function ia-captura
    set img "/tmp/portapapeles_ia.png"
    if not wl-paste --type image/png > $img 2>/dev/null
        notify-send "IA Local" "❌ No hay ninguna imagen en el portapapeles."
        echo "❌ No hay ninguna imagen copiada en el portapapeles."
        return 1
    end
    notify-send "IA Local" "Analizando imagen del portapapeles en RX 7600..."
    set resp (ollama run qwen3.5:9b --think=false "Extrae el texto, resume el aviso o transcribe las ecuaciones a LaTeX limpio de esta imagen: $img")
    echo "$resp" | wl-copy
    echo "$resp"
    notify-send "IA Local (Texto copiado)" "$resp"
end

# Resolver con DeepSeek-R1 un problema físico/matemático que YA está como imagen en tu portapapeles
function ia-fisica
    set img "/tmp/problema_fisica.png"
    if not wl-paste --type image/png > $img 2>/dev/null
        echo "❌ Copia primero la imagen del problema al portapapeles."
        return 1
    end

    set flag_qwen 0
    set flag_pdf 0
    set instruccion ""

    for arg in $argv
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

    echo "⚙️  Procesando problema inicial..."
    
    if test $flag_qwen -eq 1
        set resultado (ollama run qwen3.8:27b "$instruccion. Analiza la siguiente imagen: $img")
    else
        set enunciado (ollama run qwen3.5:9b --think=false "Actúa como OCR científico exacto. Transcribe el texto y pasa las fórmulas a LaTeX: $img")
        set resultado (ollama run deepseek-r1:32b "$instruccion\n\nEnunciado:\n$enunciado")
    end

    if test $flag_pdf -eq 1
        # Generar ID único usando nanosegundos para evitar cualquier conflicto
        set id_temporal (date +%s%N)
        set archivo_md "/tmp/resolucion_$id_temporal.md"
        set archivo_pdf "/tmp/Resolucion_Fisica_$id_temporal.pdf"
        
        set bucle_activo 1
        while test $bucle_activo -eq 1
            echo "📄 Compilando código LaTeX a PDF..."
            echo "$resultado" > $archivo_md
            pandoc $archivo_md -o $archivo_pdf -V geometry:margin=1in
            
            # Abre el PDF (reabrirá o actualizará tu visor)
            xdg-open $archivo_pdf > /dev/null 2>&1 & disown
            
            echo ""
            read -l -P "🤔 ¿Qué deseas hacer? [G]uardar / [C]orregir / [D]escartar: " accion
            
            if test "$accion" = "g" -o "$accion" = "G"
                read -l -P "📁 Ingresa la ruta de destino (ej. ~/Documentos/tarea.pdf): " ruta_destino
                set ruta_expandida (string replace -r '^~' "$HOME" "$ruta_destino")
                mkdir -p (dirname "$ruta_expandida")
                cp "$archivo_pdf" "$ruta_expandida"
                echo "✅ PDF guardado exitosamente en: $ruta_expandida"
                set bucle_activo 0
                
            else if test "$accion" = "c" -o "$accion" = "C"
                read -l -P "Tú (ej. 'Corrige la integral final') > " correccion
                echo "⚙️  Regenerando resolución..."
                
                # Construir nuevo prompt inyectando la respuesta anterior para dar contexto
                set prompt_correccion "Esta fue tu respuesta anterior:\n$resultado\n\nEl usuario solicita esta corrección: $correccion\nReescribe la resolución completa y corregida en formato Markdown con ecuaciones LaTeX."
                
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
end

# Acceso rápido a Open-Interpreter
function ia
    set modelo "ollama/qwen3.8:27b"
    set flags_extra

    for arg in $argv
        if test "$arg" = "-ds"
            set modelo "ollama/deepseek-r1:32b"
        else if test "$arg" = "-q36"
            set modelo "ollama/qwen3.6:35b"
        else if test "$arg" = "-q35"
            set modelo "ollama/qwen3.5:9b"
        else
            set flags_extra $flags_extra $arg
        end
    end

    echo "🚀 Lanzando Open Interpreter con: $modelo"
    ~/.local/bin/interpreter --model $modelo --config ~/.memoria_agente.yaml $flags_extra
end

# Added by Antigravity CLI installer
set -gx PATH "/home/sandman/.local/bin" $PATH
