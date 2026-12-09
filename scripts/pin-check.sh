#!/bin/sh
# Proposes pin bumps (README, "Pins"): for each core whose upstream is on
# GitHub, finds what the rule would pin today and, when that is newer than
# the pinned commit, opens or updates one PR per core on branch pin/<core>.
#   scripts/pin-check.sh [--dry-run] [<core>...]
# --dry-run: only prints what it would propose (the PR title and body); safe
# to run locally. Without it (the weekly workflow, pin-check.yml) it commits,
# pushes pin/<core> to origin and opens or edits the PR; it needs a clean
# checkout of main.
#
# Which commit the rule picks:
# - Upstream made a release newer than the pin: that release's tag.
# - Otherwise, a core pinned to a release tag stays on releases (no PR).
# - Otherwise (version-hash or bare hash pins), the newest default-branch
#   commit whose upstream CI passed, looking back at most CI_LOOKBACK commits
#   from the head. A head with no CI at all is taken as it is (the PR says so).
#
# Needs gh (logged in, or GH_TOKEN) and jq. Non-GitHub upstreams are skipped.
set -eu
. "$(dirname "$0")/common.sh"

# How far back from the head to look for a commit whose CI passed: each step
# costs two API calls, and a head that failed ten times in a row needs a look
# by hand anyway.
CI_LOOKBACK=10
# Commits listed in a PR body; the compare link has the rest.
MAX_LISTED_COMMITS=30
BASE_BRANCH=main
# Check runs that aren't upstream's build or tests (a jq regex on the name).
# create_intl_file: libretro's Crowdin translation upload, which fails on
# every push in repos without the translation secrets.
IGNORED_CHECKS='^create_intl_file$'

dry_run=false
cores=""
for arg in "$@"; do
    case "$arg" in
        --dry-run) dry_run=true ;;
        -*) die "usage: pin-check.sh [--dry-run] [<core>...]" ;;
        *) cores="$cores $arg" ;;
    esac
