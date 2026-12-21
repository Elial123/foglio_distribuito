#!/usr/bin/env bash

# Avvia i nodi Erlang per il progetto foglio_distribuito in WSL

# setta le variabili di ambiente e le opzioni di shell in modalità rigorosa
set -eu

# spostati nella directory dello script
cd -- "$(dirname -- "$0")"
script_path="$PWD/$(basename -- "$0")"

if [ "${1:-}" = "--nodo" ]; then
    if [ "$#" -ne 3 ] || [ -z "${WSL_DISTRO_NAME:-}" ]; then
        echo "Argomenti di avvio del nodo non validi." >&2
        exit 2
    fi
    name="$2"
    ebin="$3"
    case "$name" in
        foglio1|foglio2|foglio3) ;;
        *) echo "Nome del nodo non valido: $name" >&2; exit 2 ;;
    esac
    if [ ! -r "$ebin/foglio_node.beam" ]; then
        echo "Modulo foglio_node non trovato in $ebin. Compila prima il progetto." >&2
        exit 1
    fi

    quote_arg() {
        local escaped=${1//\'/\'\\\'\'}
        printf "'%s'" "$escaped"
    }

    relaunch=""
    for arg in wt.exe -w new new-tab --title "$name" \
        wsl.exe -d "$WSL_DISTRO_NAME" --cd "$PWD" --exec \
        bash "$script_path" --nodo "$name" "$ebin"; do
        relaunch="$relaunch $(quote_arg "$arg")"
    done
    exec erl -sname "$name" -pa "$ebin" \
        -heart -env HEART_COMMAND "$relaunch" -env HEART_BEAT_TIMEOUT 30 \
        -s foglio_node start
fi

# verifica gli argomenti passati allo script
if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != "--verifica" ]; }; then
    echo "Uso: bash avvia.sh [--verifica]" >&2
    exit 2
fi

# verifica che i comandi necessari siano disponibili
for command in erl rebar3 epmd; do
    # controlla se il comando è disponibile
    if ! command -v "$command" >/dev/null 2>&1; then
        echo "Comando $command non trovato. Installa Erlang e rebar3 in WSL." >&2
        exit 1
    fi
done

# verifica che Windows Terminal e WSL siano disponibili se non si usa l'opzione --verifica
if [ "$#" -eq 0 ]; then
    for command in wt.exe wsl.exe; do
        if ! command -v "$command" >/dev/null 2>&1; then
            echo "Comando $command non trovato. Installa Windows Terminal e usa WSL." >&2
            exit 1
        fi
    done
    if [ -z "${WSL_DISTRO_NAME:-}" ]; then # verifica che la variabile d'ambiente WSL_DISTRO_NAME sia impostata
        echo "Impossibile identificare la distribuzione WSL." >&2
        exit 1
    fi
fi

# imposta la directory di build di rebar3 e compila il progetto
export REBAR_BASE_DIR="${REBAR_BASE_DIR:-_build/wsl}"
rebar3 compile

case "$REBAR_BASE_DIR" in
    /*) ebin="$REBAR_BASE_DIR/default/lib/foglio_distribuito/ebin" ;;
    *) ebin="$PWD/$REBAR_BASE_DIR/default/lib/foglio_distribuito/ebin" ;;
esac

# avvia il demone EPMD (Erlang Port Mapper Daemon) per la registrazione dei nodi Erlang
epmd -daemon
registered_nodes="$(epmd -names)"
if printf '%s\n' "$registered_nodes" | grep -Eq '^name foglio[123] at port '; then
    echo "Un nodo foglio e' gia' attivo. Chiudilo prima di avviare il progetto." >&2
    exit 1
fi

pids=()

# funzione di pulizia per terminare i nodi Erlang avviati
cleanup() {
    for pid in "${pids[@]}"; do
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
        fi
        wait "$pid" 2>/dev/null || true
    done
}

# imposta i trap che fanno partire la funzione di pulizia al termine dello script
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ "$#" -eq 1 ]; then
    cookie="foglio_$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
    for name in foglio2 foglio3; do
        erl -sname "$name" -setcookie "$cookie" -pa "$ebin" \
            -noshell -s foglio_node start &
        pids+=("$!")
    done
    erl -sname foglio1 -setcookie "$cookie" -pa "$ebin" \
        -noshell -s foglio_node start -s foglio_node connect -s foglio_demo verifica
else
    for name in foglio1 foglio2 foglio3; do
        if ! wt.exe -w new new-tab --title "$name" \
            wsl.exe -d "$WSL_DISTRO_NAME" --cd "$PWD" --exec \
            bash "$script_path" --nodo "$name" "$ebin"; then
            echo "Impossibile aprire il terminale per $name. Chiudi gli eventuali nodi gia' avviati." >&2
            exit 1
        fi

        ready=false

        # attende che il nodo si registri correttamente con EPMD entro 100 tentativi
        for attempt in {1..100}; do
            registered_nodes="$(epmd -names)"

            # verifica se il nodo corrente è registrato con EPMD in base al nome e alla porta
            if printf '%s\n' "$registered_nodes" | grep -Fq "name $name at port "; then
                ready=true
                break
            fi
            sleep 0.1
        done

        # verifica che il nodo si sia registrato correttamente entro il numero massimo di tentativi
        if [ "$ready" != true ]; then
            echo "$name non si e' registrato. Controlla i terminali e chiudi gli eventuali nodi avviati." >&2
            exit 1
        fi
        echo "Avviato $name in un terminale separato." >&2
    done
fi
