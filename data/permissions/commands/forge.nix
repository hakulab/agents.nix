# ==================================================================================================
# Allowed Commands - GitHub / GitLab
# ==================================================================================================

{
  readOnly = [
    "gh issue view"
    "gh label list"
    "gh pr checks"
    "gh pr diff"
    "gh pr list"
    "gh pr view"
    "gh release list"
    "gh release view"
    "gh repo view"
    "gh run list"
    "gh run view"
    "gh run watch"
    "gh search code"
    "gh search issues"

    "glab ci list"
    "glab ci status"
    "glab ci trace"
    "glab issue list"
    "glab issue view"
    "glab label list"
    "glab mr list"
    "glab mr view"
  ];

  mutating = [
    "gh auth status"
  ];
}
