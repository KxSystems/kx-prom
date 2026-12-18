# Installing kx.prom

kx.prom is the conda package `q-kx-prom` on KX's `kx` channel. It's pure q, so one package serves every
platform. There are three ways to install it:

1. [qmamba](#install-with-qmamba), KX's own package manager, run from inside q.
2. [pixi](#install-with-pixi), which declares the module in a project's `pixi.toml`.
3. [The zip](#install-from-the-zip), the fallback: an install without conda.

To work on kx.prom itself, [use a checkout](#from-a-checkout).

## Prerequisites

A licensed KDB-X `q`. kx.prom uses the KDB-X module framework, so it doesn't load on kdb+ 4.x: use the
[1.0.1 release](https://github.com/KxSystems/kx-prom/releases/tag/1.0.1) there.

## Install with qmamba

[qmamba](https://github.com/KxSystems/qmamba) installs conda packages from inside q:

```q
q)qmamba:use`kx.qmamba
q)qmamba.create "prom"
q)qmamba.activate "prom"
q)qmamba.install (`SPECS`CHANNEL)!(enlist "q-kx-prom"; enlist "kx")
```

An activation lasts for the q session it ran in, so activate the environment again in each new session
before loading the module.

## Install with pixi

List the `kx` channel, and point `QPATH` at the environment's modules:

```toml
[workspace]
name = "my-app"
channels = ["kx", "conda-forge"]
channel-priority = "strict"
platforms = ["linux-64", "osx-arm64", "win-64"]

[activation.env]
QPATH = "$CONDA_PREFIX/lib/q/mod"

[dependencies]
q-kx-prom = "*"
```

Then `pixi install`, and start q with `pixi run q`.

## Install from the zip

Each GitHub release carries `prom.zip`. Unzip it into `~/.kx/mod`, which puts the module at
`~/.kx/mod/kx/prom/`, on KDB-X's default module path.

## From a checkout

For development: point `QPATH` at the checkout's `modules/` directory,

```bash
export QPATH=/path/to/kx-prom/modules
```

or copy the module onto q's default module path with `./install.sh` (`install.bat` on Windows). Pass a
directory to install somewhere else.

## Checking it works

```q
q)prom:use`kx.prom
NOTE: setting .z.ph for /metrics
q)prom.create ([name:`up_total; mtype:`counter; help:"a check"])
q)prom.inc[`up_total;`]
q)prom.serve[]
```

`serve` returns the text Prometheus scrapes, with `up_total 1` in it. Start q with a port (`-p 8080`) and
the same text is at http://localhost:8080/metrics.
