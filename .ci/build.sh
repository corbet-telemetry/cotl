#!/usr/bin/env bash
# Builds the Collector as one static x86_64 Linux binary from the committed generated tree (main.go, components.go, go.mod and go.sum pin
# every module; Go checks each against go.sum). Usage: build.sh <output file>.
# The tag remove_all_sd leaves out the cloud service-discovery plugins of the Prometheus receiver (about 25 SDKs the configs never use).
set -euo pipefail
out=${1:?usage: build.sh <output file>}
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
git -C "$root" archive HEAD | tar -x -C "$work"
cd "$work"
version=$(sed -n 's/^  version: \(.*\)$/\1/p' builder-config.yaml | head -n 1)
[ -n "$version" ] || { echo "builder-config.yaml names no dist version" >&2; exit 1; }
# The modules come from the public Go proxy, checked against go.sum and the public checksum database: a shared module cache of the build host
# once held a different go.mod for github.com/aws/aws-sdk-go-v2/credentials@v1.19.17 (2026-12-12) and made the checksum check fail.
export GOPATH="$work/gopath" GOCACHE="$work/gocache" GOMODCACHE="$work/gomod" GOPROXY=https://proxy.golang.org,direct GOFLAGS=-modcacherw CGO_ENABLED=0 GOOS=linux GOARCH=amd64
go build -mod=readonly -trimpath -buildvcs=false -tags remove_all_sd -ldflags "-s -w" -o "$out" .
# The binary must be static, name the Collector version it is and carry no build path.
kind=$(file -b "$out")
grep -q 'statically linked' <<< "$kind" || { echo "otelcol-corbet is not statically linked: $kind" >&2; exit 1; }
shown=$(env -i "$out" --version)
[ "$shown" = "otelcol-corbet version $version" ] || { echo "--version does not name $version: $shown" >&2; exit 1; }
if grep -a -q -E "$work|/nix/store" "$out"; then echo "a build path is left in the binary" >&2; exit 1; fi
