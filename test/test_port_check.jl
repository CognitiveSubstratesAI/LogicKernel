# ORIGINAL: the port-provenance gate and its fixture; no swipl-devel counterpart.
# test/test_port_check.jl — the swipl-devel mirror rule, run on LogicKernel AND proven able to fail.
#
# A FIXTURE builds a fake `swipl-devel` git repo and a kernel tree laid out as its mirror, plants one
# instance of every violation `tools/port_check.jl` exists to catch next to correct ports, and
# asserts the reported set is EXACTLY the planted set — every check fires on its case, none on a
# correct file. A clean fixture must pass, and must FAIL again after one deliberate mutation.
# allow-docstring-interp: fixture text, not a docstring (audit D-0831)
using Test, LogicKernel

include(joinpath(@__DIR__, "..", "tools", "port_check.jl"))
# At TOP LEVEL, not inside a testset: a method defined by an `include` that runs inside already-
# executing code is "too new" for that code to call (Julia 1.12+ world-age rule — measured here).
include(joinpath(@__DIR__, "..", "tools", "upstream_drift.jl"))

function _pc_git(dir, args...)
    run(
        pipeline(
            `git -C $dir -c user.email=t@t -c user.name=t $args`;
            stdout=devnull,
            stderr=devnull
        )
    )
end

"A fake upstream checkout; returns (dir, commit)."
function _pc_fake_upstream(base)
    up = joinpath(base, "swipl-devel")
    for d in ("src", "boot", "tests/core_lang")
        mkpath(joinpath(up, d))
    end
    write(
        joinpath(up, "src", "pl-fake.c"),
        """
/*  Part of a fixture
    Copyright (c)  2001-2026, Fixture University
                              Fixture Lab b.v.
*/
int
compareFoo(int a, int b)
{ return a - b; }
void
fooBar(int *v)
{ *v = 1; }
struct foo_rec
{ int a; };
#define FOO_MAX 4
typedef enum { FOO_A, FOO_B } foo_kind;
#define foo_twice(x) ((x)*2)
"""
    )
    # a generated file with no copyright notice, and the generator that carries one (R1c:
    # src/pl-umap.c and src/Unicode/prolog_syntax_map.pl)
    for f in ("pl-gen.c", "pl-gen2.c")
        write(
            joinpath(up, "src", f), "/* Generated file. Do not edit! */\nint gen_table;\n"
        )
    end
    write(
        joinpath(up, "src", "gen.pl"),
        "/*  Copyright (c)  2006-2026, Generator Lab */\ngen.\n"
    )
    for f in ("pl-nocopy.c", "pl-badcopy.c", "pl-noclass.c")
        write(
            joinpath(up, "src", f),
            "/* Copyright (c) 2020, Someone */\nint x(void) { return 0; }\n"
        )
    end
    write(joinpath(up, "boot", "tabling.pl"), "'\$tbl_add'(X) :- true.\n")
    write(joinpath(up, "tests", "core_lang", "test_fake.pl"),
        "/* Copyright (C): Fixture Tester */\n:- begin_tests(fake).\ntest(unit_a) :- true.\n:- end_tests(fake).\n"
    )
    write(joinpath(up, "tests", "core_lang", "test_shadow.pl"), "test(x) :- true.\n")
    _pc_git(up, "init", "-q")
    _pc_git(up, "add", "-A")
    _pc_git(up, "commit", "-qm", "fixture")
    sha = strip(read(`git -C $up rev-parse HEAD`, String))
    return up, String(sha)
end

_pc_write(root, rel, text) = (p=joinpath(root, rel); mkpath(dirname(p)); write(p, text))

"""
The fixture's docs: the inventory (`table` in its generated section, an empty coverage section) and
an architecture document whose "What is here now" table lists the clean src/ files and whose code
graph section is empty — `write_inventory` fills the generated sections.
"""
function _pc_inventory(root, table)
    _pc_write(
        root,
        "docs/port_inventory.md",
        "# inv\n\n$INVENTORY_BEGIN\n$table\n$INVENTORY_END\n\n$COVERAGE_BEGIN\n$COVERAGE_END\n"
    )
    _pc_write(
        root,
        "docs/architecture.md",
        """
# arch

$WHATS_HERE_HEADING

| file | what | upstream |
|---|---|---|
| `src/LogicKernel.jl` | the entry file | — |
| `src/orig.jl` | a helper | — |
| `src/pl-fake.jl` | the fake port | `src/pl-fake.c` |

## Code graph

$GRAPH_BEGIN
$GRAPH_END
"""
    )
end

"Clean ports at their mirrored paths: a code port, a design port with `as`, a ported test unit, an ORIGINAL."
function _pc_good_files(root, sha)
    _pc_write(
        root,
        "src/pl-fake.jl",
        """
# UPSTREAM: swipl-devel src/pl-fake.c @ $sha
# CLASS: code
# COPYRIGHT: Copyright (c)  2001-2026, Fixture University
# COPYRIGHT: Fixture Lab b.v.

# PORT: pl-fake.c compareFoo
\"\"\"docstring between marker and definition\"\"\"
function compareFoo(a::Int, b::Int)::Int
    return a - b
end

# PORT: pl-fake.c fooBar
fooBar!(v::Vector{Int}) = push!(v, 1)

# PORT: pl-fake.c foo_rec
mutable struct foo_rec{T} <: Number
    a::T
end

# PORT: pl-fake.c FOO_MAX
"a ported constant, docstring between marker and definition"
const FOO_MAX = 4

# PORT: pl-fake.c foo_kind
"a ported enum, with a base type"
@enum foo_kind::UInt8 FOO_A FOO_B

# PORT: pl-fake.c foo_twice
"a ported C macro, as a Julia macro"
macro foo_twice(x)
    return :(2 * \$(esc(x)))
end
"""
    )
    _pc_write(
        root,
        "boot/tabling.jl",
        """
# UPSTREAM: swipl-devel boot/tabling.pl @ $sha
# CLASS: design

# PORT: tabling.pl \$tbl_add as tbl_add
tbl_add(x) = x
"""
    )
    _pc_write(
        root,
        "test/core_lang/test_fake.jl",
        """
# UPSTREAM: swipl-devel tests/core_lang/test_fake.pl @ $sha
# CLASS: code
# COPYRIGHT: Copyright (C): Fixture Tester
using Test
@testset "fake" begin
    # PORT: test_fake.pl unit_a
    @testset "unit_a" begin
        @test true
    end
end
"""
    )
    _pc_write(
        root,
        "src/LogicKernel.jl",
        """
# ORIGINAL: fixture — the module entry file.
include("orig.jl")
include("pl-fake.jl")
"""
    )
    _pc_write(
        root,
        "src/orig.jl",
        """
# ORIGINAL: fixture — no upstream counterpart.
helper(x) = compareFoo(x, 0)
const NOT_A_MARKER = \"\"\"
# PORT: pl-fake.c compareFoo
\"\"\"
"""
    )
end

# the NEW_AT_TARGET rows whose marker (file, name, upstream base name) is in the scanned files: the one extractor
_pc_marked_rows(files, rows) = [
    (k.file, k.name) for k in rows if any(
        f ->
            f.rel == k.file &&
            any(
                m -> m.name == k.name && m.upstream_base == basename(k.upstream),
                f.markers
            ),
        files
    )
]

_pc_codes(vs) = sort!([
    let p = split(v)
        (p[1], basename(rstrip(split(p[2], ":")[1], '/')))
    end for v in vs
])

