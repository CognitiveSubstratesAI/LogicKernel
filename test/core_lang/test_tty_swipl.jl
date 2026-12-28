# ORIGINAL: a differential of the tty_* predicates (pl-term.c) against swipl at the pin
# test/core_lang/test_tty_swipl.jl — tty_get_capability/3, tty_goto/2, tty_put/2, tty_size/2
# (the harness follows test_setlocale_swipl.jl's). The terminal is initialised ONCE per
# database (and once per swipl process), so every row has its own database here and its own
# swipl process there. A row is `(TERM, goal, answer, bytes)`: the answer is `~q` of
# `yes(G)`, `no` or `ex(E)`, the bytes are what the row wrote to user_output. The answers
# are swipl 10.1.20's; when `swipl` is on PATH they are checked against a live run as well.
# COLUMNS and LINES are set, so no answer depends on the host's terminal.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# (TERM; `nothing`: unset)
const _TTY_ROWS = [
    # no TERM: the first capability raises, tty_put needs none
    (nothing, "tty_get_capability(co,number,V)",
        "ex(existence_error(environment,'TERM'))", ""),
    (nothing, "tty_goto(1,2)", "ex(existence_error(environment,'TERM'))", ""),
    (nothing, "tty_put(abc,1)", "yes(tty_put(abc,1))", "abc"),
    # xterm: each type, a capability it lacks, the argument errors
    ("xterm", "tty_get_capability(co,number,V)",
        "yes(tty_get_capability(co,number,80))", ""),
    ("xterm", "tty_get_capability(li,number,V)",
        "yes(tty_get_capability(li,number,24))", ""),
    ("xterm", "tty_get_capability(am,bool,V)",
        "yes(tty_get_capability(am,bool,on))", ""),
    ("xterm", "tty_get_capability(hz,bool,V)",
        "yes(tty_get_capability(hz,bool,off))", ""),
    ("xterm", "tty_get_capability(zz,string,V)", "no", ""),
    ("xterm", "tty_get_capability(zz,number,V)", "no", ""),
    ("xterm", "tty_get_capability(zz,bool,V)",
        "yes(tty_get_capability(zz,bool,off))", ""),
    ("xterm", "tty_get_capability(co,number,81)", "no", ""),
    ("xterm", "tty_get_capability(co,foo,V)",
        "ex(domain_error(termcap_type,foo))", ""),
    ("xterm", "tty_get_capability(1,number,V)", "ex(type_error(atom,1))", ""),
    ("xterm", "tty_get_capability(co,1,V)", "ex(type_error(atom,1))", ""),
    ("xterm", "tty_get_capability(N,number,V)", "ex(instantiation_error)", ""),
    # the entry is remembered by its name: the second read's type is not looked at
    ("xterm", "(tty_get_capability(co,number,V), tty_get_capability(co,foo,W))",
        "yes((tty_get_capability(co,number,80),tty_get_capability(co,foo,80)))", ""),
    ("xterm", "(tty_get_capability(zz,string,V) -> true ; tty_get_capability(zz,bool,W))",
        "no", ""),
    ("xterm", "cm_codes(C)",
        "yes(cm_codes([27,91,37,105,37,112,49,37,100,59,37,112,50,37,100,72]))", ""),
    # a terminal that does not exist: raised at the first call only
    ("no-such-term", "tty_get_capability(co,number,V)",
        "ex(existence_error(terminal,'no-such-term'))", ""),
    ("no-such-term",
        "(catch(tty_get_capability(co,number,V),_,true), tty_get_capability(li,number,W))",
        "no", ""),
    ("", "tty_get_capability(co,number,V)", "ex(existence_error(terminal,''))", ""),
    ("dumb", "tty_get_capability(co,number,V)",
        "yes(tty_get_capability(co,number,80))", ""),
    ("dumb", "tty_goto(1,2)", "ex(existence_error(terminal_capability,cm))", ""),
    # tty_goto/2 and tty_put/2
    ("xterm", "tty_goto(1,2)", "yes(tty_goto(1,2))", "\e[3;2H"),
    ("xterm", "tty_goto(a,2)", "ex(type_error(integer,a))", ""),
    ("xterm", "tty_goto(1,b)", "ex(type_error(integer,b))", ""),
    ("xterm", "tty_put(abc,a)", "ex(type_error(integer,a))", ""),
    ("xterm", "tty_put(f(x),1)", "ex(type_error(string,f(x)))", ""),
    ("xterm", "tty_put(A,1)", "ex(instantiation_error)", ""),
    ("xterm", "tty_put(42,1)", "yes(tty_put(42,1))", "42"),
    # the padding `$<5>` is tputs' to interpret: it is not written
    ("xterm", "tty_put(\"a\$<5>b\",1)", "yes(tty_put(\"a\$<5>b\",1))", "ab"),
    # the argument checks of TTY1's rows: text for an atom, floats, int ranges, lists
    ("xterm", "tty_get_capability(\"co\",number,V)", "ex(type_error(atom,\"co\"))", ""),
    ("xterm", "tty_goto(X,1)", "ex(instantiation_error)", ""),
    ("xterm", "tty_goto(1.5,2)", "ex(type_error(integer,1.5))", ""),
    ("xterm", "tty_goto(100000000000000000000,1)",
        "ex(representation_error(int(100000000000000000000)))", ""),
    ("xterm", "tty_goto(1,2147483648)", "ex(representation_error(int(2147483648)))", ""),
    ("xterm", "tty_put(abc,2147483648)", "ex(representation_error(int(2147483648)))", ""),
    ("xterm", "tty_put([a|_],0)", "ex(instantiation_error)", ""),
    ("xterm", "tty_put([a,b|c],0)", "ex(type_error(string,[a,b|c]))", ""),
    ("xterm", "tty_put([f(x)],0)", "ex(type_error(character_code,f(x)))", ""),
    # the TERM lookup comes before the capability's type; a TERM of 100 bytes is as unset
    (nothing, "tty_get_capability(co,foo,V)",
        "ex(existence_error(environment,'TERM'))", ""),
    ("x"^100, "tty_get_capability(co,number,V)",
        "ex(existence_error(environment,'TERM'))", "")
]

