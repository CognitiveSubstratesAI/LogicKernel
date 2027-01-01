# ORIGINAL: LB4 b2's T2 gate, the booted clauses (loader_boot design §6 T2) — upstream's boot compilation is the command src/CMakeLists.txt:357-361 runs (`swipl --home=HOME -q -O -o boot.prc -b HOME/boot/init.pl`); swipl-devel has no test of its boot image's clauses.
# test/db/test_boot_clauses_swipl.jl — T2 THE BOOTED CLAUSES, EQUAL UP TO VARIANT (=@=) PER STATIC PREDICATE:
#   * ONE Prolog driver, test_boot_clauses_swipl_rows.pl, runs on both sides: per static Prolog predicate DEFINED (not
#     imported, not foreign, not dynamic) in `system` and every module of a boot file, the number of clauses clause/2
#     gives and a HASH over an encoding of each clause in which the variables are numbered by first occurrence (equal
#     encodings <=> =@=); a full-text fixture would be ~1.3 MB, the rows are 138 KB;
#   * the oracle is test_boot_clauses_swipl_rows.out: swipl's own boot from source, with the driver and a one-line main
#     file as further files of the boot command (pl-qlf.c:4784-4806 compileFileList; the driver's header gives the
#     command). With `swipl` on PATH the command is run again here and its output must equal the .out byte for byte;
#   * the kernel's side: the booted database `PL_global_data{T}()`, the driver loaded into `user` (load_file!), its rows
#     enumerated through the query API and printed in the driver's text, BOTH sides read back by ONE parser;
#   * non-vacuity: over 1300 oracle rows, over 1000 common rows, over 2000 clauses in the common rows.
# THE CONFIGURATION: the boot session has the build's `-O` (src/CMakeLists.txt:357-361; src/pl-qlf.jl
# `_boot_optimise!`), so the oracle is swipl's boot with `-O`. Without it 33 predicates, all in `$tabling`, print other
# rows (pinned in the oracle testset below).
# No row of the oracle is rewritten since S13RULE1G: the flag `open_shared_object` is true as in swipl's build, so
# syspred.pl:487-549 compiles the clauses swipl's own boot compiles (unload_file_/1 with two, use_foreign_library/1,2,
# use_foreign_library_noi/1, ensure_shlib/0) and the `elif` of :551-591 is skipped. Worked out from those clauses,
# to be confirmed by a run.
# NOT RUN when written (edit-only, LB4 b2 writer 7): every expectation on the kernel is UNVERIFIED on the kernel: gate
# decides; the `_BC_KERNEL_*` pins are filled from the first boot run (G9), each entry with its cause.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _BC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_bcs(x) = lk_sym(_BC, Symbol(x))
_bce(f, xs::_BC...) = LK.mk_expr(_BC, _BC[_bcs(f), xs...])
_bcv(i) = lk_var(_BC, UInt64(i))

const _BC_SWIPL = (
    get(ENV, "LOGICKERNEL_NO_SWIPL", "") == "1" ? nothing : Sys.which("swipl")
)
"The shell variables of the swipl on PATH, `PLBASE` and `PLVERSION` among them; empty without one."
const _BC_VARS =
    _BC_SWIPL === nothing ? "" : readchomp(`$(_BC_SWIPL) --dump-runtime-variables=sh`)
const _BC_OUT = joinpath(@__DIR__, "test_boot_clauses_swipl_rows.out")
const _BC_DRIVER = joinpath(@__DIR__, "test_boot_clauses_swipl_rows.pl")

# ---- ONE text for a row (the driver's `format/2` line) and ONE parser for both sides
_bc_codes(s::AbstractString)::String = "[" * join(Int.(collect(s)), ",") * "]"
_bc_text(c::AbstractString)::String =
    c == "[]" ? "" : String(Char.(parse.(Int, split(c[2:(end - 1)], ","))))
_bc_line(m, n, a, nc, h)::String = "t2 $(_bc_codes(m)) $(_bc_codes(n)) $a $nc $h"

const _BcKey = Tuple{String, String, Int}
"Rows `t2 MODULE NAME ARITY NCLAUSES HASH` -> Dict((module, name, arity) => (nclauses, hash)); a key at most once."
function _bc_parse(lines::Vector{String})::Dict{_BcKey, Tuple{Int, Int}}
    d = Dict{_BcKey, Tuple{Int, Int}}()
    for l in lines
        p = split(l, ' ')
        @test length(p) == 6 && p[1] == "t2"
        length(p) == 6 || continue
        k = (_bc_text(p[2]), _bc_text(p[3]), parse(Int, p[4]))
        @test !haskey(d, k)
        d[k] = (parse(Int, p[5]), parse(Int, p[6]))
    end
    return d
end
_bc_key_line(k::_BcKey)::String = "$(k[1]):$(k[2])/$(k[3])"

# the rows of the branch of syspred.pl:487-549, compiled when `open_shared_object` is true: (clauses, hash), swipl's own
const _BC_SHLIB = (
    ("\$syspreds", "unload_file_", 1), ("\$syspreds", "use_foreign_library", 1),
    ("\$syspreds", "use_foreign_library", 2), ("\$syspreds", "use_foreign_library_noi", 1),
    ("\$syspreds", "ensure_shlib", 0)
)

# ---- THE KERNEL'S PIN (G9 fills it from the first boot run, each entry with its cause; the list only shrinks):
# the common rows whose (clauses, hash) differ: "KEY swipl-nc swipl-hash kernel-nc kernel-hash"
# SYNC: 11.1.3 5e1598561 (boot/autoload.pl), b7bb88742 (boot/dwim.pl), 74a460b04 (boot/tabling.pl): upstream's own later text
const _BC_KERNEL_DIFFER = String[
    "\$autoload:exports/5 1 1983064229 1 578446915",
    "\$autoload:index_files/3 2 1714200500 2 654342484",
    "\$dwim:correct_goal/4 8 1365955398 8 1975446532",
    "\$tabling:eval_dl_in_residual/1 5 552985346 5 1197003900",
    "\$tabling:eval_subgoal_in_residual/2 2 1423611328 2 690760141"
]