@testset "port_check" begin
    @testset "LogicKernel follows the swipl-devel mirror rule" begin
        r = port_check(joinpath(@__DIR__, ".."))
        @test !isempty(r.files)                         # a scan of nothing proves nothing
        isempty(r.violations) ||
            foreach(v -> println(stderr, "  port_check: ", v), r.violations)
        @test isempty(r.violations)
        # where the upstream names were looked up, exactly the listed names whose marker is in the tree are reported as new
        # (the table has rows only while a sync runs; the fixture rows of the NEW_AT_TARGET testset below make both sides non-empty)
        if "swipl-devel" in r.existence_checked
            @test length(r.new_at_target) == length(_pc_marked_rows(r.files, NEW_AT_TARGET))
        end
        isempty(r.existence_checked) &&
            @info "port_check: no upstream checkout here — structure and inventory checked, upstream existence NOT (checked on local runs with ~/dev-zone/swipl-devel)"
        # M1: with every checkout the headers name, the coverage block WAS compared — not skipped
        if issubset(["swipl-bench", "swipl-devel"], r.existence_checked)
            @test r.coverage_checked
        else
            @info "port_check: the coverage block is present and non-empty, NOT recomputed (it needs every upstream checkout)"
        end
    end

    mktempdir() do base
        up, sha = _pc_fake_upstream(base)
        dirs = Dict("swipl-devel" => up)

        @testset "fixture: reports exactly the planted violations" begin
            root = joinpath(base, "planted")
            _pc_good_files(root, sha)
            open(joinpath(root, "src/pl-fake.jl"), "a") do io
                write(
                    io,
                    """

          # PORT: pl-fake.c compareFoo
          notCompareFoo(x) = 3

          # PORT: pl-fake.c noSuchFn
          noSuchFn() = 1

          # PORT: pl-other.c fooBar
          fooBar(x) = x

          # PORT: pl-fake.c compareFoo
          # DIVERGES:
          compareFoo(x) = 2

          # PORT: pl-fake.c compareFoo
          # DIVERGES: waits for V1, which the inventory marks DONE
          compareFoo(x::Float64) = 4

          # PORT: broken

          # PORT: pl-fake.c fooBar
          """
                )
            end
            _pc_write(root, "src/nohead.jl", "f(x) = x\n")
            _pc_write(
                root,
                "src/pl-wrongname.jl",
                "# UPSTREAM: swipl-devel src/pl-fake.c @ $sha\n# CLASS: design\n"
            )
            _pc_write(root, "src/pl-orig.jl", "# ORIGINAL: named like a port\n")
            _pc_write(
                root,
                "src/orig2.jl",
                "# ORIGINAL: has a port in it\n# PORT: pl-fake.c compareFoo\ncompareFoo(x) = x\n"
            )
            _pc_write(root, "src/orig3.jl", "# ORIGINAL:\n")
            _pc_write(
                root,
                "src/orig4.jl",
                "# ORIGINAL: stray divergence\n# DIVERGES: from nothing\ng(x) = x\n"
            )
            _pc_write(
                root,
                "src/pl-nocopy.jl",
                "# UPSTREAM: swipl-devel src/pl-nocopy.c @ $sha\n# CLASS: code\n"
            )
            _pc_write(
                root,
                "src/pl-badcopy.jl",
                "# UPSTREAM: swipl-devel src/pl-badcopy.c @ $sha\n# CLASS: code\n# COPYRIGHT: Copyright (c) 1999, Nobody\n"
            )
            _pc_write(
                root,
                "src/pl-gen.jl",
                "# UPSTREAM: swipl-devel src/pl-gen.c @ $sha\n# UPSTREAM: swipl-devel src/gen.pl @ $sha\n# CLASS: code\n# COPYRIGHT: Copyright (c)  2006-2026, Generator Lab\n"
            )
            _pc_write(
                root,
                "src/pl-gen2.jl",
                "# UPSTREAM: swipl-devel src/pl-gen2.c @ $sha\n# UPSTREAM: swipl-devel src/gen.pl @ $sha\n# CLASS: code\n# COPYRIGHT: Copyright (c) 1999, Nobody\n"
            )
            _pc_write(
                root,
                "src/pl-gone.jl",
                "# UPSTREAM: swipl-devel src/pl-gone.c @ $sha\n# CLASS: design\n"
            )
            _pc_write(
                root,
                "src/pl-badsha.jl",
                "# UPSTREAM: swipl-devel src/pl-badsha.c @ deadbeef\n# CLASS: design\n"
            )
            _pc_write(
                root,
                "src/unknownrepo.jl",
                "# UPSTREAM: notarepo src/unknownrepo.c @ $sha\n# CLASS: design\n"
            )
            _pc_write(
                root,
                "src/pl-noclass.jl",
                "# UPSTREAM: swipl-devel src/pl-noclass.c @ $sha\n"
            )
            _pc_write(
                root,
                "src/both.jl",
                "# ORIGINAL: confused\n# UPSTREAM: swipl-devel src/pl-fake.c @ $sha\n"
            )
            _pc_write(
                root,
                "src/terms/inner.jl",
                "# ORIGINAL: in a directory swipl-devel's src/ does not have\n"
            )
            _pc_write(
                root,
                "test/conformance/test_x.jl",
                "# ORIGINAL: in a tests area swipl-devel does not have\n"
            )
            _pc_write(root, "boot/orig.jl", "# ORIGINAL: boot/ holds ports only\n")
            _pc_write(
                root,
                "bench/mine/x.jl",
                "# ORIGINAL: in a bench directory swipl-bench does not have\n"
            )
            _pc_write(
                root,
                "test/core_lang/test_shadow.jl",
                "# ORIGINAL: shadows an upstream test file\n"
            )
            _pc_inventory(root, "| stale | row |")
            open(joinpath(root, "docs", "port_inventory.md"), "a") do io
                write(io, "\n| **V1** a plan step — ✅ **DONE 2026-01-01** | x |\n")
            end

            r = port_check(root; upstream_dirs=dirs)
            @test r.existence_checked == ["swipl-devel"]
            expected = sort!([
                ("HEADER-MISSING", "nohead.jl"), ("PATH-MISMATCH", "pl-wrongname.jl"),
                ("DEF-MISMATCH", "pl-fake.jl"), ("UPSTREAM-NAME-MISSING", "pl-fake.jl"),
                ("MARKER-FILE-UNKNOWN", "pl-fake.jl"), ("DIVERGES-NO-REASON", "pl-fake.jl"),
                ("MARKER-ORPHAN", "pl-fake.jl"), ("MARKER-MALFORMED", "pl-fake.jl"),
                ("ORIGINAL-PORT-NAME", "pl-orig.jl"), ("ORIGINAL-HAS-PORT", "orig2.jl"),
                ("ORIGINAL-NO-REASON", "orig3.jl"), ("DIVERGES-ORPHAN", "orig4.jl"),
                ("COPYRIGHT-ABSENT", "pl-nocopy.jl"),
                ("COPYRIGHT-MISMATCH", "pl-badcopy.jl"),
                ("COPYRIGHT-MISMATCH", "pl-gen2.jl"),
                ("UPSTREAM-FILE-MISSING", "pl-gone.jl"), ("COMMIT-MISSING", "pl-badsha.jl"),
                ("UNKNOWN-REPO", "unknownrepo.jl"), ("PATH-MISMATCH", "unknownrepo.jl"),
                ("CLASS-MISSING", "pl-noclass.jl"), ("HEADER-BOTH", "both.jl"),
                ("DIR-NOT-UPSTREAM", "terms"), ("DIR-NOT-UPSTREAM", "conformance"),
                ("DIR-NOT-UPSTREAM", "mine"),
                ("ORIGINAL-PORT-NAME", "orig.jl"),
                ("ORIGINAL-SHADOWS-UPSTREAM", "test_shadow.jl"),
                ("INVENTORY-DRIFT", "port_inventory.md"), ("MARKER-STALE", "pl-fake.jl")
            ])
            # M1's code-map checks have their own fixture below; here the planted set is the rest
            m1 = r"^(COVERAGE|CODE-GRAPH|WHATS-HERE|ARCHITECTURE)-"
            got = filter(c -> !occursin(m1, c[1]), _pc_codes(r.violations))
            got == expected || foreach(v -> println(stderr, "  got: ", v), r.violations)
            @test got == expected
        end

        @testset "fixture: a clean mirror passes, and one mutation fails it" begin
            root = joinpath(base, "clean")
            _pc_good_files(root, sha)
            _pc_inventory(root, "")
            write_inventory(root; upstream_dirs=dirs)
            r = port_check(root; upstream_dirs=dirs)
            r.violations == String[] ||
                foreach(v -> println(stderr, "  clean: ", v), r.violations)
            @test isempty(r.violations)
            @test length(r.files) == 5
            # THE PIN (user, 2026-10-11): with a pin file, every swipl-devel header cites the
            # pinned commit — the fixture's own passes; another commit is a violation in each of
            # the swipl-devel ports; and DURING A SYNC the previous pin is allowed too
            mkpath(joinpath(root, "tools"))
            pinfile = joinpath(root, "tools", "SWIPL_VERSION")
            full = readchomp(`git -C $(dirs["swipl-devel"]) rev-parse $sha`)
            write(pinfile, "version: 1.0.0\ncommit: $full\n")
            @test isempty(port_check(root; upstream_dirs=dirs).violations)
            write(pinfile, "version: 1.0.0\ncommit: $("f"^40)\n")
            moved = _pc_codes(port_check(root; upstream_dirs=dirs).violations)
            @test !isempty(moved) && all(c -> c[1] == "PIN-MISMATCH", moved)
            write(pinfile, "version: 1.0.0\ncommit: $("f"^40)\nsync-from: $full\n")
            @test isempty(port_check(root; upstream_dirs=dirs).violations)
            # port_check runs the packages' pins (D-1644 item 4): one wrong header under packages/ is its violation
            write(pinfile, "version: 1.0.0\ncommit: $full\nfoo: $("a"^40)\n")
            _pc_write(
                root,
                "packages/foo/a.jl",
                "# UPSTREAM: swipl-devel packages/foo/a.c @ $("b"^12)\n# CLASS: design\n"
            )
            # port_check scans packages/ too: the inventory above was written before a.jl, and the fixture's checkout has no submodule
            @test _pc_codes(port_check(root; upstream_dirs=dirs).violations) == [
                ("INVENTORY-DRIFT", "port_inventory.md"),
                ("PACKAGE-COMMIT-MISMATCH", "a.jl"),
                ("PACKAGE-SUBMODULE-MISSING", "a.jl")
            ]
            rm(joinpath(root, "packages"); recursive=true)
            rm(pinfile)
            inv = read(joinpath(root, "docs/port_inventory.md"), String)
            @test occursin("`src/pl-fake.jl` | 6 |", inv)      # struct, const, enum, macro count
            @test occursin("`boot/tabling.jl` | 1 |", inv)
            @test occursin("`test/core_lang/test_fake.jl` | 1 |", inv)   # a ported TEST unit
            p = joinpath(root, "src/pl-fake.jl")
            write(
                p,
                replace(read(p, String), "function compareFoo(" => "function compare_foo(")
            )
            # the rename also drops the code graph's edge (orig.jl uses `compareFoo`)
            @test _pc_codes(port_check(root; upstream_dirs=dirs).violations) ==
                [("CODE-GRAPH-DRIFT", "architecture.md"), ("DEF-MISMATCH", "pl-fake.jl")]
        end

        # S13NOCOPY: an upstream file with no notice is SAID to have none, and that is verified. The base is
        # the clean mirror with boot/tabling.jl (boot/tabling.pl carries no notice) made a code port; every
        # case is that with ONE edit.
        @testset "`# UPSTREAM NOTICE: none in …` is verified against the upstream file" begin
            line(p, l="the package's") = "# UPSTREAM NOTICE: none in $p (licence: $l)"
            tab = "# UPSTREAM: swipl-devel boot/tabling.pl @ $sha"
            gen = "# UPSTREAM: swipl-devel src/pl-gen.c @ $sha"
            own = line("boot/tabling.pl")
            function noticecase(name, head...; rel="boot/tabling.jl")
                root = joinpath(base, "notice_" * name)
                _pc_good_files(root, sha)
                _pc_inventory(root, "")
                p = joinpath(root, rel)
                text = read(p, String)
                i = first(findfirst("\n\n", text))
                write(p, join(head, "\n") * text[i:end])
                write_inventory(root; upstream_dirs=dirs)
                r = port_check(root; upstream_dirs=dirs)
                return _pc_codes(r.violations)
            end
            # each form of statement alone, and prose that is none of them
            for s in ("COPYRIGHT 2001 Someone", "SPDX-License-Identifier: MIT",
                "see the LICENCE",
                "\"THE BEER-WARE LICENSE\"", "(c) 2001", "© 2001", "in the public domain",
                "All rights reserved."
            )
                @test occursin(RX_UPSTREAM_HAS_NOTICE, s)
            end
            @test !occursin(RX_UPSTREAM_HAS_NOTICE, "case (c): the author's licensee")
            code = "# CLASS: code"
            at = c -> [(c, "tabling.jl")]
            @test noticecase("pass", tab, code, own) == []
            @test noticecase(
                "pass_path", tab, code, line("boot/tabling.pl", "src/gen.pl")
            ) == []
            @test noticecase("pass_two", tab, gen, code, own, line("src/pl-gen.c")) == []
            @test noticecase("noline", tab, code) == at("COPYRIGHT-ABSENT")
            @test noticecase("onemissing", tab, gen, code, own) == at("NOTICE-MISSING")
            @test noticecase("uncited", tab, code, own, line("src/pl-gen.c")) ==
                at("NOTICE-UNKNOWN")
            @test noticecase("wildcard", tab, code, line("boot/*")) ==
                sort!([
                ("NOTICE-MISSING", "tabling.jl"), ("NOTICE-UNKNOWN", "tabling.jl")
            ])
            @test noticecase(
                "licence", tab, code, line("boot/tabling.pl", "boot/LICENSE")
            ) ==
                at("NOTICE-LICENCE-MISSING")
            @test noticecase("bare", tab, code, own, "# UPSTREAM NOTICE: none") ==
                at("MARKER-MALFORMED")
            @test noticecase(
                "both", tab, code, own, "# COPYRIGHT: Copyright (c) 1999, Nobody"
            ) == sort!([
                ("COPYRIGHT-MISMATCH", "tabling.jl"), ("NOTICE-AND-COPYRIGHT", "tabling.jl")
            ])
            # src/pl-fake.c carries a copyright notice: saying it has none is the fault
            @test noticecase(
                "false",
                "# UPSTREAM: swipl-devel src/pl-fake.c @ $sha", code, line("src/pl-fake.c");
                rel="src/pl-fake.jl"
            ) == [("NOTICE-FALSE", "pl-fake.jl")]
        end

        # AUDIT D-0609: an ORIGINAL file that mixes several upstream files names them (`# UPSTREAM-PARTS:`),
        # one line each, and keeps its PORT markers. Every case below is the clean mirror plus ONE file,
        # and its verdict goes through the ONE extractor (`_pc_codes`) on both sides: the pass cases
        # must be clean WITH markers and parts read (so a clean verdict is not an empty scan), each fail
        # case is the pass case with ONE edit and names exactly that violation.
        @testset "an ORIGINAL mix names its upstream files (UPSTREAM-PARTS)" begin
            fake_part = "# UPSTREAM-PARTS: swipl-devel src/pl-fake.c @ $sha"
            tbl_part = "# UPSTREAM-PARTS: swipl-devel boot/tabling.pl @ $sha"
            orig = "# ORIGINAL: fixture — a mix of two upstream files."
            # pl-fake.c carries a copyright notice, so a file with it as a part carries these (F2)
            cr1 = "# COPYRIGHT: Copyright (c)  2001-2026, Fixture University"
            cr2 = "# COPYRIGHT: Fixture Lab b.v."
            fake_marker = "# PORT: pl-fake.c fooBar as partsFooBar\npartsFooBar() = 1\n"
            tbl_marker = "# PORT: tabling.pl \$tbl_add as partsTblAdd\npartsTblAdd() = 2\n"
            # markers for the bad parts below, so that PARTS-UNUSED does not join their verdict
            gone_marker = "# PORT: pl-gone.c goneFn as partsGone\npartsGone() = 3\n"
            nope_marker = "# PORT: x.c xFn as partsX\npartsX() = 4\n"
            function mixcase(
                name; head=[orig, cr1, cr2, fake_part, tbl_part],
                body=[fake_marker, tbl_marker],
                rel="src/parts.jl", upcol="—", pin=nothing
            )
                root = joinpath(base, "parts_" * name)
                _pc_good_files(root, sha)
                _pc_inventory(root, "")
                arch = joinpath(root, "docs/architecture.md")
                write(
                    arch,
                    replace(
                        read(arch, String),
                        "| `src/orig.jl` | a helper | — |" => "| `src/orig.jl` | a helper | — |\n| `$rel` | a mix | $upcol |"
                    )
                )
                _pc_write(root, rel, join(head, "\n") * "\n\n" * join(body, "\n") * "\n")
                write_inventory(root; upstream_dirs=dirs)
                if pin !== nothing
                    mkpath(joinpath(root, "tools"))
                    write(
                        joinpath(root, "tools", "SWIPL_VERSION"),
                        "version: 1.0.0\ncommit: $pin\n"
                    )
                end
                r = port_check(root; upstream_dirs=dirs)
                f = only(filter(f -> f.rel == rel, r.files))
                return _pc_codes(r.violations), f
            end
            # PASS: the clean mirror plus a valid mix, markers and parts read
            got, f = mixcase("pass")
            @test length(f.markers) == 2 && length(f.parts) == 2 && f.original
            @test got == []
            # the path check and CLASS-MISSING are skipped for a parts file (condition d): a junk CLASS: is clean
            got, f = mixcase(
                "pass_class"; head=[orig, "# CLASS: code", cr1, cr2, fake_part, tbl_part]
            )
            @test length(f.markers) == 2 && f.class == "code" && length(f.copyright) == 2
            @test got == []
            # F2 of the PORTCHK review: the copyright check is PER PART. A COPYRIGHT line that is in no
            # part is COPYRIGHT-MISMATCH (this case was clean while the check was skipped)
            got, f = mixcase(
                "copyright_wrong";
                head=[orig, cr1, cr2, "# COPYRIGHT: Copyright (c) 1999, Nobody", fake_part,
                    tbl_part]
            )
            @test length(f.markers) == 2 && length(f.copyright) == 3
            @test got == [("COPYRIGHT-MISMATCH", "parts.jl")]
            # ... a part with a notice and NO COPYRIGHT line is COPYRIGHT-ABSENT: the relabel of a one-file
            # port (`# ORIGINAL:` + one UPSTREAM-PARTS line) no longer skips the copyright check
            got, f = mixcase("relabel"; head=[orig, fake_part, tbl_part])
            @test length(f.markers) == 2 && length(f.parts) == 2 && isempty(f.copyright)
            @test got == [("COPYRIGHT-ABSENT", "parts.jl")]
            got, f = mixcase("relabel1"; head=[orig, fake_part], body=[fake_marker])
            @test length(f.markers) == 1 && length(f.parts) == 1 && isempty(f.copyright)
            @test got == [("COPYRIGHT-ABSENT", "parts.jl")]
            # PASS: parts that carry no notice at all (libtai: public domain) need no COPYRIGHT line
            got, f = mixcase("nocopy_parts"; head=[orig, tbl_part], body=[tbl_marker])
            @test length(f.markers) == 1 && length(f.parts) == 1 && isempty(f.copyright)
            @test got == []
            # F3: an UPSTREAM-PARTS line no PORT marker cites (a stale header after a rename)
            got, f = mixcase("partsunused"; body=[fake_marker])
            @test length(f.markers) == 1 && length(f.parts) == 2
            @test got == [("PARTS-UNUSED", "parts.jl")]
            # FAIL (a): a marker naming a file the header does not list
            got, f = mixcase("unlisted"; head=[orig, cr1, cr2, fake_part])
            @test length(f.markers) == 2 && length(f.parts) == 1
            @test got == [("MARKER-FILE-UNKNOWN", "parts.jl")]
            # FAIL (a): a marker name that is not in the listed file at the pin
            got, f = mixcase(
                "noname"; body=[replace(fake_marker, "fooBar" => "noSuchFn"), tbl_marker]
            )
            @test length(f.markers) == 2 && length(f.parts) == 2
            @test got == [("UPSTREAM-NAME-MISSING", "parts.jl")]
            # FAIL (c): markers and no UPSTREAM-PARTS line: refused as before
            got, f = mixcase("noparts"; head=[orig])
            @test length(f.markers) == 2 && isempty(f.parts)
            @test got == [("ORIGINAL-HAS-PORT", "parts.jl")]
            # FAIL (c): UPSTREAM-PARTS together with UPSTREAM (no ORIGINAL: the file is checked as the port
            # it claims to be, at the path of its first upstream file)
            got, f = mixcase(
                "both";
                head=["# UPSTREAM: swipl-devel src/pl-fake.c @ $sha", "# CLASS: code",
                    "# COPYRIGHT: Copyright (c)  2001-2026, Fixture University",
                    "# COPYRIGHT: Fixture Lab b.v.", fake_part],
                body=[fake_marker], upcol="`src/pl-fake.c`"
            )
            @test length(f.markers) == 1 && length(f.parts) == 1 && length(f.upstreams) == 1
            @test got == [("HEADER-BOTH", "parts.jl"), ("PATH-MISMATCH", "parts.jl")]
            # FAIL (b): the name checks stay in force for a parts file
            got, f = mixcase("portname"; rel="src/pl-partsname.jl")
            @test length(f.markers) == 2 && length(f.parts) == 2
            @test got == [("ORIGINAL-PORT-NAME", "pl-partsname.jl")]
            got, f = mixcase("shadow"; rel="test/core_lang/test_shadow.jl")
            @test length(f.markers) == 2 && length(f.parts) == 2
            @test got == [("ORIGINAL-SHADOWS-UPSTREAM", "test_shadow.jl")]
            # FAIL (e): the other checks apply unchanged: a wrong definition after a marker, a malformed
            # line, a part that is not at the commit, a marker with no definition
            got, f = mixcase(
                "defmismatch";
                body=[
                    replace(fake_marker, "partsFooBar() = 1" => "partsOther() = 1"),
                    tbl_marker
                ]
            )
            @test length(f.markers) == 2 && got == [("DEF-MISMATCH", "parts.jl")]
            got, f = mixcase(
                "malformed";
                head=[
                    orig, cr1, cr2, fake_part, tbl_part,
                    "# UPSTREAM-PARTS: swipl-devel src/pl-fake.c"
                ]
            )
            @test length(f.markers) == 2 && length(f.parts) == 2
            @test got == [("MARKER-MALFORMED", "parts.jl")]
            got, f = mixcase(
                "gone";
                head=[
                    orig,
                    cr1,
                    cr2,
                    fake_part,
                    tbl_part,
                    "# UPSTREAM-PARTS: swipl-devel src/pl-gone.c @ $sha"
                ],
                body=[fake_marker, tbl_marker, gone_marker]
            )
            @test length(f.markers) == 3 && length(f.parts) == 3
            @test got == [("UPSTREAM-FILE-MISSING", "parts.jl")]
            got, f = mixcase(
                "orphan";
                body=[fake_marker, "# PORT: tabling.pl \$tbl_add as partsTblAdd\n"]
            )
            @test length(f.markers) == 2 && got == [("MARKER-ORPHAN", "parts.jl")]
            # FAIL (e), F1 of the diff read: the pin, repo and commit checks iterate the PARTS lines.
            # A parts line citing a real commit that is not the pin (a dangling commit object on the
            # fixture's tree: it exists, HEAD does not move), an unknown repo, a missing commit.
            full = readchomp(`git -C $(dirs["swipl-devel"]) rev-parse $sha`)
            tree = readchomp(`git -C $(dirs["swipl-devel"]) rev-parse $(sha * "^{tree}")`)
            # commit-tree needs an identity and the CI runner carries none: give this one its own.
            other = withenv(
                "GIT_AUTHOR_NAME" => "lk-fixture",
                "GIT_AUTHOR_EMAIL" => "lk-fixture@example.invalid",
                "GIT_COMMITTER_NAME" => "lk-fixture",
                "GIT_COMMITTER_EMAIL" => "lk-fixture@example.invalid"
            ) do
                readchomp(
                    `git -C $(dirs["swipl-devel"]) commit-tree $tree -p $full -m other`
                )
            end
            @test other != full
            got, f = mixcase("pin_ok"; pin=full)
            @test length(f.markers) == 2 && length(f.parts) == 2
            @test got == []
            got, f = mixcase(
                "pin_wrong";
                head=[orig, cr1, cr2, fake_part, tbl_part,
                    "# UPSTREAM-PARTS: swipl-devel src/pl-fake.c @ $other"],
                pin=full
            )
            @test length(f.markers) == 2 && length(f.parts) == 3
            @test got == [("PIN-MISMATCH", "parts.jl")]
            got, f = mixcase(
                "unknown_repo";
                head=[orig, cr1, cr2, fake_part, tbl_part,
                    "# UPSTREAM-PARTS: nope x.c @ $sha"],
                body=[fake_marker, tbl_marker, nope_marker]
            )
            @test length(f.markers) == 3 && length(f.parts) == 3
            @test got == [("UNKNOWN-REPO", "parts.jl")]
            got, f = mixcase(
                "commit_missing";
                head=[orig, cr1, cr2, fake_part, tbl_part,
                    "# UPSTREAM-PARTS: swipl-devel src/pl-fake.c @ 0123456"]
            )
            @test length(f.markers) == 2 && length(f.parts) == 3
            @test got == [("COMMIT-MISSING", "parts.jl")]
        end

        @testset "M1: the generated code map is held to its generators" begin
            root = joinpath(base, "m1")
            _pc_good_files(root, sha)
            _pc_inventory(root, "")
            write_inventory(root; upstream_dirs=dirs)
            inv = joinpath(root, "docs/port_inventory.md")
            arch = joinpath(root, "docs/architecture.md")
            codes(; kw...) =
                _pc_codes(port_check(root; upstream_dirs=dirs, kw...).violations)
            # run `f` with `from` replaced by `to` (once, asserted) in `path`; restore the file
            function with_edit(f, path, from, to)
                t = read(path, String)
                @assert count(from, t) == 1 "fixture edit: $(repr(from)) is not in $path once"
                write(path, replace(t, from => to))
                try
                    return f()
                finally
                    write(path, t)
                end
            end
            r = port_check(root; upstream_dirs=dirs)
            @test isempty(r.violations) && r.coverage_checked
            # what the generators wrote — both sides non-empty
            @test occursin(
                "| swipl-devel `src/pl-fake.c` | `$sha` | 2 | 2 | 0 | src/pl-fake.jl |",
                read(inv, String)
            )                                                   # compareFoo, fooBar of 2
            @test occursin("`src/pl-fake.jl` | 6 | 0 |", read(inv, String))
            @test occursin("    orig --> pl_fake", read(arch, String))
            row = "| 2 | 2 | 0 | src/pl-fake.jl |"
            # a stale coverage block; without a checkout it is not recomputed, but must be there
            with_edit(inv, row, "| 1 | 2 | 0 | src/pl-fake.jl |") do
                @test codes() == [("COVERAGE-DRIFT", "port_inventory.md")]
                @test isempty(
                    port_check(root; upstream_dirs=Dict{String, String}()).violations
                )
            end
            cov = _section(read(inv, String), COVERAGE_BEGIN, COVERAGE_END)
            with_edit(inv, cov, "") do
                @test codes() == [("COVERAGE-EMPTY", "port_inventory.md")]
                @test _pc_codes(
                    port_check(root; upstream_dirs=Dict{String, String}()).violations
                ) == [("COVERAGE-EMPTY", "port_inventory.md")]
            end
            with_edit(inv, COVERAGE_BEGIN, "") do
                @test codes() == [("COVERAGE-MISSING", "port_inventory.md")]
            end
            # a stale code graph; an EMPTY generator, also against an empty block
            with_edit(arch, "    orig --> pl_fake\n", "") do
                @test codes() == [("CODE-GRAPH-DRIFT", "architecture.md")]
            end
            lk = joinpath(root, "src/LogicKernel.jl")
            with_edit(lk, "include(\"orig.jl\")\ninclude(\"pl-fake.jl\")\n", "") do
                @test codes() == [("CODE-GRAPH-EMPTY", "generator")]
                g = _section(read(arch, String), GRAPH_BEGIN, GRAPH_END)
                with_edit(arch, g, "") do               # empty == empty must not pass
                    @test codes() == [("CODE-GRAPH-EMPTY", "generator")]
                end
            end
            # the hand-kept table: a file missing, a file that does not exist, a wrong upstream
            orow = "| `src/orig.jl` | a helper | — |\n"
            with_edit(arch, orow, "") do
                @test codes() == [("WHATS-HERE-MISSING", "architecture.md")]
            end
            with_edit(arch, orow, orow * "| `src/nope.jl` | gone | — |\n") do
                @test codes() == [("WHATS-HERE-UNKNOWN", "architecture.md")]
            end
            with_edit(arch, "`src/pl-fake.c` |", "`src/pl-other.c` |") do       # a wrong file
                @test codes() == [("WHATS-HERE-UPSTREAM", "architecture.md")]
            end
            with_edit(arch, "`src/pl-fake.c` |", "`src/pl-fake.c`, `src/pl-extra.c` |") do
                @test codes() == [("WHATS-HERE-UPSTREAM", "architecture.md")]   # one too many
            end
            with_edit(arch, "| `src/pl-fake.c` |\n", "| — |\n") do     # a header left unnamed
                @test codes() == [("WHATS-HERE-UPSTREAM", "architecture.md")]
            end
            @test codes(; architecture="docs/nope.md") ==
                [("ARCHITECTURE-MISSING", "nope.md")]
        end

        @testset "upstream_drift: commits since the recorded one, and coverage" begin
            root = joinpath(base, "drift")
            _pc_good_files(root, sha)
            _pc_inventory(root, "")
            write_inventory(root; upstream_dirs=dirs)
            rows0 = upstream_drift(root; upstream_dirs=dirs)
            r0 = only(filter(r -> r.path == "src/pl-fake.c", rows0))
            @test isempty(r0.commits_since)
            @test r0.upstream_names == ["compareFoo", "fooBar"]
            @test r0.ported == ["compareFoo", "fooBar"]
            open(joinpath(up, "src", "pl-fake.c"), "a") do io
                write(io, "int\nnewFn(void)\n{ return 0; }\n")
            end
            _pc_git(up, "commit", "-qam", "upstream adds newFn")
            r1 = only(
                filter(
                    r -> r.path == "src/pl-fake.c", upstream_drift(root; upstream_dirs=dirs)
                )
            )
            @test length(r1.commits_since) == 1 &&
                occursin("upstream adds newFn", r1.commits_since[1])
            @test r1.upstream_names == ["compareFoo", "fooBar", "newFn"]
            @test r1.ported == ["compareFoo", "fooBar"]            # 2 of 3: newFn is the work list
            rt = only(filter(r -> r.path == "boot/tabling.pl", rows0))
            @test rt.upstream_names == ["\$tbl_add"] && rt.ported == ["\$tbl_add"]

            # not ported: unreachable upstream — listed at the commit where nothing uses it, and
            # reported the moment upstream does
            open(joinpath(up, "src", "pl-fake.c"), "a") do io
                write(io, "#define FAKE_TRY(x) (x)\n")
            end
            _pc_git(up, "commit", "-qam", "upstream adds FAKE_TRY")
            sha2 = strip(read(`git -C $up rev-parse HEAD`, String))[1:12]
            open(joinpath(root, "docs", "port_inventory.md"), "a") do io
                write(
                    io,
                    "\n$UNREACHABLE_BEGIN -->\n| file | name | commit | why |\n|---|---|---|---|\n" *
                    "| swipl-devel `src/pl-fake.c` | `FAKE_TRY` | `$sha2` | never used |\n$UNREACHABLE_END\n"
                )
            end
            rows = unreachable_rows(
                read(joinpath(root, "docs", "port_inventory.md"), String)
            )
            @test length(rows) == 1 && rows[1].name == "FAKE_TRY" && rows[1].commit == sha2
            @test [u for (_, u) in unreachable_drift(root; upstream_dirs=dirs)] == [Int[]]
            open(joinpath(up, "src", "pl-fake.c"), "a") do io
                write(io, "int\nuseTry(void)\n{ return FAKE_TRY(1); }\n")
            end
            _pc_git(up, "commit", "-qam", "upstream uses FAKE_TRY")
            d = only(unreachable_drift(root; upstream_dirs=dirs))
            @test length(d[2]) == 1                                  # reported, at its one use
            @test isempty(
                only(unreachable_drift(root; upstream_dirs=dirs, at_head=false))[2]
            )
        end

        @testset "unreachable_uses: a definition is not a use" begin
            @test unreachable_uses("#define X(a) a\n  y = X(2);\nXY(3)\n", "X") == [2]
            @test unreachable_uses("#define VMI(n) n\nVMI(I_CUT)\n", "VMI") == [2]  # a macro used at column 0
            @test unreachable_uses("static int\nf(int a)\n{ return f(a-1); }\n", "f") == [3]
            @test unreachable_uses("", "X") == Int[]
        end

        @testset "c_lines_in_comment: strings, character literals, // and block comments" begin
            lines = [
                "int a; /* opens",                  # 1: starts outside
                "  prose(x) inside",                # 2: starts inside
                "  closes */ int b;",               # 3: starts inside
                "char *s = \"/* not a comment\";",    # 4: a string holds the opener
                "char c = '\"'; /* a quote char */",   # 5: the quote char opens no string
                "// line comment /* not a block",   # 6
                "int d;",                           # 7: still outside
                "// continued \\",                  # 8: a trailing backslash continues it
                "/* inside the continued comment, never closed",   # 9: so this opens nothing
                "int e;",                           # 10: still outside
                "/* really opens",                  # 11
                "int f;"                           # 12: inside
            ]
            @test c_lines_in_comment(lines) ==
                [
                false,
                true,
                true,
                false,
                false,
                false,
                false,
                false,
                false,
                false,
                false,
                true
            ]
        end

        @testset "upstream_names skips prose inside block comments; pred_impls reads PRED_IMPL" begin
            ctext = """
/* freeze(Goal) is prose, so are
unify(a, b) and
PRED_IMPL("\$prose", 1, prose_c, 0)
*/
int
realFn(void)
{ return 0; }
PRED_IMPL("\$freeze", 1, freeze, 0)
PRED_IMPL("=\\\\=", 2, neq, PL_FA_ISO)
"""
            @test upstream_names("src/pl-x.c", ctext) == ["\$freeze", "=\\\\=", "realFn"]
            @test pred_impls(ctext) == [("\$freeze", 1, "freeze"), ("=\\\\=", 2, "neq")]
        end

        @testset "coverage_credits: a C-name marker is credited when its body is real work and registered" begin
            up2, _ = _pc_fake_upstream(joinpath(base, "credits"))
            write(
                joinpath(up2, "src", "pl-preds.c"),
                """
/* a double entry:
dbl(Goal) is prose here, and dbl is the C name of the predicate below */
PRED_IMPL("\$dbl", 1, dbl, 0)
PRED_IMPL("real_pred", 1, real_c, 0)
PRED_IMPL("refused_pred", 1, refused_c, 0)
PRED_IMPL("guarded_pred", 1, guarded_c, 0)
PRED_IMPL("shell_pred", 1, shell_c, 0)
PRED_IMPL("shell_ok_pred", 1, shell_ok_c, 0)
PRED_IMPL("unreg_pred", 1, unreg_c, 0)
PRED_IMPL("two_pred", 1, two_c1, 0)
PRED_IMPL("two_pred", 2, two_c2, 0)
PRED_IMPL("nobody_pred", 1, nobody_c, 0)
"""
            )
            _pc_git(up2, "add", "-A")
            _pc_git(up2, "commit", "-qm", "preds")
            sha2 = String(strip(read(`git -C $up2 rev-parse HEAD`, String)))
            root2 = joinpath(base, "kernel2")
            hdr = "# UPSTREAM: swipl-devel src/pl-preds.c @ $sha2\n# CLASS: code\n"
            fn(name, body) = "function $name(ld, t, ac, ctx)\n    v = PL_get_atom_ex(ld, t)\n    v === nothing && return FFALSE\n$body\nend\n"
            function kernel(; two2)
                _pc_write(
                    root2,
                    "src/pl-preds.jl",
                    hdr * """
const PL_predicates_from_preds = (
    PL_extension("\\\$dbl", 1, pl_dbl1_va, 0),
    PL_extension("real_pred", 1, pl_real1_va, 0),
    PL_extension("refused_pred", 1, pl_refused1_va, 0),
    PL_extension("guarded_pred", 1, pl_guarded1_va, 0),
    PL_extension("shell_pred", 1, pl_shell1_va, 0),
    PL_extension("two_pred", 1, pl_two1_va, 0),
    PL_extension("two_pred", 2, pl_two2_va, 0),
    PL_extension("nobody_pred", 1, pl_nobody1_va, 0),
)
function _refused(::Type{T}) where {T}
    throw(NotPortedError{T}(:x, "why", "id"))
end
# PORT: pl-preds.c dbl as pl_dbl1_va
$(fn("pl_dbl1_va", "    ld.x = v\n    return FTRUE"))
# PORT: pl-preds.c real_c as pl_real1_va
$(fn("pl_real1_va", "    ld.x = v\n    return FTRUE"))
# PORT: pl-preds.c refused_c as pl_refused1_va
$(fn("pl_refused1_va", "    _refused(Int)"))
# PORT: pl-preds.c guarded_c as pl_guarded1_va
$(fn("pl_guarded1_va", "    if v == 1\n        return FTRUE\n    end\n    _refused(Int)"))
# PORT: pl-preds.c shell_c as pl_shell1_va
$(fn("pl_shell1_va", "    return FTRUE"))
# PORT: pl-preds.c unreg_c as pl_unreg1_va
$(fn("pl_unreg1_va", "    ld.x = v\n    return FTRUE"))
# PORT: pl-preds.c two_c1 as pl_two1_va
$(fn("pl_two1_va", "    ld.x = v\n    return FTRUE"))
$(two2 ? "# PORT: pl-preds.c two_c2 as pl_two2_va\n" * fn("pl_two2_va", "    ld.y = v\n    return FTRUE") : "")
# PORT: pl-preds.c nobody_c as pl_nobody1_va
# a comment, then something that is not the marker's function:
helper_nobody() = 1
"""
                )
                _pc_write(
                    root2,
                    "src/pl-preds2.jl",
                    hdr * """
const PL_predicates_from_preds2 = (PL_extension("shell_ok_pred", 1, pl_shell_ok1_va, 0),)
# PORT: pl-preds.c shell_ok_c as pl_shell_ok1_va
function pl_shell_ok1_va(ld, t, ac, ctx)
    return FFALSE
end
"""
                )
                vs = String[]
                files = [
                    read_source(root2, rel, vs) for
                    rel in ("src/pl-preds.jl", "src/pl-preds2.jl")
                ]
                @test isempty(vs)
                return only(coverage_credits(files, Dict("swipl-devel" => up2)))
            end
            r = kernel(; two2=false)
            @test r.names ==
                Set(["\$dbl", "real_pred", "refused_pred", "guarded_pred", "shell_pred",
                "shell_ok_pred", "unreg_pred", "two_pred", "nobody_pred"])
            @test "dbl" ∉ r.names                                     # the prose line is not a function
            @test haskey(r.ported, "\$dbl") && haskey(r.ported, "real_pred")   # the double entry is ONE entry
            @test !haskey(r.ported, "dbl")
            @test !haskey(r.ported, "refused_pred")                   # every path that does not fail refuses
            @test haskey(r.ported, "guarded_pred")                    # a path that does not refuse exists: credited
            @test !haskey(r.ported, "shell_pred")                     # a constant result beside refusals
            @test haskey(r.ported, "shell_ok_pred")                   # a constant result in a file with none
            @test !haskey(r.ported, "unreg_pred")                     # not registered to the marker's function
            @test !haskey(r.ported, "two_pred")                       # /1 ported, /2 not: not every arity
            @test !haskey(r.ported, "nobody_pred")                    # no definition follows the marker
            r2 = kernel(; two2=true)
            @test haskey(r2.ported, "two_pred")                       # every arity covered
            @test sort!(collect(keys(r2.ported))) ==
                ["\$dbl", "guarded_pred", "real_pred", "shell_ok_pred", "two_pred"]
        end
    end

    @testset "the VM inventory's `declared` column follows the pl-vmi.c PORT markers" begin
        row(n, k) = "| `$n` | 1 | — | N | $k |"
        doc(rows...) =
            "x\n$VM_INVENTORY_BEGIN -->\n| instruction | pl-vmi.c | operands | needed by | kernel |\n|---|---|---|---|---|\n" *
            join(rows, "\n") * "\n$VM_INVENTORY_END\n"
        two = doc(row("H_ATOM", "declared"), row("H_NIL", ""))
        @test vm_inventory_violations(two, Set(["H_ATOM"]), "inv") == String[]
        # a pl-vmi.c helper or macro (a run-loop label, `h_const`) is no row: it does not count
        @test vm_inventory_violations(two, Set(["H_ATOM", "h_const"]), "inv") == String[]
        @test _pc_codes(vm_inventory_violations(two, Set(["H_ATOM", "H_NIL"]), "inv")) ==
            [("VM-INVENTORY-DRIFT", "inv")]                     # ported, row left blank
        @test _pc_codes(vm_inventory_violations(two, Set{String}(), "inv")) ==
            [("VM-INVENTORY-DRIFT", "inv")]                     # declared, never ported
        @test _pc_codes(vm_inventory_violations("x\n", Set(["H_ATOM"]), "inv")) ==
            [("VM-INVENTORY-MISSING", "inv")]
        @test vm_inventory_violations("x\n", Set{String}(), "inv") == String[]
        @test _pc_codes(vm_inventory_violations(doc(), Set{String}(), "inv")) ==
            [("VM-INVENTORY-MISSING", "inv")]                   # a section that parses to nothing

        # On LogicKernel itself: both sides NON-EMPTY, and one blanked row is caught BY `port_check`
        # (so the check is wired in, not only correct).
        root = joinpath(@__DIR__, "..")
        text = read(joinpath(root, "docs/port_inventory.md"), String)
        ported = Set(
            m.name for f in port_check(root).files for
            m in f.markers if m.upstream_base == "pl-vmi.c"
        )
        vm = _vm_inventory(text)
        @test vm !== nothing && vm.rows == 233                  # every VMI() of pl-vmi.c
        @test !isempty(ported) && vm.declared == intersect(ported, vm.names)
        @test "h_const" in ported && !("h_const" in vm.names)  # the run loop's helpers are marked
        blanked = replace(
            text,
            "| `H_NIL` | 528 | — | NQP | declared |" => "| `H_NIL` | 528 | — | NQP |  |"
        )
        @test blanked != text
        mktempdir() do d
            inv = joinpath(d, "port_inventory.md")
            write(inv, blanked)
            @test _pc_codes(port_check(root; inventory=inv).violations) ==
                [("VM-INVENTORY-DRIFT", "port_inventory.md")]
        end
    end

    @testset "a definition in a branch of `@static if` is a definition" begin
        src = """
        @static if Sys.iswindows()
            # PORT: a.c f
            f() = 1
        elseif Sys.isapple()
            "doc"
            @pce function g()
            end
        else
            const H = 1
        end
        """
        @test last.(definitions(src, "f.jl")) == ["f", "g", "H"]
        @test last.(definitions("if x\n@static if y\nh() = 1\nend\nend\n", "f.jl")) == ["h"]
        @test last.(
            definitions("abstract type A end\n\"d\"\nabstract type B <: A end\n", "f.jl")
        ) == ["A", "B"]
    end

    @testset "a `@label` inside a function is a definition; outside one it is not" begin
        src = """
        function run(x)
            @goto H_ATOM
            # PORT: pl-vmi.c H_ATOM
            @label H_ATOM
            y = x
            # PORT: pl-vmi.c h_const
            @label h_const
            return y
        end
        """
        @test definitions(src, "f.jl") == [(1, "run"), (4, "H_ATOM"), (7, "h_const")]
        # …and through a docstring, as the run loop is written (the definition at the docstring's
        # line, as for every documented definition)
        @test definitions("\"doc\"\n" * src, "f.jl") ==
            [(1, "run"), (5, "H_ATOM"), (8, "h_const")]
        @test definitions("x = 1\n", "f.jl") == Tuple{Int, String}[]
        # a label in a `begin` block at top level is no definition (it is in no function)
        @test definitions("begin\n    @label L\nend\n", "f.jl") == Tuple{Int, String}[]
    end

    @testset "a package that stands ahead of its recorded commit is read there" begin
        pin, ahead = PACKAGE_AHEAD["xpce"]
        u = UpstreamRef("swipl-devel", "packages/xpce/src/x.c", pin[1:12])
        at(pins) = upstream_location(Dict("swipl-devel" => "d"), pins, u)[2]
        @test at(Dict("xpce" => pin)) == ahead
        @test at(Dict("xpce" => "a"^40)) == "a"^40     # the pin has moved: the difference is over
        other = UpstreamRef("swipl-devel", "packages/clib/x.c", pin[1:12])
        @test upstream_location(Dict("swipl-devel" => "d"), Dict("clib" => pin), other)[2] ==
            pin
    end

    @testset "expected_path mirrors the upstream path" begin
        @test expected_path("swipl-devel", "src/pl-prims.c") == "src/pl-prims.jl"
        @test expected_path("swipl-devel", "boot/tabling.pl") == "boot/tabling.jl"
        @test expected_path("swipl-devel", "tests/core_lang/test_bips.pl") ==
            "test/core_lang/test_bips.jl"
        @test expected_path("scryer-prolog", "src/lib/tabling.pl") ==
            "scryer-prolog/src/lib/tabling.jl"
        # swipl-devel's bench/ SUBMODULE is its own repo, mounted where swipl-devel mounts it
        @test expected_path("swipl-bench", "programs/derive.pl") ==
            "bench/programs/derive.jl"
    end

    # THE SPLIT-FILE RULE (D-0649): a C file too large for one Julia file is ported over LISTED kernel files. Three levels:
    # the table itself, `port_path_ok` on names, and `port_check` on a fixture tree (verdict level, the mutation battery's
    # target). Every row has both sides non-empty and goes through ONE extractor (`_pc_pm`, `_pc_codes`).
    @testset "a split port: the LISTED parts of pl-gc.c may hold it, nothing else" begin
        parts = SPLIT_PORTS["swipl-devel src/pl-gc.c"]
        @test !isempty(parts) && allunique(parts)
        # the table is pinned by name: a part dropped or added shows here (D-0649: LISTED, never matched)
        @test collect(parts) == [
            "src/pl-gccompact.jl", "src/pl-gcdriver.jl", "src/pl-gcmark.jl",
            "src/pl-gcsweep.jl", "src/pl-gctrail.jl", "src/pl-gcwalk.jl"
        ]
        # no pattern in the table: every key is "<repo> <path>", every part a plain src/*.jl name
        for (k, ps) in SPLIT_PORTS
            @test length(split(k, " ")) == 2
            for p in ps
                @test !occursin(r"[*?\[\]{}]", p) && endswith(p, ".jl")
                # a part lies where its upstream lies: src/ for src/, packages/<p>/ for that package
                top = match(r"^\S+ (packages/[^/]+/|src/)", k)
                @test top !== nothing && startswith(p, top[1])
            end
        end
        @test port_path_ok("src/pl-gc.jl", "swipl-devel", "src/pl-gc.c")           # the mirrored path stays right
        for part in parts
            @test port_path_ok(part, "swipl-devel", "src/pl-gc.c")
            @test part != expected_path("swipl-devel", "src/pl-gc.c")
        end
        @test !port_path_ok("src/pl-gcother.jl", "swipl-devel", "src/pl-gc.c")     # a misnamed port is still a mismatch
        # a name that only a pattern such as `src/pl-gc*.jl` would match stays a mismatch (the glob is FORBIDDEN)
        @test startswith("src/pl-gcextra.jl", "src/pl-gc") &&
            endswith("src/pl-gcextra.jl", ".jl")
        @test !port_path_ok("src/pl-gcextra.jl", "swipl-devel", "src/pl-gc.c")
        @test !port_path_ok("src/pl-gc-extra.jl", "swipl-devel", "src/pl-gc.c")
        @test !port_path_ok("src/pl-gcdriver.jl", "swipl-devel", "src/pl-attvar.c")  # a part of another file's port
        @test !port_path_ok("src/pl-gcdriver.jl", "swipl-devel", "src/pl-gc.h")    # the listing is per upstream path
        @test !port_path_ok("src/pl-gcdriver.jl", "scryer-prolog", "src/pl-gc.c")  # and per repo
    end

    @testset "a split port through port_check: listed passes, unlisted and glob-only names are PATH-MISMATCH" begin
        _pc_pm(r) = [c[2] for c in _pc_codes(r.violations) if c[1] == "PATH-MISMATCH"]
        mktempdir() do base
            up = joinpath(base, "swipl-devel")
            mkpath(joinpath(up, "src"))
            for f in ("pl-gc.c", "pl-attvar.c")
                write(
                    joinpath(up, "src", f),
                    "/* Copyright (c) 2020, Someone */\nint x(void) { return 0; }\n"
                )
            end
            _pc_git(up, "init", "-q")
            _pc_git(up, "add", "-A")
            _pc_git(up, "commit", "-qm", "fixture")
            sha = strip(read(`git -C $up rev-parse HEAD`, String))
            dirs = Dict("swipl-devel" => up)
            hdr(c) = "# UPSTREAM: swipl-devel src/$c @ $sha\n# CLASS: design\n"
            listed = collect(SPLIT_PORTS["swipl-devel src/pl-gc.c"])
            unlisted = ["src/pl-gcextra.jl", "src/pl-gcother.jl"]      # the first one matches `src/pl-gc*.jl`
            root = joinpath(base, "kernel")
            for rel in [["src/pl-gc.jl"]; listed; unlisted]
                _pc_write(root, rel, hdr("pl-gc.c"))
            end
            _pc_write(root, "src/pl-gcother2.jl", hdr("pl-attvar.c"))  # a listed-looking name, another upstream
            _pc_inventory(root, "")
            r = port_check(root; upstream_dirs=dirs)
            scanned = Set(f.rel for f in r.files)
            # both sides non-empty: every file of the rows was SCANNED, and some name was refused
            @test all(rel -> rel in scanned, [["src/pl-gc.jl"]; listed; unlisted])
            @test !isempty(_pc_pm(r))
            # (a) the mirrored path and the six listed parts pass; (b) the unlisted names, the glob-only name and a
            # name under another upstream's port are exactly what is refused
            @test _pc_pm(r) == sort!(basename.([unlisted; "src/pl-gcother2.jl"]))
            # the same fixture without the unlisted files is clean of PATH-MISMATCH (the rows above are the files)
            for rel in [unlisted; "src/pl-gcother2.jl"]
                rm(joinpath(root, rel))
            end
            r2 = port_check(root; upstream_dirs=dirs)
            @test length(r2.files) >= 7 && isempty(_pc_pm(r2))
            # a listed part under the wrong upstream is refused (the listing is per upstream path)
            _pc_write(root, "src/pl-gcdriver.jl", hdr("pl-attvar.c"))
            @test _pc_pm(port_check(root; upstream_dirs=dirs)) == ["pl-gcdriver.jl"]
            # (c) a listed part that is no kernel file: pl-gc.c's six parts all exist in this tree, so nothing dangles
            # (the row of pl-gc.c alone: the fixture tree holds no part of the table's other upstream files)
            gcrow = Dict(
                "swipl-devel src/pl-gc.c" => SPLIT_PORTS["swipl-devel src/pl-gc.c"]
            )
            @test isempty(split_parts_dangling(root; table=gcrow))
            # the whole table against the real tree
            @test isempty(split_parts_dangling(joinpath(@__DIR__, "..")))
            rm(joinpath(root, "src", "pl-gcmark.jl"))
            @test split_parts_dangling(root; table=gcrow) ==
                ["swipl-devel src/pl-gc.c -> src/pl-gcmark.jl"]
            @test split_parts_dangling(
                root; table=Dict("swipl-devel src/pl-gc.c" => ("src/pl-gcdriver.jl",))
            ) == String[]
        end
    end

    # THE NAMES NEW AT THE TARGET (NEW_AT_TARGET, audit D-1520 (1)): markers whose names the pin's upstream file lacks.
    # Every row is verdict level on a fixture tree with the REAL table through the default (so no swipl-devel checkout of
    # this machine is needed); the fixture uses two rows picked BY NAME, so no row of the table is assumed by position,
    # and its verdict goes through ONE extractor (`verdict`) on both sides.
    @testset "NEW_AT_TARGET: the listed (file, name, upstream path) may miss at the pin, nothing else; a contradicted row fails" begin
        # tools/SYNC_TARGET is there exactly while a sync runs, and the table has no rows without it: a pin move that leaves
        # either behind shows here
        @test isfile(joinpath(@__DIR__, "..", "tools", "SYNC_TARGET")) ==
            !isempty(NEW_AT_TARGET)
        target8 = "af9e2e7e"
        saved = copy(NEW_AT_TARGET)
        # the fixture's rows, in the table itself for this testset: the default (`new_names === nothing`) is what is judged
        append!(
            empty!(NEW_AT_TARGET),
            NewAtTarget[
                (file=f, name=n, upstream=u, new_at=target8, reason="new at the target") for
                (f, n, u) in (
                    ("src/pl-incl.jl", "VARIANT_BIT", "src/pl-data.h"),
                    ("src/pl-incl.jl", "TAGEX_MASK", "src/pl-data.h"),
                    ("src/os/pl-table.jl", "htable_advance_kvs", "src/os/pl-table.c"),
                    ("src/pl-hash.jl", "MurmurHashWide", "src/pl-hash.c"),
                    ("packages/yaml/yaml4pl.jl", "emit_event", "packages/yaml/yaml4pl.c")
                )
            ]
        )
        mktempdir() do root                             # the reader: no file, one line, no line, two lines
            @test sync_target(root) === nothing
            file = joinpath(root, "tools", "SYNC_TARGET")
            line = "commit: " * "0123456789"^4 * "\n"
            _pc_write(root, "tools/SYNC_TARGET", "# x\n" * line)
            @test sync_target(root) == "0123456789"^4
            for bad in ("", "commit: af9e2e7e\n", line * line)
                write(file, bad)
                @test_throws ErrorException sync_target(root)
            end
        end
        row(name) = only(filter(k -> k.name == name, NEW_AT_TARGET))
        mktempdir() do base
            up = joinpath(base, "swipl-devel")
            for f in
                ("src/pl-incl.h", "src/pl-data.h", "src/os/pl-table.c", "src/pl-inline.h")
                _pc_write(up, f, "int still_here;\n")
            end
            _pc_git(up, "init", "-q")
            _pc_git(up, "add", "-A")
            _pc_git(up, "commit", "-qm", "fixture")
            sha = String(strip(read(`git -C $up rev-parse HEAD`, String)))
            # a second commit whose pl-data.h has the name: the tree that cites it has a contradicted row
            _pc_write(up, "src/pl-data.h", "int still_here;\n#define VARIANT_BIT 1\n")
            _pc_git(up, "add", "-A")
            _pc_git(up, "commit", "-qm", "the name is there")
            sha_has = String(strip(read(`git -C $up rev-parse HEAD`, String)))
            dirs = Dict("swipl-devel" => up)
            hdr(path, at=sha) = "# UPSTREAM: swipl-devel $path @ $at\n# CLASS: design\n"
            mark(file, name) = "# PORT: $file $name\n$name() = 1\n"
            m_var = mark("pl-data.h", "VARIANT_BIT")
            m_tab = mark("pl-table.c", "htable_advance_kvs")
            # `kernel`: with src/pl-inline.jl the fixture is the kernel's own tree to port_check, so the default rows apply
            function tree(
                label; kernel=true, incl=[m_var], incl_at=sha, tab=[m_tab], other=nothing
            )
                root = joinpath(base, label)
                kernel && _pc_write(root, "src/pl-inline.jl", hdr("src/pl-inline.h"))
                _pc_write(
                    root,
                    "src/pl-incl.jl",
                    # first header line = the mirrored path (pl-incl.h); the second is the one the markers cite
                    "# UPSTREAM: swipl-devel src/pl-incl.h @ $sha\n" *
                    "# UPSTREAM: swipl-devel src/pl-data.h @ $incl_at\n# CLASS: design\n\n" *
                    join(incl, "\n")
                )
                tab === nothing ||
                    _pc_write(
                        root,
                        "src/os/pl-table.jl",
                        hdr("src/os/pl-table.c") * "\n" * join(tab, "\n")
                    )
                other === nothing ||
                    _pc_write(
                        root,
                        "src/parts.jl",
                        "# ORIGINAL: fixture\n# UPSTREAM-PARTS: swipl-devel src/os/pl-table.c @ $sha\n\n" *
                        other
                    )
                return root
            end
            function verdict(root; upstream_dirs=dirs, kw...)
                res = port_check(root; upstream_dirs=upstream_dirs, kw...)
                # the fixture carries no docs/ and its upstream has no snapshot of the real tree's directories: those
                # three verdicts, and only those, are set aside
                vs = filter(
                    v ->
                        !occursin(
                            r"^(INVENTORY|ARCHITECTURE)-MISSING |^SNAPSHOT-STALE ", v
                        ),
                    res.violations
                )
                return _pc_codes(vs), _pc_codes(res.new_at_target), res
            end
            both = [("NEW-AT-TARGET", "pl-incl.jl"), ("NEW-AT-TARGET", "pl-table.jl")]

            # ROW 1: listed and missing at the pin: no violation, two NEW-AT-TARGET lines; the other rows have no
            # marker in this tree and stay inert
            got, hits, r = verdict(tree("listed"))
            @test r.existence_checked == ["swipl-devel"]
            @test sum(f -> length(f.markers), r.files) == 2     # both sides non-empty
            @test got == []
            @test length(r.new_at_target) ==
                length(_pc_marked_rows(r.files, NEW_AT_TARGET)) == 2
            @test hits == both
            @test all(l -> occursin("NEW at $target8", l), r.new_at_target)
            # with no checkout the name is not looked up: the rows count neither as new nor as stale
            got, hits, r = verdict(tree("nocheckout"); upstream_dirs=Dict{String, String}())
            @test isempty(r.existence_checked) && sum(f -> length(f.markers), r.files) == 2
            @test got == [] && hits == []
            # the default rows are the kernel tree's only: elsewhere both names are missing, and no row is stale
            got, hits, _ = verdict(tree("notkernel"; kernel=false))
            @test got == [
                ("UPSTREAM-NAME-MISSING", "pl-incl.jl"),
                ("UPSTREAM-NAME-MISSING", "pl-table.jl")
            ]
            @test hits == []

            # ROW 2: a third missing name fails: in a listed file (the match is not by file alone), and a LISTED name in
            # another file that cites the SAME upstream path (the match is not by name, nor by name and path, alone)
            got, hits, _ = verdict(
                tree(
                    "third"; incl=[m_var, mark("pl-data.h", "M_THIRD_GONE")],
                    other=mark("pl-table.c", "htable_advance_kvs")
                )
            )
            @test got == [
                ("UPSTREAM-NAME-MISSING", "parts.jl"),
                ("UPSTREAM-NAME-MISSING", "pl-incl.jl")
            ]
            @test hits == both

            # ROW 3: a row the pin contradicts fails. (a) the name IS in the upstream file the header cites
            got, hits, _ = verdict(tree("present"; incl_at=sha_has))
            @test got == [("NEW-AT-TARGET-STALE", "pl-incl.jl")]
            @test hits == [("NEW-AT-TARGET", "pl-table.jl")]
            # (b) no header line names the row's upstream PATH (same basename): the row is stale and covers nothing
            moved = NewAtTarget[
                merge(row("VARIANT_BIT"), (upstream="src/os/pl-data.h",)),
                row("htable_advance_kvs")
            ]
            got, hits, _ = verdict(tree("otherpath"); new_names=moved)
            @test got == [
                ("NEW-AT-TARGET-STALE", "pl-incl.jl"),
                ("UPSTREAM-NAME-MISSING", "pl-incl.jl")
            ]
            @test hits == [("NEW-AT-TARGET", "pl-table.jl")]

            # ROW 4: a row without its marker is INERT, whatever the pin has (nothing is exempted, nothing is hidden):
            # (a) another marker of the same file stays, with and without a checkout
            gone = tree("nomarker"; incl=[mark("pl-data.h", "still_here")])
            got, hits, _ = verdict(gone)
            @test got == [] && hits == [("NEW-AT-TARGET", "pl-table.jl")]
            got, hits, _ = verdict(gone; upstream_dirs=Dict{String, String}())
            @test got == [] && hits == []
            # (b) the name is at the pin but has no marker
            got, hits, _ = verdict(
                tree(
                    "nomarker_present";
                    incl=[mark("pl-data.h", "still_here")],
                    incl_at=sha_has
                )
            )
            @test got == [] && hits == [("NEW-AT-TARGET", "pl-table.jl")]
            # (c) the whole kernel file of a row is gone
            got, hits, _ = verdict(tree("nofile"; tab=nothing))
            @test got == [] && hits == [("NEW-AT-TARGET", "pl-incl.jl")]

            # ROW 5: an inert row exempts NOTHING and hides NOTHING (audit D-1522 (1)(ii)). A marker whose name is missing
            # at the pin and is not listed stays UPSTREAM-NAME-MISSING while the rows of its own file and upstream path
            # (their markers are not in the tree) sit beside it: (a) pl-incl.jl: VARIANT_BIT and its ten siblings have no
            # marker here; (b) pl-table.jl: htable_advance_kvs has no marker here
            got, hits, r = verdict(
                tree("inert_incl"; incl=[mark("pl-data.h", "M_THIRD_GONE")])
            )
            @test sum(f -> length(f.markers), r.files) == 2     # both sides non-empty
            @test length(r.new_at_target) ==
                length(_pc_marked_rows(r.files, NEW_AT_TARGET)) == 1
            @test got == [("UPSTREAM-NAME-MISSING", "pl-incl.jl")]
            @test hits == [("NEW-AT-TARGET", "pl-table.jl")]
            got, hits, r = verdict(
                tree("inert_tab"; tab=[mark("pl-table.c", "M_OTHER_GONE")])
            )
            @test sum(f -> length(f.markers), r.files) == 2
            @test length(r.new_at_target) ==
                length(_pc_marked_rows(r.files, NEW_AT_TARGET)) == 1
            @test got == [("UPSTREAM-NAME-MISSING", "pl-table.jl")]
            @test hits == [("NEW-AT-TARGET", "pl-incl.jl")]

            # ROW 6: a row is satisfied by ITS OWN marker only (audit D-1524 (5), mutant TN12): another marker of the same
            # upstream file (the same base name, another name) does not act for it. pl-incl.jl cites pl-incl.h only: no
            # header line names src/pl-data.h, so a row whose marker is in the file is NEW-AT-TARGET-STALE, and a row
            # without its marker is inert. (a) the file has only marker B (still_here): row VARIANT_BIT stays inert, the
            # verdict is MARKER-FILE-UNKNOWN alone; (b) the file has marker A (VARIANT_BIT): its row acts and is stale
            nohdr(label, incl) = begin
                root = tree(label)
                _pc_write(
                    root,
                    "src/pl-incl.jl",
                    "# UPSTREAM: swipl-devel src/pl-incl.h @ $sha\n# CLASS: design\n\n" *
                    join(incl, "\n")
                )
                root
            end
            got, hits, r = verdict(nohdr("only_b", [mark("pl-data.h", "still_here")]))
            @test sum(f -> length(f.markers), r.files) == 2     # both sides non-empty
            @test length(r.new_at_target) ==
                length(_pc_marked_rows(r.files, NEW_AT_TARGET)) == 1
            @test got == [("MARKER-FILE-UNKNOWN", "pl-incl.jl")]
            @test hits == [("NEW-AT-TARGET", "pl-table.jl")]
            got, hits, r = verdict(nohdr("has_a", [mark("pl-data.h", "VARIANT_BIT")]))
            @test sum(f -> length(f.markers), r.files) == 2
            @test length(_pc_marked_rows(r.files, NEW_AT_TARGET)) == 2
            @test got == [
                ("MARKER-FILE-UNKNOWN", "pl-incl.jl"), ("NEW-AT-TARGET-STALE", "pl-incl.jl")
            ]
        end
        append!(empty!(NEW_AT_TARGET), saved)
    end
