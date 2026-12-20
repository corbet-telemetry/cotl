#!/usr/bin/env bash
# The file of a cotl release, made by the release run (`cidr release build`): the Collector as one static x86_64 Linux binary named
# otelcol-corbet-v<version>-x86_64-unknown-linux-musl; see .ci/build.sh for how it is built and checked. The Go toolchain comes from the release job's
# runtime. The version and the output directory come from the release run; promotion adds SHA256SUMS.
set -euo pipefail
: "${CIDR_RELEASE_DIR:?run by cidr release build}"
: "${CIDR_RELEASE_VERSION:?run by cidr release build}"
: "${CIDR_RELEASE_PROGRAM:?run by cidr release build}"
export CARGO_INCREMENTAL=0
[ "$CIDR_RELEASE_PROGRAM" = "otelcol-corbet" ] || { echo "CIDR_RELEASE_PROGRAM=$CIDR_RELEASE_PROGRAM names no released program" >&2; exit 1; }
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bash "$here/build.sh" "$CIDR_RELEASE_DIR/otelcol-corbet-v${CIDR_RELEASE_VERSION}-x86_64-unknown-linux-musl"
