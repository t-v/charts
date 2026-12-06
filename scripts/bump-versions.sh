#!/usr/bin/env bash
# Compute and write the next version for every chart under charts/ that
# changed since its last release tag, using Conventional Commits scoped to
# that chart's own path. Falls back to a patch bump when no commit since the
# last tag is conventionally-typed. A chart with no release tag yet is a
# first release: Chart.yaml's own version is used as-is, unbumped.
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
#   ./scripts/bump-versions.sh                       # bump every changed chart
#   ./scripts/bump-versions.sh --dry-run              # show the plan, write nothing
#   ./scripts/bump-versions.sh --chart radarr         # restrict to one chart
#   ./scripts/bump-versions.sh --output-json out.json # also write the list of
#                                                      # released chart names as
#                                                      # a JSON array
#
# ⚠️ --output-json IS THE SOURCE OF TRUTH for which charts release.yml's
# publish job packages - NOT a `git diff` against Chart.yaml. A first release
# does not necessarily change Chart.yaml's version (it is used as-is), so a
# diff-based "what changed" check misses it. This script already knows which
# charts it decided to release; it is the only place that should say so.
#
# Exit code 0 with no output means nothing changed since the last release.
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$(repo_root)"

dry_run=false
only_chart=""
output_json=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) dry_run=true; shift ;;
        --chart) only_chart="$2"; shift 2 ;;
        --output-json) output_json="$2"; shift 2 ;;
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

# local_deps_of <chart> - names of sibling charts under charts/ that this
# chart depends on, one per line. Only LOCAL siblings: a dependency pulled
# from a remote repository is versioned independently and is not our problem.
local_deps_of() {
    local chart="$1" f="charts/$1/Chart.yaml"
    [[ -f "$f" ]] || return 0
    sed -n '/^dependencies:/,$p' "$f" \
        | sed -n 's/^[[:space:]]*-\{0,1\}[[:space:]]*name:[[:space:]]*//p' \
        | while read -r dep; do
            [[ -n "$dep" && -d "charts/$dep" ]] && printf '%s\n' "$dep"
        done
}

# chart_touched_since <chart> <range> - true if commits in <range> touched
# this chart's own directory, OR the directory of any local chart it
# depends on.
#
# WHY DEPENDENTS MUST BE INCLUDED. Consumers declare `common` as a version
# RANGE and vendor it at release time via `helm dependency update`. A chart
# that is not republished keeps shipping whatever common/*.tgz it vendored
# when it last released, so a fix in common reaches consumers only by
# accident - whenever each happens to be republished for its own reasons.
# That drift is silent and unbounded: charts were found still shipping
# common 0.3.2 after common had moved on.
chart_touched_since() {
    local chart="$1" range="$2" dir
    for dir in "charts/$chart" $(local_deps_of "$chart" | sed 's|^|charts/|'); do
        if [[ -n "$(git log --format='%H' "$range" -- "$dir" 2>/dev/null | head -1)" ]]; then
            return 0
        fi
    done
    return 1
}

any_changed=false
released_charts=()

while IFS= read -r chart; do
    [[ -n "$only_chart" && "$chart" != "$only_chart" ]] && continue

    chart_dir="charts/$chart"
    tag_prefix="${chart}-v"

    last_tag="$(git tag --list "${tag_prefix}*" --sort=-v:refname | head -1 || true)"

    # A chart with NO prior tag yet is a first release, not a bump. The
    # version already sitting in Chart.yaml is the one its author chose when
    # they wrote the chart - release it as-is, with no Chart.yaml edit.
    #
    # A MISSING or placeholder version (empty, or the scaffold default
    # 0.0.0) defaults to 0.0.1 instead of being skipped - a chart that is
    # otherwise ready to release should not silently never ship just
    # because nobody set version: explicitly. 0.0.1, not 0.1.0: this is a
    # default picked FOR the author, and the smallest possible real version
    # is the honest one to assume on their behalf.
    if [[ -z "$last_tag" ]]; then
        chart_version="$(sed -n 's/^version:[[:space:]]*//p' "$chart_dir/Chart.yaml" | head -1)"
        if [[ -z "$chart_version" || "$chart_version" == "0.0.0" ]]; then
            chart_version="0.0.1"
            if ! $dry_run; then
                if grep -q '^version:' "$chart_dir/Chart.yaml"; then
                    # version: is present but empty ("version:" with
                    # nothing after it) - substitute the line.
                    sed -i "0,/^version:[[:space:]]*.*/{s/^version:[[:space:]]*.*/version: $chart_version/}" \
                        "$chart_dir/Chart.yaml"
                else
                    # No version: key at all - append it, apiVersion and
                    # name are the only Chart.yaml fields Helm truly
                    # requires, so a hand-written minimal Chart.yaml may
                    # genuinely omit it.
                    printf 'version: %s\n' "$chart_version" >> "$chart_dir/Chart.yaml"
                fi
            fi
            log "$chart: no version set, defaulting first release to $chart_version"
        else
            log "$chart: first release, tagging Chart.yaml's own version $chart_version"
        fi
        any_changed=true
        released_charts+=("$chart")
        continue
    fi

    last_version="${last_tag#"$tag_prefix"}"
    range="${last_tag}..HEAD"

    # Commits that touched this chart's own directory since its last tag.
    # %x00 separates subjects so a multi-line body never merges two commits.
    mapfile -d '' -t subjects < <(
        git log --format='%s%x00' $range -- "$chart_dir" 2>/dev/null || true
    )

    if [[ ${#subjects[@]} -eq 0 ]]; then
        # Nothing in this chart's own directory - but a local dependency may
        # have moved, and consumers vendor it at release time. Republish so
        # the new dependency actually reaches the registry.
        if chart_touched_since "$chart" "$range"; then
            log "$chart: unchanged, but a local dependency moved - republishing"
            subjects=("fix: refresh vendored dependency")
        else
            log_skip "$chart: no commits since $last_tag, skipping"
            continue
        fi
    fi

    kind=""
    for subj in "${subjects[@]}"; do
        [[ -z "$subj" ]] && continue
        this_kind="$(bump_kind_for_commit "$subj")"
        kind="$(highest_of "${kind:-patch}" "$this_kind")"
    done
    [[ -n "$kind" ]] || kind="patch"

    new_version="$(bump_semver "$last_version" "$kind")"

    if [[ "$new_version" == "$last_version" ]]; then
        log_skip "$chart: version unchanged ($last_version)"
        continue
    fi

    any_changed=true
    released_charts+=("$chart")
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

if [[ -n "$output_json" ]]; then
    # jq -R -s -c 'split("\n")[:-1]' on an EMPTY printf still produces one
    # blank line ("[\"\"]", not "[]"), because printf with no arguments after
    # the format still emits the trailing \n once. Build the JSON directly
    # from the array instead, so a release with nothing to publish is
    # unambiguously `[]`.
    if [[ ${#released_charts[@]} -eq 0 ]]; then
        printf '[]\n' > "$output_json"
    else
        printf '%s\n' "${released_charts[@]}" | jq -R -s -c 'split("\n")[:-1]' > "$output_json"
    fi
fi
