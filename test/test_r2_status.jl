# ORIGINAL: the test of tools/r2_status.jl, the generated R2 status (audit D-0370 item 1); no swipl-devel counterpart.
# test/test_r2_status.jl — the R2 generator on a small fixture tree, and both sides of each comparison non-empty on the real tree.
#
# Text only: no kernel term type is involved, so this file runs once (it is no `term_under_test` file).
using Test

include(joinpath(@__DIR__, "..", "tools", "r2_status.jl"))

"A fixture root: a vendor tree with boot files and one library file, and a kernel `src/`."
function _r2_fixture(base::AbstractString)
    boot = joinpath(base, "vendor", "swipl-devel", "boot")
    lib = joinpath(base, "vendor", "swipl-devel", "library")
    mkpath(boot)
    mkpath(lib)
    mkpath(joinpath(base, "src"))
    write(
        joinpath(boot, "init.pl"),
        """
% a comment mentioning old_pred(1,2,3)
my_helper(X) :- exists_file(X), atom_length('a b', _).
'\$memberchk'(a, b, c).
init :- sub_atom(abc, 0'a, 1, _, S), print_message(S), halt.
user_pred(X, Y) :- foo(X), bar(Y), baz.
"""
    )
    write(
        joinpath(boot, "load.pl"),
        """
:- consult([ a, b ]).
:- if(current_prolog_flag(threads, true)).
:- consult(t).
:- endif.
:- consult([ user:c ]).
"""
    )
    write(
        joinpath(boot, "a.pl"),
        "a_pred :- thread_self(_), time_file(f, _), my_helper(1), win_only(1).\n:- use_module(library(debug)).\n"
    )
    write(
        joinpath(boot, "b.pl"),
        "b_pred :- exists_file(f), garbage_collect, '\$qlf_load'(x, y).\n"
    )
    write(joinpath(boot, "c.pl"), "c_pred :- tab(2).\n")
    write(joinpath(boot, "t.pl"), "t_pred :- thread_create(g, _).\n")
    write(
        joinpath(lib, "debug.pl"),
        ":- use_module(library(lists)).\n:- autoload(library(dcg/high_order), [sequence/3]).\ndbg :- true.\n"
    )
    write(joinpath(lib, "lists.pl"), "append(X, Y, Z) :- tab(X).\n")
    return base
end

const _R2_FIXTURE_C = """
/* a comment with PRED_IMPL("in_comment", 1, c, 0) */
PRED_IMPL("exists_file", 1, exists_file, 0)
PRED_IMPL("time_file", 2,
          time_file, 0)
PRED_IMPL("\$memberchk", 3, memberchk, 0)
PRED_IMPL("garbage_collect", 0, gc, 0)
PRED_IMPL("\$qlf_load", 2, qlf_load, 0)
#ifdef O_PLMT
PRED_IMPL("thread_self", 1, thread_self, 0)
PRED_IMPL("thread_create", 3, thread_create, 0)
#endif
#ifdef __WINDOWS__
PRED_IMPL("win_only", 1, win_only, 0)
#else
PRED_IMPL("not_win", 1, not_win, 0)
#endif
PRED_IMPL("tab", 1, tab1, 0)
PRED_IMPL("atom_length", 2, atom_length, 0)
VMI(I_ENTER, 0, 0, ())
VMI(A_ADD, 0, 0, ())
  FRG("frg_fixture", 0, pl_frg_fixture, 0),
"""

@testset "r2_status: the Prolog tokenizer and the call/head scans" begin
    toks = r2_tokenize(
        "foo(a, [b,c], g(d)) :- bar, 0'a, 0''', X = 'it''s', 16'FF, 1.5e3, \"s(t)\".\n% c\nnext(1).\n"
    )
    @test count(t -> t.kind == :end, toks) == 2
    cls = r2_clauses(toks)
    @test length(cls) == 2
    calls = r2_calls(cls[1])
    @test ("foo", 3, 1) in calls && ("g", 1, 1) in calls
    @test ("bar", 0, 1) in calls                               # an atom in goal position
    @test !any(c -> c[1] in ("b", "c", "d", "a"), calls)       # list elements and arguments are no goals
    @test r2_heads(cls) == Set(["foo/3", "next/1"])
    @test r2_heads(
        r2_clauses(r2_tokenize("x:y(1,2) :- true.\nd --> e.\nh.\n:- dynamic q/1.\n"))
    ) == Set(["y/2", "d/2", "h/0"])
    @test r2_arity(r2_tokenize("f((a,b), c)"), 2) == (2, 10)
    # operators are calls too (:<, \=@=, is, a prefix directive operator), a clause neck is none
    oc = r2_calls(
        only(
            r2_clauses(
                r2_tokenize(
                    "p(X, Y) :- X :< Y, X \\=@= Y, Z is X + 1, =(X, Z), dynamic foo/1, q.\n"
                )
            )
        )
    )
    @test ":<" in first.(oc) && "\\=@=" in first.(oc) && ("is", 2, 1) in oc &&
        ("=", 2, 1) in oc && ("dynamic", 1, 1) in oc
    @test !(":-" in first.(oc)) && ("q", 0, 1) in oc
    # an atom that is a goal argument of a control predicate is a call; one that is a plain argument is none
    mc = r2_calls(
        only(
            r2_clauses(
                r2_tokenize(
                    "p :- catch('\$a', b, c), setup_call_cleanup(d, e, f), findall(x, g, y), foo(h, i).\n"
                )
            )
        )
    )
    @test issubset(
        [("\$a", 0, 1), ("c", 0, 1), ("d", 0, 1), ("e", 0, 1), ("f", 0, 1), ("g", 0, 1)], mc
    )
    @test !any(n -> n in first.(mc), ("b", "x", "y", "h", "i"))
end

@testset "r2_status: load.pl's consult lists, conditions and the library closure" begin
    mktempdir() do base
        _r2_fixture(base)
        files = r2_boot_files(base)
        rels = [f.rel for f in files]
        @test rels[1:2] == ["boot/init.pl", "boot/load.pl"]
        @test rels[3:6] == ["boot/a.pl", "boot/b.pl", "boot/t.pl", "boot/c.pl"]
        @test [f.loaded for f in files[3:6]] == [true, true, true, true]       # threads is true in the kernel
        @test files[5].cond == "current_prolog_flag(threads,true)"
        libs = [f.rel for f in files if f.kind == "library"]
        @test "library/debug.pl" in libs && "library/lists.pl" in libs &&
            "library/dcg/high_order.pl" in libs
        @test !files[findfirst(f -> f.rel == "library/dcg/high_order.pl", files)].exists
        @test r2_library_deps(
            ":- use_module(library(dcg/high_order)).\n:- autoload(library(lists), [append/3]).\nx :- y.\n"
        ) ==
            ["dcg/high_order", "lists"]
        @test r2_eval_cond("current_prolog_flag(threads, true)") === true
        @test r2_eval_cond("current_prolog_flag(threads, false)") === false
        @test r2_eval_cond("current_prolog_flag(windows, true)") === nothing
    end
