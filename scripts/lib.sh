#!/usr/bin/env bash
# Shared helpers for this repo's scripts. Source this file; do not execute it.
#
#   source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if [[ -t 1 ]]; then
    _C_RED=$'\033[31m'; _C_YLW=$'\033[33m'; _C_GRN=$'\033[32m'
    _C_BLU=$'\033[36m'; _C_DIM=$'\033[2m'; _C_OFF=$'\033[0m'
else
    _C_RED=''; _C_YLW=''; _C_GRN=''; _C_BLU=''; _C_DIM=''; _C_OFF=''
fi

log()      { printf '%s==>%s %s\n' "$_C_BLU" "$_C_OFF" "$*"; }
log_ok()   { printf '%s  ok%s %s\n' "$_C_GRN" "$_C_OFF" "$*"; }
log_skip() { printf '%s  --%s %s\n' "$_C_DIM" "$_C_OFF" "$*"; }
log_warn() { printf '%swarn%s %s\n' "$_C_YLW" "$_C_OFF" "$*" >&2; }
die()      { printf '%serr %s %s\n' "$_C_RED" "$_C_OFF" "$*" >&2; exit 1; }

repo_root() { cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd; }

# list_charts - every directory under charts/ with a Chart.yaml, one per line.
list_charts() {
    find "$(repo_root)/charts" -mindepth 1 -maxdepth 1 -type d | while read -r d; do
        [[ -f "$d/Chart.yaml" ]] && basename "$d"
    done | sort
}
