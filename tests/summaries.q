// run from the repo root: QPATH=$PWD/modules q tests/summaries.q -q </dev/null
// request summaries off needs a fresh process (it must be set before enableInstHdlr)
// PROM_REQUEST_SUMMARIES is read at load: run with it set, this checks that it took effect and stops
prom:use`kx.prom
if[count e:getenv`PROM_REQUEST_SUMMARIES; -1 string prom.requestSummaries[]; exit 0];
.t.f:0; .t.e:{r:@[value;x;{"error: ",x}]; if[not 1b~r; -1"FAIL ",x,$[10h=type r;" -- ",r;""]; .t.f+:1]}  / a failing assertion prints itself and fails the run
t)prom.requestSummaries[]                            / on by default
t)0b~@[prom.setRequestSummaries;`no;0b]              / must be a boolean
prom.setRequestSummaries 0b;
t)not prom.requestSummaries[]
prom.enableInstHdlr`pg;
t)0b~@[prom.setRequestSummaries;1b;0b]               / too late once the handlers are enabled
t)4999950000=.z.pg "sum til 100000"
m:prom.metrics[]
t)not any (exec metric from m) like "*_summary_seconds"
t)1=exec first cnt from m where metric=`kdb_sync_histogram_seconds
t)1=exec first first val from m where metric=`kdb_sync_total
s:prom.serve[]
t)0=count ss[s;"_summary_seconds"]
t)0<count ss[s;"kdb_sync_histogram_seconds_count 1"]
-1"summaries.q done";
exit $[.t.f;1;0]
