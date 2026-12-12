#!/usr/bin/env bash
# The file of a cotl release, made by the release run (`ccid release build`): the Collector as one static x86_64 Linux binary named
# otelcol-corbet-v<version>-x86_64-unknown-linux-musl; see .ci/build.sh for how it is built and checked. The Go toolchain comes from the release job's
# runtime. The version and the output directory come from the release run; promotion adds SHA256SUMS.
set -euo pipefail
: "${CCID_RELEASE_DIR:?run by ccid release build}"
: "${CCID_RELEASE_VERSION:?run by ccid release build}"
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
bash "$here/build.sh" "$CCID_RELEASE_DIR/otelcol-corbet-v${CCID_RELEASE_VERSION}-x86_64-unknown-linux-musl"