# tty_size/2 where user_input is no terminal: the error with its context
const _TTY_SIZE_ROW = (
    "xterm", "tty_size(R,C)",
    "ex(system_error,tty_size/2,'Inappropriate ioctl for device')", ""
)

_tty_program(goal::String) =
    "cm_codes(C) :- tty_get_capability(cm,string,S), atom_codes(S,C).\n" *
    "r(R) :- G = ($goal), catch((G -> X = yes(G) ; X = no), error(E,_), X = ex(E)),\n" *
    "    format(atom(R), \"~q\", [X]).\n"

_tty_size_program(goal::String="tty_size(_,_)") =
    "r(R) :- catch(($goal -> X = yes ; X = no), error(E,context(P,M)),\n" *
    "    X = ex(E,P,M)), format(atom(R), \"~q\", [X]).\n"

# the kernel's (answer, bytes) of `r/1` of `program`, in a database of its own
function kernel_row(::Type{T}, program::String)::Tuple{String, String} where {T}
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st = mktempdir() do d
        f = joinpath(d, "row.pl")
        write(f, program)
        first(LK.load_file!(gd, ld, f))
    end
    st === :ok || return ("load failed", "")
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, :r)), 1, LK.MODULE_user(gd))
    proc === nothing && return ("r/1 undefined", "")
    out = IOBuffer()
    LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    rc = LK.PL_next_solution(gd, ld, qid)
    answer = if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
        sym_text(only(lk_answers(ld, (a:a)...)))
    else
        rc == LK.PL_S_EXCEPTION ? "exception" : "failed"
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    LK.Sflush(LK.Suser_output(ld))
    return (answer, String(take!(out)))
end

# swipl's (answer, bytes): the bytes on stdout, the answer on stderr; stdin is no terminal
function swipl_row(term::Union{Nothing, String}, program::String)::Tuple{String, String}
    mktempdir() do d
        f = joinpath(d, "row.pl")
        write(
            f,
            program *
            ":- initialization((r(R), write(user_error, R), halt)).\n"
        )
        out, err = IOBuffer(), IOBuffer()
        cmd = pipeline(`swipl -q $f`; stdin=devnull, stdout=out, stderr=err)
        withenv(() -> run(cmd), "TERM" => term, "COLUMNS" => "80", "LINES" => "24")
        # the answer is the last line: a row with a lone variable draws a warning before it
        answer = last(split(String(take!(err)), '\n'))
        (String(answer), String(take!(out)))
    end
end

_tty_kernel(term, program) = withenv(
    () -> kernel_row(_TL, program), "TERM" => term, "COLUMNS" => "80", "LINES" => "24"
)

@testset "tty_get_capability/3, tty_goto/2, tty_put/2, tty_size/2 == swipl" begin
    swipl = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
    swipl === nothing &&
        @info "TTY DIFFERENTIAL NOT RUN LIVE: `swipl` is not on PATH here."
    @test length(_TTY_ROWS) >= 30
    for (term, goal, answer, bytes) in _TTY_ROWS
        program = _tty_program(goal)
        got = _tty_kernel(term, program)
        @test (term, goal, got...) == (term, goal, answer, bytes)
        if swipl !== nothing
            @test (term, goal, swipl_row(term, program)...) ==
                (term, goal, answer, bytes)
        end
    end
    term, _, answer, bytes = _TTY_SIZE_ROW
    if ccall(:isatty, Cint, (Cint,), 0) == 1
        @info "tty_size/2 ERROR ROW NOT RUN: fd 0 is a terminal here."
    else
        @test _tty_kernel(term, _tty_size_program()) == (answer, bytes)
        # the ioctl fails before either argument is looked at
        @test _tty_kernel(term, _tty_size_program("tty_size(a,b)")) == (answer, bytes)
    end
    if swipl !== nothing
        @test swipl_row(term, _tty_size_program()) == (answer, bytes)
        @test swipl_row(term, _tty_size_program("tty_size(a,b)")) == (answer, bytes)
    end
end
