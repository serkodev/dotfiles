# gwr / gwr! - Git Worktree Remove
#
# Remove the worktree associated with a local branch (if any),
# then remove the local branch.
# If .git is missing, folder deletion requires confirmation even in force mode.
#
# Usage:
#   gwr <branch>    Safe removal
#   gwr! <branch>   Force removal
#
# Example:
#   gwr "feature/foo"
#   gwr! "feature/foo"

gwr() {
  local force=false

  if [[ "$1" == "--force" ]]; then
    force=true
    shift
  fi

  local branch="$1"

  if [[ -z "$branch" ]]; then
    echo "Usage: gwr[!] <branch>"
    return 1
  fi

  if ! git rev-parse --git-dir >/dev/null 2>&1; then
    echo "gwr: not inside a git repository"
    return 1
  fi

  local worktree_path

  worktree_path=$(
    git worktree list --porcelain | awk -v target="refs/heads/$branch" '
      /^worktree / {
        path = substr($0, 10)
      }
      /^branch / {
        if (substr($0, 8) == target) {
          print path
          exit
        }
      }
    '
  )

  if [[ -n "$worktree_path" ]]; then
    echo "Removing worktree: $worktree_path"

    local -a remove_args=()
    if [[ "$force" == true ]]; then
      remove_args+=(--force)
    fi

    local remove_output
    if ! remove_output=$(LC_ALL=C git worktree remove "${remove_args[@]}" -- "$worktree_path" 2>&1); then
      print -ru2 -- "$remove_output"

      if [[ "$remove_output" != *"validation failed, cannot remove working tree: '$worktree_path/.git' does not exist"* ||
            ! -d "$worktree_path" || -e "$worktree_path/.git" || -L "$worktree_path/.git" ]]; then
        return 1
      fi

      local answer
      read -r "answer?Delete folder '$worktree_path' and all its contents, then retry? [y/N] " || return 1

      case "${answer:l}" in
        y|yes)
          command rm -rf -- "$worktree_path" || return 1
          git worktree remove "${remove_args[@]}" -- "$worktree_path" || return 1
          ;;
        *)
          echo "Cancelled."
          return 1
          ;;
      esac
    elif [[ -n "$remove_output" ]]; then
      print -r -- "$remove_output"
    fi
  fi

  if git show-ref --verify --quiet "refs/heads/$branch"; then
    echo "Removing branch: $branch"

    if [[ "$force" == true ]]; then
      git branch -D "$branch"
    else
      git branch -d "$branch"
    fi
  fi
}

function gwr! {
  gwr --force "$@"
}