end

# LogicKernel's own list: non-empty, and every name on it unreachable at the commit it records.
@testset "LogicKernel's not-ported-because-unreachable list" begin
    root = joinpath(@__DIR__, "..")
    rows = unreachable_rows(read(joinpath(root, "docs", "port_inventory.md"), String))
    @test any(r -> r.name == "TRY_CLAUSE" && r.path == "src/pl-vmi.c", rows)
    d = unreachable_drift(root; at_head=false)
    if isempty(d)
        @info "the unreachable list was not re-checked: no swipl-devel checkout here (CI)"
        @test length(rows) >= 1
    else
        @test length(d) == length(rows) && all(isempty(u) for (_, u) in d)
    end
end

# ── the pin (user, 2026-10-11) ───────────────────────────────────────────────────────────────────
@testset "the pin: a swipl-devel header cites the pinned commit — or, during a sync, the previous one" begin
    new, old = "a"^40, "b"^40
    ref(c; repo="swipl-devel") = UpstreamRef(repo, "src/pl-x.c", c)
    @test pin_violation(nothing, ref("c"^12)) === nothing           # no pin file: no rule
    @test pin_violation((new, ""), ref(new[1:12])) === nothing      # an abbreviation of the pin
    @test pin_violation((new, ""), ref(new)) === nothing
    @test pin_violation((new, ""), ref(old[1:12])) !== nothing      # outside a sync: the pin only
    @test pin_violation((new, old), ref(old[1:12])) === nothing     # during one: the previous too
    @test pin_violation((new, old), ref("c"^12)) !== nothing
    @test pin_violation((new, ""), ref("aaaa")) !== nothing         # too short to name a commit
    @test pin_violation((new, ""), ref("c"^12; repo="scryer-prolog")) === nothing
    mktempdir() do d
        @test read_pin(d) === nothing
        mkpath(joinpath(d, "tools"))
        f = joinpath(d, "tools", "SWIPL_VERSION")
        write(f, "# a comment\nversion: 1.2.3\ncommit: $new\n")
        @test read_pin(d) == (new, "")
        write(f, "version: 1.2.3\ncommit: $new\nsync-from: $old\n")
        @test read_pin(d) == (new, old)
        write(f, "version: 1.2.3\n")
        @test_throws ErrorException read_pin(d)                     # a pin file names a commit
        write(f, "commit: $new\nsync-from: abc\n")
        @test_throws ErrorException read_pin(d)
    end
    @test read_pin(joinpath(@__DIR__, "..")) !== nothing            # LogicKernel has a pin
