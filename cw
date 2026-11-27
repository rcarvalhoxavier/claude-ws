#!/usr/bin/env bash
# cw: abre uma sessão do Claude Code numa janela nova do tmux.
#
#   cw                     janela nova no diretório atual
#   cw <dir>               janela nova em <dir>, com o nome da pasta
#   cw <dir> <args...>     repassa os argumentos para o claude (ex.: cw . --model sonnet)
#
# Dentro do tmux, cria a janela na sessão atual. Fora do tmux, usa a sessão
# "claude" (ou $CW_TMUX_SESSION), criando-a se preciso, e entra nela.
# O claude roda dentro do shell da janela: ao sair dele, a janela continua aberta.
set -euo pipefail

# CLAUDE_WS_TMUX_SOCKET=<nome> usa outro servidor tmux (tmux -L), útil para testes.
tmux() { command tmux ${CLAUDE_WS_TMUX_SOCKET:+-L "$CLAUDE_WS_TMUX_SOCKET"} "$@"; }

usage() { sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; }

dir="$PWD"
if [[ $# -gt 0 && $1 != -* ]]; then
  dir="$1"
  shift
elif [[ ${1:-} == "-h" || ${1:-} == "--help" ]]; then
  usage
  exit 0
fi

if [[ ! -d $dir ]]; then
  echo "cw: diretório não encontrado: $dir" >&2
  exit 1
fi
dir="$(cd "$dir" && pwd)"
name="$(basename "$dir")"

cmd="${CLAUDE_WS_CLAUDE_CMD:-claude}"
for arg in "$@"; do
  cmd+=" $(printf '%q' "$arg")"
done

session="${CW_TMUX_SESSION:-${CLAUDE_WS_TMUX_SESSION:-claude}}"

if [[ -n ${TMUX:-} ]]; then
  pane="$(tmux new-window -c "$dir" -n "$name" -P -F '#{pane_id}')"
  tmux send-keys -t "$pane" -l "$cmd"
  tmux send-keys -t "$pane" Enter
  exit 0
fi

if tmux has-session -t "=$session" 2>/dev/null; then
  pane="$(tmux new-window -t "=$session:" -c "$dir" -n "$name" -P -F '#{pane_id}')"
else
  pane="$(tmux new-session -d -s "$session" -c "$dir" -n "$name" -P -F '#{pane_id}')"
fi
tmux send-keys -t "$pane" -l "$cmd"
tmux send-keys -t "$pane" Enter
exec tmux attach -t "=$session"