end

@testset "r2_status: the upstream C scan, the registered scan, the predicate rows" begin
    up = r2_scan_c(_R2_FIXTURE_C, "src/pl-fixture.c")
    ukeys = Set(u.key for u in up if u.kind == "pred")
    @test "exists_file/1" in ukeys && "time_file/2" in ukeys && "\$memberchk/3" in ukeys   # the multi-line one too
    @test !("in_comment/1" in ukeys)
    @test "frg_fixture/0" in ukeys                                                       # FRG
    cls = Dict(u.key => u.cls for u in up if u.kind == "pred")
    @test cls["thread_self/1"] == "threads" && cls["win_only/1"] == "windows"
    @test cls["not_win/1"] == "" && cls["tab/1"] == ""                                     # `#else` and `#endif` close the class
    vmi = [u for u in r2_scan_c(_R2_FIXTURE_C, "src/pl-vmi.c") if u.kind == "vmi"]
    @test Set(u.key for u in vmi) == Set(["I_ENTER", "A_ADD"])
    @test isempty([u for u in up if u.kind == "vmi"])                                       # VMI() is read in pl-vmi.c only
    @test isempty([
        u for u in r2_scan_c(replace(_R2_FIXTURE_C, "VMI(" => "XMI("), "src/pl-vmi.c") if
        u.kind == "vmi"
    ])
    reg = r2_registered([
        """
        const T = (
            PL_extension("exists_file", 1, f, 0),
            PL_extension(
                "\\\$memberchk", 3, g, 0
            ),
            # PL_extension("commented", 1, h, 0),
            PL_extension(     # PRED_SHARE("clause", 2, clause, META|NDET)
                "trailing_comment", 2, i, 0
            ),
        )
        """
    ])
    @test reg == Set(["exists_file/1", "\$memberchk/3", "trailing_comment/2"])

    mktempdir() do base
        _r2_fixture(base)
        files = r2_boot_files(base)
        scan = r2_boot_scan(base, files)
        @test !isempty(scan.refs) && !isempty(scan.defined)                                # both sides non-empty
        @test "my_helper/1" in scan.defined && !("t_pred/0" in keys(scan.refs))
        @test haskey(scan.refs, "thread_create/2")                                         # t.pl is consulted (threads)
        rows = r2_pred_rows(scan.refs, up, reg, scan.defined)
        st = Dict(r.label => r.status for r in rows)
        @test st["exists_file/1"] == "done"
        @test st["time_file/2"] == "missing" && st["garbage_collect/0"] == "missing" &&
            st["\$qlf_load/2"] == "missing"
        @test st["win_only/1"] == "platform"
        @test st["thread_self/1"] == "missing"
        @test !haskey(st, "my_helper/1")                                                   # defined by the boot Prolog itself
        @test !haskey(st, "foo/1")                                                         # no C definition: no row
        @test r2_counts(rows).done >= 1 && r2_counts(rows).nmissing >= 3 &&
            r2_counts(rows).platform == 1
        ft = r2_file_table(files, rows)
        a = ft[findfirst(t -> t.rel == "boot/a.pl", ft)]
        @test a.done == 0 && a.nmissing == 2 && a.platform == 1                            # thread_self, time_file / win_only
        @test ft[findfirst(t -> t.rel == "boot/t.pl", ft)].loaded == true

        # MUTATION: registering time_file/2 moves exactly that row from missing to done
        rows2 = r2_pred_rows(scan.refs, up, union(reg, Set(["time_file/2"])), scan.defined)
        @test Dict(r.label => r.status for r in rows2)["time_file/2"] == "done"
        @test r2_counts(rows2).nmissing == r2_counts(rows).nmissing - 1

        # A REFUSED owner with the reason "absent in the pin" makes a missing row platform; another reason leaves it missing;
        # a windows/apple row stays platform (D-1147 (5)).
        ow = r2_owners_parse(
            "pred:time_file/2\tREFUSED\trefused (no step ports it): absent in the pin's configuration\n" *
            "pred:garbage_collect/0\tREFUSED\trefused by design (no step ports it): no Julia equivalent\n" *
            "pred:\$qlf_load/2\tQ1\tabsent in the pin\n"
        ).owners
        rows3 = r2_pred_rows(scan.refs, up, reg, scan.defined, ow)
        st3 = Dict(r.label => r.status for r in rows3)
        @test st3["time_file/2"] == "platform"                                             # REFUSED + absent in the pin
        @test st3["garbage_collect/0"] == "missing"                                        # REFUSED, another reason: as before
        @test st3["\$qlf_load/2"] == "missing"                                             # the reason under another owner: as before
        @test st3["win_only/1"] == "platform" && st3["exists_file/1"] == "done"            # windows / done rows unchanged
        @test r2_counts(rows3).platform == r2_counts(rows).platform + 1 &&
            r2_counts(rows3).nmissing == r2_counts(rows).nmissing - 1
        @test [r.label for r in rows3 if r.status != st[r.label]] == ["time_file/2"]       # exactly that row moved
        # the owner line of such a platform row is not STALE; a windows row's owner line still is
        @test isempty(
            r2_owner_violations(rows3, "pred:time_file/2\tREFUSED\tabsent in the pin\n")
        )
        @test !isempty(
            r2_owner_violations(rows3, "pred:win_only/1\tREFUSED\tabsent in the pin\n")
        )
        # a cfile: key carries the reason to every row of that C file
        rows4 = r2_pred_rows(
            scan.refs, up, reg, scan.defined,
            r2_owners_parse(
                "cfile:$(basename(only(r.cfile for r in rows if r.label == "time_file/2")))\tREFUSED\tabsent in the pin\n"
            ).owners
        )
        @test Dict(r.label => r.status for r in rows4)["time_file/2"] == "platform"
    end
end

@testset "r2_status: the committed upstream snapshot round-trips (the drift guard's input)" begin
    up = r2_scan_c(_R2_FIXTURE_C, "src/pl-vmi.c")
    text = r2_snapshot_text(up, "0123456789012345678901234567890123456789")
    back = r2_read_snapshot(text)
    @test !isempty(up) && !isempty(back)
    @test sort(back; by=u -> (u.kind, u.key)) == sort(unique(up); by=u -> (u.kind, u.key))
    @test startswith(text, "# swipl-devel 0123456789")
end