end

# ── the packages' pins (audit D-1644 item 4) ─────────────────────────────────────────────────────
@testset "packages/ is scanned under the rules of src/, each file read at its package's pin" begin
    mktempdir() do base
        up, sha = _pc_fake_upstream(base)
        sub = joinpath(up, "packages", "foo")
        note = "Copyright (c)  2020, Package Author"
        _pc_write(
            sub,
            "foo.c",
            "/*  $note\n*/\nstatic foreign_t\npl_foo(term_t a)\n{ PL_succeed; }\nstatic foreign_t\npl_bar(void)\n{ PL_succeed; }\n"
        )
        _pc_git(sub, "init", "-q")
        _pc_git(sub, "add", "-A")
        _pc_git(sub, "commit", "-qm", "package")
        psha = String(strip(read(`git -C $sub rev-parse HEAD`, String)))
        dirs = Dict("swipl-devel" => up)
        root = joinpath(base, "kernel")
        pins(c) =
            _pc_write(
                root, "tools/SWIPL_VERSION", "version: 1.0.0\ncommit: $sha\nfoo: $c\n"
            )
        head(path; commit=psha) = "# UPSTREAM: swipl-devel $path @ $commit\n# CLASS: code\n# COPYRIGHT: $note\n\n"
        good = "# PORT: foo.c pl_foo\npl_foo(x) = x\n# PORT: foo.c pl_bar\n# DIVERGES: a reason\npl_bar() = 1\n"
        put(text; rel="packages/foo/foo.jl") = _pc_write(root, rel, text)
        # the codes of one file: every case below goes through this ONE extractor
        function codes(file="foo.jl")
            r = port_check(root; upstream_dirs=dirs)
            @test any(f -> basename(f.rel) == file, r.files)      # the file was scanned
            return [c[1] for c in _pc_codes(r.violations) if c[2] == file]
        end
        pins(psha)
        _pc_inventory(root, "")
        put(head("packages/foo/foo.c") * good)
        @test codes() == String[]
        for (bad, code) in (
            ("x = 1\n", "HEADER-MISSING"),
            (
                head("packages/foo/foo.c") * "# PORT: bar.c pl_foo\npl_foo(x) = x\n",
                "MARKER-FILE-UNKNOWN"
            ),
            (
                head("packages/foo/foo.c") * "# PORT: foo.c pl_nope\npl_nope(x) = x\n",
                "UPSTREAM-NAME-MISSING"
            ),
            (head("packages/foo/foo.c") * "# PORT: foo.c pl_foo\n", "MARKER-ORPHAN"),
            (
                head("packages/foo/foo.c") *
                "# PORT: foo.c pl_foo\n# PORT: foo.c pl_bar\npl_bar() = 1\n",
                "MARKER-ORPHAN"
            ),
            (
                head("packages/foo/foo.c") * "# PORT: foo.c pl_foo\nother(x) = x\n",
                "DEF-MISMATCH"
            ),
            (
                head("packages/foo/foo.c") *
                "# PORT: foo.c pl_foo\n# DIVERGES:\npl_foo(x) = x\n",
                "DIVERGES-NO-REASON"
            ),
            (
                head("packages/foo/foo.c") * "# DIVERGES: a reason\n" * good,
                "DIVERGES-ORPHAN"
            ),
            (
                replace(head("packages/foo/foo.c"), note => "Copyright (c) 1999, Nobody") *
                good,
                "COPYRIGHT-MISMATCH"
            ),
            (head("packages/foo/gone.c") * "x = 1\n", "UPSTREAM-FILE-MISSING")
        )
            put(bad)
            @test code in codes()
        end
        rm(joinpath(root, "packages", "foo", "foo.jl"))
        put(head("packages/foo/foo.c") * good; rel="packages/foo/other.jl")
        @test codes("other.jl") == ["PATH-MISMATCH"]
        rm(joinpath(root, "packages", "foo", "other.jl"))
        put("# ORIGINAL: a helper\nx = 1\n")
        @test codes() == ["ORIGINAL-SHADOWS-UPSTREAM"]
        # the upstream file is read at the package's pin, not at the submodule's HEAD
        _pc_write(sub, "foo.c", "/*  $note\n*/\n")
        _pc_git(sub, "commit", "-qam", "later")
        put(head("packages/foo/foo.c") * good)
        @test codes() == String[]
        files = port_check(root; upstream_dirs=dirs).files
        rows = coverage_credits(files, dirs; pins=read_package_pins(root))
        row = only(filter(r -> r.path == "packages/foo/foo.c", rows))
        @test sort!(collect(keys(row.ported))) == ["pl_bar", "pl_foo"]
        # a clone without the commit, then one without the submodule: named, never a silent pass
        pins("c"^40)
        put(head("packages/foo/foo.c"; commit="c"^40) * good)
        @test codes() == ["COMMIT-MISSING"]
        pins(psha)
        put(head("packages/foo/foo.c") * good)
        rm(joinpath(sub, ".git"); recursive=true, force=true)
        @test codes() == ["PACKAGE-SUBMODULE-MISSING"]
        @test coverage_credits(files, dirs; pins=read_package_pins(root)) === nothing
    end
