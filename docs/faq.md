# FAQ

## Why worktrees instead of switching branches?
Worktrees let you keep multiple branches checked out simultaneously without changing your root checkout.

## Does preview modify my workspace?
No. Preview is a separate worktree that rebuilds from base and merges your branch there.

## What happens if preview merge conflicts?
Lettuce stops and tells you to resolve conflicts in the preview worktree or reset it.

## Do I need WezTerm?
No. WezTerm integration is optional; if available, Lettuce opens a new tab by default.
