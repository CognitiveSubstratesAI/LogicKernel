# ORIGINAL: LK-ONLY — S13FLG2: the flags `engines` (pl-prologflag.c:2623-2625) and `emacs_inferior_process` (pl-init.c:838-862), and the
# flags boot/toplevel.pl creates inside '$initialise' (set_toplevel :547, init_debug_flags :549) on a PL_initialise!d database.
# Both sides run one program; swipl is asked for every expected value.
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

const _FL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

const _FL_PL = raw"""
s13flg2_row(F, R) :-
    (   current_prolog_flag(F, V), '$current_prolog_flag'(F, V, _, A, T)
    ->  term_to_atom(v(V, A, T), R)
    ;   R = none
    ).
"""

const _FL_TOPLEVEL = String[
    "answer_write_options", "debugger_write_options", "print_write_options",
    "prompt_alternatives_on",
    "toplevel_extra_white_line", "toplevel_goal", "toplevel_list_wfs_residual_program",
    "toplevel_print_factorized", "toplevel_residue_vars"
]
const _FL_NAMES = String[_FL_TOPLEVEL; "engines"; "emacs_inferior_process"]

const _FL_NOEMACS = ("EMACS" => nothing, "INSIDE_EMACS" => nothing, "INFERIOR" => nothing)

const _FL_SWIPL = get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")

# swipl's text of the row of each name, started as the kernel is (`-f none -F none -t halt`)
function fl_swipl(path::String)::Vector{String}
    goal =
        "consult('$path'), forall(member(F, [" * join(_FL_NAMES, ",") *
        "]), (s13flg2_row(F, R), write(R), nl)), halt"
    out = read(
        pipeline(`$_FL_SWIPL -q -f none -F none -g $goal -t halt`; stdin=devnull), String
    )
    return String.(split(chomp(out), '\n'))
end

# the same program's answers on a database started by PL_initialise!
function fl_kernel(path::String)::Vector{String}
    argv = String["swipl", "-f", "none", "-F", "none", "-t", "halt"]
    gd, ld, ok = redirect_stdio(; stdin=devnull, stdout=devnull) do
        LK.PL_initialise!(_FL, argv)
    end
    ok || return String["initialise failed"]
    st, _ = LK.load_file!(gd, ld, path)
    st === :ok || return String["load failed"]
    proc = LK.isCurrentProcedure(
        sym_key(lk_sym(_FL, :s13flg2_row)), 2, LK.MODULE_user(gd)
    )
    out = String[]
    for name in _FL_NAMES
        fid = LK.PL_open_foreign_frame(ld)
        a = LK.PL_new_term_refs(ld, 2)
        pvm = LK.PutVarMap()
        LK.putSlotValue!(ld, a + 1, lk_sym(_FL, Symbol(name)), pvm)
        LK.putSlotValue!(ld, a + 2, mk_var(_FL, LK.fresh_var_keys!(1)), pvm)
        qid = LK.PL_open_query(
            gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
        )
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            push!(out, String(sym_text(lk_answers(ld, a + 1)[1])))
        else
            push!(out, "no answer")
        end
        LK.PL_close_query(ld, qid)
        LK.PL_close_foreign_frame(ld, fid)
    end
    return out
end

@testset "S13FLG2: the flags of a PL_initialise!d database == swipl, without and under Emacs" begin
    if _FL_SWIPL === nothing
        @test true
    else
        mktempdir() do dir
            path = joinpath(dir, "s13flg2.pl")
            write(path, _FL_PL)
            for env in (_FL_NOEMACS, (_FL_NOEMACS..., "EMACS" => "t"))
                withenv(env...) do
                    sw = fl_swipl(path)
                    kl = fl_kernel(path)
                    @test length(sw) == length(_FL_NAMES)
                    @test !("none" in sw)                 # swipl has every one of them
                    @test length(kl) == length(sw)
                    for (name, k, s) in zip(_FL_NAMES, kl, sw)
                        @test (name, k) == (name, s)
                    end
                end
            end
        end
    end
end

# The booted copy (no PL_initialise!) has the two flags of the C files and none of the toplevel's: '$initialise' creates those.
@testset "S13FLG2: the booted copy has engines and emacs_inferior_process, not the flags of '\$initialise'" begin
    gd = withenv(_FL_NOEMACS...) do
        LK.PL_global_data{_FL}()
    end
    for name in ("engines", "emacs_inferior_process")
        @test LK.current_prolog_flag(gd, name) !== nothing
    end
    f = LK.current_prolog_flag(gd, "engines")
    @test f !== nothing && sym_text(f.a) == "true"
    for name in _FL_TOPLEVEL
        @test (name, LK.current_prolog_flag(gd, name) === nothing) == (name, true)
    end
end
