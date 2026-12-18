/ recipe/load-test.q -- the load test for an installed q-kx-prom package. It needs q (KDB-X) and a licence.
/ Run it in a fresh environment holding only q-kx-prom, with QPATH at that environment's module root alone:
/ .
/     QPATH=<env>/lib/q/mod q recipe/load-test.q -q
/ .
/ This script never sets .Q.m.SP, so it finds kx.prom only where the package installed it. It prints one
/ "ok <name>" or "FAIL <name> - <why>" line per check, then exits 0 if every check passed and 1 otherwise.
/ Each check passes only on the documented outcome (docs/reference.md): the module loads, exports its API,
/ and serves a metric it was given in Prometheus text format. The GitHub workflow
/ (.github/workflows/build.yml) only builds and installs the package; it doesn't run q, so it doesn't run this.
/ .
/ NB avoid lone-'/' lines in q source -- they start a block comment to EOF.

.t.pkg.failed:0b;
.t.pkg.check:{[name;f]
  e:@[{[g] g[]; `ok}; f; {x}];
  if[not `ok~e; .t.pkg.failed::1b];
  -1 $[`ok~e; "ok ",string name; "FAIL ",(string name)," - ",$[10h=type e; e; -3!e]]; };

-1 "QPATH=",getenv`QPATH;

.t.pkg.check[`theModuleLoadsFromQPATH; {[] .t.prom::use`kx.prom}];

.t.pkg.check[`itExportsTheDocumentedApi; {[]
  want:`create`inc`incr`dec`decr`setv`obs`del`init`metrics`metricMeta`overLoadHdlr`enableInstHdlr,
    `overRideInstHdlr`serve`addCollector`delCollector`collectors`setRequestBuckets`requestBuckets,
    `setRequestSummaries`requestSummaries;
  if[count m:want except key .t.prom; '"missing from the export: ",", " sv string m];
  }];

.t.pkg.check[`itServesAMetricItWasGiven; {[]
  .t.prom.create ([name:`load_test_total; mtype:`counter; help:"the load test's counter"]);
  .t.prom.inc[`load_test_total;`];
  s:.t.prom.serve[];
  if[not 10h=type s; '"serve didn't return text"];
  if[not count s ss "load_test_total 1"; '"serve didn't show the counter at 1: ",200 sublist s];
  }];

-1 "done";
exit `int$.t.pkg.failed
