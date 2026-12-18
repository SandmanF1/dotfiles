function gatekeeper --description 'Gatekeeper: automatización, consulta, diagnóstico y cierre'
    set -l core $HOME/.local/share/gatekeeper/core/gatekeeper.mjs
    set -l profile ''
    set -l rest
    set -l i 1

    while test $i -le (count $argv)
        switch $argv[$i]
            case -p --profile
                set i (math $i + 1)
                if test $i -gt (count $argv)
                    echo "gatekeeper: falta el valor de --profile" >&2
                    return 2
                end
                set profile $argv[$i]
            case -h --help
                _gatekeeper_help
                return 0
            case '*'
                set -a rest $argv[$i]
        end
        set i (math $i + 1)
    end

    set -l cmd $rest[1]
    set -l sub $rest[2..-1]

    set -l target_args
    if test -n "$profile"
        set target_args --profile $profile
    else
        set -l repo_root (command git rev-parse --show-toplevel 2>/dev/null)
        if test -n "$repo_root"
            set target_args --repo $repo_root
        else
            set target_args --repo $PWD
        end
    end

    switch "$cmd"
        case '' help
            _gatekeeper_help
        case init
            set -l init_args
            set -l has_profile 0
            if test -n "$profile"
                set -a init_args --profile $profile
                set has_profile 1
            end
            for arg in $sub
                if test $has_profile -eq 0 -a (string sub -l 1 -- "$arg") != "-"
                    set -a init_args --profile $arg
                    set has_profile 1
                else
                    set -a init_args $arg
                end
            end
            set -l repo_root (command git rev-parse --show-toplevel 2>/dev/null)
            if test -n "$repo_root"
                set -a init_args --repo $repo_root
            end
            command node $core init-profile $init_args
        case check
            command gk-check $target_args $sub
        case dev
            command gk-check $target_args --dev $sub
        case status
            command node $core status $target_args
        case doctor
            command node $core doctor $target_args
        case lock
            command node $core lock $target_args
        case install
            command node $core install $target_args $sub
        case bootstrap
            command node $core bootstrap $target_args $sub
        case ci-init
            command node $core ci-init $target_args $sub
        case edit
            set -l cfg_path (command node -e '
                const fs=require("fs"), path=require("path"), cp=require("child_process");
                const cfgHome=path.join(process.env.XDG_CONFIG_HOME||path.join(require("os").homedir(),".config"),"gatekeeper");
                const reg=JSON.parse(fs.readFileSync(path.join(cfgHome,"projects.json"),"utf8"));
                const p=process.argv[1];
                if (p && reg[p]) { console.log(path.resolve(cfgHome, reg[p])); process.exit(0); }
                const r=cp.spawnSync("git",["rev-parse","--show-toplevel"],{encoding:"utf8"});
                const root=fs.realpathSync(r.status===0&&r.stdout.trim()?r.stdout.trim():process.cwd());
                for (const rel of Object.values(reg)) {
                  const cand=path.resolve(cfgHome, rel);
                  if (!fs.existsSync(cand)) continue;
                  const c=JSON.parse(fs.readFileSync(cand,"utf8"));
                  const repo=fs.realpathSync(path.resolve(path.dirname(cand), c.repo.replace(/^~(?=\/|$)/, require("os").homedir())));
                  if (repo===root) { console.log(cand); process.exit(0); }
                }
                process.exit(1);
            ' "$profile")
            if test $status -ne 0 -o -z "$cfg_path"
                echo "gatekeeper: no se encontró perfil para este repo (usa: gatekeeper init)" >&2
                return 1
            end
            set -l ed (set -q EDITOR; and echo $EDITOR; or echo micro)
            $ed $cfg_path
            echo "Nota: si modificaste protected/protected_globs, ejecuta: gatekeeper lock"
        case tag
            command git tag $sub
        case profiles
            command node -e '
                const fs=require("fs"), path=require("path"), os=require("os");
                const cfgHome=path.join(process.env.XDG_CONFIG_HOME||path.join(os.homedir(),".config"),"gatekeeper");
                const pFile=path.join(cfgHome,"projects.json");
                if (!fs.existsSync(pFile)) process.exit(0);
                const reg=JSON.parse(fs.readFileSync(pFile,"utf8"));
                for (const [id, rel] of Object.entries(reg)) {
                  const cand=path.resolve(cfgHome, rel);
                  let repo="?";
                  if (fs.existsSync(cand)) repo=JSON.parse(fs.readFileSync(cand,"utf8")).repo;
                  console.log(id + "\t" + repo);
                }
            '
        case '*'
            echo "gatekeeper: comando desconocido: $cmd" >&2
            _gatekeeper_help >&2
            return 2
    end
end

function _gatekeeper_help
    printf '%s\n' \
        'gatekeeper — validación determinista en 3 capas (Core / Profile / Integration)' \
        '' \
        'Uso: gatekeeper [-p|--profile <id>] <comando> [opciones]' \
        '(Sin -p, detecta automáticamente el perfil según el repo git actual)' \
        '' \
        'Comandos:' \
        '  init [id] [--force]  detecta stack, crea perfil, lock e instala hook' \
        '  check [--json]       validación completa estricta (gk-check)' \
        '  dev [--json]         validación en worktree sucio para depuración (gk-check --dev)' \
        '  status               última evidencia registrada' \
        '  doctor               diagnóstico de hook/lock/estado/tags' \
        '  lock                 actualiza lock de criterios protegidos (TTY)' \
        '  edit                 edita profile.json del repo actual' \
        '  install [--force]    instala el hook en el repo' \
        '  bootstrap [--force]  inicializa lock/estado/hook de un perfil existente' \
        '  ci-init              exporta .gatekeeper/profile.json y GitHub Actions workflow' \
        '  tag <tag>            crea el tag (el hook reference-transaction lo gatea)' \
        '  profiles             lista perfiles registrados' \
        '  help, -h, --help     esta ayuda'
end