"The driver's rows over the modules `mods`, run in the booted kernel and printed in the driver's text."
function _bc_kernel(mods)::Vector{String}
    gd = LK.PL_global_data{_BC}()
    ld = LK.PL_local_data{_BC}(gd)
    st, ball = LK.load_file!(gd, ld, _BC_DRIVER)
    @test st === :ok && ball === nothing
    f = joinpath(mktempdir(), "lb4b2c_kernel.pl")
    write(
        f,
        "lb4b2c_kmods([" *
        join(("'" * replace(m, "'" => "\\'") * "'" for m in sort(collect(mods))), ",") *
        "]).\n" *
        "lb4b2c_krow(M, N, A, NC, H) :- lb4b2c_kmods(Ms), lb4b2c_row(Ms, M, N, A, NC, H).\n"
    )
    st, ball = LK.load_file!(gd, ld, f)
    @test st === :ok && ball === nothing
    goal = _bce(
        ":", _bcs(:user), _bce(:lb4b2c_krow, _bcv(1), _bcv(2), _bcv(3), _bcv(4), _bcv(5))
    )
    lines = String[]
    for a in LK.query_answers(ld, goal)
        g = LK.child(a, 3)
        push!(
            lines,
            _bc_line(
                LK.sym_text(LK.child(g, 2)), LK.sym_text(LK.child(g, 3)),
                (lk_value(LK.child(g, i))::Integer for i in 4:6)...
            )
        )
    end
    return lines
end

@testset "T2: the booted clauses =@= swipl's boot, per static predicate" begin
    o = _bc_parse(readlines(_BC_OUT))
    omods = Set(k[1] for k in keys(o))
    k = _bc_parse(_bc_kernel(omods))
    # non-vacuity: both sides read, the common rows carry clauses
    @test length(o) > 1300 && length(k) > 1000 && length(omods) > 20
    common = intersect(Set(keys(o)), Set(keys(k)))
    @test length(common) > 1000
    @test sum(o[c][1] for c in common; init=0) > 2000
    # THE GUARDS. UNVERIFIED on the kernel: gate decides.
    differ = sort([
        "$(_bc_key_line(c)) $(o[c][1]) $(o[c][2]) $(k[c][1]) $(k[c][2])" for
        c in common if o[c] != k[c]
    ])
    differ == _BC_KERNEL_DIFFER ||
        println(stderr, "  PIN (_BC_KERNEL_DIFFER): ", repr(differ))
    @test differ == _BC_KERNEL_DIFFER
    @test all(c -> k[c][1] >= 0, common)                  # clause/2 raised on no common row (NCLAUSES -1)
    # the shared-object clauses are there, each as swipl compiles it
    @test [o[c][1] for c in _BC_SHLIB] == [2, 1, 1, 1, 2]
    for c in _BC_SHLIB
        @test (c, get(k, c, nothing)) == (c, o[c])
    end
end

# swipl's rows without -O differ from the oracle's (-O) in these many predicates, all in `$tabling` (2026-11-06, the pin; 33 at V10.1.19 and at 11.1.0 too)
const _BC_OPTIMISE_DIFFER = 33

@testset "T2 oracle: swipl's boot prints the same rows again (and -O changes 33 \$tabling rows of them)" begin
    # the inert-testset guard (audit D-0411 item 8): an assertion without swipl too, on the pinned rows the run is compared with
    pin = _bc_parse(readlines(_BC_OUT))
    @test length(pin) > 1300
    @test count(c -> c[1] == "\$tabling", keys(pin)) >= _BC_OPTIMISE_DIFFER
    if _BC_SWIPL === nothing
        @test_skip "swipl not on PATH (the pin: test_boot_clauses_swipl_rows.out)"
    else
        m = match(r"PLBASE=\"([^\"]*)\"", _BC_VARS)
        @test m !== nothing
        plbase = String(m.captures[1])
        out = mktempdir()
        initpl = joinpath(plbase, "boot", "init.pl")
        mainpl = joinpath(out, "main.pl")
        write(mainpl, ":- lb4b2c_main.\n")
        rows = joinpath(out, "rows.out")
        cmd = `$(_BC_SWIPL) --home=$plbase -q -O -o $(joinpath(out, "a.prc")) -b $initpl $(_BC_DRIVER) $mainpl`
        p = run(pipeline(ignorestatus(cmd); stdout=rows, stderr=joinpath(out, "rows.err")))
        @test p.exitcode == 0 && read(joinpath(out, "rows.err"), String) == ""
        @test read(rows, String) == read(_BC_OUT, String)
        # the same boot without -O: what the option changes
        orows = joinpath(out, "rows_plain.out")
        cmd = `$(_BC_SWIPL) --home=$plbase -q -o $(joinpath(out, "b.prc")) -b $initpl $(_BC_DRIVER) $mainpl`
        p = run(
            pipeline(
                ignorestatus(cmd); stdout=orows, stderr=joinpath(out, "rows_plain.err")
            )
        )
        @test p.exitcode == 0
        o = _bc_parse(readlines(_BC_OUT))
        oo = _bc_parse(readlines(orows))
        @test keys(o) == keys(oo)
        d = [c for c in keys(o) if o[c] != oo[c]]
        @test length(d) == _BC_OPTIMISE_DIFFER && all(c -> c[1] == "\$tabling", d)
    end
end
