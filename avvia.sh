#!/usr/bin/env bash
set -eu

if [ "$#" -gt 1 ] || { [ "$#" -eq 1 ] && [ "$1" != "--verifica" ]; }; then
    echo "Uso: bash avvia.sh [--verifica]" >&2
    exit 2
fi

cd -- "$(dirname -- "$0")"

for command in erl rebar3; do
    if ! command -v "$command" >/dev/null 2>&1; then
        echo "Comando $command non trovato. Installa Erlang e rebar3 in WSL." >&2
        exit 1
    fi
done

export REBAR_BASE_DIR="${REBAR_BASE_DIR:-_build/wsl}"
rebar3 compile
ebin="$REBAR_BASE_DIR/default/lib/foglio_distribuito/ebin"
cookie="foglio_$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')"
pids=()

cleanup() {
    for pid in "${pids[@]}"; do
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid" 2>/dev/null || true
        fi
        wait "$pid" 2>/dev/null || true
    done
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

for name in foglio2 foglio3; do
    erl -sname "$name" -setcookie "$cookie" -pa "$ebin" \
        -noshell -s foglio_node start &
    pids+=("$!")
done

arguments=(-sname foglio1 -setcookie "$cookie" -pa "$ebin"
           -s foglio_node start -s foglio_node connect)
if [ "$#" -eq 1 ]; then
    arguments+=(-noshell -s foglio_demo verifica)
fi
erl "${arguments[@]}"
