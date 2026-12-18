# Prometheus function reference

`kx.prom`   **Prometheus Exporter module**

Load the module<br>
[Loading](#loading)                Put the module on the search path and `use` it<br>
[Configuration](#configuration)    `METRICS_ENDPOINT` and `CACHELENGTH` environment variables

Define metrics<br>
[`prom.create`](#promcreate)       Define a metric (name, type, labels, parameters)<br>
[`prom.init`](#prominit)           Initialize an empty instance of a metric for a given label set<br>
[`prom.del`](#promdel)             Delete a metric and all of its instances

Update metric values<br>
[`prom.inc`](#prominc)             Increment a counter or gauge by 1<br>
[`prom.incr`](#promincr)           Increase a counter or gauge by an amount<br>
[`prom.dec`](#promdec)             Decrement a gauge by 1<br>
[`prom.decr`](#promdecr)           Decrease a gauge by an amount<br>
[`prom.setv`](#promsetv)           Set a gauge to a value<br>
[`prom.obs`](#promobs)             Record an observation on a histogram or summary

Inspect and serve<br>
[`prom.metrics`](#prommetrics)     Current metric instances and values<br>
[`prom.metricMeta`](#prommetricmeta)  Metric definitions<br>
[`prom.serve`](#promserve)         Render all metrics in the Prometheus text exposition format

Collect on scrape<br>
[`prom.addCollector`](#promaddcollector)  Register a named function run on every serve<br>
[`prom.delCollector`](#promdelcollector)  Remove a collector<br>
[`prom.collectors`](#promcollectors)      Names of the registered collectors

Request-duration buckets<br>
[`prom.setRequestBuckets`](#promsetrequestbuckets)  Set the default instrumentation's histogram buckets<br>
[`prom.requestBuckets`](#promrequestbuckets)        Current request-duration buckets

Request-duration summaries<br>
[`prom.setRequestSummaries`](#promsetrequestsummaries)  Turn the default instrumentation's summaries on or off<br>
[`prom.requestSummaries`](#promrequestsummaries)        Whether the request-duration summaries are on

Instrument event handlers<br>
[`prom.enableInstHdlr`](#promenableinsthdlr), [`prom.overRideInstHdlr`](#promoverrideinsthdlr), [`prom.overLoadHdlr`](#promoverloadhdlr) are documented in [Event-handler instrumentation](#event-handler-instrumentation).

:point_right:
[Migrating from v1.x](migration.md)

---

## Loading

The exporter is a [KDB-X module](https://code.kx.com/kdb-x/modules/module-framework/quickstart.html). It requires KDB-X; it does not load on kdb+ 4.x (use the [1.0.1 release](https://github.com/KxSystems/kx-prom/releases/tag/1.0.1) there).

The `kx/prom` directory must be on the module search path (`.Q.m.SP`, resolved relative to the KDB-X runtime, e.g. `~/.kx/mod`); `install.sh`/`install.bat` ask `q` for that path and copy the module there. Alternatively point `QPATH` at the directory that contains `kx/prom/`, for example the repository's `modules/` directory:

```bash
QPATH=/path/to/kx-prom/modules q -p 8080
```

```q
q)prom:use`kx.prom
NOTE: setting .z.ph for /metrics
q)key prom
`create`inc`incr`dec`decr`setv`obs`del`init`metrics`metricMeta`overLoadHdlr`enableInstHdlr`overRideInstHdlr`addCollector`delCollector`collectors`setRequestBuckets`requestBuckets`setRequestSummaries`requestSummaries`serve
```

Loading the module replaces `.z.ph` so that `GET /metrics` returns [`prom.serve[]`](#promserve). Any `.z.ph` already defined is preserved and called for every other path.

:warning:
Load the module **after** all of your own `.z.*` handler definitions. Defining `.z.ph`, `.z.pg`, etc. after `use`kx.prom` (or after [`prom.enableInstHdlr`](#promenableinsthdlr)) silently discards the exporter's wrapper.

## Configuration

Read from the environment when the module loads.

| variable           | default   | description                                                                                                                 |
| ------------------ | --------- | --------------------------------------------------------------------------------------------------------------------------- |
| `METRICS_ENDPOINT` | `metrics` | HTTP path served by `.z.ph`, i.e. `http://host:port/metrics`. Set without a leading slash.                                 |
| `PROM_REQUEST_BUCKETS` | `.25,.5,1,5,10` | comma-separated upper bounds (seconds) for the default instrumentation's request-duration histograms; see [`prom.setRequestBuckets`](#promsetrequestbuckets) |
| `PROM_REQUEST_SUMMARIES` | on | `0` or `false` turns off the default instrumentation's request-duration summaries; see [`prom.setRequestSummaries`](#promsetrequestsummaries) |
| `CACHELENGTH`      | `100000`  | default window of observations kept per `summary` instance; can be overridden per metric with `cacheLength` in `prom.create` |

---

## `prom.create`

_Define a metric_

```txt
prom.create[argDict]
```

Where `argDict` is a dictionary with the following keys

| name        | required | type                | default         | example                 | description                                                                                        |
| ----------- | -------- | ------------------- | --------------- | ----------------------- | -------------------------------------------------------------------------------------------------- |
| name        | yes      | symbol              | N/A             | kdb_metric              | name of metric - used in all other APIs                                                            |
| mtype       | yes      | symbol              | N/A             | summary                 | metric type: `counter`, `gauge`, `histogram` or `summary`                                          |
| labels      | no       | symbol[]            | N/A             | `method`status`handler  | label keys; every instance of the metric must supply exactly these keys                            |
| help        | yes      | string              | N/A             | "kdb summary metric"    | appears in the `# HELP` header                                                                     |
| quantiles   | no       | float[]             | 0.25 0.5 0.75   | 0.5 0.95 0.99           | `summary` only                                                                                     |
| buckets     | no       | float[]             | 0.25 0.5 1 5 10 | 0.1 0.5 1 2.5           | `histogram` only; upper bounds (`le`), `+Inf` is appended automatically                            |
| cacheLength | no       | integer             | `CACHELENGTH`   | 5000                    | `summary` only - number of most recent observations kept for quantile calculation                  |
| init        | no       | dict or null symbol | N/A             | ([method:"GET"]) or `   | initialize an instance for this label set at create time (see [`prom.init`](#prominit))            |

Throws if the name is already defined, a required key is missing, an unknown key is supplied, or a parameter is given for a type that does not accept it (e.g. `buckets` on a `gauge`).

```q
// summary with labels and a custom window
prom.create ([name:`metric_D;
              mtype:`summary;
              help:"some description";
              labels:`method`status`handler;
              quantiles:0.5 0.9 0.99;
              cacheLength:5000])

// unlabelled counter, served as 0 immediately
prom.create ([name:`metric_A;
              mtype:`counter;
              help:"some description";
              init:`])
```

> `summary` metrics keep a window of the last `cacheLength` observed values per instance. Quantiles are calculated over that window when Prometheus polls; `_sum` and `_count` are running totals over all observations.


## `prom.init`

_Initialize an empty instance of a metric_

```txt
prom.init[metric;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of a created metric                                                   |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

A metric that has been created but never updated is not served, because `prom.create` only defines it. `prom.init` creates an instance with a zero value (counter/gauge at 0, histogram buckets at 0, summary with no observations) so that it appears on the endpoint and in dashboards before the first update. Throws if the instance already exists.

The `init` key of `prom.create` does the same thing at create time.

```q
prom.init[`metric_A;`]
prom.init[`metric_B;([method:"GET";handler:"/db"])]
```


## `prom.inc`

_Increment a counter or gauge by 1_

```txt
prom.inc[metric;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `counter` and `gauge`. The instance is initialized if it does not exist yet.

```q
prom.inc[`metric_B;([method:"GET";handler:"/db"])]
prom.inc[`metric_B;([method:"POST";handler:"/db"])]
prom.inc[`metric_C;`]
```


## `prom.incr`

_Increase a counter or gauge by an amount_

```txt
prom.incr[metric;val;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| val    | yes      | numeric            | N/A     | 20                                                     | amount to add; must be > 0                                                 |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `counter` and `gauge`. The instance is initialized if it does not exist yet.

```q
prom.incr[`metric_B;50;([method:"GET";handler:"/db"])]
prom.incr[`metric_B;10;([method:"POST";handler:"/db"])]
prom.incr[`metric_C;15;`]
```


## `prom.dec`

_Decrement a gauge by 1_

```txt
prom.dec[metric;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `gauge` only; throws on a `counter`. The instance is initialized if it does not exist yet.

```q
prom.dec[`metric_B;([method:"GET";handler:"/db"])]
```


## `prom.decr`

_Decrease a gauge by an amount_

```txt
prom.decr[metric;val;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| val    | yes      | numeric            | N/A     | 20                                                     | amount to subtract; must be > 0                                            |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `gauge` only. The instance is initialized if it does not exist yet.

```q
prom.decr[`metric_B;30;([method:"GET";handler:"/db"])]
```


## `prom.setv`

_Set a gauge to a value_

```txt
prom.setv[metric;val;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| val    | yes      | numeric            | N/A     | 20                                                     | value to set; may be positive or negative                                  |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `gauge` only. The instance is initialized if it does not exist yet.

```q
prom.setv[`metric_B;94;([method:"GET";handler:"/db"])]
prom.setv[`metric_B;-28;([method:"POST";handler:"/db"])]
prom.setv[`metric_C;12;`]
```


## `prom.obs`

_Record an observation on a histogram or summary_

```txt
prom.obs[metric;val;labels]
```

| name   | required | type               | default | example                                                | description                                                                |
| ------ | -------- | ------------------ | ------- | ------------------------------------------------------ | -------------------------------------------------------------------------- |
| metric | yes      | symbol             | N/A     | kdb_metric                                             | name of metric to update                                                   |
| val    | yes      | numeric            | N/A     | 0.2                                                    | observed value; must be >= 0                                               |
| labels | yes      | symbol **OR** dict | N/A     | ([method:"GET";status:"200";handler:"/home"]) **OR** ` | dict keys must match the label keys given at create. For no labels use `   |

Available on `histogram` and `summary` only. The instance is initialized if it does not exist yet.

-   `histogram`: increments the cumulative count of every bucket whose upper bound is >= `val` (including `+Inf`), and adds to `_sum` and `_count`.
-   `summary`: appends `val` to the instance's observation window (truncated to `cacheLength`), and adds to `_sum` and `_count`. Quantiles are computed from the window when [`prom.serve`](#promserve) runs.

```q
prom.obs[`metric_C;0.2;([method:"POST"])]
prom.obs[`metric_C;0.15;([method:"GET"])]
prom.obs[`metric_F;0.32;`]
```


## `prom.del`

_Delete a metric and all of its instances_

```txt
prom.del[metric]
```

| name   | required | type   | default | example    | description              |
| ------ | -------- | ------ | ------- | ---------- | ------------------------ |
| metric | yes      | symbol | N/A     | kdb_metric | name of metric to delete |

```q
prom.del[`metric_C]
```


## `prom.metrics`

_Current metric instances and values_

```txt
prom.metrics[]
```

Returns a copy of the instance table: one row per (metric, label set). `total` and `cnt` are only populated for `histogram` and `summary`; `val` holds the current value (counter/gauge), the bucket counts keyed by upper bound (histogram) or the observation window (summary).

```q
q)prom.metrics[]
metric   mtype     label                      total cnt val
------------------------------------------------------------------------------------
metric_A counter                                        ,41
metric_D summary                              0.6   2   0.2 0.4
metric_B gauge     method="GET",handler="/db"           300
metric_C histogram method="POST"              0.2   1   (0.1;0.5;1f;2.5;0W)!(0i;1;1;1;1)
```


## `prom.metricMeta`

_Metric definitions_

```txt
prom.metricMeta[]
```

Returns a copy of the definitions created with [`prom.create`](#promcreate), keyed by metric name. Each value is the (defaulted) argument dictionary.

```q
q)prom.metricMeta[]
metric_A| +`name`mtype`help`init!(,`metric_A;,`counter;,"some description";,`)
metric_B| +`name`mtype`help`labels!(,`metric_B;,`gauge;,"some description";,`method`handler)
metric_C| +`name`mtype`help`labels`buckets!(,`metric_C;,`histogram;,"some description";,`method;,0.1 0.5 1 2.5)
metric_D| +`name`mtype`help`quantiles`cacheLength`init!(,`metric_D;,`summary;,"some description";,0.5 0.9 0.99;,5000;,`)
```


## `prom.serve`

_Render all metrics in the Prometheus text exposition format_

```txt
prom.serve[]
```

Returns the string served on `GET /METRICS_ENDPOINT`. Every metric with at least one instance is written with its `# HELP` and `# TYPE` header followed by one line per instance (or per bucket/quantile for aggregate types). Metrics that have been created but neither initialized nor updated are omitted.

```q
q)-1 prom.serve[];
# HELP metric_A some description
# TYPE metric_A counter
metric_A 41
# HELP metric_D some description
# TYPE metric_D summary
metric_D{quantile="0.5"} 0.3
metric_D{quantile="0.9"} 0.38
metric_D{quantile="0.99"} 0.398
metric_D_sum 0.6
metric_D_count 2
# HELP metric_B some description
# TYPE metric_B gauge
metric_B{method="GET",handler="/db"} 300
# HELP metric_C some description
# TYPE metric_C histogram
metric_C_bucket{method="POST",le="0.1"} 0
metric_C_bucket{method="POST",le="0.5"} 1
metric_C_bucket{method="POST",le="1"} 1
metric_C_bucket{method="POST",le="2.5"} 1
metric_C_bucket{method="POST",le="+Inf"} 1
metric_C_sum{method="POST"} 0.2
metric_C_count{method="POST"} 1
```

With the [default instrumentation](#event-handler-instrumentation) enabled the same format is used for the built-in metrics, for example:

```txt
# HELP kdb_sync_total number of sync requests
# TYPE kdb_sync_total counter
kdb_sync_total 1
# HELP kdb_sync_histogram_seconds duration of sync requests
# TYPE kdb_sync_histogram_seconds histogram
kdb_sync_histogram_seconds_bucket{le="0.25"} 1
kdb_sync_histogram_seconds_bucket{le="0.5"} 1
kdb_sync_histogram_seconds_bucket{le="1"} 1
kdb_sync_histogram_seconds_bucket{le="5"} 1
kdb_sync_histogram_seconds_bucket{le="10"} 1
kdb_sync_histogram_seconds_bucket{le="+Inf"} 1
kdb_sync_histogram_seconds_sum 0.000797174
kdb_sync_histogram_seconds_count 1
# HELP kdb_sync_summary_seconds duration of sync requests
# TYPE kdb_sync_summary_seconds summary
kdb_sync_summary_seconds{quantile="0.25"} 0.000797174
kdb_sync_summary_seconds{quantile="0.5"} 0.000797174
kdb_sync_summary_seconds{quantile="0.75"} 0.000797174
kdb_sync_summary_seconds_sum 0.000797174
kdb_sync_summary_seconds_count 1
```

---

## `prom.addCollector`

_Register a named function that runs on every serve_

```txt
prom.addCollector[name;fn]
```

| argument | type     | description |
| -------- | -------- | ----------- |
| `name`   | symbol   | collector name; adding an existing name replaces that collector |
| `fn`     | function | called with `::` at the start of every [`prom.serve`](#promserve), before the text is rendered |

Use a collector to set gauges from process state (table counts, file sizes, subscriber lists) just before a scrape, instead of on every update. A collector that signals is trapped: the scrape still answers, the error goes to stderr, and `prom_collector_errors_total{collector="name"}` is incremented.

```q
q)prom.create([name:`rows;mtype:`gauge;help:"rows in trade";init:`])
q)trade:([]sym:`a`b;px:1 2f)
q)prom.addCollector[`rows;{prom.setv[`rows;count trade;`]}]
q)-1 prom.serve[];
# HELP rows rows in trade
# TYPE rows gauge
rows 2
```

## `prom.delCollector`

_Remove a collector_

```txt
prom.delCollector name
```

Removing a name that is not registered does nothing.

## `prom.collectors`

_Names of the registered collectors_

```q
q)prom.collectors[]
,`rows
```

## `prom.setRequestBuckets`

_Set the request-duration histogram buckets of the default instrumentation_

```txt
prom.setRequestBuckets buckets
```

| argument  | type         | description |
| --------- | ------------ | ----------- |
| `buckets` | float vector | strictly ascending upper bounds, in seconds; `+Inf` is added when served |

The defaults (`.25 .5 1 5 10`) suit HTTP-style requests. An in-memory q query usually takes well under a millisecond, so every observation lands in the first bucket; set finer buckets for q services. Call it **before** the first [`prom.enableInstHdlr`](#promenableinsthdlr), which creates the histograms; afterwards it signals. The `PROM_REQUEST_BUCKETS` environment variable sets the same thing at load.

```q
q)prom.setRequestBuckets .0001 .001 .01 .1 1
q)prom.enableInstHdlr`pg
```

## `prom.requestBuckets`

_Current request-duration buckets_

```q
q)prom.requestBuckets[]
0.0001 0.001 0.01 0.1 1
```

## `prom.setRequestSummaries`

_Turn the request-duration summaries of the default instrumentation on or off_

```txt
prom.setRequestSummaries on
```

| argument | type    | description |
| -------- | ------- | ----------- |
| `on`     | boolean | `0b` to leave out the `kdb_*_summary_seconds` metrics; the default is `1b` |

The default instrumentation records each request's duration twice: in a histogram and in a summary. A summary keeps its last `CACHELENGTH` observations and sorts them on every scrape to compute its quantiles; each request also pays for the observation. A process whose dashboards and alerts read the histograms (with `histogram_quantile`) can turn the summaries off: they are then neither created, observed nor served. Prometheus cannot aggregate summary quantiles across instances, which is one reason its guidance prefers histograms. Call it **before** the first [`prom.enableInstHdlr`](#promenableinsthdlr), which creates the metrics; afterwards it signals. The `PROM_REQUEST_SUMMARIES` environment variable (`0` or `false`) sets the same thing at load.

```q
q)prom.setRequestSummaries 0b
q)prom.enableInstHdlr`pg`ph
```

## `prom.requestSummaries`

_Whether the request-duration summaries are on_

```q
q)prom.requestSummaries[]
0b
```

## Event-handler instrumentation

The module can instrument the process's `.z.*` event handlers to produce a standard set of metrics (connection counts, request counts and durations, memory) without any code changes in the application. Instrumentation is **opt-in per handler** and is enabled after the module is loaded.

`prom.`   **event handler APIs**<br>
[`enableInstHdlr`](#promenableinsthdlr)     Enable the default instrumentation for a list of handlers<br>
[`overRideInstHdlr`](#promoverrideinsthdlr) Replace the logic run inside an instrumented handler<br>
[`overLoadHdlr`](#promoverloadhdlr)         Stack arbitrary logic on any `.z.*` handler

[Default metrics](#default-metrics)<br>
[Hook signatures](#hook-signatures)

:point_right:
[Example usage](../examples/kdb_user_example.q)

:warning:
Load the module and call `prom.enableInstHdlr` **after** all of your own `.z.*` definitions. Assigning `.z.pg`, `.z.ph`, etc. afterwards replaces the exporter's wrapper and the corresponding metrics stop updating. This is the same rule as `.prom.init` in v1.

---

## `prom.enableInstHdlr`

_Enable the default instrumentation for a list of handlers_

```txt
prom.enableInstHdlr[hdlrs]
```

Where `hdlrs` is a symbol or list of symbols from

```txt
po pc wo wc pg ps ph pp ws ts
```

each corresponding to `.z.po`, `.z.pc`, `.z.wo`, `.z.wc`, `.z.pg`, `.z.ps`, `.z.ph`, `.z.pp`, `.z.ws`, `.z.ts`.

For each handler named, the current definition (or the q default if none is defined) is wrapped so that the hooks listed under [Hook signatures](#hook-signatures) run before and after it. The first call also creates every metric in the [default metrics](#default-metrics) table, so they are served as zero immediately.

```q
q)prom:use`kx.prom
q)prom.enableInstHdlr`po`pc`wo`wc`pg`ps`ph`pp`ws`ts   / everything
q)prom.enableInstHdlr`pg`ps                          / or just IPC requests
```

-   Enabling is one-way; there is no `disable`.
-   Throws `Handle(s) already customized` if any handler in the list has already been enabled, and `Handler override non-existent` for an unknown name.
-   `ph`: the module already takes over `.z.ph` at `use` time to serve `/METRICS_ENDPOINT`. Enabling `ph` additionally counts and times HTTP GET requests. Because the endpoint request itself is timed, the first scrape shows `kdb_http_get_total` one ahead of `kdb_http_get_histogram_seconds_count`; they agree from the second scrape on.
-   `po`: handles opened before `po` was enabled are not counted in `kdb_ipc_opened_total`, but `kdb_handles_total` is set from `count .z.W` and so is always correct after the next open/close.
-   Memory and symbol gauges are refreshed on every scrape by the `on_poll` hook, not by a timer.


## `prom.overRideInstHdlr`

_Replace the logic run inside an instrumented handler_

```txt
prom.overRideInstHdlr[hook;func]
```

Where

-   `hook` is one of the hook names listed under [Hook signatures](#hook-signatures)
-   `func` is a function with the arity of that hook

replaces the default logic for that hook. The handler wrapper installed by `enableInstHdlr` picks up the new definition immediately. Throws `Provided function not available for override` for an unknown hook name.

Use this to change *what is measured* while keeping the wrapping. For example, to label sync-request durations by the first token of the query:

```q
prom.create ([name:`kdb_sync_by_fn_seconds;mtype:`summary;help:"sync duration by function";labels:enlist`fn])
prom.enableInstHdlr`pg
prom.overRideInstHdlr[`after_pg;{[tmp;msg;res]
  fn:$[10h=type msg;first" "vs msg;string first msg];
  prom.obs[`kdb_sync_by_fn_seconds;1e-9*.z.p-tmp;(enlist`fn)!enlist fn]}]
```

Note that the replaced default no longer runs, so in the example above `kdb_sync_histogram_seconds` and `kdb_sync_summary_seconds` stop being observed unless the new function also calls `prom.obs` on them. `before_pg` still increments `kdb_sync_total` and returns the start timestamp.


## `prom.overLoadHdlr`

_Stack arbitrary logic on any `.z.*` handler_

```txt
prom.overLoadHdlr[hdlr;olFunc]
```

Where

-   `hdlr` is the handler name as a symbol, e.g. `` `.z.ps ``
-   `olFunc` is a dyadic function `{[f;arg] ... }` where `f` is the existing handler (or the q default if none is defined) and `arg` is the handler's argument

sets `hdlr` to `olFunc[f;]`. This is the primitive that `enableInstHdlr` uses internally; call it directly to add your own metrics to a handler that the defaults do not cover, or to stack extra logic on top of the defaults.

`olFunc` **must** call `f arg`, and for `.z.pg`, `.z.ps`, `.z.ph`, `.z.pp` and `.z.ws` must return its result. `arg` is a handle for `po`/`pc`/`wo`/`wc`, a message for `pg`/`ps`/`ws`, `(requestText;headers)` for `ph`/`pp`, and a timestamp for `ts`.

```q
prom.create ([name:`app_async_bytes_total;mtype:`counter;help:"bytes received on async handles";init:`])
prom.overLoadHdlr[`.z.ps;{[f;msg] prom.incr[`app_async_bytes_total;count -8!msg;`]; f msg}]
```

Can be called repeatedly on the same handler; each call wraps the previous definition.


## Default metrics

Created by the first call to `enableInstHdlr`, all without labels. Which of them move depends on which handlers are enabled.

| metric                            | type      | updated by | help                                        |
| --------------------------------- | --------- | ---------- | ------------------------------------------- |
| `kdb_handles_total`               | gauge     | po pc wo wc | number of open handles (ipc and websocket) |
| `kdb_info`                        | gauge     | any        | 1, labelled `version`, `release`, `os`, `cores` |
| `process_start_time_seconds`      | gauge     | any        | module load time, seconds since the unix epoch |
| `kdb_ipc_opened_total`            | counter   | po         | number of ipc sockets opened                |
| `kdb_ipc_closed_total`            | counter   | pc         | number of ipc sockets closed                |
| `kdb_ws_opened_total`             | counter   | wo         | number of websockets opened                 |
| `kdb_ws_closed_total`             | counter   | wc         | number of websockets closed                 |
| `kdb_sync_total`                  | counter   | pg         | number of sync requests                     |
| `kdb_async_total`                 | counter   | ps         | number of async requests                    |
| `kdb_http_get_total`              | counter   | ph         | number of http get requests                 |
| `kdb_http_post_total`             | counter   | pp         | number of http post requests                |
| `kdb_ws_total`                    | counter   | ws         | number of websocket messages                |
| `kdb_ts_total`                    | counter   | ts         | number of timer calls                       |
| `kdb_sync_histogram_seconds`      | histogram | pg         | duration of sync requests (buckets: [`setRequestBuckets`](reference.md#promsetrequestbuckets)) |
| `kdb_async_histogram_seconds`     | histogram | ps         | duration of async requests                  |
| `kdb_http_get_histogram_seconds`  | histogram | ph         | duration of http get requests               |
| `kdb_http_post_histogram_seconds` | histogram | pp         | duration of http post requests              |
| `kdb_ws_histogram_seconds`        | histogram | ws         | duration of websocket messages              |
| `kdb_ts_histogram_seconds`        | histogram | ts         | duration of timer calls                     |
| `kdb_sync_summary_seconds`        | summary   | pg         | duration of sync requests                   |
| `kdb_async_summary_seconds`       | summary   | ps         | duration of async requests                  |
| `kdb_http_get_summary_seconds`    | summary   | ph         | duration of http get requests               |
| `kdb_http_post_summary_seconds`   | summary   | pp         | duration of http post requests              |
| `kdb_ws_summary_seconds`          | summary   | ws         | duration of websocket messages              |
| `kdb_ts_summary_seconds`          | summary   | ts         | duration of timer calls                     |
| `memory_usage_bytes`              | gauge     | on_poll    | memory allocated (`.Q.w[]` `used`)          |
| `memory_heap_bytes`               | gauge     | on_poll    | memory available in the heap (`heap`)       |
| `memory_heap_peak_bytes`          | gauge     | on_poll    | maximum heap size so far (`peak`)           |
| `memory_heap_limit_bytes`         | gauge     | on_poll    | limit on thread heap size (`wmax`)          |
| `memory_mapped_bytes`             | gauge     | on_poll    | mapped memory (`mmap`)                      |
| `memory_physical_bytes`           | gauge     | on_poll    | physical memory available (`mphy`)          |
| `kdb_syms_total`                  | gauge     | on_poll    | number of symbols (`syms`)                  |
| `kdb_syms_memory_bytes`           | gauge     | on_poll    | memory use of symbols (`symw`)              |

Histograms use buckets `0.25 0.5 1 5 10` seconds; summaries use quantiles `0.25 0.5 0.75` over a window of `CACHELENGTH` observations.

Not emitted in v2 (present in v1): the six `kdb_*_err_total` counters. (`kdb_info` is still emitted, with new labels: see above.) The v1 error counters incremented on every request and decremented on completion rather than counting errors, so they were not meaningful; remove any dashboard panels or alerts that reference them.


## Hook signatures

These are the functions run inside the wrapped handlers. Replace them with [`prom.overRideInstHdlr`](#promoverrideinsthdlr). Signatures are unchanged from v1.

| hook        | arity | signature                                      | default behaviour                                                       |
| ----------- | ----- | ---------------------------------------------- | ----------------------------------------------------------------------- |
| `on_poll`   | 1     | `on_poll (requestText;headers)`                | set the memory/symbol gauges from `.Q.w[]`                              |
| `on_po`     | 1     | `on_po hdl`                                    | `inc kdb_ipc_opened_total`; `setv kdb_handles_total`                    |
| `on_pc`     | 1     | `on_pc hdl`                                    | `inc kdb_ipc_closed_total`; `setv kdb_handles_total`                    |
| `on_wo`     | 1     | `on_wo hdl`                                    | `inc kdb_ws_opened_total`; `setv kdb_handles_total`                     |
| `on_wc`     | 1     | `on_wc hdl`                                    | `inc kdb_ws_closed_total`; `setv kdb_handles_total`                     |
| `before_pg` | 1     | `before_pg msg`                                | `inc kdb_sync_total`; return `.z.p`                                     |
| `after_pg`  | 3     | `after_pg[tmp;msg;res]`                        | `obs` elapsed seconds on `kdb_sync_histogram_seconds` and `_summary_`   |
| `before_ps` | 1     | `before_ps msg`                                | as `before_pg` for `kdb_async_total`                                    |
| `after_ps`  | 3     | `after_ps[tmp;msg;res]`                        | as `after_pg` for `kdb_async_*`                                         |
| `before_ph` | 1     | `before_ph (requestText;headers)`              | as `before_pg` for `kdb_http_get_total`                                 |
| `after_ph`  | 3     | `after_ph[tmp;(requestText;headers);res]`      | as `after_pg` for `kdb_http_get_*`                                      |
| `before_pp` | 1     | `before_pp (requestText;headers)`              | as `before_pg` for `kdb_http_post_total`                                |
| `after_pp`  | 3     | `after_pp[tmp;(requestText;headers);res]`      | as `after_pg` for `kdb_http_post_*`                                     |
| `before_ws` | 1     | `before_ws msg`                                | as `before_pg` for `kdb_ws_total`                                       |
| `after_ws`  | 3     | `after_ws[tmp;msg;res]`                        | as `after_pg` for `kdb_ws_*`                                            |
| `before_ts` | 1     | `before_ts dtm`                                | as `before_pg` for `kdb_ts_total`                                       |
| `after_ts`  | 3     | `after_ts[tmp;dtm;res]`                        | as `after_pg` for `kdb_ts_*`                                            |

Where

-   `tmp` is whatever the matching `before_*` hook returned (a timestamp by default)
-   `msg` / `(requestText;headers)` / `dtm` is the handler argument
-   `res` is the value returned by the wrapped handler
-   `hdl` is the connection handle
