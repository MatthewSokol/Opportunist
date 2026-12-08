#!/usr/bin/env bash
# What's left for you after the Release workflow uploads a tag: written to the run's summary page (and the log).
# CurseForge's API can't edit a project's description or its Images tab, so those stay manual; this says when
# they're needed. Usage (the workflow sets these): VERSION=0.1.1 TAG=v0.1.1 [CF_RELEASE_TYPE=beta] tools/release-summary.sh
set -u
# The previous release: a plain vX.Y.Z tag before this one (never a -beta or other suffixed tag).
prev=$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' --exclude '*-*' "$TAG^" 2>/dev/null || true)
since=${prev:-the first release}
changed() { [ -z "$prev" ] || ! git diff --quiet "$prev" "$TAG" -- "$@"; }
{
  echo "## Opportunist $VERSION is uploaded"
  echo
  echo "CurseForge lists it as **${CF_RELEASE_TYPE:-release}** and shows it Under Review until it's approved."
  echo
  if changed README.md; then
    echo "- **The README changed since $since:** update the project's Description on CurseForge to match (the API"
    echo "  can't edit it)."
  else
    echo "- The README is the same as at $since: the Description needs nothing."
  fi
  if changed docs/screenshots; then
    echo "- **Screenshots changed since $since:** upload them on the project's Images tab (the API can't)."
  fi
} | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