_r2_fixture_jl(; beta=true) = """
# $(R2_REFUSAL_EXCEPTION){T}(a, "in a comment", "X")
\"\"\"
doc mentioning $(R2_REFUSAL_EXCEPTION){T}(a, "in a docstring", "Y")
\"\"\"
function alpha(x::T) where {T}
    x > 0 || throw(
        $(R2_REFUSAL_EXCEPTION){T}(
            x,
            "a feature, \$(x)",
            "V9"
        )
    )
end
$(beta ? "beta(y) = throw($(R2_REFUSAL_EXCEPTION){Nothing}(y, \"other (with, comma)\", \"LB6\"))" : "")
function $(R2_QLF_REFUSAL_HELPER)(::Type{T}, name::String, arity::Int)::Union{} where {T}
    throw($(R2_REFUSAL_EXCEPTION){T}(mk_sym(T, Symbol(name)), "the QLF predicate \$name/\$arity", "LB3"))
end
function $(R2_FLAG_REFUSAL_HELPER)(key::T, effect::String) where {T}
    throw($(R2_REFUSAL_EXCEPTION){T}(key, effect, "R2 F1b"))
end
function pl_q1(ld)
    $(R2_QLF_REFUSAL_HELPER)(T, "\\\$qlf_versions", 6)
end
function pl_split(x)
    throw($(R2_REFUSAL_EXCEPTION){T}(x, "split
        what", "R2 first; " *
        "second part"))
end
function pl_dup(x)
    throw($(R2_REFUSAL_EXCEPTION){T}(x, "same", "S1")); throw($(R2_REFUSAL_EXCEPTION){T}(x, "same", "S2"))
end
"""

@testset "r2_status: the refusal sites (constructor by name, the QLF helper, comments and docstrings blanked)" begin
    rows = r2_refusal_rows(Dict("src/fix.jl" => _r2_fixture_jl()))
    @test !isempty(rows)
    labels = [r.label for r in rows]
    @test sort(labels) == sort([
        "a feature, \$(x)",
        "other (with, comma)",
        "QLF predicate \$qlf_versions/6",
        "same",
        "same",
        "split what"
    ])
    @test all(
        r -> r.status == "refused" && r.cat == "refusal" && r.cfile == "src/fix.jl", rows
    )
    ks = [r.key for r in rows]
    @test length(unique(ks)) == length(ks)                                           # a second identical site gets a suffix
    @test "refusal:src/fix.jl::alpha::a feature, \$(x)" in ks &&
        any(k -> startswith(k, "refusal:src/fix.jl::beta::"), ks)
    @test any(r -> r.label == "a feature, \$(x)" && occursin("step V9", r.detail), rows)
    @test "refusal:src/fix.jl::pl_dup::same #2" in ks
    # a literal split over lines (what, or a `"a; " * "b"` step) is ONE line: it must not break a TSV or Markdown row
    sp = only(r for r in rows if r.label == "split what")
    @test sp.detail == "line 25; step R2 first; second part" &&
        all(r -> !occursin(r"[\n\t]", r.label * r.detail * r.key), rows)
    # MUTATION: one site fewer, one row fewer
    @test length(r2_refusal_rows(Dict("src/fix.jl" => _r2_fixture_jl(; beta=false)))) ==
        length(rows) - 1
    @test r2_strip_jl("x = 1 # c\ny = 'a'  # d\nz = \"s # not a comment\"") ==
        "x = 1    \ny = 'a'     \nz = \"s # not a comment\""
    @test r2_call_args("f(a, g(b, c), \"x,y\")", 2) == (["a", "g(b, c)", "\"x,y\""], 20)
end

@testset "r2_status: the real tree, both sides non-empty" begin
    root = abspath(joinpath(@__DIR__, ".."))
    files = r2_boot_files(root)
    rels = [f.rel for f in files]
    @test all(
        r -> r in rels,
        [
            "boot/init.pl",
            "boot/load.pl",
            "boot/tabling.pl",
            "boot/topvars.pl",
            "library/debug.pl"
        ]
    )
    @test files[findfirst(f -> f.rel == "boot/threads.pl", files)].loaded == true
    @test all(f -> f.exists, filter(f -> f.kind == "boot", files))
    scan = r2_boot_scan(root, files)
    reg = r2_registered(values(r2_kernel_texts(root)))
    @test length(scan.refs) > 500 && !isempty(scan.defined)
    @test length(reg) > 100 && "op/3" in reg && "between/3" in reg
    @test r2_pin(root) !== nothing
    rr = r2_refusal_rows(r2_kernel_texts(root))
    # the sites left in src/ by a text search are pl-init.jl 1, os/pl-os.jl 1, pl-ntconsole.jl 1, pl-dde.jl 1 and pl-tabling.jl 1 (the
    # two of pl-fli.jl are ported); the floor only says that the scan finds them, so it goes down when a site is ported
    @test length(rr) >= 5 && any(r -> r.cfile == "src/pl-tabling.jl", rr)
    @test length(unique(r.key for r in rr)) == length(rr)
end

