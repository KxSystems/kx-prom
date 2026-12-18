# kx.prom's tests. Run from the repository root (the GitHub repo's root):
#
#   make test        # the four q suites: tests/t.q, buckets.q, summaries.q, exposition.q
#   make bench       # us/op of the update paths, the instrumented .z.pg and the scrape (not part of test)
#
# Each suite runs in a fresh q process with QPATH at modules/, so it loads this checkout's kx.prom. A suite
# passes when it exits 0; a failing assertion prints its expression.
#
# Q is q: $QHOME/bin/q on a KDB-X install, $QHOME/q on the modules tools image, else the first q on PATH.
# Override with `make Q=/path/to/q`. A q on PATH that's a wrapper may ignore QPATH, and then every suite
# fails with 'kx.prom not found: point Q at the KDB-X binary.
#
# A dev checkout, where this directory is public/, adds its own targets from ../dev.mk (see the bottom).

QHOME ?= $(HOME)/.kx
Q     ?= $(firstword $(wildcard $(QHOME)/bin/q $(QHOME)/q) q)
ROOT  := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
SUITES := t buckets summaries exposition
# The module reads these at load, and a suite set up for the defaults would test something else (summaries.q
# even stops early when PROM_REQUEST_SUMMARIES is set), so every suite runs without them.
ENV_CLEAN := env -u PROM_REQUEST_BUCKETS -u PROM_REQUEST_SUMMARIES -u METRICS_ENDPOINT -u CACHELENGTH

test: test-q

test-q:
	@for s in $(SUITES); do \
	  echo "q tests/$$s.q"; \
	  $(ENV_CLEAN) QPATH="$(ROOT)/modules" "$(Q)" "$(ROOT)/tests/$$s.q" -q </dev/null || { echo "FAIL tests/$$s.q" >&2; exit 1; }; \
	done

bench:
	QPATH="$(ROOT)/modules" "$(Q)" "$(ROOT)/bench/bench.q" -q </dev/null

.PHONY: test test-q bench

-include $(ROOT)/../dev.mk
