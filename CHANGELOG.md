# Changelog

All notable changes to kx.prom are recorded here. Each release is tagged `X.Y.Z` on GitHub, and its
release notes are that version's section below. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [2.0.0] - 2026-12-18

2.0.0 rewrites the exporter as the KDB-X module `kx.prom`. It requires KDB-X: on kdb+ 3.x or 4.x, stay on
[1.0.1](https://github.com/KxSystems/kx-prom/releases/tag/1.0.1). The [migration guide](docs/migration.md)
covers the upgrade, and the [reference](docs/reference.md) every function.

### Breaking

- Requires KDB-X, and loads as a module, `` prom:use`kx.prom ``. The `q/exporter.q` script and the `.prom.*`
  globals are gone.
- A new metric API, modelled on Prometheus's client libraries: `create` a metric, then `inc`, `setv` or `obs`
  it, with labels as dictionaries. The migration guide maps each 1.x call.
- Nothing is instrumented at load: `enableInstHdlr` turns on the `.z.*` handler metrics. Their names are
  unchanged, so existing dashboards keep working.
- The `kdb_*_err_total` metrics are removed, since they never counted errors, and `kdb_info` has new
  labels.

### Added

- Collectors (`addCollector`), which set metrics from process state at scrape time.
- Configurable request-duration buckets, and an opt-out for the request-duration summaries.
- `process_start_time_seconds`, with the default instrumentation.
- A Claude Code skill, `prom-migrate`, that migrates 1.x code, dashboards and alerts.

### Changed

- **The GitHub repo is now [KxSystems/kx-prom](https://github.com/KxSystems/kx-prom)**, renamed from
  `KxSystems/prometheus-kdb-exporter`. GitHub redirects the old URL.
- Releases ship as the conda package `q-kx-prom` on anaconda.org's `kx` channel, and as `prom.zip`: see the
  [install guide](docs/install.md).
- Histograms count into their buckets as they observe, and summaries keep a bounded window, so memory no
  longer grows with every observation. Updates and scrapes are cheaper too.
- `kdb_syms_total`, `kdb_syms_memory_bytes` and `memory_heap_peak_bytes` are gauges, not counters.

### Fixed

- Histogram series are named `<metric>_bucket`, so `histogram_quantile` reads them.
- `/metrics` output ends with a newline, which `promtool check metrics` requires.
- The websocket wrapper returns the handler's result, so `.z.ws` replies reach the client (#21).

## [1.0.1] - 2022-11-28

### Fixed

- `before_ph` / `after_ph` were assigned the HTTP POST hooks, so GET requests were counted and timed
  as POSTs, and the POST hooks themselves were never set (#14).

### Changed

- Histogram `le` buckets are cumulative and include the `+Inf` bucket, as the exposition format
  requires (#13).
- Request durations are reported in seconds to match the `_seconds` metric names (#13).

### Added

- `-noinit` command-line flag to load `exporter.q` without wiring the `.z.*` handlers, so a process
  can define its own handlers first and call `.prom.init[]` afterwards (#11).

## [1.0.0] - 2020-08-11

Initial stable release, promoting 1.0.0-rc.1 unchanged. Standalone `q/exporter.q` script exposing
memory, symbol, handle, request-count, request-duration (summary and histogram) and error-count
metrics for a kdb+ process on `/metrics`; `q/extract.q` library with `.prom.newmetric`,
`.prom.addmetric`, `.prom.updval` and overridable `.prom.on_*` / `before_*` / `after_*` hooks; Docker
Compose demo with Prometheus and a provisioned Grafana dashboard; `install.sh` / `install.bat`.

## [1.0.0-rc.1] - 2020-05-21

Repository standardisation, Travis build producing release archives, directory restructure into
`q/`, `docs/` and `examples/`, install script instructions (#4, #5, #7, #9, #10).

## [1.0.0-rc] - 2020-05-12

Initial release candidate (#1, #3).

[Unreleased]: https://github.com/KxSystems/kx-prom/compare/2.0.0...master
[2.0.0]: https://github.com/KxSystems/kx-prom/compare/1.0.1...2.0.0
[1.0.1]: https://github.com/KxSystems/kx-prom/compare/1.0.0...1.0.1
[1.0.0]: https://github.com/KxSystems/kx-prom/compare/1.0.0-rc.1...1.0.0
[1.0.0-rc.1]: https://github.com/KxSystems/kx-prom/compare/1.0.0-rc...1.0.0-rc.1
[1.0.0-rc]: https://github.com/KxSystems/kx-prom/releases/tag/1.0.0-rc