@testset "r2_status: flags (referenced, defined, created, refused) and VM instructions" begin
    mktempdir() do base
        _r2_fixture(base)
        open(joinpath(base, "vendor", "swipl-devel", "boot", "a.pl"), "a") do io
            write(
                io,
                ":- create_prolog_flag(made_here, 1, []).\n:- set_prolog_flag(verbose, silent).\n" *
                "q :- current_prolog_flag(bounded, B), current_prolog_flag(Var, _), B == Var.\n"
            )
        end
        fs = r2_flag_scan(base, r2_boot_files(base))
        @test Set(keys(fs.refs)) == Set(["made_here", "verbose", "bounded", "threads"])    # threads: load.pl's own `:- if` && fs.created == Set(["made_here"])
        @test fs.refs["bounded"] == ["boot/a.pl"]
    end
    defd = r2_flags_defined([
        "setPrologFlag(gd, \"verbose\", FT_ATOM, 1)\nsetPrologFlag(\n    gd, ld, \"bounded\", FT_BOOL, x)\n# setPrologFlag(gd, \"commented\", FT_BOOL, x)\n"
    ])
    @test defd == Set(["verbose", "bounded"])
    # the argv setter defines `argv` / `os_argv` (src/pl-init.jl); the function's own definition and a comment are no definition
    defd_argv = r2_flags_defined([
        "function _set_argv_prolog_flag!(gd, ld, name, v)\nend\n_set_argv_prolog_flag!(gd, ld, \"os_argv\", cmd.os_argv)\n" *
        "_set_argv_prolog_flag!(\n    gd, ld, \"argv\", cmd.appl_argv)\n# _set_argv_prolog_flag!(gd, ld, \"commented\", x)\n"
    ])
    @test defd_argv == Set(["os_argv", "argv"])
    jl = """
    function $(R2_FLAG_REFUSAL_HELPER)(key::T, effect::String) where {T}
        throw($(R2_REFUSAL_EXCEPTION){T}(key, effect, "R2 F1b"))
    end
    function setter()
        if name == "debug"
            $(R2_FLAG_REFUSAL_HELPER)(k, "debugmode")
        elseif name == "tty_control"
            val != x &&
                $(R2_FLAG_REFUSAL_HELPER)(k, "PushTty")
        end

        ci_is_flag(k) && $(R2_FLAG_REFUSAL_HELPER)(k, "ci_set_flag (pl-index.c)")
        sym_key(k) == sym_key(mk_sym(T, :autoload)) &&
            $(R2_FLAG_REFUSAL_HELPER)(k, "propagateAutoload")
    end
    """
    refusals = r2_flag_refusals(Dict("src/os/fix.jl" => jl))
    @test [(f, e) for (f, e, _, _) in refusals] ==
        [
        ("debug", "debugmode"),
        ("tty_control", "PushTty"),
        (nothing, "ci_set_flag (pl-index.c)"),
        ("autoload", "propagateAutoload")
    ]
    rows = r2_flag_rows(
        Dict(
            "verbose" => ["boot/a.pl"],
            "ghost" => ["boot/a.pl"],
            "debug" => ["boot/a.pl"],
            "made_here" => ["boot/b.pl"]
        ),
        Set(["made_here"]), Set(["verbose", "debug"]), refusals)
    st = Dict(r.key => r.status for r in rows)
    @test st["flag:verbose"] == "done" && st["flag:made_here"] == "done" &&
        st["flag:ghost"] == "missing"
    @test st["flag:debug"] == "refused" && st["flag:autoload"] == "refused" &&
        st["flag:(ci_set_flag (pl-index.c))"] == "refused"
    # MUTATION: dropping the refusal sites turns `debug` back into done (the refusal is what makes it refused)
    @test Dict(
        r.key => r.status for
        r in r2_flag_rows(Dict("debug" => ["x"]), Set{String}(), Set(["debug"]), [])
    )["flag:debug"] == "done"

    markers = r2_vmi_markers([
        "# PORT: pl-vmi.c I_ENTER\n    # PORT: pl-vmi.c A_ADD as helper\nx = 1  # PORT: pl-vmi.c NOT_ON_ITS_OWN_LINE\n"
    ])
    @test markers == Set(["I_ENTER", "A_ADD"])
    up = r2_scan_c(_R2_FIXTURE_C, "src/pl-vmi.c")
    vr = Dict(r.label => r.status for r in r2_vmi_rows(up, Set(["I_ENTER"])))
    @test vr == Dict("I_ENTER" => "done", "A_ADD" => "missing")
    @test all(
        ==("missing"),
        values(Dict(r.label => r.status for r in r2_vmi_rows(up, Set{String}())))
    )      # MUTATION: no marker, no row done

    root = abspath(joinpath(@__DIR__, ".."))
    res = r2_collect(root, r2_upstream(root))
    fl = [r for r in res.rows if r.cat == "flag"]
    # No flag setter refuses any more (the generated block of docs/architecture.md: Prolog flags, 0 refused), so the
    # real tree is pinned at exactly none; that a refusal IS seen is the fixture's check above (flag:debug, flag:autoload)
    @test length(fl) > 50 && !any(r -> r.status == "refused", fl) &&
        any(r -> r.status == "done", fl) && any(r -> r.status == "missing", fl)
    @test count(r -> r.status == "refused", fl) ==
        length(unique(r.key for r in fl if r.status == "refused"))
    vm = [r for r in res.rows if r.cat == "vmi"]
    # every VM instruction is ported (the generated block of docs/architecture.md: 233 done, 0 missing); that a missing one IS seen is
    # the fixture's check above
    @test length(vm) > 100 && all(r -> r.status == "done", vm)
    @test Dict(r.label => r.status for r in vm)["I_NOP"] == "done"
end

# ── slice 4: the snapshot guards and the owners ──────────────────────────────────────────────────────

"A one-file swipl-devel stand-in as a git repo under `base`; returns its HEAD (the fixture's pin)."
function _r2_fixture_upstream(base::AbstractString; extra::AbstractString="")
    mkpath(joinpath(base, "src"))
    write(
        joinpath(base, "src", "pl-x.c"),
        "PRED_IMPL(\"alpha\", 1, alpha, 0)\nPRED_IMPL(\"beta\", 2, beta, 0)\n$extra"
    )
    id = (
        "GIT_AUTHOR_NAME" => "t",
        "GIT_AUTHOR_EMAIL" => "t@t",
        "GIT_COMMITTER_NAME" => "t",
        "GIT_COMMITTER_EMAIL" => "t@t"
    )
    withenv(id...) do
        run(pipeline(`git -C $base init -q`; stdout=devnull, stderr=devnull))
        run(pipeline(`git -C $base add src`; stdout=devnull, stderr=devnull))
        run(pipeline(`git -C $base commit -q -m x`; stdout=devnull, stderr=devnull))
    end
    return strip(read(`git -C $base rev-parse HEAD`, String))
end

@testset "r2_status: the upstream snapshot's guards (missing, empty, pin, drift) can pass and fail" begin
    mktempdir() do d
        co = joinpath(d, "up")
        pin = _r2_fixture_upstream(co)
        root = joinpath(d, "root")
        mkpath(joinpath(root, "tools"))
        mkpath(joinpath(root, "docs"))
        write(joinpath(root, "tools", "SWIPL_VERSION"), "commit: $pin\n")
        withenv("LOGICKERNEL_UPSTREAM_SWIPL_DEVEL" => co) do
            @test startswith(only(r2_upstream_violations(root)), "R2-UPSTREAM-MISSING")             # no file
            @test basename(r2_write_snapshot(root)) == "r2_upstream.tsv"
            @test length(
                r2_read_snapshot(read(joinpath(root, "docs", "r2_upstream.tsv"), String))
            ) == 2   # non-empty side
            @test r2_upstream_violations(root) == String[]                                           # PASS: snapshot equals the pin's C
            snap = joinpath(root, "docs", "r2_upstream.tsv")
            good = read(snap, String)
            write(snap, replace(good, "beta/2" => "gamma/2"))                                        # MUTATION: one key edited
            @test startswith(only(r2_upstream_violations(root)), "R2-UPSTREAM-DRIFT")
            write(snap, "# swipl-devel $pin: header only\n")                                         # MUTATION: nothing in it
            @test any(startswith("R2-UPSTREAM-EMPTY"), r2_upstream_violations(root))
            write(snap, replace(good, pin => "0"^40))                                                # MUTATION: another pin
            @test startswith(only(r2_upstream_violations(root)), "R2-UPSTREAM-PIN")
            write(snap, good)
            @test r2_upstream_violations(root) == String[]
        end
        # without a checkout (CI) the drift check is skipped: the snapshot is the source (one-sided by design, the block is checked)
        withenv(
            "LOGICKERNEL_UPSTREAM_SWIPL_DEVEL" => joinpath(d, "nowhere"), "HOME" => d
        ) do
            snap = joinpath(root, "docs", "r2_upstream.tsv")
            write(snap, replace(read(snap, String), "beta/2" => "gamma/2"))
            @test r2_upstream_violations(root) == String[]
        end
    end
