# FAQ

## Why worktrees instead of switching branches?
Worktrees let you keep multiple branches checked out simultaneously without changing your root checkout.

## Does preview modify my workspace?
No. Preview only force-resets a local `preview` branch; worktree workspaces are untouched.

## What happens if preview merge conflicts?
Preview no longer merges; it only resets `preview` to a target branch.

## Do I need WezTerm?
No. WezTerm integration is optional; if available, Lettuce opens a new tab by default.
