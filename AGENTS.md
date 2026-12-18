# AGENTS.md

Guidance for coding agents and contributors working on the **kx.prom** module: its contracts, its own traps,
and how to test. `CLAUDE.md` imports this file.

## What this is

`kx.prom` is a [KDB-X module](https://code.kx.com/kdb-x/modules/module-framework/overview.html) that exposes a
process's metrics to Prometheus: a metric API, opt-in instrumentation of the `.z.*` handlers, and a `/metrics`
endpoint. [README.md](README.md) is the overview, [docs/PROMETHEUS.md](docs/PROMETHEUS.md) the model, and
[GLOSSARY.md](GLOSSARY.md) the terms. Version 2 rewrote 1.x (tag
[`1.0.1`](https://github.com/KxSystems/kx-prom/tree/1.0.1), unmaintained).

This repository is published from KX's development repo, and pull requests here are synced into it. Releases
are made by the maintainers' CI from a version tag; a pull request never tags or releases anything.

The module is [modules/kx/prom/](modules/kx/prom/): `init.q` is `kx.prom` and defines `export`, `prom.q` the
metric model, validation, updates and serving, and `evhdlr.q` the default metrics and the handler wrappers.

## Contracts

- **The `export` dict in [init.q](modules/kx/prom/init.q) is the public contract**, documented in
  [docs/reference.md](docs/reference.md). Changing it is a contract change (see Before committing).
- **Metric names, label keys and the env vars are contracts too**: dashboards and alerts depend on them.
  Renaming a default metric is *Breaking*. `promtool`'s lint warnings about the 1.x names
  (`*_histogram_seconds`, `*_summary_seconds`, `kdb_handles_total`) are accepted.
- **The instance table's lookups stay in step with it**: `mdef`, `rows` (`` `u# ``) and the summary
  [windows](GLOSSARY.md), maintained only by `create`, `initMetricVals` and `del`/`reindex`. Rows added any
  other way break every later update.
- **Keep the two-file split** above. Default metrics are created when `enableInstHdlr` is first called, never
  at load.
- **One load-time side effect**: `use` replaces `.z.ph`, chaining to any earlier handler. Anything else goes
  behind an explicit call.
- **The migration table is in two places**, [docs/migration.md](docs/migration.md) and the
  [prom-migrate skill](.claude/skills/prom-migrate/references/api-mapping.md), each marked `KEEP IN SYNC`.
  Edit both or neither.
- **The output is Prometheus's
  [text exposition format](https://prometheus.io/docs/instrumenting/exposition_formats/)**: `quantile="…"`,
  `le="+Inf"`, `_sum`/`_count`, and a final newline. `promtool` checks it (Testing).

## Traps

- **`:` applied as a function returns an atom; `+`/`-` on a one-element list return a list.** `updVal`'s
  guard is `enlist (),x[z;y]`: keep the `(),`, or a `setv` first turns `val` into a float list and the next
  `create` fails with `'type`.
- **`0i` initial values with long increments make a mixed list.** Buckets start as longs (`#0`).
- **`after_*` hooks are triadic, `on_*` and `before_*` monadic** ([hooks](docs/reference.md#hook-signatures)).
  A wrong-rank override fails with `'rank` on the next request, not when set.
- **A missing final newline in the served text hides in tests**, since `0:` adds one and HTTP doesn't.
  Validate over a real `curl`.
- **`update ... from .z.M.metrics` amends the stored table** and returns its name; update a local copy
  instead.
- **Dictionaries assigned into a dictionary of dictionaries collapse it to a table**, and the next with
  other keys fails with `'mismatch`. `mdef` and `collectorFns` start with a null-symbol sentinel.
- **NaN's sign bit differs by platform** (set on linux-64), so a byte-exact `-8!` comparison writes nulls
  from fixed bytes, as [tests/exposition.q](tests/exposition.q) does.

## Before committing

1. `make test` passes. Touched serving? `promtool` parses the live output.
2. A `t)` assertion covers what you changed, in [tests/t.q](tests/t.q) or a fresh-process suite.
3. Changed a contract? Update [docs/reference.md](docs/reference.md), add a *Breaking* or *Changed* bullet,
   and name the change in the commit message. A 1.x migration change also updates the migration table and the
   skill.
4. **Record every user-visible change in the CHANGELOG.** A commit that changes what this module does for a
   user adds a bullet under `[Unreleased]` in [CHANGELOG.md](CHANGELOG.md), in the same commit. Its sections
   are the release notes. Internal refactors and tests need none. When the change has a GitHub issue, end the
   bullet `(#N)`.
5. Write commit bodies with real newlines: `git commit -F <file>`. One concern per commit.

## Conventions for q code

- A flat private namespace per file; no `\d`. Globals change with `::`. Sibling files load with
  `\l ::file.q`.
- Every export has a section in [docs/reference.md](docs/reference.md) with an argument table and sample
  code that was run.

## Testing

```bash
make test       # the four q suites, each in a fresh process: exit 0 means pass
make bench      # the update path's cost: run before and after touching prom.q or evhdlr.q

# regenerate tests/exposition.golden only for an intended output change, and review the diff
QPATH=$PWD/modules q tests/exposition.q -q -regen </dev/null

# the exposition format, over real HTTP: exit 3 is lint warnings only, exit 1 a parse error
QPATH=$PWD/modules q examples/exporter.q -p 8080 &
curl -s localhost:8080/metrics | docker run --rm -i --entrypoint promtool prom/prometheus:v3.5.0 check metrics
```

`make` finds q at `$QHOME/bin/q`, then `$QHOME/q`, then on PATH (`make Q=…` picks another). A q wrapper on
PATH may ignore `QPATH`, and then every suite fails with `'kx.prom` not found. The end-to-end demo is in
[examples/](examples/README.md).

## Skills

[.claude/skills/prom-migrate/](.claude/skills/prom-migrate/SKILL.md) applies the 1.x → 2.x migration to a
codebase. For q and KDB-X, install `q-knowledge` and `kdbx-knowledge` from
[KxSystems/kx-skills](https://github.com/KxSystems/kx-skills).