done
if [ -z "$cores" ]; then
    for cfg in "$repo_root"/cores/*/core.cfg; do
        cores="$cores $(basename "$(dirname "$cfg")")"
    done
fi

command -v gh >/dev/null || die "gh not found"
command -v jq >/dev/null || die "jq not found"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
summary="$work/summary.md"
printf '| Core | Pinned | Result |\n|------|--------|--------|\n' > "$summary"

if [ "$dry_run" = false ]; then
    [ -z "$(git -C "$repo_root" status --porcelain)" ] || die "the checkout has changes; run on a clean main"
    git -C "$repo_root" fetch -q origin "$BASE_BRANCH"
fi

# summary_line CORE PINNED RESULT
summary_line() {
    printf '| %s | %s | %s |\n' "$1" "$2" "$3" >> "$summary"
    printf '%-16s %-16s %s\n' "$1" "$2" "$3"
}

# api PATH...: gh api, quiet; fails (non-zero) on 404 and other errors.
api() {
    gh api "$@" 2>/dev/null
}

# ci_state SLUG SHA: passed, failed, pending or none, from the commit's check
# runs and its combined status together. Cancelled, skipped and neutral runs
# count as neither (a cancelled run is usually one superseded by a newer push),
# and IGNORED_CHECKS aren't looked at.
ci_state() {
    runs=$(api "repos/$1/commits/$2/check-runs?per_page=100" --jq '
        .check_runs | map(select(.name | test("'"$IGNORED_CHECKS"'") | not) | .conclusion // "pending")
        | if length == 0 then "none"
          elif any(. == "failure" or . == "timed_out" or . == "action_required" or . == "startup_failure") then "failed"
          elif any(. == "pending") then "pending"
          elif any(. == "success") then "passed"
          else "none" end') || runs=none
    status=$(api "repos/$1/commits/$2/status" --jq '
        if .total_count == 0 then "none"
        elif .state == "success" then "passed"
        elif .state == "pending" then "pending"
        else "failed" end') || status=none
    if [ "$runs" = failed ] || [ "$status" = failed ]; then
        echo failed
    elif [ "$runs" = pending ] || [ "$status" = pending ]; then
        echo pending
    elif [ "$runs" = passed ] || [ "$status" = passed ]; then
        echo passed
    else
        echo none
    fi
}

# write_body FILE: the PR body, from the variables check_core sets.
write_body() {
    {
        echo "Weekly pin check (README, \"Pins\") for **$core**."
        echo
        echo "- Upstream: https://github.com/$slug ($why)"
        echo "- Pinned: \`$old_tag\` ($old_commit)"
        echo "- Proposed: \`$new_tag\` ($new_commit)"
        echo "- Upstream CI on the proposed commit: **$new_ci**"
        echo "- Compare: $compare_url"
        echo
        echo "### Commits ($ahead_by)"
        echo
        # The compare API lists oldest first; newest first reads better.
        tail -n "$MAX_LISTED_COMMITS" "$work/commits" | sed -n '1!G;h;$p' | sed 's/^/- /'
        if [ "$ahead_by" -gt "$MAX_LISTED_COMMITS" ]; then
            echo "- ... and $((ahead_by - MAX_LISTED_COMMITS)) older ones (compare link)"
        fi
        if [ -n "$tag_note" ]; then
            echo
            echo "$tag_note"
        fi
        if [ -n "$patches" ]; then
            echo
            echo "**This core carries patches** ($patches): they may not apply to the new commit. Our build CI on this PR shows it; a patch that fails needs porting before merging (and the README's \"Our changes to the cores\" updated if it changes)."
        fi
        echo
        echo "Only \`tag=\` and \`commit=\` change. Merge by hand; one commit, easy to revert."
    } > "$1"
}

# propose CFG: commits the new pin on pin/<core>, pushes it and opens or
# updates the PR. Skips the push when the branch already proposes this commit
# (each push reruns the whole build CI).
propose() {
    branch="pin/$core"
    title="$core: $old_tag -> $new_tag"
    write_body "$work/body.md"
    if [ "$dry_run" = true ]; then
        echo "  would open or update PR \"$title\" on $branch:"
        sed 's/^/    | /' "$work/body.md"
        return
    fi

    proposed=""
    if git -C "$repo_root" fetch -q origin "$branch" 2>/dev/null; then
        proposed=$(git -C "$repo_root" show "FETCH_HEAD:cores/$core/core.cfg" | sed -n 's/^commit=//p')
    fi
    if [ "$proposed" != "$new_commit" ]; then
        git -C "$repo_root" checkout -q -B "$branch" "origin/$BASE_BRANCH"
        sed -i -e "s/^tag=.*/tag=$new_tag/" -e "s/^commit=.*/commit=$new_commit/" "$1"
        git -C "$repo_root" add "$1"
        git -C "$repo_root" commit -q -m "$title" -m "Weekly pin check: $why. Upstream CI on $new_commit: $new_ci."
        git -C "$repo_root" push -q --force origin "$branch"
        git -C "$repo_root" checkout -q "$BASE_BRANCH"
    fi

    number=$(gh pr list --head "$branch" --base "$BASE_BRANCH" --state open --json number --jq '.[0].number // empty')
    if [ -n "$number" ]; then
        gh pr edit "$number" --title "$title" --body-file "$work/body.md" >/dev/null
        echo "  updated PR #$number"
    else
        gh pr create --base "$BASE_BRANCH" --head "$branch" --title "$title" --body-file "$work/body.md"
    fi
}

