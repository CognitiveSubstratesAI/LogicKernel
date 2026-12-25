# ORIGINAL: MAINGAP1 — rows of pl-main.c `main` (src/pl-main.jl), pl-atom.c `atom_generator_create_key` (src/pl-atom.jl) and the declared-equivalent
# rows of pl-atom.c `static_assert` and `track_atom` and pl-wam.c `API_STUB`, against swipl 10.1.20 where it can be queried.
# test/core_lang/test_maingap1.jl — NOT RUN when written (edit-only lane):
#   * `main`: the oracle rows of evidence/MAINGAP1/main_rows.out (swipl 10.1.20, `swipl -f none -F none <args>`, LC_ALL=C: exit status and the standard
#     output of the `-g` goal); the kernel's `main(gd, ld, argv)` runs with `gd.halt_exit = false` (the seam: statuses are recorded in
#     `gd.halt_exited`, not the process ended) and must answer the same status and print the same output; a failing option parse halts with 1 and
#     answers 1; `epilog = true` sets the `epilog` flag (pl-main.c: `PL_set_prolog_flag("epilog", PL_BOOL, true)`, SWIPL_EPILOG builds), swipl
#     itself has none (`n`).
#   * `atom_generator_create_key`: the semantics of `pthread_key_create`/`pthread_setspecific`/`pthread_getspecific` (a static C key; swipl cannot be
#     queried): a fresh key reads 0, a set value is read back, two keys are independent, the values are kept per thread id.
#   * `static_assert` (pl-atom.c:233): the layout of `PL_blob_t` it guards is a C layout with nothing to guard in Julia; the rows show the type is `(flags, name)` and
#     that registering it alters neither the type value nor the five statistics' initial 0.
#   * `track_atom` (pl-atom.c:1108, O_DEBUG_ATOMGC only): the kernel's atom registration table has no `$track_atom/2`; swipl 10.1.20 has none either
#     (evidence/MAINGAP1/probe_track_atom.out: `track_atom_defined=no`, `raised($track_atom/2)`).
#   * `API_STUB` (pl-wam.c:366): the wrapper it generates for `PL_open_foreign_frame` — the API call opens a frame and closing it gives back the
#     local stack.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the term layer: src/pl-main.jl (main) over the engine, src/pl-atom.jl (the key and the blob registration)
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _MG = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# swipl 10.1.20, `swipl -f none -F none <args> </dev/null`, LC_ALL=C: (args, exit status, standard output); evidence/MAINGAP1/main_rows.out
const _MG_ROWS = Tuple{Vector{String}, Int, String}[
    (["-t", "halt"], 0, ""),
    (["-g", "halt(3)"], 3, ""),
    (["-g", "true", "-t", "halt"], 0, ""),
    (["-g", "fail", "-t", "halt"], 1, ""),
    (["-g", "write(hello),nl", "-t", "halt"], 0, "hello\n"),
    (
        ["-g", "(current_prolog_flag(epilog,true)->write(y);write(n)),nl", "-t", "halt"],
        0,
        "n\n"
    ),
    (["-t", "true"], 0, ""),
    (["-t", "fail"], 1, ""),
    (["-t", "halt(4)"], 4, ""),
    (["--no-such-option-x"], 1, ""),
    (["--on-error=bogus"], 1, "")
]

"""
A run of the kernel's `main` on `args` (the words after `swipl -f none -F none`) with the exit seam off and the three standard streams in
buffers: `(answer, statuses recorded by the seam, standard output)`.
"""
function _mg_run(args::Vector{String}; epilog::Union{Bool, Nothing}=false)
    gd = LK.PL_global_data{_MG}()
    gd.halt_exit = false
    ld = LK.PL_local_data{_MG}(gd)
    bufs = (IOBuffer(), IOBuffer(), IOBuffer())
    LK.set_standard_stream!(ld, LK.SNO_USER_INPUT, bufs[1])
    uo = LK.set_standard_stream!(ld, LK.SNO_USER_OUTPUT, bufs[2])
    ue = LK.set_standard_stream!(ld, LK.SNO_USER_ERROR, bufs[3])
    argv = String["swipl", "-f", "none", "-F", "none", args...]
    r = epilog === nothing ? LK.main(gd, ld, argv) : LK.main(gd, ld, argv; epilog=epilog)   # `nothing`: the keyword is not given
    LK.Sflush(uo)
    LK.Sflush(ue)
    return r, copy(gd.halt_exited), String(take!(bufs[2]))
end

@testset "MAINGAP1 pl-main.c main against swipl 10.1.20 ($(LK_TERM_IMPL))" begin
    @test !isempty(_MG_ROWS)
    for (args, status, out) in _MG_ROWS
        @testset "swipl -f none -F none $(join(args, ' '))" begin
            r, exited, o = _mg_run(args)
            @test r == status
            @test !isempty(exited)
            @test first(exited) == status
            @test o == out
        end
    end
    # a command line `parseCommandLineOptions` refuses (pl-init.c:1231-1236, `--on-error=` with a style that is none of print, halt, status;
    # swipl 10.1.20: status 1, usage on stderr, nothing on stdout): `PL_initialise!` answers false, `main` does `PL_halt(1)` once and answers 1
    # (the seam returned where `exit` does not). `--no-such-option-x` is NOT such a line: the C parse leaves it for the application and
    # `$initialise` halts with 1 from Prolog (it is a table row above, not this one).
    r, exited, _ = _mg_run(["--on-error=bogus"])
    @test r == 1
    @test exited == [1]
    # `-g halt(3)` ends inside `PL_initialise!`: the toplevel does not run and no second halt is recorded
    r, exited, _ = _mg_run(["-g", "halt(3)"])
    @test r == 3
    @test exited == [3]
