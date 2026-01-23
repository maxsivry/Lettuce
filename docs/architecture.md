# Architecture

## Overview
Lettuce is a shell-first CLI that orchestrates git worktrees and a deterministic preview worktree without mutating the root checkout. The `lets` entrypoint routes commands to small modules in `lib/`.

## Modules
- `lib/common.sh`: shared utilities, logging, and repo discovery.
- `lib/git.sh`: all git interactions in one place.
- `lib/registry.sh`: JSON registry for workspace ownership and preview state.
- `lib/wezterm.sh`: WezTerm tab spawning and tab titles.
- `lib/ui_fzf.sh`: interactive selection UX via fzf.
- `lib/workspace.sh`: workspace lifecycle commands.
- `lib/preview.sh`: preview projection commands.
- `lib/doctor.sh`: diagnostics and status summaries.

## Data flow
1. Command router resolves intent.
2. Workspace creation uses git helpers and writes registry data.
3. Preview rebuild resets the preview worktree to base and merges a branch.
4. UI lists are generated from registry + filesystem for safety.

## Invariants
- Root checkout is never switched.
- Preview always lives in `.lettuce/preview`.
- Registry acts as allowlist for interactive selection.
