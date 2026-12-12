#!/usr/bin/env bash
# Regenerates the committed tree from builder-config.yaml: ocb writes the main module, `go mod tidy` resolves and pins every dependency in
# go.mod and go.sum. Run it after a change of the manifest, review the diff, commit, release. Needs ocb (opentelemetry-collector-builder, the
# release named by the manifest) and Go with network access.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp "$root/builder-config.yaml" "$work/"
cd "$work"
export GOPATH="$work/gopath" GOFLAGS=-modcacherw
ocb --config builder-config.yaml --skip-compilation
(cd build && go mod tidy)
for f in main.go main_others.go main_windows.go components.go go.mod go.sum; do cp "build/$f" "$root/$f"; done