end

@testset "the packages' pins: a header under packages/<name>/ cites the recorded commit of its package" begin
    swi, foo, other = "1"^40, "a"^40, "b"^40
    pin = (swi, "")
    hdr(path, c; repo="swipl-devel") = "# UPSTREAM: $repo $path @ $c\nx = 1\n"
    mktempdir() do d
        pins(extra="foo: $foo\n") =
            _pc_write(d, "tools/SWIPL_VERSION", "version: 1.0.0\ncommit: $swi\n$extra")
        run_(listed=()) = package_pin_violations(d, pin, listed)
        codes(listed=()) = _pc_codes(run_(listed)[1])
        a(text) = _pc_write(d, "packages/foo/a.jl", text)
        pins()
        @test run_() == (String[], String[])                       # no packages/ directory
        # ACCEPTS the right commit, abbreviated or whole, a list of files, and a swipl-devel file at the pin
        a(hdr("packages/foo/a.c", foo[1:12]))
        _pc_write(d, "packages/foo/b.jl", hdr("packages/foo/sub/b.c, b.h", foo))
        _pc_write(d, "packages/foo/c.jl", hdr("src/pl-x.c", swi[1:12]))
        _pc_write(d, "packages/foo/d.jl", hdr("src/d.pl", "c"^12; repo="scryer-prolog"))
        _pc_write(d, "packages/foo/e.jl", "# no upstream line\n# UPSTREAMISH\nx = 1\n")
        _pc_write(d, "packages/foo/f.pl", "% @ $other\n")
        @test run_() == (String[], String[])
        # REFUSES another commit: the package's, the swipl-devel pin for a package path, a package one for src/
        for (path, c) in
            (("packages/foo/a.c", other[1:12]), ("packages/foo/a.c", swi[1:12]),
            ("src/pl-x.c", foo[1:12]))
            a(hdr(path, c))
            @test codes() == [("PACKAGE-COMMIT-MISMATCH", "a.jl")]
        end
        a("# UPSTREAM-PARTS: swipl-devel packages/foo/a.c @ $(other[1:12])\n")
        @test codes() == [("PACKAGE-COMMIT-MISMATCH", "a.jl")]
        a("# UPSTREAM: swipl-devel packages/foo/a.c @ $foo (see below)\n")
        @test codes() == [("PACKAGE-HEADER-MALFORMED", "a.jl")]
        # a path naming another package is held to THAT package's line
        a(hdr("packages/bar/a.c", foo[1:12]))
        @test codes() == [("PACKAGE-COMMIT-MISMATCH", "a.jl")]
        pins("foo: $foo\nbar: $other\n")
        a(hdr("packages/bar/a.c", other[1:12]))
        @test run_() == (String[], String[])
        # REFUSES a package that has files and no recorded commit — once, also for a .pl alone
        a(hdr("packages/foo/a.c", foo[1:12]))
        _pc_write(d, "packages/baz/z.pl", "% z\n")
        @test codes() == [("PACKAGE-COMMIT-UNRECORDED", "baz")]
        rm(joinpath(d, "packages/baz/z.pl"))
        @test run_() == (String[], String[])                       # an empty directory needs none
        pins("")
        @test codes() == [("PACKAGE-COMMIT-UNRECORDED", "foo")]
        pins()
        # a LISTED row is printed, not a violation; it is stale once the header agrees; only the exact row counts
        row = ("packages/foo/a.jl", "packages/foo/a.c", other[1:12])
        a(hdr("packages/foo/a.c", other[1:12]))
        v, hits = run_((row,))
        @test isempty(v) && length(hits) == 1 &&
            startswith(hits[1], "PACKAGE-COMMIT-LISTED")
        @test codes((("packages/foo/b.jl", row[2], row[3]),)) ==
            [("PACKAGE-COMMIT-MISMATCH", "a.jl"), ("PACKAGE-LISTED-STALE", "b.jl")]
        a(hdr("packages/foo/a.c", foo[1:12]))
        @test codes((row,)) == [("PACKAGE-LISTED-STALE", "a.jl")]
        @test package_pin_violations(d, nothing, ()) == (String[], String[])     # no pin file: no rule
    end
    # LogicKernel's own tree: every package recorded, and no header disagrees
    repo = joinpath(@__DIR__, "..")
    v, hits = package_pin_violations(repo, read_pin(repo), PACKAGE_COMMIT_LISTED)
    @test v == String[]
    @test length(hits) == length(PACKAGE_COMMIT_LISTED) == 0
    @test read_package_pins(repo)["plunit"] == "5d986bf9e8f22777103f230472505834e28986c8"
