# herdr-worktree-layout

A tiny [herdr](https://herdr.dev) plugin that builds a fixed three-pane layout for a
git worktree — a file viewer beside two shells:

```
+---------------+--------+
| shell  (75%)  |        |   <- empty; start `claude` (or anything) here
+---------------+ viewer |
| terminal(25%) | (40%)  |   <- the file viewer launches automatically
+---------------+--------+
     left 60%
```

Sizes are exact (60/40 horizontal, 75/25 vertical). It builds the layout with herdr's
native `pane split --ratio`, because herdr-plus's project/worktree layout format can't
express custom split ratios or this geometry. Only the file viewer is launched; both
shells are left empty so you start your agent yourself.

## How it triggers

Two ways, because herdr emits the `worktree.created` / `worktree.opened` plugin events
only for the worktree **API** (`herdr worktree create/open`), **not** for the right-click
"select a tree" UI dialog:

1. **Automatically** — on `worktree.created` / `worktree.opened` (CLI / API worktrees).
2. **On demand** — an `apply-layout` action you bind to a key. Select a worktree any way
   you like, press the key, and it lays out the *focused* workspace. Safe to press
   anywhere: it no-ops unless the workspace is a fresh single pane.

## Install

It's a shell-only plugin (no build step), so link it:

```bash
herdr plugin link /path/to/herdr-worktree-layout
```

Then bind a key to the on-demand action in `~/.config/herdr/config.toml` and reload:

```toml
[[keys.command]]
key = "prefix+\\"                       # or any free combo
type = "plugin_action"
command = "worktree-layout.apply-layout"
description = "worktree-layout: build the layout"
```

```bash
herdr server reload-config
```

(`prefix+shift+l` / `prefix+shift+w` collide with herdr's built-in `swap_pane_right` /
`rename_workspace`; `reload-config` reports such conflicts in its diagnostics.)

## Configuration

Edit the defaults at the top of [`scripts/apply-layout.sh`](scripts/apply-layout.sh).
They can also be overridden via environment variables (handy for testing; herdr runs the
event handler with its own env, so for the automatic path change the defaults in the file):

| Variable | Default | Meaning |
| --- | --- | --- |
| `LAYOUT_VIEWER_BIN` | `…/herdr-file-viewer/target/release/herdr-file-viewer` | the file-viewer binary to run on the right (**edit this for your machine**) |
| `LAYOUT_H_RATIO` | `0.6` | left column (shells) share vs the viewer |
| `LAYOUT_V_RATIO` | `0.75` | top shell share vs the terminal in the left column |
| `LAYOUT_REPO_ALLOWLIST` | _(empty = every worktree)_ | space-separated repo basenames to restrict to |
| `LAYOUT_READY_SLEEP` | `0.7` | seconds to let the viewer's shell start before typing |
| `LAYOUT_FORCE` | `0` | `1` bypasses the single-pane guard |

## License

MIT
