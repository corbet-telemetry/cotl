#!/usr/bin/env bash
# Builds the Collector as one static binary (x86_64 Linux, or aarch64 FreeBSD by cross-compiling) from the committed generated tree (main.go, components.go, go.mod and go.sum pin
# every module; Go checks each against go.sum). Usage: build.sh <output file> [target].
# The tag remove_all_sd leaves out the cloud service-discovery plugins of the Prometheus receiver (about 25 SDKs the configs never use).
set -euo pipefail
out=${1:?usage: build.sh <output file> [target]}
target=${2:-x86_64-unknown-linux-musl}
case $target in
  x86_64-unknown-linux-musl) goos=linux goarch=amd64 ;;
  aarch64-unknown-freebsd) goos=freebsd goarch=arm64 ;;
  *) echo "no build for the target $target" >&2; exit 2 ;;
esac
root=$(git rev-parse --show-toplevel)
work=$(mktemp -d)
# Whatever lands read-only in the module cache (the fetched toolchain) is made writable before the removal.
trap 'chmod -R u+w "$work" 2>/dev/null; rm -rf "$work"' EXIT
mkdir "$work/src" "$work/fetch"
git -C "$root" archive HEAD | tar -x -C "$work/src"
cd "$work/src"
version=$(sed -n 's/^  version: \(.*\)$/\1/p' builder-config.yaml | head -n 1)
[ -n "$version" ] || { echo "builder-config.yaml names no dist version" >&2; exit 1; }
# The modules come from the public Go proxy, checked against go.sum and the public checksum database: a shared module cache of the build host
# once held a different go.mod for github.com/aws/aws-sdk-go-v2/credentials@v1.19.17 (2026-12-12) and made the checksum check fail.
# go.mod's toolchain line names the toolchain when present; else its go line, which must then be a full release.
go_toolchain=$(sed -n 's#^toolchain go\([0-9][0-9.]*\)$#\1#p' go.mod)
go_version=${go_toolchain:-$(sed -n 's#^go \([0-9][0-9.]*\)$#\1#p' go.mod)}
[[ $go_version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "go.mod names no full Go release (toolchain goX.Y.Z, or go X.Y.Z): '$go_version'" >&2; exit 1; }
# The official Go toolchain of exactly that release builds, whatever go is on PATH. A distribution's toolchain may differ
# from upstream: Nixpkgs' patches the standard library to read /etc/services, /etc/protocols, mime.types and the zoneinfo
# from /nix/store paths, which the binary then carries (and the build-path check below refuses). GOTOOLCHAIN=go<release>
# alone does not ensure that: a go on PATH of that very release (or newer, for a go line) runs and fetches nothing. So the
# toolchain module is fetched here, checked against the Go checksum database, and its go runs (as in ccdy ed400dc).
# GOENV=off: a per-user go env file (go env -w, read through HOME) could switch the checksum database off for the
# toolchain and every module; only the defaults and what this script sets apply.
# COTL_BUILD_CACHE (the CI check) keeps Go's caches between runs; a release sets none and starts from nothing.
cache=${COTL_BUILD_CACHE:-$work}
export GOENV=off GOPATH="$work/gopath" GOCACHE="$cache/gocache" GOMODCACHE="$cache/gomod" GOPROXY=https://proxy.golang.org,direct GOFLAGS=-modcacherw
host=$(GOTOOLCHAIN=local go env GOHOSTOS)-$(GOTOOLCHAIN=local go env GOHOSTARCH)
# Fetched outside the module, so go.mod and go.sum stay as committed.
goroot=$(cd "$work/fetch" && GOTOOLCHAIN=local go mod download -json "golang.org/toolchain@v0.0.1-go${go_version}.${host}" | sed -n 's#^\t"Dir": "\(.*\)",$#\1#p')
[ -d "$goroot/bin" ] || { echo "the Go toolchain go${go_version} for ${host} was not fetched" >&2; exit 1; }
# A module zip carries no file modes; Go's own toolchain switch makes the commands executable the same way.
chmod u+x "$goroot"/bin/* "$goroot"/pkg/tool/*/*
export PATH="$goroot/bin:$PATH" GOTOOLCHAIN=local
unset GOROOT
running=$(go env GOVERSION)
[ "$running" = "go${go_version}" ] && [ "$(go env GOROOT)" = "$goroot" ] || { echo "the fetched toolchain does not run: $running from $(go env GOROOT)" >&2; exit 1; }
export CGO_ENABLED=0 GOOS=$goos GOARCH=$goarch
go build -mod=readonly -trimpath -buildvcs=false -tags remove_all_sd -ldflags "-s -w" -o "$out" .
# The binary must be static, name the Collector version it is and carry no build path.
kind=$(file -b "$out")
grep -q 'statically linked' <<< "$kind" || { echo "otelcol-corbet is not statically linked: $kind" >&2; exit 1; }
if [ "$goos" = linux ]; then
  shown=$(env -i "$out" --version)
  [ "$shown" = "otelcol-corbet version $version" ] || { echo "--version does not name $version: $shown" >&2; exit 1; }
else
  # a foreign program cannot be run here: what the file is stands for it
  grep -q 'ARM aarch64' <<< "$kind" && grep -q '(FreeBSD)' <<< "$kind" || { echo "otelcol-corbet is not a FreeBSD program for ARM: $kind" >&2; exit 1; }
fi
if grep -a -q -F -e "$work/" -e "$root/" -e "$HOME/" -e /nix/store "$out"; then echo "a build path is left in the binary" >&2; exit 1; fi