end

@testset "r2_status: owners (exact beats file keys; BAD, DUP, STALE can fire; NO OWNER counts on both sides)" begin
    row(cat, key, st, cfile="") = R2Row(cat, key, key, st, cfile, "", String[], "")
    rows = [
        row("pred", "pred:a/1", "missing", "src/pl-x.c"),
        row("pred", "pred:b/1", "missing", "src/pl-x.c"),
        row("pred", "pred:c/1", "done", "src/pl-x.c"),
        row("pred", "pred:w/1", "platform", "src/pl-w.c"),
        row("refusal", "refusal:src/pl-q.jl::f::m", "refused", "src/pl-q.jl"),
        row("flag", "flag:f", "missing"),
        row("vmi", "vmi:I_X", "missing", "src/pl-vmi.c")
    ]
    text = "# comment\n\npred:b/1\tB1\tx\ncfile:pl-x.c\tX1\n\nkfile:pl-q.jl\tQ1\nflag:f\tF1\ncfile:pl-vmi.c\tV1\n"
    (; owners, bad) = r2_owners_parse(text)
    @test isempty(bad) && length(owners) == 5
    @test r2_owner_of(rows[1], owners) == "X1" && r2_owner_of(rows[2], owners) == "B1"        # exact beats the file key
    @test r2_owner_of(rows[5], owners) == "Q1" && r2_owner_of(rows[6], owners) == "F1" &&
        r2_owner_of(rows[7], owners) == "V1"
    @test r2_owner_violations(rows, text) == String[]                                          # PASS
    @test isempty(r2_no_owner(rows, owners))                                                   # every row owned: 0 (the fixture side)
    @test [r.key for r in r2_no_owner(rows, r2_owners_parse("pred:b/1\tB1\n").owners)] ==     # a partial file: the rest print NO OWNER
        ["pred:a/1", "refusal:src/pl-q.jl::f::m", "flag:f", "vmi:I_X"]
    @test r2_owner_of(rows[3], owners) == "X1" && !r2_owes(rows[3]) && !r2_owes(rows[4])       # done and platform owe nothing
    # MUTATIONS: each violation fires, each on its own line
    @test only(r2_owner_violations(rows, text * "pred:c/1\tZ\n")) ==
        "R2-OWNER-STALE $R2_OWNERS: key pred:c/1 names no missing or refused row"
    @test startswith(
        only(r2_owner_violations(rows, text * "pred:ghost/9\tZ\n")), "R2-OWNER-STALE"
    )
    @test startswith(
        only(r2_owner_violations(rows, text * "cfile:pl-w.c\tZ\n")), "R2-OWNER-STALE"
    )   # a platform-only file
    @test startswith(
        only(r2_owner_violations(rows, text * "pred:b/1\tZ\n")), "R2-OWNER-DUP"
    )
    @test startswith(only(r2_owner_violations(rows, text * "pred:a/1\n")), "R2-OWNER-BAD")
    @test startswith(only(r2_owner_violations(rows, text * "\tZ\n")), "R2-OWNER-BAD")
    # the real tree: the seed file is clean, and NO OWNER is non-empty on the real rows (the fixture's 0 is the other side)
    root = abspath(joinpath(@__DIR__, ".."))
    res = r2_collect(root, r2_upstream(root))
    otext = read(joinpath(root, R2_OWNERS), String)
    @test r2_owner_violations(res.rows, otext) == String[]
    ow = r2_owners_parse(otext).owners
    # the owned-row floor is a RATCHET set to the current count (audit D-0621 item 3): 200 owned rows at TAB1 batch 3, against
    # 229 before it (> 200): the owner lines of the rows TB2-TB4 ported went (the tbl and idg predicates and refusals,
    # owners TB2, TB3, TB4). Both sides stay non-empty and a dead owner lookup (0 owned rows) fails. D-0083: the real-tree
    # count is internal identity; lower it only with the rows a step closed, named in that commit.
    # 2026-11-14 (D-0083 disclosure): 200 -> 165. Measured 168 owned rows on the tree of the TAB1 integration branch merged with
    # origin/main a8cb295c (main itself: 229): the branch's TB5-TB9 and TX1 work closed 62 owned rows, one row was re-keyed (+1:
    # the PL_CREATE_THREAD_LOCAL refusal of TH1 replaces the PL_CREATE_INCREMENTAL/THREAD_LOCAL one), net -61. The 62 rows:
    # 51 pl-tabling.c predicates of owner TAB1 (`$idg_*`, `$mono_*`, `$tbl_*`, e.g. `$idg_add_edge/1`, `$idg_mono_index/2`,
    # `$tbl_answer_dl/3`, `$tbl_propagate_start/1`, `$tbl_wkl_negative/1`), 4 of owner TX1 (`$transaction/2,3`, `$undo/1`,
    # `$snapshot/1`), the 4 pl-wam.jl refusals (S_TABLED, T_DELAY, the two dtbl_reset6 branches), `vmi:S_INCR_DYNAMIC` (TB6),
    # `pred:\=@=/2` (Q10, pl-variant.c) and the PL_CREATE_INCREMENTAL half of the assert_term refusal (TB6). The owner line
    # `cfile:pl-tabling.c` is gone (TABINT-PC). 165 -> 168 (the ratchet sits AT the measured count, audit D-0736 (1)):
    # re-measured with this expression on wip/tabm-diag 397efdd3 (main b29b887d merged): 168 owned rows.
    # 168 -> 163 on the TAB1 landing line (wip/tab1land 551af2b6), measured with this expression by the generator run
    # of 2026-11-15: five owner rows closed by the merged steps: `vmi:S_DET` and the setAttrDefinition attribute
    # refusal (SSU1b), writeAttVar's attributes(portray) refusal (AV10), format_predicate/2 (W5b) and expandVars'
    # ~user branch (W5c); the CONT1 row only changed its key (pl-vmi.c:7037-7038 cited) and stays owned.
    # 163 -> 162 on merging gate/small1 (main c1c104f4) into the TAB1 landing line: TRIMSTACKS ported `trim_stacks/0` (pl-setup.c:1751) and its owner row
    # `pred:trim_stacks/0 Q10` went (main: 200 -> 199); the row is owned on this line until the merge (D-0083 disclosure: derived, the floor test below measures it).
    # RT (the R2 line 057b79fe resolved against main e1185b08, audit D-0926): both sides start at main a7d89b0b's floor 199 (200 -> 199 TRIMSTACKS).
    # The TAB1 landing closed 37 owned rows (199 -> 162, above); the R2 line closed 16 (199 -> 183, below). If no row is closed by both, the sum
    # is 199 - 37 - 16 = 146. MEASURED on RT with the generator's own r2_collect (the warm daemon, tools/r2_status.jl: 841 rows, 146 owned, 43 NO OWNER):
    # exactly 146, so no row was closed by both sides, and the floor stays 146 (audit D-0736 (1)).
    # 199 after TRIMSTACKS: it ported `trim_stacks/0` (pl-setup.c:1751) and its owner row `pred:trim_stacks/0 Q10` went (200 -> 199).
    # 184 at the R2 landing line (measured with the generator's own r2_collect on the tree, D-0813): 199 on main 87a88328 minus the
    # 30 owner lines of the rows the line closed (29 pred: rows done now: $depth_limit/3, $depth_limit_except/3, $depth_limit_false/3,
    # $depth_limit_true/5, $inference_limit/2, $inference_limit_except/3, $inference_limit_false/1, $inference_limit_true/3,
    # $urgent_exception/3 (P3); $on_signal/4, $put_token/2, $set_prolog_stack/4, $suspend_findall_bag/0, current_blob/2,
    # garbage_collect_atoms/0, shell/2, thread_idle/2, trim_heap/0 (Q10); $rc_handle/1, zip_clone/2, zip_close_/2,
    # zip_file_info_/3, zipper_goto/2, zipper_open_current/3 (ZIP1); $seek_list/4, sub_atom_icasechk/3 (P2); char_type/2,
    # code_type/2 (CT1); format_time/3 (TAI1); and the refusal row get_procedure: other than GP_DEFINE, PR1) plus 15 refusal rows
    # that gained an owner (13 ZIP1 minizip refusals in pl-zip.jl, pl_on_signal4_va TH1, pl_set_prolog_stack4_va R2 F1b; the
    # set_module code-accounting row only changed its owner to REFUSED). No owner row was lost.
    # 183 after F1b (fbad7cbc), measured with the generator's own r2_collect on the tree: the owner line of the refusal row `set_stack_limit (a changed stack limit)`
    # in pl_set_prolog_stack4_va (src/pl-setup.jl, owner R2 F1b) went (184 -> 183); the Q10-42 port closed no owner row.
    # 146 -> 151 (R2-OWNERS2, audit D-0928 (3)): five refusal rows lane F (R2 stack 1) introduced had no owner: os/pl-cstack.jl sigCrashHandler and CStackSize,
    # pl-coverage.jl pc_call_site (REFUSED), pl_cov_start1_va (COV1), pl-prof.jl _prof_refuse (PROF1). MEASURED with the generator's own r2_collect on the tree: 841 rows, 151 owned, 38 NO OWNER.
    # 151 -> 147 (stack-1130b, 2026-11-30): four owned rows were ported and their owner lines went: pred:get_flag/2 and
    # pred:set_flag/2 (FL1 replay), pred:thread_exit/1 (THREAD-EXIT), the tmp_file refusal row of pl-files.jl (TMP-FILE
    # replay). MEASURED with the generator's own r2_collect: 151 on main 540ed5ce, 147 on the stack.
    # 147 -> 146 (FILESEX): one owned row was ported and its owner line `LB5-LB7` went: the predicate row
    # activate_static_extension/1 (its name starts with a dollar; library(filesex), src/pl-load.jl). MEASURED with the
    # generator's own r2_collect: 841 rows on both trees, 147 owned on base adf05556 and 146 here, 39 NO OWNER on both;
    # that row is the only owned key of the base that is not owned here, and no key is newly owned.
    # 147 -> 146 carrying TH1a onto the stack: the one owned row TH1a closes is
    # `refusal:src/pl-event.jl::PL_call_event_hook_va::the thread events` (owner TH1; th13 ports the thread events); the other TH1
    # owner lines only change their wording and stay owned (audit D-0734; pred:thread_exit/1 was already closed on the stack).
    # MEASURED with the generator's own r2_collect on the TH1-AB tree (base adf05556 plus the 15 replayed commits): 840 rows,
    # 146 owned, 39 NO OWNER.
    # 146 -> 145 with both blocks above on one tree (INTEG2-A): each takes one different owned row from base adf05556's
    # 147 (docs/r2_owners.tsv: FILESEX `pred:$activate_static_extension/1`, TH1a the PL_call_event_hook_va refusal row
    # of the second block). 145 is derived, not measured.
    # 145 -> 144 (INTEG2-B, the integ-1, ovfctx-2 and chario-r1 lines appended): one more owned row goes with its owner
    # line, the predicate row succ/2 of owner AR1 (SUCC2 registers it; docs/r2_owners.tsv). The three lines leave the
    # refusal call sites under src/ with the same text per file (85 before and after each, compared by a script), no
    # owner line besides that one goes, and no other owner key names a predicate they register. 145 - 1 = 144,
    # derived. The integ-1 line kept floor 147 in this file while removing that owner line.
    # MEASURED 144 on wip/integ-2 at 3cb5cb99 with the generator's own r2_collect (the warm daemon, tools/r2_status.jl):
    # 840 rows, 144 owned, 39 NO OWNER; this file passed 128/128 there (local warm run). The floor sits AT that count
    # (audit D-0736 (1)): 146 on the TH1-AB tree, less the FILESEX row of the INTEG2-A block and succ/2 of INTEG2-B.
    # FRAMEWATCH-1: prolog_frame_attribute/3 is registered and its DBG1 owner row is removed: 144 - 1 = 143, derived, not
    # measured (D-0083: the ratchet moves with the one owned row that closed).
    # 146 -> 153 (REPLAY-EASY, wip/replay-easy on main 88b83b5e, 2026-12-02): seven owner rows were added with the replayed ports (docs/r2_owners.tsv:
    # the CT1 refusal of collation_key/2, four REFUSED rows of the PL_register_atom family, two R2 refusals of the cyclic term_hash/variant_hash walk)
    # and none was closed. MEASURED with the generator's own r2_collect on the tree (the warm daemon): 848 rows, 153 owned, 39 NO OWNER, 0 owner violations.
    # INTEG3-2 (REPLAY-EASY's seven owner rows stacked on the integ-3 line, 143): the seven rows are added and none closes the
    # integ-3 owned rows, so 143 + 7 = 150, derived, not measured (the ratchet moves with the owned rows).
    # 153 -> 152 on the replay line (REPLAY-CYCLIC, wip/replay-cyclic, 2026-12-02): the owner row of the `_variant_arg` refusal (the digest of a cyclic
    # term, owner R2) was closed with the port of its canonical-form path (variant_hash/2, variant_sha1/2 of a cyclic term, pl-termhash.c
    # variant_hash). Derived 152 on the replay line; see the next lines for its measured count.
    # INTEG3-2: stacked on the integ-3 line (150 above), the same closed row: 150 - 1 = 149, derived, not measured.
    # 152 -> 151 on the replay line (REPLAY-CYCLIC part 2, 2026-12-02): the owner row of the `_term_hash_arg` refusal (term_hash/2 and term_hash/4 of
    # a cyclic term, owner R2) was closed with the port of the cell walk (pl-termhash.c CYCLE_CONST, pl-prims.c visited).
    # MEASURED on the replay line (REPLAY-CYCLIC, the warm daemon, generator's own r2_collect): 846 rows, 151 owned, 39 NO OWNER, 0 owner violations.
    # INTEG3-2: stacked on the integ-3 line (149 above), the same closed row: 149 - 1 = 148, derived, not measured.
    # INTEG3-J1: MEASURED 142 on wip/integ-3 at dcb882e0 (the merged stack: integ-3 plus replay-easy plus replay-cyclic) with the generator's own
    # r2_collect (the warm daemon, tools/r2_status.jl): 838 rows, 142 owned, 38 NO OWNER. The derived 148 was 6 too high: the stack closed more owner rows
    # than the derivation counted (observed in the regenerated R2 table against the stale block: RD2 8 -> 3 rows, ENC1 16 -> 15, DBG1 11 -> 10).
    # The floor sits AT the measured count (the ratchet moves with the owned rows).
    # 146 -> 121 on the AR1 line rebased onto main 88b83b5e (AR1-REBASE-2; D-0083, internal identity: a count of owed rows with an owner).
    # AR1's own change to the count, from its landing-line note: it closes 26 missing rows it owned (succ/2 and 25 A_* instructions of pl-vmi.c)
    # and 1 refusal it owned (compileSubClause!: compileArith under the optimise flag); it adds 2 owned refusals in set_arith_flag (a size for
    # the rational/integer limits, the action `float`); vmi:A_INTEGERW stays owed, its owner now REFUSED: 146 - 26 - 1 + 2 = 121. MEASURED
    # 121 on wip/ar1-r6 (AR1-J1, the generator's own r2_collect in the warm daemon: 841 rows, 121 owned, 38 NO OWNER), exactly the derived number: the
    # AR1 line alone measured 151 -> 126, the base's five lost owner lines and AR1's are different keys.
    # INTEG4-1 (the AR1 line, wip/ar1-r8, merged into the integ-3 line above, which measured 142): the AR1 comment lines above count from main's 146. Both lines
    # closed succ/2 (integ-3 through SUCC2, AR1 as its own port): one row, taken once, already inside the 142. What AR1 adds on the merged tree: it closes the 25
    # A_* vmi rows and the refusal compileSubClause!::compileArith (optimise), and adds 2 owned refusals in set_arith_flag: 142 - 25 - 1 + 2 = 118. MEASURED
    # 118 on wip/integ-4 at 00fd43eb (INTEG4-J1, the generator's own r2_collect in the warm daemon, tools/r2_status.jl: 838 rows, 118 owned, 37 NO OWNER,
    # 0 owner violations), exactly the derived number although docs/r2_owners.tsv was merged by hand: the merge lost no row. The floor sits AT the
    # measured count (audit D-0736 (1)).
    # c1 STACK (CLAFILE, 2026-12-08): 118 -> 116, DERIVED, not measured: the two owner lines pred:put/1 and pred:put/2 (owner S2a) went when
    # pl-file.jl registered them as the Edinburgh put_code/1,2 aliases (CLAFILE alone measured 144 -> 142 on its base). CI measures the stacked count.
    # THR stack (THR-A6, 2026-12-10): 116 -> 112, DERIVED 116 - 4 and MEASURED 112 with the generator's own r2_collect in the warm daemon (839 rows, 112 owned, 38 NO OWNER):
    # the four owner lines pred:message_queue_create/1, message_queue_destroy/1, thread_get_message/2 and thread_send_message/2 (owner TH1) went when THR-T6 registered them.
    # S04 stack (2026-12-18): 112 -> 95, MEASURED with the generator's own r2_collect (843 rows, 95 owned, 51 NO OWNER, 0 owner violations): the S04 ports closed owner
    # rows. The floor sits AT the measured count (audit D-0736 (1)).
    # S13N (2026-12-21): 95 -> 71, MEASURED on wip/s13n (6b6d8954e) with the generator's own r2_collect (833 rows, 71 owned, 49 NO OWNER): the ports landed
    # since S04 (git log docs/r2_owners.tsv: gmp_check_size, the engine predicates, the H_SMALLINTW family ..) closed owner rows. CI run 50734643381 failed the old floor of 95.
    # S13AL (2026-12-22): 71 -> 69, MEASURED on the S13AL tree (kill3 6f432e375) with the generator's own r2_collect in the warm daemon (831 rows, 69 owned, 49 NO OWNER,
    # 0 owner violations): the zip ports (zip_open_stream, zip_close_/2) closed owner rows, among them the refusal line of the zipper close that pl_zip_close2_va now ports.
    # CI run 50964239568 (gate/s13vs a6d66587f) failed the floor of 71. The floor sits AT the measured count.
    # S13AS-S13AU (2026-12-22): 69 -> 59, MEASURED on kill3 (S13AU tree) with the same r2_collect (821 rows, 59 owned, 49 NO OWNER, 0 owner violations): the ten
    # `refusal:src/pl-zip.jl::` owner rows went with the refusals the zip ports replaced (docs/r2_owners.tsv, 10 rows dropped). The floor sits AT the measured count.
    # QQREAD on the lineage (S13BQ): 59 -> 57, DERIVED, not measured: the two RD2 quasi-quotation refusal rows of docs/r2_owners.tsv
    # went with the refusals the reader port replaced.
    # 59 -> 58 (S13BO, stack s16): `'$cov_start'/1` is ported (the VM's Coverage hooks, src/pl-wam.jl), so its refusal row and owner line (docs/r2_owners.tsv,
    # COV1) went. DERIVED 59 - 1, TO BE MEASURED with the generator's own r2_collect.
    # MERGE S13DJ: both removals together, 59 - 2 - 1 = 56. DERIVED, TO BE MEASURED.
    # 56 -> 53 (S13SIG4): three owned refusal rows were ported and their owner lines went: sigCrashHandler, the foreign handler of
    # '$on_signal'/4 and collation_key/2's key that is no code point. DERIVED 56 - 3, TO BE MEASURED.
    # S13STRM2 (2026-12-22): 56 -> 38, DERIVED, TO BE MEASURED with the generator's own r2_collect. The R2 status block of docs/architecture.md
    # as regenerated at 0cd0e0811 lists 43 owned rows (99 missing or refused, 56 NO OWNER), so the 56 above was too high. Since then five owned
    # refusal rows went with their refusals: open/4's lock(Lock), open/4's and set_stream/2's locale(Locale), put_code and Scanrepresent in
    # ENC_ANSI (their lines in docs/r2_owners.tsv are dropped): 43 - 5 = 38.
    # MERGE S13DU: S13SIG4's three rows and S13STRM2's five are different rows: 43 - 5 - 3 = 35, DERIVED.
    # 35 -> 26: MEASURED on the merged tree, from the block the generator wrote (74 missing or refused, 48 NO OWNER), after the owner lines
    # of seven more refusals that are gone were dropped.
    # 26 -> 24: MEASURED on the merged tree (52 refused and 20 missing, 48 NO OWNER): S_THREAD_LOCAL and assert_term's
    # PL_CREATE_THREAD_LOCAL refusal went with their code.
    # 24 -> 18: MEASURED on the merged tree (46 refused and 20 missing, 48 NO OWNER): the text encodings of PL_text_recode and
    # text_error (five rows) and set_module's program_space (one) went with their code.
    # 18 -> 17: MEASURED on the merged tree (41 refused and 19 missing, 43 NO OWNER): the refusal of set_module(program_space(N)) went with its code.
    # 17 -> 14: MEASURED on the merged tree (38 refused and 19 missing, 43 NO OWNER): three TH1 refusals went with their code.
    # 14 -> 13 (S13PROFV, 2026-12-22): DERIVED, not measured: `_prof_refuse` (src/pl-prof.jl) went with its last caller, and its owner
    # line of docs/r2_owners.tsv with it.
    # 13 -> 11 (S13SUSPB, 2026-12-22): DERIVED, not measured: S13REFV removed two of LB3's three state-file refusals (loading and
    # saving a VM instruction by name); left: 4 atom-registration rows and the coverage row (REFUSED), one each of LB3, CONT1, TAB1,
    # TB5-TB9, WR2 and WRAP1.
    # 11 -> 7 (S13AGC1, 2026-12-23): DERIVED, not measured: the 4 atom-registration refusals of src/pl-fli.jl are ported and their
    # owner lines of docs/r2_owners.tsv went with them.
    # 7 -> 1: MEASURED by the generated block of docs/architecture.md (5 refused and 18 missing, 22 NO OWNER): TB5-TB9 has the one line left
    # in docs/r2_owners.tsv.
    # allow-docstring-interp: the hook matches existing R2_REFUSAL_EXCEPTION lines elsewhere in this file, not this comment
    @test !isempty(r2_no_owner(res.rows, ow)) &&
        count(r -> r2_owes(r) && !isempty(r2_owner_of(r, ow)), res.rows) >= 1