# check_core CORE: one core, from its core.cfg to a summary line (and a PR).
check_core() {
    core=$1
    cfg="$repo_root/cores/$core/core.cfg"
    [ -f "$cfg" ] || die "no $cfg"
    repo=$(cfg_get "$cfg" repo)
    old_tag=$(cfg_get "$cfg" tag)
    old_commit=$(cfg_get "$cfg" commit)

    case "$repo" in
        https://github.com/*) ;;
        *)
            summary_line "$core" "$old_tag" "skipped: upstream not on GitHub ($repo)"
            return
            ;;
    esac
    slug=$(echo "$repo" | sed -e 's|^https://github.com/||' -e 's|\.git$||' -e 's|/$||')
    patches=$(cd "$repo_root/cores/$core" && ls -- *.patch 2>/dev/null | tr '\n' ' ' | sed 's/ $//') || patches=""

    branch_name=$(api "repos/$slug" --jq .default_branch) || {
        summary_line "$core" "$old_tag" "error: can't read repos/$slug"
        return
    }

    # A release newer than the pin wins.
    new_commit=""
    tag_note=""
    release_tag=$(api "repos/$slug/releases/latest" --jq .tag_name) || release_tag=""
    if [ -n "$release_tag" ]; then
        release_commit=$(api "repos/$slug/commits/$release_tag" --jq .sha) || release_commit=""
        if [ -n "$release_commit" ] && [ "$release_commit" != "$old_commit" ]; then
            state=$(api "repos/$slug/compare/$old_commit...$release_commit" --jq .status) || state=""
            if [ "$state" = ahead ]; then
                new_commit=$release_commit
                new_tag=$release_tag
                why="new release $release_tag"
            fi
        fi
    fi

    if [ -z "$new_commit" ]; then
        # Pinned to a release tag: stays on releases.
        if api "repos/$slug/git/ref/tags/$old_tag" >/dev/null; then
            summary_line "$core" "$old_tag" "up to date (follows releases; latest ${release_tag:-none})"
            return
        fi
        head=$(api "repos/$slug/commits/$branch_name" --jq .sha) || {
            summary_line "$core" "$old_tag" "error: can't read $branch_name"
            return
        }
        if [ "$head" = "$old_commit" ]; then
            summary_line "$core" "$old_tag" "up to date ($branch_name head)"
            return
        fi
        state=$(api "repos/$slug/compare/$old_commit...$head" --jq .status) || state=""
        if [ "$state" != ahead ]; then
            summary_line "$core" "$old_tag" "check by hand: pin vs $branch_name is '${state:-unknown}'"
            return
        fi
        # Newest first, at most CI_LOOKBACK, the first one whose CI passed.
        api "repos/$slug/compare/$old_commit...$head" --jq '.commits[].sha' > "$work/shas"
        sed -n '1!G;h;$p' "$work/shas" | head -n "$CI_LOOKBACK" > "$work/candidates"
        head_ci=$(ci_state "$slug" "$head")
        if [ "$head_ci" = none ]; then
            new_commit=$head
            new_ci=none
        else
            while read -r sha; do
                if [ "$sha" = "$head" ]; then
                    sha_ci=$head_ci
                else
                    sha_ci=$(ci_state "$slug" "$sha")
                fi
                if [ "$sha_ci" = passed ]; then
                    new_commit=$sha
                    new_ci=passed
                    break
                fi
            done < "$work/candidates"
        fi
        if [ -z "$new_commit" ]; then
            summary_line "$core" "$old_tag" "no bump: upstream CI not passing on the last $CI_LOOKBACK commits of $branch_name (head: $head_ci)"
            return
        fi
        short=$(echo "$new_commit" | cut -c1-7)
        # version-hash pins keep their version; check it when upstream bumps it.
        prefix=$(echo "$old_tag" | sed -n 's/^\([^-]*\)-[0-9a-f]\{7\}$/\1/p')
        if [ -n "$prefix" ]; then
            new_tag="$prefix-$short"
            tag_note="The version part of \`tag=\` ($prefix) is kept from the old pin: change it in this PR if upstream's version moved."
        else
            new_tag=$short
        fi
        why="$branch_name"
        if [ "$new_commit" != "$head" ]; then
            why="$branch_name, newest commit whose CI passed (head is $(echo "$head" | cut -c1-7), CI $head_ci)"
        fi
    else
        new_ci=$(ci_state "$slug" "$new_commit")
    fi

    # Saved to a file: sh's echo would mangle backslashes in commit messages.
    api "repos/$slug/compare/$old_commit...$new_commit" > "$work/compare.json" || {
        summary_line "$core" "$old_tag" "error: can't compare to $new_commit"
        return
    }
    compare_url=$(jq -r .html_url "$work/compare.json")
    ahead_by=$(jq -r .ahead_by "$work/compare.json")
    jq -r '.commits[] | "\(.sha[0:7]) \(.commit.message | split("\n")[0])"' "$work/compare.json" > "$work/commits"

    summary_line "$core" "$old_tag" "bump to $new_tag: $ahead_by commit(s), upstream CI $new_ci${patches:+, patches: $patches}"
    propose "$cfg"
}

for core in $cores; do
    check_core "$core"
done

if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    cat "$summary" >> "$GITHUB_STEP_SUMMARY"
fi
