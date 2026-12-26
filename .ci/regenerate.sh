#!/usr/bin/env bash
# Regenerates the committed tree from builder-config.yaml: ocb writes the main module, `go mod tidy` resolves and pins every dependency in
# go.mod and go.sum. Run it after a change of the manifest, review the diff, commit, release. Needs ocb (opentelemetry-collector-builder, the
# release named by the manifest) and Go with network access.
#
# With --check nothing is written: it fails when the manifest, go.mod and the committed generated source do not belong together (the CI check
# `build`; a patch update that still compiles would else keep the old version strings). It runs the ocb of go.mod's release through `go run`,
# checked against the Go checksum database, and compares the source only: go.mod and go.sum may hold newer indirect modules than ocb would write.
set -euo pipefail
check=''
case ${1-} in
  '') ;;
  --check) check=1 ;;
  *) echo "usage: regenerate.sh [--check]" >&2; exit 2 ;;
esac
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
if [ -n "$check" ]; then
  # Go's caches of the build check, where there is one; a per-user go env file could switch the checksum database off
  cache=${COTL_BUILD_CACHE:-$work}
  export GOENV=off GOCACHE="$cache/gocache" GOMODCACHE="$cache/gomod" GOPROXY=https://proxy.golang.org,direct
  release=$(sed -n 's#^\tgo.opentelemetry.io/collector/otelcol \(v[0-9][0-9.]*\)$#\1#p' "$root/go.mod")
  [ -n "$release" ] || { echo "go.mod does not require go.opentelemetry.io/collector/otelcol" >&2; exit 1; }
  grep -q -x "  version: ${release#v}" builder-config.yaml || { echo "builder-config.yaml: dist.version is not ${release#v}, go.mod's collector release" >&2; exit 1; }
  while read -r module version; do
    grep -q -E "^(require )?[[:space:]]*${module//./\\.} ${version//./\\.}( |$)" "$root/go.mod" || { echo "go.mod does not require $module $version, which builder-config.yaml names" >&2; exit 1; }
  done < <(sed -n 's#^[[:space:]]*-\{0,1\}[[:space:]]*gomod: \([^ ]*\) \(v[^ ]*\)$#\1 \2#p' builder-config.yaml)
  go run "go.opentelemetry.io/collector/cmd/builder@$release" --config builder-config.yaml --skip-compilation --skip-get-modules
  for f in main.go main_others.go main_windows.go components.go; do
    diff -u "$root/$f" "build/$f" || { echo "$f is not what ocb $release makes of builder-config.yaml: run .ci/regenerate.sh and commit" >&2; exit 1; }
  done
  exit 0
fi
ocb --config builder-config.yaml --skip-compilation
(cd build && go mod tidy && go mod edit -toolchain="$toolchain")
for f in main.go main_others.go main_windows.go components.go go.mod go.sum; do cp "build/$f" "$root/$f"; done
