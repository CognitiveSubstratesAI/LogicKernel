# ORIGINAL: S13TRAD2's gate: the database of `swipl --traditional` (`traditional_global_data`), swipl-devel 18168e629eab.
# test/core_lang/test_s13trad2_swipl.jl
#   * EXPECTED VALUES, from `swipl [--traditional] -q -f none -F none -g "<goal>,halt"` (10.1.20): the goal, its output with the option, its
#     output without it. Both columns run here: the option must change the first and leave the second.
#   * The registry, `setTraditional!` and `_argv_traditional` have no predicate: their values are derived from the C (pl-init.c:1095-1103
#     setTraditional; :1113-1200 parseCommandLineOptions, where an option's letter takes the next word and `--` ends the options).
# UNVERIFIED on the kernel: gate decides (nothing was run when this file was written).
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _S2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# (goal, output with --traditional, output without)
const _S2_ROWS = [
    ("[a,b]=..L,writeq(L)", "['.',a,[b]]", "['[|]',a,[b]]"),
    ("([]=='[]'->write(t);write(f))", "t", "f"),
    ("writeq('[|]'(a,[]))", "'[|]'(a,[])", "[a]"),
    ("functor([a],N,A),writeq(N/A)", "'.'/2", "'[|]'/2"),
    ("atom_length([],L),write(L)", "0", "0"),
    ("msort([[],b,a,'Z'],L),writeq(L)", "['Z',[],a,b]", "[[],'Z',a,b]"),
    ("writeq('[]'(x))", "[](x)", "'[]'(x)"),
    ("writeq(f('[]','.'))", "f([],'.')", "f('[]','.')"),
    ("X=\"ab\",writeq(X)", "[97,98]", "\"ab\""),
    ("write_term([a,b],[dotlists(true)])", ".(a,.(b,[]))", ".(a,.(b,[]))"),
    ("catch(call([]),error(E,_),writeq(E))",
        "existence_error(procedure,[]/0)", "existence_error(procedure,[]/0)"),
    ("assertz(p([])),assertz(p('[]')),findall(x,p([]),L),writeq(L)", "[x,x]", "[x]"),
    ("blob([],T),writeq(T)", "text", "reserved_symbol"),
    ("X is [5]+\"a\",writeq(X)", "102", "102"),
    ("(atom([])->write(t);write(f))", "t", "f"),
    ("atom_to_term('[a|b]',T,_),T=..L,writeq(L)", "['.',a,b]", "['[|]',a,b]"),
    ("term_to_atom([a,[]],A),writeq(A)", "'[a,[]]'", "'[a,[]]'"),
    # the boot files' own clauses: `[]` and `[_|_]` in a head are the list instructions, though the option is set only after the boot
    (
        "forall(nth_clause(system:'\$append'(_,_,_),K,R),(system:'\$fetch_vm'(R,0,_,I),functor(I,N,_),write(K-N),write(' ')))",
        "1-h_nil 2-h_list_ff ", "1-h_nil 2-h_list_ff ")
]

"The standard output of the kernel's `main` on `-g goal,halt`, with `--traditional` or without, and the first status the exit seam recorded."
function _s2_run(goal::String, traditional::Bool)
    gd = traditional ? LK.traditional_global_data(_S2) : LK.PL_global_data{_S2}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_S2}(gd)
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, IOBuffer())
    out = IOBuffer()
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, out)
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, IOBuffer())
    args = String["swipl", "-q", "-f", "none", "-F", "none", "-g", goal * ",halt"]
    traditional && insert!(args, 2, "--traditional")
    LK.main(gd, ld, args)
    LK.Sflush(uo)
    LK.Sflush(ue)
    return String(take!(out)), first(gd.halt_exited)
end

@testset "goals with and without --traditional ($(LK_TERM_IMPL))" begin
    for (goal, with, without) in _S2_ROWS
        @testset "$goal" begin
            @test _s2_run(goal, true) == (with, 0)
            @test _s2_run(goal, false) == (without, 0)
        end
    end
end

@testset "a database made for --traditional" begin
    gd = LK.traditional_global_data(_S2)
    @test gd.options.traditional === true
    @test LK.sym_text(gd.atom_dot) == "." && LK.sym_text(gd.atom_nil) == "[]"
    @test !LK.is_reserved_symbol(gd.atom_nil)
    @test LK.setTraditional!(gd) === true               # nothing left to change: not refused
    @test LK.traditional_global_data(_S2) !== gd        # a copy each time
    other = LK.PL_global_data{_S2}()                    # the default database is untouched by the other template
    @test other.options.traditional === false
    @test LK.is_reserved_symbol(other.atom_nil) && LK.sym_text(other.atom_dot) == "[|]"
end

@testset "PL_initialise!(T, argv) chooses the database by the option" begin
    @test LK._argv_traditional(["swipl", "--traditional"])
    @test LK._argv_traditional(["swipl", "-q", "-g", "true", "--traditional"])
    @test !LK._argv_traditional(["swipl", "-q"])
    @test !LK._argv_traditional(["--traditional"])                      # the program name
    @test !LK._argv_traditional(["swipl", "-g", "--traditional"])       # the goal of -g
    @test !LK._argv_traditional(["swipl", "--", "--traditional"])       # the application's
    @test !LK._argv_traditional(["swipl", "file.pl", "--traditional"])  # after the script
end
