#!/usr/bin/env bash
# Regenerates the committed tree from builder-config.yaml: ocb writes the main module, `go mod tidy` resolves and pins every dependency in
# go.mod and go.sum. Run it after a change of the manifest, review the diff, commit, release. Needs ocb (opentelemetry-collector-builder, the
# release named by the manifest) and Go with network access.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
# ocb writes go.mod anew: the toolchain line, the Go release that builds (.ci/build.sh), is carried over
toolchain=$(sed -n 's#^toolchain \(go[0-9][0-9.]*\)$#\1#p' "$root/go.mod")
[ -n "$toolchain" ] || { echo "go.mod names no toolchain" >&2; exit 1; }
export GOTOOLCHAIN=$toolchain
cp "$root/builder-config.yaml" "$work/"
cd "$work"
export GOPATH="$work/gopath" GOMODCACHE="$work/gopath/pkg/mod" GOFLAGS=-modcacherw
ocb --config builder-config.yaml --skip-compilation
(cd build && go mod tidy && go mod edit -toolchain="$toolchain")
for f in main.go main_others.go main_windows.go components.go go.mod go.sum; do cp "build/$f" "$root/$f"; done
