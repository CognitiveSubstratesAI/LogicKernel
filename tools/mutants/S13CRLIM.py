# ORIGINAL: S13CRLIM's mutant list — no swipl-devel counterpart.
# tools/mutants/S13CRLIM.py — the mutation battery of S13CRLIM (library(rlimit), library(syslog),
# library(mallocinfo): packages/clib/rlimit.c, syslog.c, mallocinfo.c, their static-extension entries and the
# ERR_TYPE/ERR_DOMAIN method of packages/clib/error.c). Format: tools/mutate_drive.py's.
# NOT LISTED: a changed limit (no row changes one), the permission of a failed get, the text that reaches the
# system log, and the open_memstream failure.
# NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/library/test_s13crlim_swipl.jl"]
TARGETS = T
R = "packages/clib/rlimit.jl"
S = "packages/clib/syslog.jl"
M = "packages/clib/mallocinfo.jl"
E = "packages/clib/error.jl"
L = "src/pl-load.jl"

MUTANTS = [
    dict(id="RL-L1 library(rlimit) is no static extension", file=L, targets=T,
         old='("rlimit", install_rlimit)', new='("no_rlimit", install_rlimit)'),
    dict(id="RL-L2 library(syslog) is no static extension", file=L, targets=T,
         old='("syslog", install_syslog)', new='("no_syslog", install_syslog)'),
    dict(id="RL-L3 library(mallocinfo) is no static extension", file=L, targets=T,
         old='("mallocinfo", install_mallocinfo)', new='("no_mallocinfo", install_mallocinfo)'),
    dict(id="RL-E1 the type error of a variable is no instantiation error", file=E, targets=T,
         old='if id == CLIB_ERR_TYPE && PL_is_variable(ld, actual)', new='if id == 0 && PL_is_variable(ld, actual)'),
    dict(id="RL-R1 an unknown resource names another domain", file=R, targets=T,
         old='what, "resource"; pred="rlimit"', new='what, "limit"; pred="rlimit"'),
    dict(id="RL-R2 a resource that is no atom names another type", file=R, targets=T,
         old='what, "atom"; pred="rlimit"', new='what, "atomic"; pred="rlimit"'),
    dict(id="RL-R3 the Old that is not the limit does not fail", file=R, targets=T,
         old='        rval || return FFALSE\n', new=''),
    dict(id="RL-R4 unlimited is no New", file=R, targets=T,
         old='_clib_cstr(s) == "unlimited"', new='_clib_cstr(s) == "infinite"'),
    dict(id="RL-R5 a failed setrlimit succeeds", file=R, targets=T,
         old='what;\n                    pred="rlimit", arity=3\n                )\n                return FFALSE\n',
         new='what;\n                    pred="rlimit", arity=3\n                )\n                return FTRUE\n'),
    dict(id="RL-S1 an unknown option names another domain", file=S, targets=T,
         old='"syslog_option", head', new='"syslog_flag", head'),
    dict(id="RL-S2 the option list is not closed by nil", file=S, targets=T,
         old='return PL_get_nil_ex(ld, tail) ? option : nothing', new='return option'),
    dict(id="RL-S3 an unknown facility names another domain", file=S, targets=T,
         old='"syslog_facility", t', new='"syslog_class", t'),
    dict(id="RL-S4 an unknown priority names another domain", file=S, targets=T,
         old='"syslog_priority", t', new='"syslog_level", t'),
    dict(id="RL-S5 syslog takes atoms only as a message", file=S, targets=T,
         old='UInt32(CVT_ALL | CVT_VARIABLE | CVT_WRITE | REP_MB | CVT_EXCEPTION)',
         new='UInt32(CVT_ATOM | REP_MB | CVT_EXCEPTION)'),
    dict(id="RL-M1 a figure of mallinfo has another name", file=M, targets=T,
         old='tail, "keepcost", info.keepcost % Int', new='tail, "keep_cost", info.keepcost % Int'),
    dict(id="RL-M2 the list of mallinfo is not closed", file=M, targets=T,
         old='return PL_unify_nil(ld, tail) ? FTRUE : FFALSE', new='return FTRUE'),
    dict(id="RL-M3 malloc_info's string is an atom", file=M, targets=T,
         old='info, Int(PL_STRING), n, xml', new='info, Int(PL_ATOM), n, xml'),
]
