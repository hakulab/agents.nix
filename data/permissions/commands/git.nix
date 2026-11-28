# ==================================================================================================
# Allowed Commands - Git
# ==================================================================================================

{
  readOnly = [
    "git blame"
    "git cat-file -e"
    "git cat-file -p"
    "git cat-file -s"
    "git cat-file -t"
    "git check-ignore"
    "git describe"
    "git for-each-ref"
    "git ls-files"
    "git ls-tree"
    "git merge-base"
    "git name-rev"
    "git rev-list"
    "git rev-parse"
    "git shortlog"
    "git status"
    "git worktree list"

    "workmux path"
  ];

  mutating = [
    "git add"
    "git branch"
    "git diff"
    "git log"
    "git show"
    "git stash"
    "git switch"
    "git tag"
  ];
}
