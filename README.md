# Lettuce (lets)

Lettuce is a local-first CLI that manages parallel git worktree workspaces and a deterministic preview projection so you can work on multiple branches safely without switching your root checkout.

## Dependencies
Required:
- Git: https://git-scm.com/downloads
- Bash (macOS/Linux default)

Optional (feature-gated):
- fzf (interactive lists): https://github.com/junegunn/fzf
- WezTerm (tab spawning when inside WezTerm): https://wezfurlong.org/wezterm/
- OpenCode CLI (`opencode`) for editor launch: https://opencode.ai
- Graphite CLI (`gt`) for `--graphite`: https://graphite.dev/docs/graphite-cli

## Core concepts
- **Workspace**: one branch, one worktree, one folder under `.worktrees/`.
- **Preview**: a projection worktree that deterministically rebuilds `base + workspace branch` without touching your root checkout.
- **Registry**: `.lettuce/workspaces.json` stores display names and ownership so interactive lists only show Lettuce-managed workspaces.
- **Safety**: Lettuce never rewrites history or force-switches the root checkout.

## Quick start (under 2 minutes)
```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
./install.sh

cd /path/to/your-repo
lets workspace feat/example
lets preview feat/example
```

## Command overview
- `lets workspace <branch>`: create or open a worktree workspace.
- `lets workspace list`: interactive picker (fzf).
- `lets workspace rm <branch>`: remove worktree safely.
- `lets preview [branch]`: rebuild preview projection.
- `lets status`: summary of workspaces and preview.
- `lets doctor`: dependency and registry checks.

## Mental model
```
repo/
  .worktrees/
    feat__example/   -> workspace (branch feat/example)
  .lettuce/
    preview/         -> projection (base + branch)
    workspaces.json  -> registry
```

## Installation (macOS Intel)
```bash
git clone <lettuce-repo-url> ~/src/lettuce
cd ~/src/lettuce
chmod +x lets
ln -sf "$(pwd)/lets" /usr/local/bin/lets
```

### Other platforms
- **macOS Apple Silicon**: use `/opt/homebrew/bin`.
- **Linux**: use `/usr/local/bin` or `~/bin`.
- **WSL**: follow Linux instructions.

## Safety guarantees
- Root checkout is never switched by Lettuce.
- Workspaces are isolated per branch worktree.
- Preview is rebuilt deterministically and never mutates your workspaces.

## Known limitations (v0)
- Shell implementation (bash); no Windows-native support.
- Interactive selection requires `fzf`.
- Graphite integration is best-effort and restores the original branch.

## Roadmap
- **v0.1**: richer registry repair and conflict UX.
- **v0.2**: move core to a compiled language for speed and portability.
