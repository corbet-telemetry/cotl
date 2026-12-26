# cotl

<!-- ccid:security:begin (rendered by ccid render; do not edit by hand) -->
**Security and dependencies:** watched by Renovate (with OSV vulnerability alerts); an update is merged only when its tests pass. See the [security policy](SECURITY.md).
<!-- ccid:security:end -->

A minimal OpenTelemetry Collector for a fleet of hosts, built with the OpenTelemetry Collector Builder (`ocb`) as one static binary (x86_64 Linux,
aarch64 FreeBSD) named `otelcol-corbet`. `builder-config.yaml` lists the components: Prometheus scrape, OTLP, journal and log files in; batching, memory
limit and resource processors; OTLP/HTTP out; the failover connector. Nothing is in the binary that no configuration names, and the cloud
service-discovery plugins of the Prometheus receiver are left out (`remove_all_sd`).

The repository holds the manifest and the tree `ocb` generated from it (`main.go`, `components.go`, `go.mod`, `go.sum`): `go.sum` pins
every module, and Go checks each one against it. To change a component or move to another OpenTelemetry release, edit
`builder-config.yaml`, run `.ci/regenerate.sh` (needs `ocb` of the same release and network access), review the diff, commit, and release.

Renovate raises `go.mod` and the modules of `builder-config.yaml` together but cannot run `ocb`: every commit builds the Linux binary and
compares the generated source with `ocb`'s (`.ci/regenerate.sh --check`). When that check is red on its branch, set `dist.version`, run
`.ci/regenerate.sh` with the `ocb` of that release and commit the result there.

## Releases

A release is two static binaries, `otelcol-corbet-v<version>-x86_64-unknown-linux-musl` and
`otelcol-corbet-v<version>-aarch64-unknown-freebsd` (cross-built, not run), with a `SHA256SUMS` file, on the
forge's release page. A patch release (`X.Y.Z`, `Z > 0`) holds the Linux one only. It is built from the tagged commit by
`.ci/release-build.sh`, only when one is dispatched. `otelcol-corbet --version` names the OpenTelemetry release of the manifest; the
version of the release is the one in `package.json` and does not follow it.

```
otelcol-corbet-v0.2.0-x86_64-unknown-linux-musl --version
otelcol-corbet-v0.2.0-x86_64-unknown-linux-musl components
```

## Build by hand

```
bash .ci/build.sh ./otelcol-corbet     # needs Go; builds from the committed tree and checks the result
bash .ci/build.sh ./otelcol-corbet-freebsd aarch64-unknown-freebsd
```
