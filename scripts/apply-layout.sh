#!/usr/bin/env bash
#
# Build the worktree layout with herdr's native pane commands. Run by herdr on the
# worktree.created / worktree.opened events (see ../herdr-plugin.toml).
#
# Geometry — `herdr pane split --ratio R` keeps fraction R for the ORIGINAL
# (left/top) pane and gives the remainder to the new pane:
#
#   1. split ROOT --direction right --ratio 0.6  -> viewer on the right (40%)
#   2. split ROOT --direction down  --ratio 0.75 -> terminal bottom-left (25%);
#      ROOT stays top-left (75%). The viewer (step 1) is untouched and keeps its
#      full height.
#
# Only the file viewer is launched. The top-left and bottom-left panes are left
# as empty shells (start claude in the top one yourself).
#
#   +---------------+--------+
#   | shell  (75%)  |        |   <- empty; run `claude` here
#   +---------------+ viewer |
#   | terminal(25%) | (40%)  |
#   +---------------+--------+
#        left 60%
#
set -euo pipefail

# --- config (all overridable via the environment) -----------------------------
VIEWER_BIN="${LAYOUT_VIEWER_BIN:-/Users/riclib/repo/herdr-file-viewer/target/release/herdr-file-viewer}"
H_RATIO="${LAYOUT_H_RATIO:-0.6}"     # left column (shell+terminal) share vs viewer
V_RATIO="${LAYOUT_V_RATIO:-0.75}"    # top shell share vs terminal within the left column
READY_SLEEP="${LAYOUT_READY_SLEEP:-0.7}"  # let the viewer's fresh shell start before typing into it
# Optional: restrict to these repo basenames (space-separated). Empty = every worktree.
REPO_ALLOWLIST="${LAYOUT_REPO_ALLOWLIST:-}"

HERDR="${HERDR_BIN_PATH:-herdr}"
WS="${HERDR_WORKSPACE_ID:-}"
ROOT="${HERDR_PANE_ID:-}"
PY=/usr/bin/python3

log() { printf 'worktree-layout: %s\n' "$*"; }

# --- resolve the target workspace + root pane ---------------------------------
# Event path (worktree.created/opened): herdr sets HERDR_PANE_ID / HERDR_WORKSPACE_ID
# to the worktree's fresh workspace. Manual path (the action bound to a key — used
# because herdr's right-click "select a tree" UI does NOT emit a worktree event):
# those may be unset, so fall back to the focused pane, which is the worktree you
# just selected.
if [[ -z "$ROOT" || -z "$WS" ]]; then
  cur="$("$HERDR" pane current --current 2>/dev/null || true)"
  [[ -z "$ROOT" ]] && ROOT="$(printf '%s' "$cur" | "$PY" -c 'import sys,json;print(json.load(sys.stdin)["result"]["pane"]["pane_id"])' 2>/dev/null || true)"
  [[ -z "$WS"   ]] && WS="$(printf '%s' "$cur" | "$PY" -c 'import sys,json;print(json.load(sys.stdin)["result"]["pane"]["workspace_id"])' 2>/dev/null || true)"
fi
if [[ -z "$ROOT" || -z "$WS" ]]; then
  log "could not resolve the target pane/workspace; nothing to do."
  exit 0
fi

# Optional repo filter (reads the repo name from the worktree event payload).
if [[ -n "$REPO_ALLOWLIST" ]]; then
  repo="$(printf '%s' "${HERDR_PLUGIN_EVENT_JSON:-}" | "$PY" -c '
import sys, json
try:
    d = json.load(sys.stdin)
    w = d.get("data", {}).get("workspace", {}).get("worktree", {})
    print(w.get("repo_name") or "")
except Exception:
    print("")' 2>/dev/null || true)"
  if [[ -n "$repo" ]]; then
    case " $REPO_ALLOWLIST " in
      *" $repo "*) : ;;                                   # in the allowlist — proceed
      *) log "repo '$repo' not in allowlist; skipping."; exit 0 ;;
    esac
  fi
fi

# Idempotency: a freshly created/opened worktree workspace has exactly one (root)
# pane. We subscribe to both created and opened, and herdr may reopen a worktree
# across sessions — so if the workspace already has more than one pane the layout
# is in place and we skip rather than stack a second copy. LAYOUT_FORCE=1 bypasses
# this (used when validating in an existing workspace).
if [[ "${LAYOUT_FORCE:-0}" != "1" ]]; then
  count="$("$HERDR" pane list --workspace "$WS" 2>/dev/null \
    | "$PY" -c 'import sys, json; print(len(json.load(sys.stdin)["result"]["panes"]))' 2>/dev/null || echo 0)"
  if [[ "$count" != "1" ]]; then
    log "workspace has $count panes (expected 1) — layout already applied; skipping."
    exit 0
  fi
fi

# --- build the layout ---------------------------------------------------------
pane_id_from() { "$PY" -c 'import sys, json; print(json.load(sys.stdin)["result"]["pane"]["pane_id"])'; }

# Right 40%: the file viewer, full height.
VIEWER="$("$HERDR" pane split "$ROOT" --direction right --ratio "$H_RATIO" --no-focus | pane_id_from)"
# Bottom-left 25%: a terminal. Splitting ROOT (now the 60% left column) leaves the
# viewer untouched; ROOT stays the top-left shell (75%).
TERM="$("$HERDR" pane split "$ROOT" --direction down --ratio "$V_RATIO" --no-focus | pane_id_from)"

# Let the viewer's freshly spawned shell come up before typing the command into it.
sleep "$READY_SLEEP"

# Launch ONLY the file viewer. The top-left pane (ROOT) and the bottom-left
# terminal are left as empty shells — start claude (or anything) in the top pane
# yourself. Focus never moved off ROOT (every split used --no-focus), so the user
# lands in that top-left shell.
"$HERDR" pane run "$VIEWER" "$VIEWER_BIN" >/dev/null

log "applied (shell=$ROOT viewer=$VIEWER terminal=$TERM)."
