# Troubleshooting

## `fzf` not found
Install `fzf` and retry `lets workspace list` or `lets preview` without a branch.

## Preview worktree is dirty
Clean the preview worktree or remove untracked files before rebuilding:
```bash
git -C .lettuce/preview status
```

## Workspace remove fails
If the workspace has uncommitted changes, re-run with `--force` after confirming you want to discard them.

## WezTerm tab did not open
Ensure `WEZTERM_PANE` is set and `wezterm` CLI is on your PATH.