end

# ── markers that name a finished plan step (the divergence audit; user, 2026-10-06) ──────────────
@testset "a marker waiting for a DONE step or a DECIDED question is stale; `since …` is history" begin
    inv = """
    | step | what |
    |---|---|
    | **V1** first — ✅ **DONE 2026-10-04** | x |
    | **V5** parent | **V5a** — ✅ DONE (a); **V5c** — open, and **V1** named again |
    | **V9** later | **V5a** again, with no DONE |

    | question | decision | implemented by |
    |---|---|---|
    | **Q-B** a question — ✅ **DECIDED 2026-10-06** | (b) | V5c |
    | **Q-AR1** another — ✅ **DECIDED 2026-10-06** | (b) | V9 |
    | **Q-E** still open | — | — |
    """
    st = plan_steps(inv)
    @test st == Dict(
        "V1" => true, "V5" => false, "V5a" => true, "V5c" => false, "V9" => false,
        "Q-B" => true, "Q-AR1" => true, "Q-E" => false
    )
    mktempdir() do root
        mkpath(joinpath(root, "src"))
        write(
            joinpath(root, "src", "x.jl"),
            """
            # PORT: x.c f
            # DIVERGES: waits for V5a, then
            # V5c; since V1 it is history.
            f() = 1
            g() = 2   # DIVERGES: inline, V1
            # a prose mention of `# DIVERGES` naming V5a
            # PORT: x.c h
            # NOT PORTED: V9 brings it
            # DIVERGES: NOT PORTED: both on one line
            # PORT: x.c k
            # NOT PORTED: waits for the user's Q-AR1, and Q-E
            k() = 3
            # PORT: x.c m
            # NOT PORTED: until V5c, as decided since Q-B
            m() = 4
            # PORT: x.c n
            # DIVERGES (interim, the user's Q-B): the annotated form, which the PORT parse skips
            n() = 5
            """
        )
        blocks = marker_blocks(read(joinpath(root, "src", "x.jl"), String))
        @test first.(blocks) == [2, 5, 8, 11, 14, 17]  # the prose mention is no marker
        v = stale_marker_violations(root, ["src/x.jl"], st)
        @test length(v) == 4
        @test occursin(
            "src/x.jl:2: names V5a, which docs/port_inventory.md marks DONE", v[1]
        )
        @test occursin("src/x.jl:5: names V1", v[2])       # inline, not written as history
        # a wait on a DECIDED question, named whole (`Q-AR1`, not `Q-A`), with its own advice
        @test occursin(
            "src/x.jl:11: names Q-AR1, which docs/port_inventory.md marks DECIDED", v[3]
        )
        @test occursin("the step that implements the decision", v[3])
        # the `# DIVERGES (interim, …)` form, which port_check's PORT parse does not read as a
        # DIVERGES marker (`^#\s*DIVERGES:`), is still a marker here (user, 2026-10-06)
        @test occursin(
            "src/x.jl:17: names Q-B, which docs/port_inventory.md marks DECIDED", v[4]
        )
        # open steps, an open question, and a decision cited as history (line 14)
        @test !any(x -> occursin(r"V5c|V9|Q-E|x\.jl:14:", x), v)
        # a `# DIVERGES: NOT PORTED:` line is a DIVERGES line still to split, not a NOT PORTED marker
        @test marker_counts(root, ["src/x.jl"]) == (; diverges=4, not_ported=3, both=1)
    end
    # and LogicKernel itself: no stale marker, the counts reported (port_check's violations are
    # checked at the top of this file)
    root = joinpath(@__DIR__, "..")
    r = port_check(root)
    @test !any(x -> startswith(x, "MARKER-STALE"), r.violations)
    @test r.markers.diverges > 0 && r.markers.not_ported > 0
