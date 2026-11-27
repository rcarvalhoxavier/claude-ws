# claude-ws

Usa as sessões do [Claude Code](https://docs.claude.com/en/docs/claude-code) como um
**workspace no tmux**. Cada sessão fica numa janela do tmux, o estado é salvo sozinho
e, depois de desligar o computador, um comando reabre tudo com `claude --resume <id>`,
cada sessão na janela e no diretório em que estava.

- **`claude-ws`**: registra, salva e restaura as sessões.
- **`cw`**: abre uma sessão nova do Claude numa janela do tmux.

Requisitos: Linux, tmux, Python 3 (só biblioteca padrão), jq (só para o `install.sh`).

## Instalação

```bash
git clone <este-repo> ~/dev/wk/claude-ws
cd ~/dev/wk/claude-ws
./install.sh          # links em ~/.local/bin + hooks no ~/.claude/settings.json
claude-ws adopt       # registra as sessões que já estavam abertas (opcional)
```

O `install.sh` pode rodar de novo sem duplicar nada. `./install.sh --uninstall` remove
os links e os hooks.

## Uso

### Abrir sessões: `cw`

```bash
cw                         # janela nova no diretório atual, rodando claude
cw ~/dev/wk/handbook-ops   # janela nova "handbook-ops" nesse diretório
cw . --model sonnet        # argumentos extras vão para o claude
```

- **Dentro do tmux:** cria a janela na sessão atual.
- **Fora do tmux:** usa a sessão `claude`, criando-a se preciso, e entra nela.
- O claude roda dentro do shell da janela, então sair do claude não fecha a janela.

### Salvar e restaurar: `claude-ws`

| Comando | O que faz |
|---|---|
| `claude-ws status` | sessões abertas agora e onde estão no tmux |
| `claude-ws restore` | reabre o que estava aberto quando o computador desligou |
| `claude-ws restore --dry-run` | só mostra o que seria aberto |
| `claude-ws restore <nome>` | reabre um workspace salvo com nome |
| `claude-ws restore --history N` | reabre o N-ésimo snapshot automático mais recente |
| `claude-ws save <nome>` | salva as sessões abertas com um nome |
| `claude-ws list` / `show [nome]` | lista os workspaces / mostra o conteúdo de um |
| `claude-ws adopt` | registra sessões abertas antes da instalação |

Opções do `restore`: `--into SESSAO` abre tudo numa única sessão do tmux; `--no-attach`
não entra no tmux ao final.

## Como funciona

```
Claude Code ──hooks──▶ claude-ws hook start|prompt|end
                          │
                          ├─ registry/<pid>.json    processo → session_id, diretório, painel do tmux
                          └─ workspaces/last.json   auto-save das sessões vivas (+ history/)
```

- **Hooks** (em `~/.claude/settings.json`):
  - `SessionStart` registra a sessão. Também capta o `/clear`, que gera um ID novo.
  - `UserPromptSubmit` mantém o snapshot atualizado, no máximo uma vez a cada 30 s.
  - `SessionEnd` tira a sessão do workspace só quando a saída é explícita (`/exit`, Ctrl+D).
  - Os dois primeiros rodam em segundo plano (`async`) e não atrasam o Claude.
- **Desligar ou fechar uma aba** não dispara nenhum salvamento, então o snapshot fica como
  estava antes. Um snapshot vazio nunca sobrescreve o anterior.
- **Proteção entre boots:** no primeiro auto-save depois de um boot, o `last` do boot
  anterior vira `boot-anterior`. É ele que `claude-ws restore` reabre. Assim, abrir um
  Claude novo antes de restaurar não apaga o estado de antes do desligamento.
- **O restore** recria as sessões e janelas do tmux na ordem salva, refaz as divisões de
  tela e pula sessões que já estão abertas. Se uma sessão não tinha nenhuma mensagem, abre
  um `claude` novo no mesmo diretório.

O estado fica em `~/.local/state/claude-ws/`. Erros dos hooks vão para `hook.log`.

### Variáveis de ambiente

| Variável | Padrão | Uso |
|---|---|---|
| `CLAUDE_WS_TMUX_SESSION` | `claude` | sessão do tmux para sessões que não estavam no tmux (e para o `cw` fora do tmux) |
| `CLAUDE_WS_CLAUDE_CMD` | `claude` | comando usado para abrir o Claude |
| `CLAUDE_WS_TMUX_SOCKET` | — | usa outro servidor tmux (`tmux -L`), útil para testes |
| `CLAUDE_CONFIG_DIR` | `~/.claude` | diretório de configuração do Claude Code |

## Limitações

- O `adopt` lê `~/.claude/sessions/<pid>.json`, um arquivo interno do Claude Code que pode
  mudar entre versões. O fluxo normal (os hooks) usa só a interface documentada.
- Só o tmux é restaurado. Abas do terminal emulador viram janelas do tmux.
- Testado com tmux 3.4 e Claude Code 2.1.x no Linux. Usa `/proc` e não funciona no macOS.
