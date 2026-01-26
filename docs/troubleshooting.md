# Troubleshooting

## `fzf` not found
Install `fzf` and retry `lets workspace list`.

## Working tree is dirty
Clean or stash changes in the root repo before running `lets preview`:
```bash
git status
```

## Workspace remove fails
If the workspace has uncommitted changes, re-run with `--force` after confirming you want to discard them.

## WezTerm tab did not open
Ensure `WEZTERM_PANE` is set and `wezterm` CLI is on your PATH.
