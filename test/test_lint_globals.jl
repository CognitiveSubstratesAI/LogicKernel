# ORIGINAL: the module-state lint and its fixture; no swipl-devel counterpart.
# test/test_lint_globals.jl — the module-state lint, run on LogicKernel AND proven able to fail.
#
# A lint that cannot fail reports exactly what a passing one does. So before trusting its verdict on
# LogicKernel, this file runs it over a FIXTURE module that plants every violation the lint exists to
# catch next to clean look-alikes, and asserts the reported set is EXACTLY the planted set — every
# bad binding caught, no clean one flagged. That is a proof at VERDICT level, not by message.
using Test, LogicKernel

include(joinpath(@__DIR__, "..", "tools", "lint_globals.jl"))

module LintFixture
# ── planted violations ──
const D = Dict{Int, Int}()
const S = Set{Int}()                      # immutable struct around a Dict: caught by recursion
const V = Int[]
const R = Ref(0)
const NESTED = (1, Int[])                 # immutable tuple holding a mutable vector
const CLOSURE = let r = Ref(0)            # a closure that captured a Ref
    () -> r[]
end
x = 1                                     # non-const global
g = nothing                               # non-const, even though the VALUE is immutable
function late!()                          # `global` inside a function: Julia 1.13 declares the
    global LATE = Dict{Int, Int}()        # binding at DEFINITION, so it is caught even though
    return nothing                        # `late!` is never called (measured 2026-10-02)
end
const ALLOWED = Dict{Symbol, Int}()       # allowlisted below, so NOT reported
module Sub
    const INNER = Dict{String, Int}()     # caught in a submodule
end
# ── clean look-alikes ──
const N = 3
const NAME = "name"
const SYM = :sym
const TUP = (1, :a, "b", 2.0)
@enum Colour RED GREEN
struct Point
    a::Int
end
const ORIGIN = Point(0)
abstract type Shape end
(@main)(args) = 0                         # Julia marks the module of an entry point with a global Bool: exempt
"a documented function — the docstring creates Julia's own `#…`/META bindings"
f(y) = y + 1
"a documented CONSTANT — leaves a `#N#val` temporary holding a frozen copy: exempt"
const DOCUMENTED = 3
"a documented MUTABLE constant — flagged itself, AND its `#N#val` temporary is flagged"
const DOC_MUT = Int[]
end

module MainFixture
global var"#__main_is_entrypoint__#" = Int[]    # the name of Julia's mark with another value: flagged
end

module StateFixture
module Statics                            # allowed as a whole below: its `const` state passes
    const STATE = Dict{Int, Int}()
    "a documented mutable constant"
    const DOC_STATE = Int[]
    y = 1                                     # not `const`: caught even there
    module Inner
        const DEEP = Ref(0)                       # the state of a submodule of it passes too
        z = 2
    end
end
module Second                             # beside it and on no list: nothing in it passes
    const OTHER = Dict{Int, Int}()
    module Statics                            # the listed module's name at another place
        const SAME_NAME = Ref(0)
    end
end
const OUTSIDE = Ref(0)                    # the allowance ends with the submodule
end

module TableFixture
const t_s_0 = UInt8['a']                  # declared in the table directory, never written
const t_s_1 = UInt8['b']                  # declared there, written by index
const t_s_2 = UInt8['c']                  # declared there, written by a `!` call
const t_s_3 = UInt8['d']                  # declared there, written by broadcast
const t_other = UInt8['e']                # never written, but declared elsewhere
const t_dict = Dict{Int, Int}()           # named like a table, not a Vector
end

module GroupFixture
const g_one = Ref(1)                      # named by the group
const g_two = Ref(2)                      # named by the group
const g_three = Ref(3)                    # declared in the group's file: named in some of the cases only
const g_other = Ref(4)                    # declared in another file, never named
const g_frozen = 5                        # declared in the group's file, no state
end

const EXPECTED = Set([
    "LintFixture.D",
    "LintFixture.S",
    "LintFixture.V",
    "LintFixture.R",
    "LintFixture.NESTED",
    "LintFixture.CLOSURE",
    "LintFixture.x",
    "LintFixture.g",
    "LintFixture.LATE",
    "Sub.INNER",
    "LintFixture.DOC_MUT"
])
_lint_names(vs) = Set(first(split(v, ": ")) for v in vs)