end

@testset "r2_status: the rendering (counts, per-file table, by-owner list, chart) from hand-built rows" begin
    row(cat, key, st, cfile="", refs=String[]) = R2Row(
        cat,
        key,
        replace(split(key, ':'; limit=2)[2], r"^.*::" => ""),
        st,
        cfile,
        "",
        refs,
        ""
    )
    rows = [
        row("pred", "pred:a/1", "missing", "src/pl-x.c", ["boot/a.pl"]),
        row("pred", "pred:b|c/1", "done", "src/pl-x.c", ["boot/a.pl"]),
        row("pred", "pred:w/1", "platform", "src/pl-w.c", ["boot/a.pl", "boot/t.pl"]),
        row(
            "refusal",
            "refusal:src/pl-q.jl::f::" * "a long message " ^ 4,
            "refused",
            "src/pl-q.jl"
        ),
        row("flag", "flag:f", "missing"), row("flag", "flag:g", "done"),
        row("vmi", "vmi:I_X", "missing", "src/pl-vmi.c")
    ]
    files = [
        R2File("boot/a.pl", "boot", true, "", true),
        R2File("boot/t.pl", "boot", false, "threads", true),
        R2File("boot/gone.pl", "boot", true, "", false)
    ]
    preds = [r for r in rows if r.cat == "pred"]
    owners = r2_owners_parse("pred:a/1\tA1\nkfile:pl-q.jl\tQ1\n").owners
    out = r2_render_rows(rows, files, preds, owners, "0123456789abcdef", 12)
    @test occursin("(swipl-devel `01234567`: 12 definitions)", out)
    @test occursin(
        "| predicates (C-defined, reached by the boot) | 1 | 0 | 1 | 1 | 0 |", out
    )
    @test occursin("| refusal sites | 0 | 1 | 0 | 0 | 0 |", out) &&
        occursin("| Prolog flags | 1 | 0 | 1 | 0 | 1 |", out)
    @test occursin("| VM instructions | 0 | 0 | 1 | 0 | 1 |", out) &&
        occursin("| **total** | 2 | 1 | 3 | 1 | 2 |", out)
    @test occursin("| `boot/a.pl` | loaded | 1 | 1 | 1 |", out) &&
        occursin("| `boot/t.pl` | skipped (conditional) | 0 | 0 | 1 |", out)
    @test !occursin("gone.pl", out)                                                         # a file that does not exist is not listed
    @test occursin("| A1 | 1 | 1 | 0 | `a/1` |", out) && occursin(
        "| Q1 | 1 | 0 | 1 | `refusal a long message a long message a long mes…` |", out
    )
    @test occursin("| NO OWNER | 2 | 2 | 0 | `I_X`, `flag f` |", out)                         # the last line of the owner table, NO OWNER last
    @test occursin("    bar [1, 0, 1, 1]", out) && occursin("    line [0, 1, 0, 0]", out) &&
        occursin("y-axis \"rows\" 0 --> 50", out)
    @test !any(l -> occursin('\t', l), split(out, '\n'))
    # the pipe of a name is escaped, so a row stays one table row
    @test occursin(
        "\\|",
        r2_render_rows(
            [row("pred", "pred:b|c/1", "missing", "src/pl-x.c")],
            files,
            preds,
            owners,
            "0"^40,
            1
        )
    )
    # MUTATION: giving a.pl's missing predicate no owner moves one row to NO OWNER and drops the A1 line
    out2 = r2_render_rows(
        rows, files, preds, Dict{String, Tuple{String, String}}(), "0123456789abcdef", 12
    )
    @test occursin("| **total** | 2 | 1 | 3 | 1 | 4 |", out2) && !occursin("| A1 |", out2)
end

@testset "r2_status: the committed block in docs/architecture.md is the generator's output (both sides non-empty)" begin
    root = abspath(joinpath(@__DIR__, ".."))
    text = read(joinpath(root, "docs", "architecture.md"), String)
    i = findfirst(R2_BEGIN, text)
    j = findfirst(R2_END, text)
    @test i !== nothing && j !== nothing && last(i) < first(j)
    have = strip(text[(last(i) + 1):(first(j) - 1)])
    @test !isempty(have) && occursin("| **total** |", have) &&
        occursin("xychart-beta", have)
    @test have == strip(r2_render(root))
end
