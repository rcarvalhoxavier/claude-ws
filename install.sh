#!/usr/bin/env bash
# Instala o claude-ws e o cw: cria os links em ~/.local/bin e registra os hooks
# no ~/.claude/settings.json. Pode rodar mais de uma vez (não duplica nada).
#
#   ./install.sh               instala
#   ./install.sh --uninstall   remove os links e os hooks (mantém o estado salvo)
#
# Variáveis: BIN_DIR (padrão ~/.local/bin), CLAUDE_SETTINGS (padrão ~/.claude/settings.json)
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
SETTINGS="${CLAUDE_SETTINGS:-$HOME/.claude/settings.json}"
# Nos hooks, grava o caminho com ~ quando possível (fica portável entre máquinas).
HOOK_BIN="${BIN_DIR/#$HOME/\~}/claude-ws"

command -v jq >/dev/null || { echo "install.sh: precisa do jq" >&2; exit 1; }
command -v tmux >/dev/null || echo "aviso: tmux não encontrado no PATH" >&2

update_settings() {
  local filter="$1"
  mkdir -p "$(dirname "$SETTINGS")"
  [[ -f $SETTINGS ]] || echo '{}' >"$SETTINGS"
  cp "$SETTINGS" "$SETTINGS.bak-claude-ws"
  local tmp
  tmp="$(mktemp "$SETTINGS.XXXXXX")"
  if ! jq --arg bin "$HOOK_BIN" "$filter" "$SETTINGS" >"$tmp"; then
    rm -f "$tmp"
    echo "install.sh: falha ao atualizar $SETTINGS (arquivo não foi alterado)" >&2
    exit 1
  fi
  mv "$tmp" "$SETTINGS"
}

if [[ ${1:-} == "--uninstall" ]]; then
  for f in claude-ws cw; do
    [[ -L $BIN_DIR/$f ]] && rm -v "$BIN_DIR/$f"
  done
  update_settings '
    def is_ours: (.command // "") | test("claude-ws hook ");
    .hooks |= (with_entries(.value |= (map(.hooks |= map(select(is_ours | not)))
                                       | map(select(.hooks | length > 0))))
               | with_entries(select(.value | length > 0)))'
  echo "Hooks removidos de $SETTINGS (backup em $SETTINGS.bak-claude-ws)."
  echo "O estado salvo continua em ~/.local/state/claude-ws."
  exit 0
fi

mkdir -p "$BIN_DIR"
chmod +x "$REPO/claude-ws" "$REPO/cw"
for f in claude-ws cw; do
  ln -sfn "$REPO/$f" "$BIN_DIR/$f"
  echo "link: $BIN_DIR/$f -> $REPO/$f"
done

update_settings '
  def add(ev; cmd; extra):
    if any(.hooks[ev][]?.hooks[]?; .command == cmd) then .
    else .hooks[ev] = ((.hooks[ev] // []) + [{"hooks": [({"type": "command", "command": cmd} + extra)]}])
    end;
  .hooks //= {}
  | add("SessionStart";     $bin + " hook start";  {"async": true, "timeout": 10})
  | add("UserPromptSubmit"; $bin + " hook prompt"; {"async": true, "timeout": 10})
  | add("SessionEnd";       $bin + " hook end";    {"timeout": 5})'
echo "Hooks registrados em $SETTINGS (backup em $SETTINGS.bak-claude-ws)."

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) echo "aviso: $BIN_DIR não está no PATH" >&2 ;;
esac
echo
echo "Pronto. Sessões que já estavam abertas: rode 'claude-ws adopt'."
