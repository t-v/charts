#!/usr/bin/env bash
# Compute and write the next version for every chart under charts/ that
# changed since its last release tag, using Conventional Commits scoped to
# that chart's own path. Falls back to a patch bump when no commit since the
# last tag is conventionally-typed.
#
# Each chart is tagged independently as `<chart>-v<semver>` (NOT one version
# for the whole repo) so one chart's release never forces a version bump on
# every other chart in this monorepo.
#
# This script only WRITES charts/<name>/Chart.yaml's `version:` field and
# prints what it changed - it does not tag, package or push anything. That is
# release.yml's job, run only after this has run and the result is committed.
#
# Usage:
#   ./scripts/bump-versions.sh                 # bump every changed chart
#   ./scripts/bump-versions.sh --dry-run        # show the plan, write nothing
#   ./scripts/bump-versions.sh --chart radarr   # restrict to one chart
#
# Exit code 0 with no output means nothing changed since the last release.
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$(repo_root)"

dry_run=false
only_chart=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) dry_run=true; shift ;;
        --chart) only_chart="$2"; shift 2 ;;
        *) die "Unknown argument: $1" ;;
    esac
done

# bump_kind_for_commit <subject-and-body> -> "major" | "minor" | "patch"
#
# Conventional Commits: a `!` after the type/scope, or a `BREAKING CHANGE:`
# footer, is major. `feat:` is minor. Everything else - `fix:`, `chore:`,
# `docs:`, or a commit that is not conventionally typed at all - is patch.
# That last case is deliberate: this repo does not mandate Conventional
# Commits, so an un-typed commit must still move the version, and the safest
# default for an unclassified change is the smallest bump.
bump_kind_for_commit() {
    local msg="$1"
    if printf '%s' "$msg" | grep -qE '^[a-zA-Z]+(\([^)]*\))?!:' \
        || printf '%s' "$msg" | grep -qE '^BREAKING CHANGE:'; then
        printf 'major\n'
    elif printf '%s' "$msg" | grep -qE '^feat(\([^)]*\))?:'; then
        printf 'minor\n'
    else
        printf 'patch\n'
    fi
}

# highest_of <kind1> <kind2> -> the more significant of the two
highest_of() {
    local a="$1" b="$2"
    for k in major minor patch; do
        [[ "$a" == "$k" || "$b" == "$k" ]] && { printf '%s\n' "$k"; return; }
    done
    printf 'patch\n'
}

# bump_semver <version> <kind> -> the next version
bump_semver() {
    local version="$1" kind="$2"
    IFS='.' read -r major minor patch <<<"$version"
    case "$kind" in
        major) printf '%s.0.0\n' "$((major + 1))" ;;
        minor) printf '%s.%s.0\n' "$major" "$((minor + 1))" ;;
        patch) printf '%s.%s.%s\n' "$major" "$minor" "$((patch + 1))" ;;
    esac
}

any_changed=false

while IFS= read -r chart; do
    [[ -n "$only_chart" && "$chart" != "$only_chart" ]] && continue

    chart_dir="charts/$chart"
    tag_prefix="${chart}-v"

    last_tag="$(git tag --list "${tag_prefix}*" --sort=-v:refname | head -1 || true)"

    if [[ -n "$last_tag" ]]; then
        last_version="${last_tag#"$tag_prefix"}"
        range="${last_tag}..HEAD"
    else
        last_version="$(sed -n 's/^version:[[:space:]]*//p' "$chart_dir/Chart.yaml" | head -1)"
        [[ -n "$last_version" ]] || last_version="0.0.0"
        range="HEAD"
    fi

    # Commits that touched this chart's own directory since its last tag.
    # %x00 separates subjects so a multi-line body never merges two commits.
    mapfile -d '' -t subjects < <(
        git log --format='%s%x00' $range -- "$chart_dir" 2>/dev/null || true
    )

    if [[ -n "$last_tag" && ${#subjects[@]} -eq 0 ]]; then
        log_skip "$chart: no commits since $last_tag, skipping"
        continue
    fi

    kind="patch"
    if [[ -n "$last_tag" ]]; then
        kind=""
        for subj in "${subjects[@]}"; do
            [[ -z "$subj" ]] && continue
            this_kind="$(bump_kind_for_commit "$subj")"
            kind="$(highest_of "${kind:-patch}" "$this_kind")"
        done
        [[ -n "$kind" ]] || kind="patch"
    fi

    new_version="$(bump_semver "$last_version" "$kind")"

    if [[ "$new_version" == "$last_version" ]]; then
        log_skip "$chart: version unchanged ($last_version)"
        continue
    fi

    any_changed=true
    log "$chart: $last_version -> $new_version ($kind)"

    if ! $dry_run; then
        # Only the FIRST `version:` line - a chart's own values.yaml or
        # README can legitimately contain the same string later in the file.
        sed -i "0,/^version:[[:space:]]*.*/{s/^version:[[:space:]]*.*/version: $new_version/}" \
            "$chart_dir/Chart.yaml"
        log_ok "$chart: wrote Chart.yaml"
    fi
done < <(list_charts)

if ! $any_changed; then
    log_skip "no chart changed since its last release"
fi
