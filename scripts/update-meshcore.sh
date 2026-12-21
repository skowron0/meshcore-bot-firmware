#!/usr/bin/env bash
# Move the pinned MeshCore base to a new upstream ref and rebase the patch queue onto it.
#
#   scripts/update-meshcore.sh repeater-v1.20.0      # any tag, branch or commit of meshcore-dev/MeshCore
#   scripts/update-meshcore.sh --continue            # after fixing rebase conflicts in vendor/MeshCore
#   scripts/update-meshcore.sh --abort               # give up and restore the old pin
#
# On success the submodule is pinned to the new base, patches/meshcore/ is re-exported and both are
# staged; review with `git diff --cached`, run scripts/verify.sh, then commit.
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/meshcore-env.sh"

WORK_BRANCH="patch-queue-update"
STATE_FILE="${MESHCORE_FW_ROOT}/.git/meshcore-update-target"
mc() { git -C "${MESHCORE_DIR}" "$@"; }

finish() {
  local target
  target="$(cat "${STATE_FILE}")"
  local count
  count="$(mc rev-list --count "${target}..HEAD")"
  echo "Rebased ${count} patch(es) onto ${target}."
  mkdir -p "${PATCH_DIR}"
  rm -f "${PATCH_DIR}"/*.patch
  mc format-patch --zero-commit --no-signature --output-directory "${PATCH_DIR}" "${target}..HEAD" >/dev/null
  mc checkout -q --detach "${target}"
  mc branch -D "${WORK_BRANCH}" >/dev/null 2>&1 || true
  rm -f "${STATE_FILE}"
  git -C "${MESHCORE_FW_ROOT}" add "${MESHCORE_DIR}" "${PATCH_DIR}"
  echo "Pinned vendor/MeshCore to $(mc rev-parse --short HEAD) and re-exported patches/meshcore/."
  echo "Next: bash scripts/verify.sh --build   (or push and let CI build), then commit."
}

case "${1:-}" in
  ""|-h|--help)
    sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'
    exit 0
    ;;
  --abort)
    mc rebase --abort >/dev/null 2>&1 || true
    old="$(git -C "${MESHCORE_FW_ROOT}" ls-tree HEAD "${MESHCORE_DIR#"${MESHCORE_FW_ROOT}"/}" | awk '{print $3}')"
    mc checkout -q --detach "${old}"
    mc branch -D "${WORK_BRANCH}" >/dev/null 2>&1 || true
    rm -f "${STATE_FILE}"
    echo "Aborted; vendor/MeshCore is back at ${old:0:8}."
    exit 0
    ;;
  --continue)
    [ -f "${STATE_FILE}" ] || { echo "No update in progress." >&2; exit 1; }
    mc -c core.editor=true -c user.name="patch-queue" -c user.email="patch-queue@localhost" rebase --continue
    finish
    exit 0
    ;;
esac

target_ref="$1"
if [ -n "$(mc status --porcelain)" ]; then
  echo "vendor/MeshCore has local changes; commit, stash or reset them first (git -C vendor/MeshCore status)." >&2
  exit 1
fi

old_base="$(git -C "${MESHCORE_FW_ROOT}" ls-tree HEAD "${MESHCORE_DIR#"${MESHCORE_FW_ROOT}"/}" | awk '{print $3}')"
echo "Fetching ${target_ref} from upstream MeshCore..."
mc fetch --quiet origin "${target_ref}" 2>/dev/null || mc fetch --quiet origin "refs/tags/${target_ref}:refs/tags/${target_ref}"
target="$(mc rev-parse --verify "${target_ref}^{commit}" 2>/dev/null || mc rev-parse --verify FETCH_HEAD^{commit})"
echo "Old base ${old_base:0:8} -> new base ${target:0:8} (${target_ref})"

mc checkout -q -B "${WORK_BRANCH}" "${old_base}"
shopt -s nullglob
patches=("${PATCH_DIR}"/*.patch)
shopt -u nullglob
if [ "${#patches[@]}" -gt 0 ]; then
  mc -c user.name="patch-queue" -c user.email="patch-queue@localhost" am --quiet --3way "${patches[@]}"
fi
echo "${target}" > "${STATE_FILE}"

if ! mc -c user.name="patch-queue" -c user.email="patch-queue@localhost" rebase --quiet "${target}"; then
  cat >&2 <<EOF

Conflicts while rebasing the patch queue onto ${target_ref}.
  1. Fix the files listed by: git -C vendor/MeshCore status
  2. git -C vendor/MeshCore add <files>
  3. bash scripts/update-meshcore.sh --continue
Or give up with: bash scripts/update-meshcore.sh --abort
EOF
  exit 1
fi
finish
