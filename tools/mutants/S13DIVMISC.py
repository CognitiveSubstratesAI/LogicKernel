# ORIGINAL: S13DIVMISC's mutant list (the line-by-line comparison of pl-tai.c and its neighbours); its counterpart is the port itself.
# Format: tools/mutate_drive.py's. Every row is KILLed by test/core_text/test_tai_format_swipl.jl, the row named in its id.
TAIF = "test/core_text/test_tai_format_swipl.jl"
TARGETS = [TAIF, "test/core_text/test_tai_swipl.jl"]
T = "src/os/pl-tai.jl"
L = "src/os/pl-libtai.jl"
MUTANTS = [
    dict(id="S13DIVMISC-T1 tz_name_as_atom keeps no cache (KILL tzcache1 t0, tzcache2 t0)",
         file=T, old="    cached === nothing || return cached\n", new=""),
    dict(id="S13DIVMISC-T2 do_tzset runs every time (KILL tzcache1 t1)",
         file=T, old="    date.tz_initialized && return nothing\n", new=""),
    dict(id="S13DIVMISC-T3 a NaN stamp's nanoseconds are read signed (KILL diff t4)",
         file=T, old="Float64(nano % UInt64) / 1e9", new="Float64(nano) / 1e9"),
    dict(id="S13DIVMISC-T4 cal_ftm: the year is added in 64 bits (KILL diff t1)",
         file=T, old="caldate(\n                _wrap32(Int(tb.tm.tm_year) + 1900),",
         new="caldate(\n                Int(tb.tm.tm_year) + 1900,"),
    dict(id="S13DIVMISC-T5 %m does not wrap (KILL diff t5)",
         file=T, old="_out2digits(fd, _wrap32(Int(tb.tm.tm_mon) + 1))", new="_out2digits(fd, Int(tb.tm.tm_mon) + 1)"),
    dict(id="S13DIVMISC-T6 caltime_tai: hour * 60 is added in 64 bits (KILL diff t0)",
         file=L, old="s = Int((ct.hour * 60 + ct.minute) % Int32)", new="s = ct.hour * 60 + ct.minute"),
]
