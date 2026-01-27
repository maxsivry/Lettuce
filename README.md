# Lettuce (lets)

Lettuce is a local-first CLI that manages parallel git worktree workspaces and a disposable preview branch so you can prepare a runnable checkout without manual setup.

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
- **Preview**: a disposable local branch (`preview`) that is force-reset to a target branch.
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
- `lets workspace rm --all`: remove all worktrees safely.
- `lets preview [branch]`: reset the local `preview` branch to a target branch and open a preview tab when possible.
- `lets status`: summary of workspaces and preview.
- `lets doctor`: dependency and registry checks.

## Mental model
```
repo/
  .worktrees/
    feat__example/   -> workspace (branch feat/example)
  .lettuce/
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
- Preview only rewrites the local `preview` branch and never touches your workspaces.

## Known limitations (v0)
- Shell implementation (bash); no Windows-native support.
- Interactive selection requires `fzf`.
- Graphite integration is best-effort and restores the original branch.

## Roadmap
- **v0.1**: richer registry repair and conflict UX.
- **v0.2**: move core to a compiled language for speed and portability.
