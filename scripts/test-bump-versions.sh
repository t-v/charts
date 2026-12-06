#!/usr/bin/env bash
# Self-test for bump-versions.sh, against throwaway git repos - never this
# repo's own history. Run locally and in CI (validate.yml) before trusting a
# change to the release pipeline's version logic.
#
# Usage: ./scripts/test-bump-versions.sh
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib.sh"
SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/bump-versions.sh"

failures=0

# run_case <name> <setup-function> <expected-version-or-empty> <expected-charts-json>
assert_case() {
    local name="$1" setup="$2" expect_version="$3" expect_charts="$4"
    local tmp
    tmp="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp'" RETURN

    mkdir -p "$tmp/charts" "$tmp/scripts"
    cp "$SCRIPT" "$(dirname "$SCRIPT")/lib.sh" "$tmp/scripts/"
    chmod +x "$tmp/scripts/bump-versions.sh"

    # commit.gpgsign/tag.gpgsign from the real ~/.gitconfig would otherwise
    # be inherited here and hang waiting on an SSH/GPG signing prompt in a
    # throwaway repo with no useful key - these test repos never need to be
    # verified by anyone, only read back by this script.
    (cd "$tmp" && git init -q && git config user.email a@b.c && git config user.name test \
        && git config commit.gpgsign false && git config tag.gpgsign false)

    "$setup" "$tmp"

    (cd "$tmp" && git add -A && git commit -q -m "feat: setup")

    local out_json="$tmp/out.json"
    (cd "$tmp" && ./scripts/bump-versions.sh --output-json "$out_json") >/tmp/bump-test-stdout 2>&1 \
        || { log_warn "$name: bump-versions.sh exited nonzero"; cat /tmp/bump-test-stdout >&2; failures=$((failures + 1)); return; }

    local got_charts
    got_charts="$(cat "$out_json")"
    if [[ "$got_charts" != "$expect_charts" ]]; then
        log_warn "$name: expected charts $expect_charts, got $got_charts"
        failures=$((failures + 1))
        return
    fi

    if [[ -n "$expect_version" ]]; then
        local chart_dir
        chart_dir="$(find "$tmp/charts" -mindepth 1 -maxdepth 1 -type d | head -1)"
        local got_version
        got_version="$(sed -n 's/^version:[[:space:]]*//p' "$chart_dir/Chart.yaml" | head -1)"
        if [[ "$got_version" != "$expect_version" ]]; then
            log_warn "$name: expected Chart.yaml version $expect_version, got $got_version"
            failures=$((failures + 1))
            return
        fi
    fi

    log_ok "$name"
}

# --- test setups ---

setup_real_version() {
    mkdir -p "$1/charts/testchart"
    cat > "$1/charts/testchart/Chart.yaml" <<'EOF'
apiVersion: v2
name: testchart
version: 1.5.0
EOF
}

setup_no_version_key() {
    mkdir -p "$1/charts/testchart"
    cat > "$1/charts/testchart/Chart.yaml" <<'EOF'
apiVersion: v2
name: testchart
EOF
}

setup_empty_version_key() {
    mkdir -p "$1/charts/testchart"
    cat > "$1/charts/testchart/Chart.yaml" <<'EOF'
apiVersion: v2
name: testchart
version:
EOF
}

setup_scaffold_zero() {
    mkdir -p "$1/charts/testchart"
    cat > "$1/charts/testchart/Chart.yaml" <<'EOF'
apiVersion: v2
name: testchart
version: 0.0.0
EOF
}

# --- assertions ---

assert_case "first release keeps the author's own version" \
    setup_real_version "1.5.0" '["testchart"]'

assert_case "missing version key defaults to 0.0.1" \
    setup_no_version_key "0.0.1" '["testchart"]'

assert_case "empty version key defaults to 0.0.1" \
    setup_empty_version_key "0.0.1" '["testchart"]'

assert_case "scaffold 0.0.0 defaults to 0.0.1" \
    setup_scaffold_zero "0.0.1" '["testchart"]'

