#!/usr/bin/env bash
# Regenerate values.schema.json and README.md for one or more charts.
#
# Usage:
#   ./scripts/regenerate-chart-docs.sh <chart>...   # names under charts/
#
# Run after editing a chart's values.yaml, or after anything that changes
# Chart.yaml (bump-versions.sh does - the README's version badge is rendered
# from it, so a version bump alone makes the committed README stale).
#
# Pinned tool versions come from the environment so CI and local runs cannot
# silently diverge - see .github/workflows/validate.yml's own comment on why
# these are repo variables rather than hardcoded twice. Falls back to the
# versions this script was last updated against, for a local run with no
# environment set.
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
cd "$(repo_root)"

HELM_SCHEMA_VERSION="${HELM_SCHEMA_VERSION:-v0.24.0}"
HELM_DOCS_VERSION="${HELM_DOCS_VERSION:-v1.15.1}"

[[ $# -ge 1 ]] || die "Usage: $0 <chart>..."

for chart in "$@"; do
    chart_dir="charts/$chart"
    [[ -f "$chart_dir/Chart.yaml" ]] || die "charts/$chart is not a chart (no Chart.yaml)"

    # helm-schema reads a dependency's OWN schema from its installed .tgz
    # under charts/<name>/charts/ when one is declared - without this, a
    # chart that depends on `common` gets a merge warning and an incomplete
    # schema for that portion.
    #
    # `update`, NOT `build` - Chart.lock is gitignored for every chart here
    # (see .gitignore's own comment on why: a committed lock pins an exact
    # resolved version that goes stale the moment common releases again,
    # or 404s outright if that exact version is ever deleted from the
    # registry). `update` re-resolves the dependency RANGE in Chart.yaml
    # against whichever `common` version is current right now.
    if grep -q '^dependencies:' "$chart_dir/Chart.yaml" 2>/dev/null; then
        log "$chart: helm dependency update"
        helm dependency update "$chart_dir" >/dev/null
    fi

    log "$chart: regenerating values.schema.json"
    docker run --rm --user "$(id -u):$(id -g)" \
        -v "$PWD:/home/helm-schema" -w /home/helm-schema \
        "ghcr.io/dadav/helm-schema:${HELM_SCHEMA_VERSION}" \
        -c "$chart_dir" -k additionalProperties -K

    log "$chart: regenerating README.md"
    docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/helm-docs" \
        "ghcr.io/norwoodj/helm-docs:${HELM_DOCS_VERSION}" \
        --chart-search-root=/helm-docs/charts \
        --chart-to-generate "/helm-docs/$chart_dir" \
        --skip-version-footer

    log_ok "$chart: schema and docs regenerated"
done
