# ![Prometheus Exporter](prometheus.png) Prometheus Exporter for KDB-X

[![GitHub release (latest by date)](https://img.shields.io/github/v/release/KxSystems/kx-prom?include_prereleases)](https://github.com/KxSystems/kx-prom/releases)

> **This repository has moved** from `KxSystems/prometheus-kdb-exporter` to
> [`KxSystems/kx-prom`](https://github.com/KxSystems/kx-prom). GitHub redirects the old URL, but point an
> existing clone at the new one: `git remote set-url origin https://github.com/KxSystems/kx-prom.git`.

This interface exposes metrics from a KDB-X process to [Prometheus](https://prometheus.io/). It is a
[KDB-X module](https://code.kx.com/kdb-x/modules/module-framework/overview.html) that provides:

- a Prometheus-client-style API for instrumenting your own code with `counter`, `gauge`, `histogram`
  and `summary` metrics, with labels
- opt-in instrumentation of the `.z.*` event handlers (IPC, HTTP, websocket, timer) that produces a
  standard set of request-count, request-duration and memory metrics
- a `/metrics` HTTP endpoint served from the process for Prometheus to scrape

This interface is part of the [_Fusion for kdb+_](https://code.kx.com/q/interfaces#fusion/) project.

> **Version 2 is a rewrite for KDB-X.** It replaces the `q/exporter.q` script and `.prom.*` global
> functions of 1.x with a module loaded via `use`, and changes the metric API. It requires KDB-X and
> does not run on kdb+ 4.x. The 1.x line remains available at tag
> [`1.0.1`](https://github.com/KxSystems/kx-prom/tree/1.0.1). Existing users should
> read the [migration guide](docs/migration.md) before upgrading.

## New to KDB-X ?

KDB-X is the next generation of the kdb+ time-series database, with a module framework, native
Parquet support and multi-language access. To get started, visit https://developer.kx.com. For
general information, visit https://kx.com/

## What is Prometheus ?

An open-source monitoring system that scrapes metrics over HTTP, stores them, and alerts on them. How kx.prom
fits it, and Prometheus's four metric types, are in [Prometheus and kx.prom](docs/PROMETHEUS.md).

## Quick start

Install the conda package `q-kx-prom` from the `kx` channel, with [qmamba](https://github.com/KxSystems/qmamba)
or [pixi](https://pixi.sh): the [install guide](docs/install.md) has both, and the release zip as the
fallback.

Load the module in your process **after** any of your own `.z.*` handler definitions, then enable
the built-in instrumentation for the handlers you care about:

```q
q)prom:use`kx.prom
q)prom.enableInstHdlr`po`pc`pg`ps`ph
```

Start the process with a listening port, e.g. `q myapp.q -p 8080`, and view the exposed metrics at
http://localhost:8080/metrics. The values shown are those at the time the URL is requested.

To expose the full default set without writing any code, run the supplied
[example](examples/README.md), which also starts Prometheus and Grafana with Docker Compose.

## Instrumenting your own code

```q
prom:use`kx.prom

// define once
prom.create ([name:`orders_total; mtype:`counter; help:"orders received"; labels:`venue])
prom.create ([name:`order_latency_seconds; mtype:`histogram; help:"order round trip"; buckets:.01 .05 .1 .5 1])

// update wherever it happens
prom.inc[`orders_total;([venue:"XNAS"])]
prom.obs[`order_latency_seconds;0.042;`]
```

The full API is documented in [`docs/reference.md`](docs/reference.md).

## Configuration

Environment variables set the endpoint's path, the default summary window and the default instrumentation's
buckets and summaries: the [reference](docs/reference.md#configuration) lists them.

## Documentation

- [Install guide](docs/install.md)
- [Prometheus and kx.prom](docs/PROMETHEUS.md): how the module fits Prometheus, and its metric types
- [API reference](docs/reference.md), including the event-handler instrumentation
- [Glossary](GLOSSARY.md)
- [Docker/Grafana example](examples/README.md)
- [Migrating from 1.x](docs/migration.md)
- [Changelog](CHANGELOG.md)

## Status

If you find issues with the interface or have feature requests please [raise an issue](../../issues).

To contribute to this project, please follow the [contribution guide](CONTRIBUTING.md).

## License

[Apache-2.0](LICENSE).
