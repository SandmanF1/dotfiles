function mcp --description 'Activa o desactiva servidores MCP de OpenCode por proyecto'
    set -l global $HOME/.config/opencode/opencode.json
    set -l localdir (pwd)/.opencode
    set -l local $localdir/opencode.json

    set -l cmd $argv[1]
    if test -z "$cmd"
        set cmd list
    end

    switch $cmd
        case -h --help help
            echo 'uso: mcp <comando>'
            echo
            echo '  mcp list                 Lista servidores globales y overrides del proyecto'
            echo '  mcp status               Estado efectivo en este proyecto (conecta y verifica)'
            echo '  mcp on <servidor...>     Activa servidores solo en este proyecto'
            echo '  mcp off <servidor...>    Quita el override de este proyecto'
            echo
            echo 'Servidores: brave-devtools, context7, math-physics, web-research'
            echo 'Los globales están desactivados por defecto: no consumen contexto al abrir un proyecto.'

        case list
            echo 'Global (~/.config/opencode/opencode.json):'
            command jq -r '.mcp.servers // {} | to_entries[] | "  \(.key)\t\(if .value.disabled then "disabled" else "enabled" end)"' $global
            if test -f $local
                echo
                echo "Overrides ("(pwd)"):"
                command jq -r '.mcp.servers // {} | to_entries[] | "  \(.key)\t\(if .value.disabled then "disabled" else "enabled" end)"' $local
            end

        case status
            set -l out (env -u OPENCODE_SESSION_ID -u OPENCODE_TERMINAL -u AI_AGENT opencode mcp list 2>&1)
            if string match -q 'No MCP servers configured' -- $out
                sleep 1
                set out (env -u OPENCODE_SESSION_ID -u OPENCODE_TERMINAL -u AI_AGENT opencode mcp list 2>&1)
            end
            printf '%s\n' $out

        case on
            set -l names $argv[2..-1]
            if test (count $names) -eq 0
                echo 'error: indica al menos un servidor' >&2
                echo 'uso: mcp on <servidor...>' >&2
                return 1
            end
            if not test -d $localdir
                command mkdir -p $localdir
                or begin
                    echo "error: no se pudo crear $localdir" >&2
                    return 1
                end
            end
            if not test -f $local
                echo '{"$schema":"https://opencode.ai/config.json"}' >$local
                or begin
                    echo "error: no se pudo crear $local" >&2
                    return 1
                end
            end
            for name in $names
                if not command jq -e --arg n "$name" '.mcp.servers[$n]' $global >/dev/null 2>&1
                    echo "error: '$name' no existe en el config global" >&2
                    return 1
                end
                set -l tmp $local.tmp
                command jq --arg n "$name" --slurpfile g $global '
                    .mcp.servers = (.mcp.servers // {}) |
                    .mcp.servers[$n] = ($g[0].mcp.servers[$n] + {disabled: false})
                ' $local >$tmp
                or begin
                    command rm -f $tmp
                    echo "error: no se pudo activar '$name'" >&2
                    return 1
                end
                command mv $tmp $local
                or begin
                    command rm -f $tmp
                    echo "error: no se pudo guardar $local" >&2
                    return 1
                end
                echo "activado: $name"
            end
            echo "  -> $local (OpenCode recarga en caliente)"

        case off
            set -l names $argv[2..-1]
            if test (count $names) -eq 0
                echo 'error: indica al menos un servidor' >&2
                echo 'uso: mcp off <servidor...>' >&2
                return 1
            end
            if not test -f $local
                echo "sin overrides en "(pwd)
                return 0
            end
            for name in $names
                set -l tmp $local.tmp
                command jq --arg n "$name" '
                    del(.mcp.servers[$n]) |
                    if (.mcp.servers // {}) == {} then del(.mcp) else . end
                ' $local >$tmp
                or begin
                    command rm -f $tmp
                    echo "error: no se pudo desactivar '$name'" >&2
                    return 1
                end
                command mv $tmp $local
                or begin
                    command rm -f $tmp
                    echo "error: no se pudo guardar $local" >&2
                    return 1
                end
                echo "desactivado: $name"
            end
            echo "  -> $local"

        case '*'
            echo "error: comando desconocido: $cmd" >&2
            echo 'uso: mcp [list|status|on <servidor...>|off <servidor...>]' >&2
            return 1
    end
end
