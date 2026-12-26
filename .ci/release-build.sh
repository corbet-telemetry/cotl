#!/usr/bin/env bash
# The files of a cotl release, made by the release run (`cidr release build`): the Collector as one static binary for each platform
# of this release, named otelcol-corbet-v<version>-<target>; see .ci/build.sh for how it is built and checked. The Go toolchain comes from the release job's
# runtime. The version and the output directory come from the release run; promotion adds SHA256SUMS.
set -euo pipefail
: "${CIDR_RELEASE_DIR:?run by cidr release build}"
: "${CIDR_RELEASE_VERSION:?run by cidr release build}"
: "${CIDR_RELEASE_PROGRAM:?run by cidr release build}"
: "${CIDR_RELEASE_PLATFORMS:?run by cidr release build}"
export CARGO_INCREMENTAL=0
[ "$CIDR_RELEASE_PROGRAM" = "otelcol-corbet" ] || { echo "CIDR_RELEASE_PROGRAM=$CIDR_RELEASE_PROGRAM names no released program" >&2; exit 1; }
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
for platform in $CIDR_RELEASE_PLATFORMS; do
  case $platform in
    linux-x86_64) target=x86_64-unknown-linux-musl ;;
    freebsd-aarch64) target=aarch64-unknown-freebsd ;;
    *) echo "no build for the platform $platform" >&2; exit 1 ;;
  esac
  bash "$here/build.sh" "$CIDR_RELEASE_DIR/otelcol-corbet-v${CIDR_RELEASE_VERSION}-$target" "$target"
done