end

# THE L1 RATCHET (user, 2026-10-13): no new direct `ld.bindings` site until SWI's term layout replaces
# the store (L1). Each verdict is proved on its own case, and the count on a fixture (code lines only).
@testset "the L1 ratchet: direct ld.bindings sites" begin
    root = joinpath(@__DIR__, "..")
    real = bindings_direct_sites(root)
    @test length(real) == BINDINGS_DIRECT_MAX == 0                  # L1f f3: the store is gone (the fixture below is the non-empty side)
    @test bindings_verdict(real, BINDINGS_DIRECT_MAX) === nothing
    mktempdir() do d
        mkpath(joinpath(d, "src", "os"))
        write(
            joinpath(d, "src", "a.jl"),
            """
b = get(ld.bindings, k, nothing)
# ld.bindings in a comment does not count
x = foo.bindings
ld.bindings[k] = v   # trailing comment: ld.bindings
"""
        )
        write(joinpath(d, "src", "os", "b.jl"), "delete!(ld.bindings, k)\n")
        sites = bindings_direct_sites(d)
        @test sites == ["src/a.jl:1", "src/a.jl:4", "src/os/b.jl:1"]
        @test startswith(something(bindings_verdict(sites, 2), ""), "BINDINGS-DIRECT")
        @test startswith(
            something(bindings_verdict(sites, 4), ""), "BINDINGS-CEILING-STALE"
        )
        @test bindings_verdict(sites, 3) === nothing
        @test startswith(
            something(bindings_verdict(String[], 3), ""), "BINDINGS-CEILING-STALE"
        )
    end
