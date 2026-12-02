#!/usr/bin/env bash
# run_case.sh <worktree> <lab> <evidence> <case> <pane-shell>
W=$1 L=$2 E=$3 c=$4 sh=$5
D=$L/$c id=agy-orca-live-$c-$$
mkdir -p $D/fmhome/data/$id $D/fmhome/{projects,state,config} $D/tmux $D/agyhome
cp -R "$HOME/.gemini" "$D/agyhome/.gemini"
[ "${BREAK_TRUST:-0}" = 1 ] && printf 'invalid json\n' > "$D/agyhome/.gemini/antigravity-cli/settings.json"
touch $D/fmhome/state/.last-watcher-beat; printf 'manual\n' > $D/fmhome/config/backlog-backend
cat > $D/fmhome/data/$id/brief.md <<'EOF'
Delivery contract: mode=direct-PR
# Task
## Captain's intent
Reply with the sum of 12345 and 67890 and nothing else. Do not edit any files.

## Firstmate spec
Reply only; no file changes.
EOF
git init -q $D/project && git -C $D/project -c user.email=a@b -c user.name=lab commit -q --allow-empty -m init
start=$(date +%s); rc=0
out=$(cd /tmp && env -u NO_MISTAKES_GATE -u FM_GATE_REFUSE_BYPASS LAB_DIR=$D AGY_LAB_HOME=$D/agyhome PANE_SHELL=$sh \
  FM_ROOT_OVERRIDE='' FM_HOME=$D/fmhome HOME=$D/agyhome FM_STATE_OVERRIDE=$D/fmhome/state FM_DATA_OVERRIDE=$D/fmhome/data \
  FM_PROJECTS_OVERRIDE=$D/fmhome/projects FM_CONFIG_OVERRIDE=$D/fmhome/config FM_SPAWN_NO_GUARD=1 \
  FM_AGY_READY_POLLS=${POLLS:-120} FM_AGY_POLL_INTERVAL=0.5 PATH="$L/bin:$PATH" \
  "$W/bin/fm-spawn.sh" $id $D/project --mode direct-PR --yolo off --backend orca --harness agy 2>&1) || rc=$?
end=$(date +%s)
{
  echo "### case=$c pane_shell=$sh spawn_exit=$rc elapsed=$((end-start))s"
  echo "--- fm-spawn.sh output"; printf '%s\n' "$out"
  echo "--- terminal-closed: $([ -e $D/terminal-closed ] && echo yes || echo no)"
  echo "--- agy process args:"; pgrep -fl agy | grep -F "$D" | sed "s#$L#<lab>#g" | cut -c1-400
  echo "--- launch logs:"; find /tmp/fm-$id* $D -name 'agy-launch.*' 2>/dev/null | while read f; do echo "$f" | sed "s#$L#<lab>#g"; grep -E 'Sending user message|streamGenerateContent|CLI program exited' "$f" | cut -c1-170 | head -4; done
  echo "--- orca read calls:"; grep 'terminal read' $D/orca-calls.log | sed 's/term-1.*--limit/.../' | sort | uniq -c
  echo "--- pane tail (what Orca returned as screen-unavailable):"; TMUX_TMPDIR=$D/tmux tmux -L fm-agy-orca-lab capture-pane -p -t pane 2>/dev/null | grep -v '^$' | tail -15
} > $E/live-spawn-$c.log 2>&1
cat $E/live-spawn-$c.log
