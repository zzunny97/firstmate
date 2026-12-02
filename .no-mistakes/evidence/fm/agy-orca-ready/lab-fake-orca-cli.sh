#!/usr/bin/env bash
# Fake Orca CLI surface: worktree via real git, terminal = isolated tmux pane.
set -u
DIR="${LAB_DIR:?}"
T() { TMUX_TMPDIR="$DIR/tmux" tmux -L fm-agy-orca-lab "$@"; }
echo "orca $*" >> "$DIR/orca-calls.log"
case "$1 $2" in
  "status --json") printf '{"ok":true,"result":{"runtime":{"reachable":true,"state":"ready"}}}\n' ;;
  "repo show") exit 1 ;;
  "repo add") printf '{"ok":true,"result":{"repo":{"id":"repo1"}}}\n' ;;
  "worktree create")
    name=; prev=; for a in "$@"; do [ "$prev" = --name ] && name=$a; prev=$a; done
    wt="$DIR/orca-worktrees/$name"; mkdir -p "$DIR/orca-worktrees"
    git -C "$DIR/project" worktree add --quiet -b "orca-$name" "$wt" >&2 || exit 1
    printf '%s\n' "$wt" > "$DIR/wt.path"
    printf '{"ok":true,"result":{"worktree":{"id":"wt-%s","path":"%s"}}}\n' "$name" "$wt" ;;
  "terminal create")
    { printf '#!/bin/sh\nexec env -i HOME=%q PATH=%q TERM=xterm-256color USER=zzunny LOGNAME=zzunny GH_TOKEN=synthetic-agy-pane-token CURSOR_AGENT=1 GEMINI_CLI=1 CLAUDECODE=1 %s -f\n' "$AGY_LAB_HOME" "$PATH" "${PANE_SHELL:-zsh}"; } > "$DIR/pane.sh"; chmod +x "$DIR/pane.sh"
    T new-session -d -s pane -x 200 -y 50 -c "$(cat "$DIR/wt.path")" "$DIR/pane.sh" || exit 1
    printf '{"ok":true,"result":{"terminal":{"handle":"term-1"}}}\n' ;;
  "terminal close") touch "$DIR/terminal-closed"; T kill-session -t pane 2>/dev/null; exit 0 ;;
  "terminal send")
    text=; enter=0; interrupt=0; prev=; for a in "$@"; do [ "$prev" = --text ] && text=$a; [ "$a" = --enter ] && enter=1; [ "$a" = --interrupt ] && interrupt=1; prev=$a; done
    [ "$interrupt" = 1 ] && T send-keys -t pane C-c
    [ -n "$text" ] && T send-keys -t pane -l "$text"
    [ "$enter" = 1 ] && T send-keys -t pane Enter
    printf '{"ok":true,"result":{}}\n' ;;
  "terminal read")
    tail=$(T capture-pane -p -t pane -S -200 2>/dev/null | node -e 'const l=require("fs").readFileSync(0,"utf8").split("\n");process.stdout.write(JSON.stringify(l))')
    case " $* " in
      *' --screen '*) src=screen-unavailable ;;   # Orca could not render a frame
      *) src=stream ;;
    esac
    printf '{"ok":true,"result":{"terminal":{"handle":"term-1","status":"running","source":"%s","tail":%s}}}\n' "$src" "$tail" ;;
  *) printf '{"ok":true,"result":{}}\n' ;;
esac