end

# THE STAMP RATCHET (user, 2026-10-14, the L1 audit): the cell keys' stamp machinery may only fall,
# and is zero once L1f is DONE. Each verdict on its own case; the count on a fixture.
@testset "the stamp ratchet: transitional cell-key sites, zero at L1f" begin
    root = joinpath(@__DIR__, "..")
    real = stamp_sites(root)
    @test length(real) == STAMP_SITES_MAX == 0                      # L1f f3: zero (the fixture below is the non-empty side)
    inv = read(joinpath(root, "docs", "port_inventory.md"), String)
    @test l1f_done(inv)                                             # L1f is DONE (2026-10-23)
    @test stamp_verdict(real, STAMP_SITES_MAX, l1f_done(inv)) === nothing
    mktempdir() do d
        mkpath(joinpath(d, "src", "os"))
        write(
            joinpath(d, "src", "a.jl"),
            """
p = _cell_pos(ld, k)
# CELL_KEY_TAG in a comment does not count
x = foo.gkeys + stamp_nextx
k = CELL_KEY_TAG | s   # trailing comment: gkey
"""
        )
        write(joinpath(d, "src", "os", "b.jl"), "ld.gkey[p] = k\n")
        sites = stamp_sites(d)
        @test sites == ["src/a.jl:1", "src/a.jl:4", "src/os/b.jl:1"]
        @test startswith(something(stamp_verdict(sites, 2, false), ""), "STAMP-SITES")
        @test startswith(
            something(stamp_verdict(sites, 4, false), ""), "STAMP-CEILING-STALE"
        )
        @test stamp_verdict(sites, 3, false) === nothing
        @test startswith(something(stamp_verdict(sites, 3, true), ""), "STAMP-AT-L1F")
        @test stamp_verdict(String[], 0, true) === nothing             # L1f done, none left
        @test startswith(
            something(stamp_verdict(String[], 3, false), ""), "STAMP-CEILING-STALE"
        )
    end
    @test l1f_done("| **L1f** copy_term — ✅ **DONE 2026-12-01** |")
    @test !l1f_done("| **L1f** copy_term over cells — NEXT |")
    @test !l1f_done("| **L1e** — ✅ **DONE** | L1f waits |")
end

# ── the R2 status guards (tools/r2_status.jl, wired into port_check for the kernel's own tree) ─────────

@testset "the R2 status: snapshot, owners, rendering — each guard passes on a good tree and fires on its mutation" begin
    mktempdir() do d
        write_(rel, text) =
            (mkpath(dirname(joinpath(d, rel))); write(joinpath(d, rel), text))
        write_(
            "vendor/swipl-devel/boot/init.pl",
            "init :- exists_file(f), foo_missing(1), current_prolog_flag(bounded, _).\n"
        )
        write_("vendor/swipl-devel/boot/load.pl", "")
        write_("src/pl-inline.jl", "# the kernel's own tree marker\n")
        write_(
            "src/pl-fix.jl",
            """
PL_extension("exists_file", 1, pl_exists_file)
setPrologFlag(gd, ld, "bounded", false)
# PORT: pl-vmi.c I_ENTER
f(x) = throw($(R2_REFUSAL_EXCEPTION){T}(x, "a feature", "R2 X"))
"""
        )
        write_(
            "docs/r2_upstream.tsv",
            "# swipl-devel $("a"^40): fixture\n# kind\tkey\tfile\tclass\tcondition\npred\texists_file/1\tsrc/pl-x.c\t\t\npred\tfoo_missing/1\tsrc/pl-x.c\t\t\nvmi\tI_ENTER\tsrc/pl-vmi.c\t\t\n"
        )
        write_("docs/r2_owners.tsv", "pred:foo_missing/1\tX1\tx\nkfile:pl-fix.jl\tX2\n")
        write_("docs/architecture.md", "# arch\n\n$R2_BEGIN\n$R2_END\n")
        codes() =
            [first(split(x, ' ')) for x in r2_status_violations(d, "docs/architecture.md")]
        arch = joinpath(d, "docs", "architecture.md")
        @test codes() == ["R2-STATUS-EMPTY"]                                    # markers there, block empty
        write(arch, "# arch\n")
        @test codes() == ["R2-STATUS-MISSING"]
        gen = r2_render(d)
        write(arch, "# arch\n\n$R2_BEGIN\n$gen\n$R2_END\n")
        @test codes() == String[]                                                # PASS: all four categories have rows, nothing drifts
        @test occursin(
                "| predicates (C-defined, reached by the boot) | 1 | 0 | 1 | 0 | 0 |", gen
            ) &&
            occursin("| refusal sites | 0 | 1 | 0 | 0 | 0 |", gen) &&
            occursin("| VM instructions | 1 | 0 | 0 | 0 | 0 |", gen)
        # MUTATION: a number in the block
        write(
            arch,
            replace(
                read(arch, String),
                "| predicates (C-defined, reached by the boot) | 1 |" => "| predicates (C-defined, reached by the boot) | 2 |"
            )
        )
        @test codes() == ["R2-STATUS-DRIFT"]
        write(arch, "# arch\n\n$R2_BEGIN\n$gen\n$R2_END\n")
        @test codes() == String[]
        # MUTATION: the kernel registers one more predicate — the block is stale, and X1's predicate is done, so its line is stale
        src = joinpath(d, "src", "pl-fix.jl")
        good = read(src, String)
        write(src, good * "PL_extension(\"foo_missing\", 1, pl_foo)\n")
        @test sort(codes()) == ["R2-OWNER-STALE", "R2-STATUS-DRIFT"]
        # MUTATION: no refusal site left — the generator has a category with no row (and X2's file key names nothing)
        write(src, replace(good, R2_REFUSAL_EXCEPTION => "ArgumentError"))
        @test "R2-STATUS-EMPTY" in codes() && "R2-OWNER-STALE" in codes()
        write(src, good)
        @test codes() == String[]
        # MUTATIONS of the owners file
        ow = joinpath(d, "docs", "r2_owners.tsv")
        owgood = read(ow, String)
        write(ow, owgood * "pred:exists_file/1\tX3\n")                           # a done predicate owes no owner
        @test codes() == ["R2-OWNER-STALE"]
        write(ow, owgood * "pred:foo_missing/1\tX4\n")
        @test codes() == ["R2-OWNER-DUP"]
        write(ow, owgood * "pred:foo_missing/1\n")
        @test "R2-OWNER-DUP" in codes() || "R2-OWNER-BAD" in codes()
        rm(ow)
        @test "R2-OWNER-MISSING" in codes()
        write(ow, owgood)
        @test codes() == String[]
        # MUTATIONS of the snapshot
        snap = joinpath(d, "docs", "r2_upstream.tsv")
        sgood = read(snap, String)
        rm(snap)
        @test codes() == ["R2-UPSTREAM-MISSING"]
        write(snap, "# swipl-devel $("a"^40): fixture\n")
        @test codes() == ["R2-UPSTREAM-EMPTY"]
        write(snap, sgood)
        @test codes() == String[]
    end
    # the kernel's own tree: the committed snapshot, owners and block all hold (the pass side, on real data)
    root = abspath(joinpath(@__DIR__, ".."))
    @test isfile(joinpath(root, "src", "pl-inline.jl")) &&
        isfile(joinpath(root, R2_SNAPSHOT)) && isfile(joinpath(root, R2_OWNERS))
    @test filter(x -> startswith(x, "R2-"), port_check(root).violations) == String[]
end
