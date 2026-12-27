# S13CCENT (audit D-1626 item 3): the allow-table entries of test/test_type_discipline.jl for src/pl-term.jl,
# src/swipl-ld.jl and src/wrap-gcc.jl, and `_plld_remove` / the Base calls that replaced three foreign calls.
TT = "test/test_type_discipline.jl"
LD = ["test/files/test_swipl_ld.jl", "test/core_lang/test_ld1.jl", "test/core_lang/test_left1_exportlib.jl"]
TARGETS = [TT] + LD
PT = "src/pl-term.jl"
S = "src/swipl-ld.jl"
W = "src/wrap-gcc.jl"
MUTANTS = [
    dict(id="S13CCENT-1 one more ccall in pl-term.jl (KILL the allowlist: `found == want`)", file=PT, targets=[TT],
         old='    s == "OOPS" && return FFALSE\n',
         new='    s == "OOPS" && return FFALSE\n    ccall(:getpid, Cint, ())\n'),
    dict(id="S13CCENT-2 one more unsafe_string in pl-term.jl (KILL the allowlist)", file=PT, targets=[TT],
         old='    s == "OOPS" && return FFALSE\n',
         new='    s == "OOPS" && return FFALSE\n    unsafe_string(p)\n'),
    dict(id="S13CCENT-3 one more @ccall in pl-term.jl (KILL the allowlist)", file=PT, targets=[TT],
         old='    fd < 0 && (fd = 0)\n',
         new='    fd < 0 && (fd = 0)\n    @ccall getpid()::Cint\n'),
    dict(id="S13CCENT-4 one more ccall in swipl-ld.jl (KILL the allowlist)", file=S, targets=[TT],
         old='    return Base.Libc.strerror(errno)\n',
         new='    ccall(:getpid, Cint, ())\n    return Base.Libc.strerror(errno)\n'),
    dict(id="S13CCENT-5 one more ccall in wrap-gcc.jl (KILL the allowlist)", file=W, targets=[TT],
         old='    ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)\n',
         new='    ccall(:kill, Cint, (Cint, Cint), Libc.getpid(), sig)\n    ccall(:getpid, Cint, ())\n'),
    dict(id="S13CCENT-6 _plld_remove answers true on a refusal (KILL removeTempFiles: a gone file is not reported)",
         file=S, targets=LD,
         old='        e isa Base.IOError || rethrow()\n        return false\n',
         new='        e isa Base.IOError || rethrow()\n        return true\n'),
    dict(id="S13CCENT-7 _plld_remove removes nothing (KILL removeTempFiles: the files stay)", file=S, targets=LD,
         old='        Base.Filesystem.rm(path)\n',
         new='        nothing\n'),
]
