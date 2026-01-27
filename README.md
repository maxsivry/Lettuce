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

## Setup
1) Install dependencies (optional tools enable extra features):
- WezTerm (tab spawning): https://wezfurlong.org/wezterm/
- OpenCode CLI (`opencode`) for editor launch: https://opencode.ai
- fzf (interactive lists): https://github.com/junegunn/fzf
- Graphite CLI (`gt`) for `--graphite`: https://graphite.dev/docs/graphite-cli

2) Install Lettuce and verify readiness:
```bash
./install.sh
lets doctor
```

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

## How it works in a real repo
1) Create or open a workspace for a branch:
```bash
lets workspace feat/my-branch
```
This creates a git worktree at `.worktrees/feat__my-branch` and opens it in a new tab (WezTerm) when available.

2) Preview a branch without touching your current checkout:
```bash
lets preview feat/my-branch
```
This resets the local `preview` branch to the target and opens a preview tab when possible.

3) Clean up a workspace:
```bash
lets workspace rm feat/my-branch
```
To remove all workspaces at once:
```bash
lets workspace rm --all --force
```

## Command overview
- `lets workspace <branch>`: create or open a worktree workspace.
- `lets workspace list`: interactive picker (fzf).
- `lets workspace rm <branch>`: remove worktree safely.
- `lets workspace rm --all`: remove all worktrees safely.
- `lets workspace repair`: rebuild the workspace registry by scanning `.worktrees/`.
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

## Where data lives
- `.worktrees/`: all workspace checkouts (one per branch).
- `.lettuce/workspaces.json`: registry of Lettuce-managed workspaces.
- `preview` branch: a local branch used for preview (no worktree or files under `.lettuce/`).

## Common pitfalls
- **Running inside a worktree**: some commands may read `.lettuce/` from the worktree instead of the repo root. If output looks empty, re-run from the root repo.
- **Preview branch conflicts**: if an old `preview/run` branch exists, delete it (`git branch -D preview/run`) so `preview` can be created.
- **WezTerm tabs**: preview tabs open only when WezTerm is detected; otherwise the command still succeeds without opening a tab.

## Troubleshooting
- `lets preview` fails with exit 128:
  - Check if `preview/run` exists and delete it.
  - Ensure `preview` is not checked out in another worktree.
- `lets status` shows no workspaces:
  - Run the command from the repo root (not a worktree).
- `.lettuce/preview` or `.lettuce/preview.json` exists:
  - These are leftovers from the old preview system; remove them safely.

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
