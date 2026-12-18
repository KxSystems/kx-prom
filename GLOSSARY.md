# Glossary

The terms kx.prom's docs use. Prometheus's own are in its
[data model](https://prometheus.io/docs/concepts/data_model/).

- **Metric**: a named statistic with a type (`counter`, `gauge`, `histogram` or `summary`), help text and a
  fixed set of label keys, defined once with `prom.create`.
- **Label set**: one dictionary of values for a metric's label keys.
- **Instance**: one metric and one label set: a row of the instance table, and one time series to
  Prometheus. `prom.metrics[]` returns them.
- **Single-value metric**: a `counter` or `gauge`. Each instance holds one number.
- **Aggregate metric**: a `histogram` (counts per bucket, `_sum` and `_count`) or a `summary` (quantiles of
  a window, `_sum` and `_count`).
- **Bucket**: a histogram's upper bound (`le`), counted cumulatively, with `+Inf` always last.
- **Window** (`cacheLength`): the most recent observations a summary instance keeps for its quantiles.
  `CACHELENGTH` sets the default.
- **Exposition**: the text Prometheus scrapes, in its text format, which `prom.serve[]` returns and
  `GET /metrics` serves.
- **Default instrumentation**: the request-count, request-duration and memory metrics that
  `prom.enableInstHdlr` maintains for the `.z.*` handlers it wraps.
- **Hook**: a function an instrumented handler runs: `on_po` on a connection, or `before_pg` and `after_pg`
  around a request. `prom.overRideInstHdlr` replaces one.
- **Collector**: a function `prom.serve` calls at each scrape to refresh metrics, added with
  `prom.addCollector`.
