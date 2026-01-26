# Architecture

## Overview
Lettuce is a shell-first CLI that orchestrates git worktrees and a disposable preview branch without mutating workspace worktrees. The `lets` entrypoint routes commands to small modules in `lib/`.

## Modules
- `lib/common.sh`: shared utilities, logging, and repo discovery.
- `lib/git.sh`: all git interactions in one place.
- `lib/registry.sh`: JSON registry for workspace ownership.
- `lib/wezterm.sh`: WezTerm tab spawning and tab titles.
- `lib/ui_fzf.sh`: interactive selection UX via fzf.
- `lib/workspace.sh`: workspace lifecycle commands.
- `lib/preview.sh`: preview branch commands.
- `lib/doctor.sh`: diagnostics and status summaries.

## Data flow
1. Command router resolves intent.
2. Workspace creation uses git helpers and writes registry data.
3. Preview reset force-updates the local `preview` branch to a target branch.
4. UI lists are generated from registry + filesystem for safety.

## Invariants
- Root checkout is never switched by workspace commands.
- Preview is a local branch named `preview`.
- Registry acts as allowlist for interactive selection.