end

# pl-main.c, SWIPL_EPILOG builds: PL_set_prolog_flag("epilog", PL_BOOL, true) before PL_initialise. swipl itself has no `epilog` flag.
@testset "MAINGAP1 pl-main.c main: epilog sets the epilog flag ($(LK_TERM_IMPL))" begin
    goal = "(current_prolog_flag(epilog,true)->write(y);write(n)),nl"
    r, exited, o = _mg_run(["-g", goal, "-t", "halt"]; epilog=true)
    @test o == "y\n"
    @test r == 0
    r, exited, o = _mg_run(["-g", goal, "-t", "halt"]; epilog=false)
    @test o == "n\n"
    # MAINGAP1-M13 (the keyword's default true): a `main` called WITHOUT `epilog` is the `swipl` build, where `SWIPL_EPILOG` is not
    # defined and pl-main.c sets no flag (swipl 10.1.20 answers `n`); under the mutant the default sets the flag and the goal writes `y`.
    r, exited, o = _mg_run(["-g", goal, "-t", "halt"]; epilog=nothing)
    @test o == "n\n"
    @test r == 0
end

# pl-atom.c atom_generator_create_key: pthread_key_create(&key, NULL); the values are per thread (pthread_setspecific/getspecific; 0 = NULL).
@testset "MAINGAP1 pl-atom.c atom_generator_create_key" begin
    k = LK.atom_generator_create_key()
    @test k isa LK.atom_generator_key
    @test isempty(k.values)
    @test LK.atom_generator_getspecific(k) == 0
    LK.atom_generator_setspecific!(k, 42)
    @test LK.atom_generator_getspecific(k) == 42
    @test collect(keys(k.values)) == [Threads.threadid()]
    LK.atom_generator_setspecific!(k, 7)                        # a second set replaces
    @test LK.atom_generator_getspecific(k) == 7
    @test length(k.values) == 1
    k2 = LK.atom_generator_create_key()                         # two keys are independent
    @test LK.atom_generator_getspecific(k2) == 0
    LK.atom_generator_setspecific!(k2, 9)
    @test LK.atom_generator_getspecific(k) == 7
    @test LK.atom_generator_getspecific(k2) == 9
    @test k.values !== k2.values
end

# pl-atom.c static_assert(sizeof(reserved) + 5*sizeof(size_t) == 8*sizeof(void*)): PL_blob_t's foreign layout; here a type is (flags, name, hooks) and
# its five statistics are fields of the registration, 0 at the start.
@testset "MAINGAP1 pl-atom.c static_assert: PL_blob_t and the statistics fields" begin
    # flags, name and the hooks, in the order of SWI-Prolog.h:813-820 (after `magic`)
    @test fieldnames(LK.PL_blob_t) ==
        (:flags, :name, :release, :compare, :write, :acquire, :save, :load)
    @test fieldnames(LK.blob_registration)[(end - 4):end] ==
        (:gc_margin, :unregistered, :non_garbage, :live, :space)
    atoms = LK.do_init_atoms!(LK.atoms_t())
    ty = LK.PL_blob_t(LK.PL_BLOB_UNIQUE | LK.PL_BLOB_NOCOPY, "maingap1_blob")
    reg = LK.PL_register_blob_type(atoms, ty)
    @test reg.type === ty
    @test (reg.type.flags, reg.type.name) ==
        (LK.PL_BLOB_UNIQUE | LK.PL_BLOB_NOCOPY, "maingap1_blob")
    @test (
        reg.gc_margin,
        (@atomic reg.unregistered),
        reg.non_garbage,
        (@atomic reg.live),
        (@atomic reg.space)
    ) ==
        (0, 0, 0, 0, 0)
end

# pl-atom.c track_atom: PRED_IMPL("track_atom", 2, ...) under O_DEBUG_ATOMGC; swipl 10.1.20 (release): current_predicate('$track_atom'/2) fails
# and calling it raises existence_error(procedure, '$track_atom'/2).
@testset "MAINGAP1 pl-atom.c track_atom: no \$track_atom/2 in the atom table" begin
    @test !isempty(LK.PL_predicates_from_atom)
    @test any(e -> e.predicate_name == "current_atom", LK.PL_predicates_from_atom)
    @test !any(e -> occursin("track_atom", e.predicate_name), LK.PL_predicates_from_atom)
end

# pl-wam.c API_STUB: the API call PL_open_foreign_frame() (the DECL_LD-less wrapper) opens a frame; PL_close_foreign_frame() gives the local stack back.
@testset "MAINGAP1 pl-wam.c API_STUB: PL_open_foreign_frame and PL_close_foreign_frame ($(LK_TERM_IMPL))" begin
    ld = LK.PL_local_data{_MG}(LK.PL_global_data{_MG}())
    l0 = ld.lTop
    fid = LK.PL_open_foreign_frame(ld)
    @test fid != 0
    @test ld.lTop != l0
    LK.PL_close_foreign_frame(ld, fid)
    @test ld.lTop == l0
end

# pl-main.c force_malloc_dependency (`_PL_tc_malloc_base = malloc(1)`: a non-NULL pointer, never freed upstream) and __asan_default_options.
@testset "MAINGAP1 pl-main.c force_malloc_dependency and __asan_default_options" begin
    p = LK.force_malloc_dependency()
    @test p != C_NULL
    Libc.free(p)
    @test LK.__asan_default_options() == "detect_leaks=0"
end
