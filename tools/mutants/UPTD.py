# tools/mutants/UPTD.py — UPTD: the `pipe` flag (pl-prologflag.c HAVE_POPEN) and what it promises.
# Format: as LANED9.py. UNTESTED: nothing was run.
# TARGETS (D-0238): every test file that reads the flag or writes a broken pipe.
T1 = "test/core_lang/test_uptd_swipl.jl"
TL = [T1, "test/core_lang/test_prolog_flag_swipl.jl"]
TARGETS = TL
PF = "src/os/pl-prologflag.jl"
S = "src/os/pl-stream.jl"
_PIPE = '    setPrologFlag(gd, "pipe", FT_BOOL, true, 0)'
MUTANTS = [
    dict(id="UPTD-1 the pipe flag is false (KILL: t_flag)", file=PF, targets=TL,
         old=_PIPE, new='    setPrologFlag(gd, "pipe", FT_BOOL, false, 0)'),
    dict(id="UPTD-2 the pipe flag is read-only (KILL: t_set)", file=PF, targets=TL,
         old=_PIPE, new='    setPrologFlag(gd, "pipe", FT_BOOL | FF_READONLY, true, 0)'),
    dict(id="UPTD-3 the pipe flag is not defined (KILL: t_flag, the pinned flag list)", file=PF, targets=TL,
         old=_PIPE, new='    nothing'),
    dict(id="UPTD-4 a write that throws is taken as written (KILL: t_broken)", file=S, targets=TL,
         old="""        return Int(write(io, view(buf, from:(from + size - 1))))
    catch e
        e isa Union{SystemError, Base.IOError, ArgumentError, EOFError} || rethrow()
        Base.Libc.errno(S__io_errno(e))
        return -1
""", new="""        return Int(write(io, view(buf, from:(from + size - 1))))
    catch e
        e isa Union{SystemError, Base.IOError, ArgumentError, EOFError} || rethrow()
        Base.Libc.errno(S__io_errno(e))
        return size
"""),
]