# assert_case always commits its own single "feat: setup" and relies on
# bump-versions.sh's FIRST-RELEASE path (no tag yet). The tagged-commit path
# (an existing release tag, classifying a real commit by its Conventional
# Commits type) needs its own helper: a tag placed BEFORE the commit being
# classified, which assert_case has no way to express.
assert_tagged_case() {
    local name="$1" commit_msg="$2" expect_version="$3"
    local tmp
    tmp="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp'" RETURN

    mkdir -p "$tmp/charts/testchart" "$tmp/scripts"
    cp "$SCRIPT" "$(dirname "$SCRIPT")/lib.sh" "$tmp/scripts/"
    chmod +x "$tmp/scripts/bump-versions.sh"
    cat > "$tmp/charts/testchart/Chart.yaml" <<'EOF'
apiVersion: v2
name: testchart
version: 1.0.0
EOF
    (
        cd "$tmp"
        git init -q && git config user.email a@b.c && git config user.name test \
            && git config commit.gpgsign false && git config tag.gpgsign false
        git add -A && git commit -q -m "feat: initial"
        # -m forces a lightweight, non-interactive tag. Without it, a
        # developer machine with tag.gpgsign set globally (common for SSH
        # commit signing setups) creates an ANNOTATED tag and opens an
        # editor for the message - which has no terminal here and hangs.
        # The explicit `git config tag.gpgsign false` above already
        # prevents this for THIS repo, but -m is cheap insurance.
        git tag -m testchart-v1.0.0 testchart-v1.0.0
        echo "# touched" >> charts/testchart/Chart.yaml
        git add -A && git commit -q -m "$commit_msg"
    )

    local out_json="$tmp/out.json"
    (cd "$tmp" && ./scripts/bump-versions.sh --output-json "$out_json") >/tmp/bump-test-stdout 2>&1 \
        || { log_warn "$name: bump-versions.sh exited nonzero"; cat /tmp/bump-test-stdout >&2; failures=$((failures + 1)); return; }

    local got_version
    got_version="$(sed -n 's/^version:[[:space:]]*//p' "$tmp/charts/testchart/Chart.yaml" | head -1)"
    if [[ "$got_version" != "$expect_version" ]]; then
        log_warn "$name: expected $expect_version, got $got_version"
        failures=$((failures + 1))
        return
    fi
    log_ok "$name"
}

assert_tagged_case "fix: commit bumps patch (1.0.0 -> 1.0.1)" \
    "fix: a bug" "1.0.1"
assert_tagged_case "feat: commit bumps minor (1.0.0 -> 1.1.0)" \
    "feat: a feature" "1.1.0"
assert_tagged_case "feat!: commit bumps major (1.0.0 -> 2.0.0)" \
    "feat!: a breaking change" "2.0.0"
assert_tagged_case "unconventional commit still bumps patch (1.0.0 -> 1.0.1)" \
    "touched some stuff" "1.0.1"

# A chart whose own directory is untouched must still republish when a LOCAL
# dependency moved. Consumers vendor their dependency at release time, so a
# chart that never republishes keeps shipping a stale copy of it - the drift
# is silent, and charts were found still shipping common 0.3.2 long after
# common had moved on.
assert_dependency_case() {
    local name="dependency-only change republishes the dependent"
    local tmp
    tmp="$(mktemp -d)"
    # shellcheck disable=SC2064
    trap "rm -rf '$tmp'" RETURN

    mkdir -p "$tmp/charts/testlib" "$tmp/charts/testapp" "$tmp/scripts"
    cp "$SCRIPT" "$(dirname "$SCRIPT")/lib.sh" "$tmp/scripts/"
    chmod +x "$tmp/scripts/bump-versions.sh"
    cat > "$tmp/charts/testlib/Chart.yaml" <<'EOF'
apiVersion: v2
name: testlib
version: 1.0.0
EOF
    cat > "$tmp/charts/testapp/Chart.yaml" <<'EOF'
apiVersion: v2
name: testapp
version: 2.0.0
dependencies:
  - name: testlib
    version: ">=0.1.0"
    repository: "oci://example.invalid/charts"
EOF
    (
        cd "$tmp"
        git init -q && git config user.email a@b.c && git config user.name test \
            && git config commit.gpgsign false && git config tag.gpgsign false
        git add -A && git commit -q -m "feat: initial"
        git tag -m testlib-v1.0.0 testlib-v1.0.0
        git tag -m testapp-v2.0.0 testapp-v2.0.0
        # Only the LIBRARY changes. testapp's own directory is untouched.
        echo "# touched" >> charts/testlib/Chart.yaml
        git add -A && git commit -q -m "fix: library fix"
    )

    (cd "$tmp" && ./scripts/bump-versions.sh) >/tmp/bump-dep-stdout 2>&1 \
        || { log_warn "$name: bump-versions.sh exited nonzero"; cat /tmp/bump-dep-stdout >&2; failures=$((failures + 1)); return; }

    local got
    got="$(sed -n 's/^version:[[:space:]]*//p' "$tmp/charts/testapp/Chart.yaml" | head -1)"
    if [[ "$got" != "2.0.1" ]]; then
        log_warn "$name: expected testapp 2.0.1, got $got"
        failures=$((failures + 1))
        return
    fi
    log_ok "$name"
}

assert_dependency_case

echo
if ((failures > 0)); then
    die "$failures bump-versions.sh self-test(s) failed"
fi
log_ok "all bump-versions.sh self-tests passed"