@testset "lint_globals" begin
    @testset "LogicKernel has no module-level mutable state" begin
        r = lint_globals(LogicKernel)
        @test r.inspected > 0                       # a scan of nothing proves nothing
        isempty(r.violations) || foreach(v -> println(stderr, "  lint: ", v), r.violations)
        @test isempty(r.violations)
    end

    @testset "LogicKernel: the groups are compared, and each names its bindings" begin
        @test !isempty(LINT_GROUPS)
        @test all(!isempty, LINT_GROUPS)
        # without the declarations nothing is counted: every group is reported, and nothing but the groups
        r = lint_globals(LogicKernel; declared=Dict{String, Set{String}}())
        @test _lint_names(r.violations) == Set("group $i" for i in eachindex(LINT_GROUPS))
    end

    @testset "LogicKernel: the quasi-quotation handle table is state the lint reports without its allowlist entries" begin
        qq = ("LogicKernel._QQ_LIVE", "LogicKernel._QQ_LOCK", "LogicKernel._QQ_NEXT")
        kept = Tuple(p for p in LINT_ALLOWLIST if !(first(p) in qq))
        @test length(kept) == length(LINT_ALLOWLIST) - 3        # the entries exist
        r = lint_globals(LogicKernel; allow=kept)
        got = _lint_names(r.violations)
        @test all(n -> n in got, qq)                            # without them each is reported
        @test isempty(setdiff(got, Set(qq)))                    # and nothing else is
    end

    @testset "Julia's mark of an entry point is exempt only as the Bool it is" begin
        @test LintFixture.var"#__main_is_entrypoint__#" === true        # (the fixture below holds it, unreported)
        r = lint_globals(MainFixture; allow=())
        @test _lint_names(r.violations) == Set(["MainFixture.#__main_is_entrypoint__#"])
    end

    @testset "fixture: reports exactly the planted violations" begin
        r = lint_globals(
            LintFixture; allow=("LintFixture.ALLOWED" => "fixture: allowlist works",)
        )
        @test r.inspected > length(EXPECTED)
        got = _lint_names(r.violations)
        gen = Set(n for n in got if startswith(n, "LintFixture.#"))   # generated names: N varies
        @test setdiff(got, gen) == EXPECTED     # every bad one caught, no clean one flagged
        @test length(gen) == 1                  # DOC_MUT's temporary; DOCUMENTED's frozen one is not
    end

    @testset "fixture: without the allowlist the allowed binding IS reported" begin
        r = lint_globals(LintFixture; allow=())
        @test "LintFixture.ALLOWED" in _lint_names(r.violations)
    end

    @testset "a submodule on the allowlist: its const state passes, a non-const binding does not" begin
        r = lint_globals(StateFixture; allow=("StateFixture.Statics" => "fixture",))
        @test _lint_names(r.violations) == Set([
            "Statics.y", "Inner.z", "StateFixture.OUTSIDE", "Second.OTHER",
            "Statics.SAME_NAME"
        ])
        got = _lint_names(lint_globals(StateFixture; allow=()).violations)
        @test issubset(
            ["Statics.STATE", "Statics.DOC_STATE", "Inner.DEEP", "Statics.y"], got
        )
    end

    @testset "a submodule on no list fails, and an entry is no pattern" begin
        full = _lint_names(lint_globals(StateFixture; allow=()).violations)
        @test "Second.OTHER" in full && "Statics.STATE" in full
        for k in ("StateFixture.*", "StateFixture.S", "StateFixture", "Statics", "*")
            r = lint_globals(StateFixture; allow=(k => "fixture",))
            @test _lint_names(r.violations) == union(full, [k])         # all of it, and the entry is stale
        end
    end

    @testset "the allowlist names one submodule of LogicKernel" begin
        named = [
            first(p) for p in LINT_ALLOWLIST if
            getfield(LogicKernel, Symbol(last(split(first(p), '.')))) isa Module
        ]
        @test named == ["LogicKernel.XPCE"]
        @test LogicKernel.XPCE isa Module && parentmodule(LogicKernel.XPCE) === LogicKernel
    end

    @testset "LogicKernel.XPCE: its state is reported without its allowlist entry" begin
        kept = Tuple(p for p in LINT_ALLOWLIST if first(p) != "LogicKernel.XPCE")
        got = _lint_names(lint_globals(LogicKernel; allow=kept).violations)
        @test "XPCE.S_pl2xpce" in got && all(startswith(r"(XPCE|rgx)\."), got)
    end

    @testset "tables: never written is allowed, a written table is refused" begin
        mktempdir() do root
            mkpath(joinpath(root, "tables"))
            mkpath(joinpath(root, "code"))
            write(joinpath(root, "tables", "t.jl"),
                join(
                    (
                        "const $n = UInt8['a']\n" for n in
                        ("t_s_0", "t_s_1", "t_s_2", "t_s_3", "t_dict")
                    ), ""))
            write(
                joinpath(root, "code", "w.jl"),
                """
f() = (t_s_1[1] = 0x00; push!(t_s_2, 0x00); t_s_3 .= 0x00)
g(z) = t_s_0[1] == z || copyto!(z, t_s_0)
"""
            )
            tables = lint_never_written(root; table_dirs=("tables",),
                writer_dirs=("tables", "code"))
            @test tables == Set(["t_s_0", "t_dict"])
            r = lint_globals(TableFixture; allow=(), tables)
            @test _lint_names(r.violations) == Set(
                "TableFixture." * n for
                n in ("t_s_1", "t_s_2", "t_s_3", "t_other", "t_dict")
            )
        end
    end

    @testset "groups: the count of a group is compared with its list" begin
        mktempdir() do root
            mkpath(joinpath(root, "code"))
            write(
                joinpath(root, "code", "a.jl"),
                "const g_one = Ref(1)\nconst g_two = Ref(2)\n" *
                "@static if true\n    const g_three = Ref(3)\nend\n" *
                "const g_frozen = 5\nfunction f()\n    g_other = 1\nend\n"
            )
            write(joinpath(root, "code", "b.jl"), "const g_other = Ref(4)\n")
            declared = lint_declared(root; dirs=("code",))
            @test Set(keys(declared)) ==
                Set(["g_one", "g_two", "g_three", "g_other", "g_frozen"])
            @test declared["g_other"] == Set([joinpath(root, "code", "b.jl")])

            rows(names...) = Tuple("GroupFixture." * n => "fixture" for n in names)
            other = rows("g_other")
            function reported(allow, groups)
                r = lint_globals(
                    GroupFixture; allow, groups, declared, tables=Set{String}()
                )
                return _lint_names(r.violations)
            end
            full = rows("g_one", "g_two", "g_three")
            @test reported((full..., other...), (full,)) == Set{String}()
            # the third binding of the file has no name: it is reported, and so is the group
            short = rows("g_one", "g_two")
            @test reported((short..., other...), (short,)) ==
                Set(["GroupFixture.g_three", "group 1"])
            # it has a row of its own: the group's count leaves it out
            single = rows("g_three")
            @test reported((short..., single..., other...), (short,)) == Set{String}()
            # a binding without a name in a file of no group is reported alone
            @test reported(full, (full,)) == Set(["GroupFixture.g_other"])
            # a name twice in the list, an empty list and a list the scan found nothing of
            twice = (full..., first(full))
            @test reported((full..., other...), (twice,)) == Set(["group 1"])
            @test reported((full..., other...), (full, ())) == Set(["group 2"])
            gone = rows("g_gone")
            @test reported((full..., other..., gone...), (full, gone)) ==
                Set(["GroupFixture.g_gone", "group 2"])
        end
    end

    @testset "tables: the stemmers' tables are found and unchanged by stemming" begin
        tables = lint_never_written(dirname(@__DIR__))
        @test length(tables) > 2000
        held = [n for n in sort!(collect(tables)) if isdefined(LogicKernel, Symbol(n))]
        @test held == sort!(collect(tables))
        bytes(t::Vector{UInt8}) = copy(t)
        bytes(t::Vector) = [(a.s_size, copy(a.s), a.substring_i, a.result) for a in t]
        snapshot() = [bytes(getfield(LogicKernel, Symbol(n))) for n in held]
        before = snapshot()
        for id in eachindex(LogicKernel.algorithm_names)
            z = LogicKernel.sn_module_create(id)
            for w in ("connections", "nationalization", "happiness", "flies")
                b = Vector{UInt8}(w)
                LogicKernel.SN_set_current(z, length(b), b)
                LogicKernel.sn_module_stem(id, z)
            end
        end
        @test snapshot() == before
        @test isempty(LogicKernel.SN_NULL)
    end

    @testset "allowlist: a stale entry is a violation, an empty reason an error" begin
        r = lint_globals(LintFixture; allow=("LintFixture.NO_SUCH" => "stale",))
        @test any(v -> startswith(v, "LintFixture.NO_SUCH: STALE"), r.violations)
        @test_throws ErrorException lint_globals(
            LintFixture; allow=("LintFixture.D" => " ",)
        )
    end
end
