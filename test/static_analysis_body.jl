# ORIGINAL: body of the analysis gate, loaded only when the tools are present.
# test/static_analysis_body.jl — included by test/test_static_analysis.jl only when the tools
# load. Top-level `using` so the macros and functions exist before the code below is lowered.
using JET, Aqua, AllocCheck

include(joinpath(@__DIR__, "static_analysis_gates.jl"))
include(joinpath(@__DIR__, "static_analysis_manifest.jl"))
include(joinpath(@__DIR__, "static_analysis_split.jl"))
include(joinpath(@__DIR__, "ci_slices.jl"))

# THE SHARDS (D-0059, 2026-10-20; test/ci_slices.jl): LOGICKERNEL_SA_SHARD=k/N runs the k-th shard's share of
# the entries of the per-entry gates (JET's dispatch check, AllocCheck; `lk_in_sa_slice`: every N-th from the k-th,
# or the weighted cycle of LK_SA_ENTRY_WEIGHTS, audit D-1148 item 2), and the k-th of every N of the
# one-off gates below (`_SA_PARTS`: Aqua runs in exactly one shard). Unset, it is 1/1: everything. Each
# shard writes what it analysed to LOGICKERNEL_SA_COUNTS_OUT, counted where the analysis RUNS, and
# tools/evidence_ci.py checks that the shards' counts sum to the full ones and every part ran once.
const _SA_SHARD = lk_slice("LOGICKERNEL_SA_SHARD")
const _SA_PARTS = (
    "aqua", "jet_package", "dispatch_claims", "coverage", "argstack_push", "leaf_alloc",
    "call_path", "controls", "jet_allowlist"
)
const _SA_RAN = Dict{String, Int}()               # part or per-entry gate → what this shard ran
# THE TIME PER PART (D-0562 item 4): the artifact says which part is slow, not only which shard. An interval
# opens at each `_sa_mark(name)` and closes at the next one (or the end), so `_SA_SECS[name]` is the
# wall-clock seconds from the part's start to the next running part, the per-entry gate or the end; one
# `partsecs<TAB>name<TAB>seconds` line each in LOGICKERNEL_SA_COUNTS_OUT (a key of its own: the `part`
# lines' readers, tools/evidence_ci.py and tools/mutate_sa_part.sh, are unchanged).
const _SA_SECS = Dict{String, Float64}()
const _SA_OPEN = Ref{Tuple{String, UInt64}}(("", UInt64(0)))
"Close the open timing interval, add its seconds to its name, and open one named `name` (\"\" opens none)."
function _sa_mark(name::String)::Nothing
    t = time_ns()
    seg, t0 = _SA_OPEN[]
    isempty(seg) || (_SA_SECS[seg] = get(_SA_SECS, seg, 0.0) + (t - t0) / 1.0e9)
    _SA_OPEN[] = (name, t)
    return nothing
end
# THE SLOW ENTRIES: one line per manifest entry whose analysis took `_SA_SLOW_S` seconds or more, written and flushed
# as the entry ends, so that a job cut at its time limit still says how far it came and which entries took the time.
const _SA_SLOW_S = 20.0
"Print entry `i` of gate `gate` (`f` on `tt`) with its seconds since `t0`, if it was slow."
function _sa_slow(
    gate::String, i::Int, @nospecialize(f), @nospecialize(tt), t0::UInt64
)::Nothing
    s = (time_ns() - t0) / 1.0e9
    s < _SA_SLOW_S && return nothing
    println(
        stderr, "  [sa-entry] ", gate, " ", i, "  ", round(s; digits=1), " s  ", f, " ", tt
    )
    flush(stderr)
    return nothing
end
"Whether one-off gate `part` runs in this shard (and the record that it did)."
function _sa_part(part::String)::Bool
    j = findfirst(==(part), _SA_PARTS)
    j === nothing && error("static analysis: no such part $(repr(part))")
    lk_in_slice(j, _SA_SHARD) || return false
    _SA_RAN[part] = get(_SA_RAN, part, 0) + 1
    _sa_mark(part)
    return true
end
# THE RUN LOOP'S THREE ENTRIES HAVE FIXED PLACES. `PL_next_solution_guarded` takes 2140 to 4200 s on each term type (Evidence runs
# 52230313298, 51826313087), every other entry under 30 s. In the manifest's order their shards moved with every row added before them: all three
# stood in shard 12/18 of run 52369887862, which was cut at the job's 180 minutes. `_SA_LOOP_AT` puts them in three shards, for 9 and for 18.
const _SA_LOOP_AT = (1, 54, 102)
"""
Whether entry `e` is analysed inside a caller, `through` being `JET_ANALYSED_THROUGH`: `haskey(through, (e.f, e.tt))` without
`haskey`, which is compiled anew for the type of every row's `(f, tt)`: 12,615 compilations and 1,135 s in each of the 18 jobs
(`--trace-compile-timing`, 29 Dec). `===` for the function; a constructor row's type by `==`, as `isequal` compares it.
"""
function _sa_analysed_through(
    e::ManifestEntry, through::Dict{Tuple{Any, Any}, Tuple{Any, Any}}
)::Bool
    return any(
        k -> (k[1] === e.f || (e.f isa Type && k[1] == e.f)) && k[2] == e.tt, keys(through)
    )
end
"The dispatch check's entries: the manifest less those analysed inside a caller (the manifest), the run loop's at `_SA_LOOP_AT`."
const _SA_DISPATCH =
    let rows = [
            e for e in DISPATCH_MANIFEST if !_sa_analysed_through(e, JET_ANALYSED_THROUGH)
        ]
        isloop(e) = e[1] === LK.PL_next_solution_guarded
        loop, out = filter(isloop, rows), filter(!isloop, rows)
        length(loop) == length(_SA_LOOP_AT) ||
            error("static analysis: $(length(loop)) entries of the run loop")
        foreach((at, e) -> insert!(out, at, e), _SA_LOOP_AT, loop)
        out
    end
"AllocCheck's entries: those marked allocation-free."
const _SA_NOALLOC = [e for e in DISPATCH_MANIFEST if e[3]]

"The JET reports of the runtime-dispatch analysis (`report_opt`) of `f` on `tt`, in LogicKernel."
_sa_opt_reports(f, tt; kw...) =
    JET.get_reports(JET.report_opt(f, tt; target_modules=(LogicKernel,), kw...))

"One line for a JET report: its kind, the call and the method that holds it."
function _sa_describe(r)::String
    site = isempty(r.vst) ? "?" : string(r.vst[end].linfo)
    return string(nameof(typeof(r)), " ", r.sig.tt, " in ", site, _sa_loose_from(r))
end

"Whether `t` is a type with a free parameter, or a union that holds one."
_sa_loose(@nospecialize t)::Bool =
    t isa UnionAll || (t isa Union && (_sa_loose(t.a) || _sa_loose(t.b)))

"""
Where the JET report `r` loses a type parameter: the first frame of its stack called with an argument type that has a free
one (`_sa_loose`) and the frame that calls it, with file and line; empty when no frame is. The report itself names only the
deepest frame, which can be far below the call that is to be repaired.
"""
function _sa_loose_from(r)::String
    for (k, fr) in enumerate(r.vst)
        sig = fr.linfo.specTypes
        loose = sig isa UnionAll || (sig isa DataType && any(_sa_loose, sig.parameters))
        loose || continue
        k == 1 && return " [free type parameter in the entry itself]"
        up = r.vst[k - 1]
        return string(
            " [free type parameter from ", up.linfo.def.name, " at ",
            basename(string(up.file)), ":", up.line, ", calling ", fr.linfo.def.name, "]"
        )
    end
    return ""
end

# Positive and negative controls: each gate must FAIL on a planted defect before its verdict on
# LogicKernel means anything. (`Vector{Real}` — abstract element type — dispatches on every use.)
_sa_dispatches(v::Vector{Real}) = v[1] + 1
_sa_stable(v::Vector{Int}) = v[1] + 1
_sa_allocates(n::Int) = zeros(n)
_sa_no_alloc(x::Int) = x + 1
"A `false` allocation claim is pinned on purpose only while the function still allocates (it goes red at 0)."
_sa_residue_pinned(f, tt, noalloc_claim::Bool) =
    !noalloc_claim && !isempty(check_allocs(f, tt))
# the span checks' fixture (D-0142): `shared` allocates and has two call sites, `quiet` does not
const _SA_SPAN_FIXTURE = """
module SASpan
@noinline shared(x::Int) = length(string(x))
@noinline quiet(x::Int) = x + 1
function root(x::Int, k::Int)
    k == 1 && @goto a
    k == 2 && @goto b
    k == 3 && @goto c
    return quiet(x)
    @label a
    return shared(x)
    @label b
    return shared(x + 1) + quiet(x)
    @label c
    return quiet(x)
end
end
"""
"""
The call-site pass (D-0142) over `callees` (`span_callees`): each callee AllocChecked on its own, a
site a violation unless the callee is in `exempt` (`SPAN_CALLEE_EXEMPT`) — a `:growth` one's sites each under a
`SPAN_GROWTH_FRAMES` frame, a `:builtin` one called from `fspans` only. One line per violation.
"""
function _sa_span_violations(callees, fspans; exempt=SPAN_CALLEE_EXEMPT)::Vector{String}
    out = String[]
    for (mi, ls) in callees
        c = callee_call(mi)
        if c === nothing
            push!(out, "$mi (lines $(unique(ls))): not one call, cannot be checked")
            continue
        end
        k = findfirst(e -> e[1] === c[1], exempt)
        kind = k === nothing ? :none : exempt[k][2]
        if kind === :builtin
            all(l -> any(s -> s[1] <= l <= s[2], fspans), ls) ||
                push!(
                    out,
                    "$mi (lines $(unique(ls))): a built-in's dispatch outside the foreign path"
                )
            continue
        end
        kind in (:cold, :error) && continue
        bad = [
            s for s in check_allocs(c...)
            if kind !== :growth || !any(fr -> fr.func in SPAN_GROWTH_FRAMES, s.backtrace)
        ]
        isempty(bad) || push!(
            out,
            "$mi (lines $(unique(ls))): $(length(bad)) site(s), first: " *
            join(
                [
                    "$(fr.func)@$(basename(string(fr.file))):$(fr.line)" for
                    fr in first(bad).backtrace
                ],
                " <- "
            )
        )
    end
    return out
end
const _SA_COVERAGE_FIXTURE = """
module SACoverage
f(x::Int) = x + 1
g(x::Int) = x - 1
end
"""

@testset "static analysis" begin
    _sa_part("aqua") &&
        @testset "Aqua: ambiguities, unbound args, exports, deps, compat, piracy, tasks, docs" begin
            Aqua.test_all(LogicKernel; undocumented_names=true)
        end

    _sa_part("jet_package") &&
        @testset "JET: no errors in the kernel, no more than the counted ones in xpce (report_package)" begin
            result = JET.report_package(LogicKernel; target_modules=(LogicKernel,))
            verdict = _sa_jet_verdict(JET.get_reports(result), _SA_XPCE_ERRORS)
            verdict.ok || show(stdout, MIME("text/plain"), result)
            @info "JET errors" kernel = length(verdict.kernel) xpce = verdict.xpce bound =
                _SA_XPCE_ERRORS
            isempty(verdict.note) || @warn verdict.note
            @test isempty(verdict.kernel)
            @test 0 < verdict.xpce <= _SA_XPCE_ERRORS      # 0 would mean the two sides are not told apart
        end

    _sa_part("jet_package") &&
        @testset "the split of JET's errors fails on a planted one" begin
            report(files...) = (; vst=[(; file=Symbol(f)) for f in files])
            kernel = report("/w/LogicKernel/src/pl-read.jl")
            xpce = report(
                "/w/LogicKernel/packages/xpce/src/h/kernel.jl",
                "/w/LogicKernel/src/pl-read.jl"
            )
            v = _sa_jet_verdict([xpce, xpce], 2)
            @test v.ok && v.xpce == 2 && isempty(v.kernel) && isempty(v.note)
            @test !_sa_jet_verdict([xpce, xpce, xpce], 2).ok           # one more of xpce
            planted = _sa_jet_verdict([xpce, xpce, kernel], 2)         # one of the kernel
            @test !planted.ok && planted.kernel == [kernel] && planted.xpce == 2
            lower = _sa_jet_verdict([xpce], 2)
            @test lower.ok && occursin("lower the number to 1", lower.note)
        end

    @testset "JET: zero runtime dispatch on every manifest entry (this shard's)" begin
        _sa_mark("dispatch")
        n = 0
        for (i, (f, tt, _)) in enumerate(_SA_DISPATCH)
            lk_in_sa_slice(i, _SA_SHARD) || continue
            t0 = time_ns()
            bad = try
                filter(r -> !_sa_dispatch_allowed(r), _sa_opt_reports(f, tt))
            catch e                                 # JET throws for a row that names not exactly one method
                println(stderr, "  no analysis: ", f, tt, " — ", sprint(showerror, e))
                nothing
            end
            _sa_slow("dispatch", i, f, tt, t0)
            foreach(
                r -> println(stderr, "  runtime dispatch: ", f, tt, " — ", _sa_describe(r)),
                something(bad, ())
            )
            @test bad !== nothing && isempty(bad)
            n += 1
        end
        _SA_RAN["dispatch"] = n
        @test n == count(i -> lk_in_sa_slice(i, _SA_SHARD), eachindex(_SA_DISPATCH))
        @test n > 0                                  # a slice that analyses nothing is no slice
    end

    _sa_part("dispatch_claims") && @testset "the dispatch check's skips lose nothing" begin
        @test length(DISPATCH_MANIFEST) == length(unique(DISPATCH_MANIFEST))   # no duplicate entries
        # the dedup's claim: each skipped entry and its caller are manifest entries, the caller itself analysed. The run loop
        # is NOT skipped: PL_next_solution calls it through an inference barrier, so it must be an analysed entry on every type
        for T in (_M1, _M2, _M3)
            loop = (
                LK.PL_next_solution_guarded,
                Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Bool}
            )
            @test count(e -> (e[1], e[2]) == loop, _SA_DISPATCH) == 1
        end
        # ... each in a shard of its own (`_SA_LOOP_AT`), and nothing lost by the move
        @test findall(e -> e[1] === LK.PL_next_solution_guarded, _SA_DISPATCH) ==
            collect(_SA_LOOP_AT)
        @test allunique(_SA_DISPATCH) &&
            length(_SA_DISPATCH) == length(DISPATCH_MANIFEST) - length(JET_ANALYSED_THROUGH)
        for n in (9, 18)
            @test allunique(
                only(filter(k -> lk_in_sa_slice(i, (k, n)), 1:n)) for i in _SA_LOOP_AT
            )
        end
        calls(f, tt, name) = any(
            x -> x isa GlobalRef && x.name === name, first(code_lowered(f, tt)).code
        )
        # the look-up `_SA_DISPATCH` is filtered with, both ways (the real dictionary is empty)
        local e = first(DISPATCH_MANIFEST)
        local c = ManifestEntry(Vector{Int}, Tuple{Int}, false)      # a constructor row
        local through = Dict{Tuple{Any, Any}, Tuple{Any, Any}}(
            (e.f, e.tt) => (e.f, e.tt), (Vector{Int}, Tuple{Int}) => (e.f, e.tt)
        )
        @test _sa_analysed_through(e, through) && _sa_analysed_through(c, through)
        @test !_sa_analysed_through(e, empty(through))
        @test !_sa_analysed_through(ManifestEntry(e.f, Tuple{}, false), through)
        @test !_sa_analysed_through(
            ManifestEntry(Vector{Float64}, Tuple{Int}, false), through
        )
        for ((f, tt), (cf, ctt)) in JET_ANALYSED_THROUGH
            @test any(e -> e[1] === f && e[2] == tt, DISPATCH_MANIFEST)
            @test any(e -> e[1] === cf && e[2] == ctt, DISPATCH_MANIFEST)
            @test !haskey(JET_ANALYSED_THROUGH, (cf, ctt))
        end
        qa = Base.bodyfunction(
            which(
                LK.query_answers,
                Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.DefaultTerm}
            )
        )
        @test any(
            m -> any(
                x -> x isa GlobalRef && x.name === :PL_next_solution,
                Base.uncompressed_ast(m).code
            ),
            methods(qa)
        )
        @test calls(
            LK.PL_next_solution,
            Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}, Int},
            :_next_solution_barrier
        )
        @test calls(
            LK._next_solution_barrier,
            Tuple{
                LK.PL_global_data{LK.DefaultTerm},
                LK.PL_local_data{LK.DefaultTerm},
                Int,
                Bool
            },
            :PL_next_solution_guarded
        )
    end

    _sa_part("coverage") &&
        @testset "the manifest covers every method LogicKernel defines" begin
            r = manifest_uncovered(LogicKernel, DISPATCH_MANIFEST, DISPATCH_EXEMPT)
            isempty(r.uncovered) ||
                foreach(
                    u -> println(stderr, "  NOT CHECKED for dispatch: ", u), r.uncovered
                )
            isempty(r.stale_exempt) ||
                foreach(u -> println(stderr, "  stale exemption: ", u), r.stale_exempt)
            @test isempty(r.uncovered)
            @test isempty(r.stale_exempt)
        end

    @testset "AllocCheck: entries marked allocation-free allocate nothing (this shard's)" begin
        _sa_mark("alloc")
        n = 0
        for (i, (f, tt, _)) in enumerate(_SA_NOALLOC)
            lk_in_sa_slice(i, _SA_SHARD) || continue
            n += 1
            t0 = time_ns()
            allocs = check_allocs(f, tt)
            _sa_slow("alloc", i, f, tt, t0)
            isempty(allocs) || println(stderr, "  allocates: ", f, tt, " — ", first(allocs))
            @test isempty(allocs)
        end
        _SA_RAN["alloc"] = n
        @test n == count(i -> lk_in_sa_slice(i, _SA_SHARD), eachindex(_SA_NOALLOC))
        @test n > 0
    end

    # The one push that grows in place (pl-incl.h `pushArgumentStack`, its `else` is
    # `f_pushArgumentStack`): AllocCheck sees the growth — so this cannot pass by seeing nothing — and
    # every allocation it reports lies inside it (V4a decision 2).
    _sa_part("argstack_push") &&
        @testset "AllocCheck: the argument stack's push allocates only where it grows" begin
            allocs = check_allocs(
                LogicKernel.pushArgumentStack,
                (LogicKernel.PL_local_data{_M2}, LogicKernel.argstack_entry{_M2})
            )
            @test !isempty(allocs)
            @test all(a -> any(f -> f.func === :f_pushArgumentStack, a.backtrace), allocs)

            # S13POOL: so do the functions that take a record of the local stack, on every row the manifest has for them.
            rows = [
                e for e in DISPATCH_MANIFEST if any(f -> f === e[1], POOL_GROWTH_ENTRIES)
            ]
            @test all(f -> any(e -> e[1] === f && !e[3], rows), POOL_GROWTH_ENTRIES)
            for (f, tt, _) in rows
                allocs = check_allocs(f, tt)
                grows(a) = any(fr -> fr.func in POOL_GROWTH_FRAMES, a.backtrace)
                @test any(grows, allocs)
                # The pool of frames grows under `scan_lock`: what Julia's lock allocates to wait or to wake a waiter lies in functions
                # of Base, compiled on their own, whose backtrace does not lead back to `_more_frames!`. No frame of such a site is ours.
                stray = filter(!grows, allocs)
                @test f === LK.pushFrame! || isempty(stray)
                @test !any(
                    a -> any(
                        fr -> startswith(basename(string(fr.file)), "pl-"), a.backtrace
                    ),
                    stray
                )
            end
        end

    # A leaf's children are the shared empty vector (`_no_children`; user, 2026-10-05), so no leaf
    # constructor allocates a child vector. Each still allocates the term itself — DefaultTerm is not
    # stored inline, its `value` a Union holding a String — so this cannot pass by seeing nothing.
    _sa_part("leaf_alloc") && begin
        @testset "AllocCheck: a leaf allocates no child vector" begin
            LK = LogicKernel
            for (f, tt) in (
                (LK.mk_var, (Type{_M2}, UInt64)), (LK.var_term, (Type{_M2}, UInt64)),
                (LK.sym_term, (Type{_M2}, Symbol)),
                (LK.mk_reserved_symbol, (Type{_M2}, Symbol)),
                (LK.gnd_term, (Type{_M2}, Int64)), (LK.gnd_term, (Type{_M2}, String))
            )
                allocs = check_allocs(f, tt)
                @test any(a -> a.type === _M2, allocs)                 # the term itself is seen
                @test !any(a -> a.type === Vector{_M2}, allocs)        # …and no child vector
            end
        end

        # THE DEFAULTTERM RESIDUE OF term_hash's PRIMITIVE (audit D-1240 (4)): `primitiveHashValue` is allocation-free
        # for Term{Float64} and Term{Vector{Float64}} (manifest `true`, AllocChecked above) and `false` for DefaultTerm
        # ON PURPOSE: 16 sites (counted before DefaultTerm held big numbers, T1: to be counted again), the big integer/rational GMP words and the String payload. This pins the `false`
        # and goes RED when the count reaches 0 (then the row must become `true`: RE-OPEN IF a faithful
        # allocation-free path exists). The decision is `_sa_residue_pinned`, shown below to be able to fail.
        @testset "AllocCheck: primitiveHashValue's DefaultTerm residue is pinned, and flips red at 0" begin
            LK = LogicKernel
            claim(T) = only(
                e[3] for e in DISPATCH_MANIFEST
                if e[1] === LK.primitiveHashValue && e[2] == Tuple{T, UInt32}
            )
            @test !claim(_M2) && claim(_M1) && claim(_M3)
            @test _sa_residue_pinned(LK.primitiveHashValue, Tuple{_M2, UInt32}, claim(_M2))
            # the guard can fail: a claim `true` (not pinned), or a function that does not allocate, is red
            @test !_sa_residue_pinned(LK.primitiveHashValue, Tuple{_M2, UInt32}, true)
            @test !_sa_residue_pinned(_sa_no_alloc, (Int,), false)
            @test _sa_residue_pinned(_sa_allocates, (Int,), false)
        end
    end

    # V4b (user, 2026-10-05: static attribution AND a warm runtime check; the runtime one is in
    # test/core_lang/test_rules_swipl.jl). The call path's labels in the run loop: (1) no allocation
    # site AllocCheck attributes to a line of `PL_next_solution_guarded` lies in their spans, read
    # from the source's `@label`s; (2) every function they call is an allocation-free manifest entry,
    # AllocChecked one by one above — sites in callees shared by several labels are reported as
    # "multiple call sites" and cannot be attributed to a label. Fresh variables and building
    # compounds allocate by nature, so `B_FIRSTVAR` and the builders are not
    # in the path; growth (`growLocalSpace`) is reached through shared callees only. (2) was a LIST,
    # not the callees the spans really call: since D-0142 (3) the call-site pass reads them from the
    # optimized code (`span_callees`) and AllocChecks each, minus `SPAN_CALLEE_EXEMPT`.
    _sa_part("call_path") &&
        @testset "AllocCheck: the call path's labels allocate nothing" begin
            LK = LogicKernel
            spans_of = label_spans(
                readlines(joinpath(pkgdir(LogicKernel), "src", "pl-wam.jl")),
                "function PL_next_solution_guarded("
            )
            path = ("I_ENTER", "I_CALL", "normal_call", "depart_or_retry_continue",
                "I_DEPART", "depart_alerted",       # (ENGINE: the alerted path I_CALL/I_DEPART take: undo goals, limits)
                "I_EXIT", "exit_continue", "L_NOLCO", "L_VAR", "L_ATOM", "L_NIL",
                "L_SMALLINT",
                "I_LCALL", "I_TCALL", "I_CUT", "B_VAR0", "B_VAR1", "B_VAR2", "B_VAR",
                "B_ARGVAR", "I_VAR", "I_NONVAR", "I_INTEGER", "I_RATIONAL",
                "I_FLOAT", "I_NUMBER", "I_ATOMIC", "I_ATOM", "I_STRING", "I_COMPOUND",
                "I_CALLABLE", "I_CHP", "I_SSU_CHOICE", "I_SSU_COMMIT", "S_SSU_DET", "S_DET",   # (SSU2, SSU1b)
                "I_CONTEXT", "I_CALLM", "I_DEPARTM",                                  # (MOD3a)
                # (MOD3b; I_CALLATMV/I_DEPARTATMV left out: `lookupModule` can create a
                # module, H11 — the gate decides their exemption)
                "I_DEPARTATM", "I_CALLATM")
            @test all(n -> haskey(spans_of, n), path)
            spans = [spans_of[n] for n in path]
            loop_tt = (LK.PL_global_data{_M2}, LK.PL_local_data{_M2}, Int, Bool)
            allocs = check_allocs(LK.PL_next_solution_guarded, loop_tt)
            # V5c: resolving an UNDEFINED predicate (`getProcDefinedDefinition` → `trapUndefined` →
            # `autoImport`, which may create a procedure, the autoloader's query since AUTOLOAD1 A3,
            # or `S_UNDEF`'s supervisor) runs once per predicate, at its first call — the cold path
            # upstream takes from `I_LCALL` too — so its sites are not the call path's; every other
            # site in the spans still is (the BOUNDARY's out-of-line frames, exempt here since L1c-6,
            # went with the keyed variables in L1f f3-3). Since A3 the run loop CALLS `trapUndefined`
            # (the call-site pass sees it at I_LCALL; its own entry of `SPAN_CALLEE_EXEMPT`) instead of
            # inlining it: the sites of the callee carry no `getProcDefinedDefinition` frame, they carry
            # the `trapUndefined` one. Both frames stay: the cold path is whatever lies under either.
            # ENGINE: `raiseInferenceLimitException` joins the cold frames since `depart_alerted` is on the path. The run
            # loop inlines it at the O_INFERENCE_LIMIT block (pl-wam.jl, the `raiseInferenceLimitException(gd, ld)` line
            # of `depart_alerted`): its two sites (`mk_sym`, the limit wrapper's predicate names) lie under that frame
            # and run only once the limit is reached (the branch of `ALERT_INFERENCELIMIT` with the count at the limit),
            # a raise; every other site of `depart_alerted` still counts. Its own entry of `SPAN_CALLEE_EXEMPT` (`:error`).
            cold(a) = any(
                fr ->
                    fr.func === :getProcDefinedDefinition ||
                    fr.func === :trapUndefined ||
                    fr.func === :raiseInferenceLimitException,
                a.backtrace
            )
            @test any(cold, allocs)                     # the exemption matches real sites
            attributed = Int[]
            for a in allocs
                cold(a) && continue
                k = findfirst(fr -> fr.func === :PL_next_solution_guarded, a.backtrace)
                k === nothing || push!(attributed, a.backtrace[k].line)
            end
            @test !isempty(attributed)                  # the attribution sees the loop's own sites
            inpath = [l for l in attributed if any(s -> s[1] <= l <= s[2], spans)]
            isempty(inpath) ||
                println(stderr, "  allocates in the call path, pl-wam.jl lines: ", inpath)
            @test isempty(inpath)
            # (`discardChoicesAfter` left this list with V9g: a cut that discards a CLEANUP frame runs
            # its handler — a goal — so the function is no longer allocation-free as a whole; the
            # spans above still hold the cut's own sites to "allocates nothing")
            # L1c's allocation exemptions: a ratchet, each naming its step (static_analysis_manifest.jl)
            @test length(L1C_ALLOC_EXEMPT) <= L1C_ALLOC_EXEMPT_MAX
            @test length(unique(first.(L1C_ALLOC_EXEMPT))) == length(L1C_ALLOC_EXEMPT)
            for (f, step, kind) in L1C_ALLOC_EXEMPT
                @test step in L1C_STEPS
                @test kind in L1C_EXEMPT_KINDS
                es = [e for e in DISPATCH_MANIFEST if e[1] === f]
                @test !isempty(es) && all(e -> !e[3], es)   # listed ⇒ marked allocating
            end
            for c in
                (LK._call_procedure, LK.setNextFrameFlags,
                LK.setFramePredicate,
                LK.hasLocalSpace, LK.setLTop!, LK.setGenerationFrame,
                LK._is_newest_live_frame,
                LK.lcoSetNextFrameFlags, LK.lcoSetNextFrameFlags2, LK.copyFrameArguments,
                LK.lowerLTop!, LK.tcallSetNextFrameFlags,
                # (L1c: `deRef`, `linkValI` and `_argp_store!` left this list — they reach the cold
                # adapters on a compound; the call path moves WORDS (`_slot_link!`, `_slot_copy!`),
                # its own sites stay checked by the spans above, and nreverse/qsort's zero-export test
                # guards the hot path)
                LK._argp_add, LK._save_registers!, LK._load_registers!,
                LK.canBind, LK.isInteger, LK.isRational, LK.isFloat, LK.isNumber,
                LK.isAtomic,
                LK.isTextAtom, LK.isString, LK.isTerm, LK.isCallable)
                @test any(e -> e[1] === c && e[3], DISPATCH_MANIFEST)
            end
            @test LK.pushFrame! in POOL_GROWTH_ENTRIES          # S13POOL: it allocates where the frame pool grows only
            # V5a2: a FOREIGN call's own path allocates nothing — a built-in may (it builds terms), so
            # every site in the foreign labels' spans must come from inside the built-in it calls
            # (`_fcall_va`, `_fcall_det`) or from an error path: a bad return value
            # (`error_foreign_return_code`), or success with an exception still pending, the "false alarm"
            # (`PL_clear_foreign_exception`, which resets the ball). NF1: the non-deterministic call and its
            # REDO (the jump choice resumes at `I_FREDO`, which re-enters `foreign_redo`) — D-0136 Q2.
            fpath = (
                "I_FCALLDETVA", "I_FCALLDET0", "fcall_detn", "helper_I_FEXITDET",
                "I_FOPENNDET", "foreign_redo", "I_FCALLNDETVA", "helper_I_FEXITNDET",
                "I_FREDO", "fcall_ndetn"
            )
            @test all(n -> haskey(spans_of, n), fpath)
            fspans = [spans_of[n] for n in fpath]
            inside = (
                :_fcall_va, :_fcall_det, :_fcall_ndet, :error_foreign_return_code,
                :PL_clear_foreign_exception
            )
            stray = [
                a.backtrace[k].line for a in allocs
                for
                k in (findfirst(fr -> fr.func === :PL_next_solution_guarded, a.backtrace),)
                if
                k !== nothing && any(s -> s[1] <= a.backtrace[k].line <= s[2], fspans) &&
                    !any(fr -> fr.func in inside, a.backtrace)
            ]
            isempty(stray) ||
                println(
                    stderr,
                    "  a foreign call allocates outside its built-in, pl-wam.jl lines: ",
                    stray
                )
            @test isempty(stray)
            # …and the check sees the built-ins' own allocations, so it cannot pass by seeing nothing
            @test any(
                a -> any(fr -> fr.func === :_fcall_va, a.backtrace), allocs
            )
            @test LK.vmi_fopen in POOL_GROWTH_ENTRIES           # S13POOL: it allocates where the foreign frames' pool grows only
            # D-0142: the checks above attribute a site to a span by the run loop's frame in its
            # backtrace, which a callee with several callers does not carry — they are blind to it.
            # The call-site pass: every callee the spans do not inline, AllocChecked on its own.
            callees = span_callees(
                LK.PL_next_solution_guarded, loop_tt, "pl-wam.jl", vcat(spans, fspans)
            )
            viol = _sa_span_violations(callees, fspans)
            foreach(v -> println(stderr, "  a span callee allocates: ", v), viol)
            @test isempty(viol)
            seen = [
                c[1] for c in (callee_call(mi) for mi in keys(callees)) if c !== nothing
            ]
            @test all(e -> e[2] in SPAN_CALLEE_KINDS, SPAN_CALLEE_EXEMPT)
            @test length(unique(first.(SPAN_CALLEE_EXEMPT))) == length(SPAN_CALLEE_EXEMPT)
            stale = [e[1] for e in SPAN_CALLEE_EXEMPT if !any(f -> f === e[1], seen)]
            isempty(stale) || println(stderr, "  span exemption no span calls: ", stale)
            @test isempty(stale)
            # …and the pass sees the loop's callees and checks some, so it cannot pass by seeing nothing (functions, not method
            # instances: an exempt one called with two signatures would count twice)
            @test length(unique(seen)) > count(e -> e[2] !== :growth, SPAN_CALLEE_EXEMPT)
        end

    # THE JET ALLOWLIST (audit D-0433): one entry, S_read -> Sread_user, and the family around it. The raw reports of each
    # member's analysis are counted with the allowlist NOT applied: S_read has exactly the one allowed report, its
    # neighbours none, so a second dispatch in the family (a second call of Sread_user included) fails here.
    _sa_part("jet_allowlist") &&
        @testset "JET allowlist: one site, S_read -> Sread_user; S_write, S_close, S_read_wrapped, S_close_wrapped, Swrite_stderr, S_seek64 and the seek barriers" begin
            # STREAMX (pending Shivaji's word, Q2): the first entry is S_read -> Sread_user, the six after it are the filter
            # streams' callbacks, each in its own barrier function
            @test length(JET_DISPATCH_ALLOWED) == 7
            @test [(a.caller, a.callee) for a in JET_DISPATCH_ALLOWED[2:end]] == [
                (LK.Sread_filter, LK.Sfilter_read), (LK.Swrite_filter, LK.Sfilter_write),
                (LK.Sclose_filter, LK.Sfilter_close),
                (LK.S_control_wrapped, LK.Sfilter_control),
                (LK.Sseek_filter, LK.Sfilter_seek64),
                (LK.Sseek_slots_filter, LK.Sfilter_seek_slots)
            ]
            for a in JET_DISPATCH_ALLOWED[2:end]
                @test occursin("same as upstream", a.reason) &&
                    occursin("STREAMX", a.reason)
            end
            for a in JET_DISPATCH_ALLOWED[1:1]
                @test a.caller === LK.S_read && a.callee === LK.Sread_user
                @test a.argtypes.parameters[1] == Union{Nothing, LK.AbstractLocalData}
                @test occursin("pl-file.c:5987-5997", a.reason) &&
                    occursin("same as upstream", a.reason)
            end
            @test Set(e[1] for e in JET_DISPATCH_FAMILY) == Set(
                [
                LK.S_read,
                LK.S_write,
                LK.S_close,
                LK.S_read_wrapped,
                LK.S_close_wrapped,
                LK.S_seek64,
                LK.Swrite_stderr,
                LK.Sread_filter,
                LK.Swrite_filter,
                LK.Sclose_filter,
                LK.S_control,
                LK.S_control_wrapped,
                LK.Sseek_filter,
                LK.Sseek_slots_filter,
                LK.S_has_seek,
                LK.S_has_seek_member
            ]
            )
            for (f, tt, expected) in JET_DISPATCH_FAMILY
                rs = _sa_opt_reports(f, tt)
                isempty(rs) ||
                    foreach(r -> println(stderr, "  ", f, ": ", _sa_describe(r)), rs)
                @test length(rs) == expected                           # raw: the allowlist is not applied
                @test count(_sa_dispatch_allowed, rs) == expected      # and each report of S_read is the allowed one
            end
            # the entry is keyed on the function, the callee AND the argument types: change any and S_read's
            # report is no longer allowed (so the list cannot let a different dispatch through), and a fixture's
            # dispatch is not allowed either
            (f, tt, _) = first(JET_DISPATCH_FAMILY)
            rs = _sa_opt_reports(f, tt)
            a = first(JET_DISPATCH_ALLOWED)
            # S_read holds the Sread_user report and, through S_read_wrapped, the Sread_filter one (STREAMX): `r1` is the first
            @test length(rs) == 2 && all(_sa_dispatch_allowed, rs)
            r1 = only(filter(r -> _sa_dispatch_allowed(r, [a]), rs))
            @test !_sa_dispatch_allowed(r1, [merge(a, (; caller=LK.S_write))])
            @test !_sa_dispatch_allowed(r1, [merge(a, (; callee=LK.S_read_wrapped))])
            @test !_sa_dispatch_allowed(
                r1,
                [
                    merge(
                        a,
                        (;
                            argtypes=Tuple{
                                LK.PL_local_data{LK.DefaultTerm},
                                LK.IOSTREAM,
                                LK.wrappedIO,
                                Vector{UInt8},
                                Int,
                                Int
                            }
                        )
                    )
                ]
            )
            fixture = JET.get_reports(JET.report_opt(_sa_dispatches, (Vector{Real},)))
            @test !isempty(fixture) && !any(_sa_dispatch_allowed, fixture)
            # THE BARRIER (audit D-0462): inference does not enter `Sread_user` from the allowed call (`@max_methods 1` and
            # the fallback on the union, src/os/pl-file.jl), so nothing behind it is inferred with the term type free. JET's
            # default skips the frames that cannot be compiled but not the inlineable ones (WR2's tree: 44 reports under
            # `query_answers`, all in that subtree); with the skip off, `S_read`'s analysis still holds the one allowed report.
            rs = _sa_opt_reports(f, tt; skip_noncompileable_calls=false)
            length(rs) == 2 ||
                foreach(
                    r -> println(stderr, "  S_read, every frame: ", _sa_describe(r)), rs
                )
            @test length(rs) == 2 && all(_sa_dispatch_allowed, rs)
            # what the barrier hides is checked on each concrete term type: `Sread_user` is a dispatch entry per type
            for T in (_M1, _M2, _M3)
                tt_T = Tuple{
                    LK.PL_local_data{T}, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8}, Int, Int
                }
                @test any(e -> e[1] === LK.Sread_user && e[2] == tt_T, _SA_DISPATCH)
            end
        end

    _sa_part("controls") && @testset "controls: each gate fails on a planted defect" begin
        @test !isempty(JET.get_reports(JET.report_opt(_sa_dispatches, (Vector{Real},))))
        @test isempty(JET.get_reports(JET.report_opt(_sa_stable, (Vector{Int},))))
        @test !isempty(check_allocs(_sa_allocates, (Int,)))
        @test isempty(check_allocs(_sa_no_alloc, (Int,)))
        fx = Base.include_string(Module(:SAHost), _SA_COVERAGE_FIXTURE)
        r = manifest_uncovered(fx, ((fx.f, Tuple{Int}, false),), ())
        @test length(r.uncovered) == 1 && startswith(r.uncovered[1], "g ")
        r2 = manifest_uncovered(
            fx, ((fx.f, Tuple{Int}, false),), (((fx.g, Tuple{Int}) => " "),)
        )
        @test length(r2.stale_exempt) == 1                     # an exemption needs a reason
        r3 = manifest_uncovered(
            fx, ((fx.f, Tuple{Int}, false),), (((fx.g, Tuple{Int}) => "fixture"),)
        )
        @test isempty(r3.uncovered) && isempty(r3.stale_exempt)
        # a REDEFINED method stays in the method table (Julia >= 1.12) with its world range closed;
        # only the current one is the module's — or a warm daemon's revisions read as "NOT CHECKED"
        fr = Base.include_string(Module(:SARedefHost), "module SARedef\nf(x::Int) = 1\nend")
        Core.eval(fr, :(f(x::Int) = 2))
        @test length(owned_methods(fr)) == 1 && fr.f(1) == 2
        # the span checks (D-0142): an allocation in a callee with TWO call sites — the backtrace
        # attribution sees the site but no frame of the caller; the call-site pass finds it, and a
        # span calling only an allocation-free callee stays clean
        fs = Base.include_string(
            Module(:SASpanHost), _SA_SPAN_FIXTURE, "sa_span_fixture.jl"
        )
        sps = label_spans(String.(split(_SA_SPAN_FIXTURE, '\n')), "function root(")
        a = Base.invokelatest(check_allocs, fs.root, (Int, Int))
        @test !isempty(a)
        @test !any(s -> any(fr -> fr.func === :root, s.backtrace), a)    # the old attribution: blind
        for (lab, bad) in (("a", 1), ("c", 0))
            cs = Base.invokelatest(
                span_callees, fs.root, (Int, Int), "sa_span_fixture.jl", [sps[lab]]
            )
            @test length(cs) == 1
            @test length(Base.invokelatest(_sa_span_violations, cs, Tuple{Int, Int}[])) == bad
        end
        # an exemption's kind decides: `:growth` still checks the sites (none lies under a growth
        # frame), `:cold` does not check them
        ca = Base.invokelatest(
            span_callees, fs.root, (Int, Int), "sa_span_fixture.jl", [sps["a"]]
        )
        for (kind, bad) in ((:growth, 1), (:cold, 0))
            ex = [(fs.shared, kind, "fixture")]
            @test length(
                Base.invokelatest(_sa_span_violations, ca, Tuple{Int, Int}[]; exempt=ex)
            ) == bad
        end
    end
end

_sa_mark("")                                      # close the last interval
# What this shard analysed — the per-entry gates' counts beside the full ones, and the parts it ran —
# for tools/evidence_ci.py's sums (CI); nothing is written without the variable
let out = get(ENV, "LOGICKERNEL_SA_COUNTS_OUT", "")
    isempty(out) || open(out, "w") do io
        println(io, "shard\t", _SA_SHARD[1], '\t', _SA_SHARD[2])
        println(io, "parts\t", join(_SA_PARTS, ','))
        foreach(p -> haskey(_SA_RAN, p) && println(io, "part\t", p), _SA_PARTS)
        for p in (_SA_PARTS..., "dispatch", "alloc")
            haskey(_SA_SECS, p) || continue
            println(io, "partsecs\t", p, '\t', round(_SA_SECS[p]; digits=1))
        end
        println(io, "dispatch\t", get(_SA_RAN, "dispatch", 0), '\t', length(_SA_DISPATCH))
        println(io, "alloc\t", get(_SA_RAN, "alloc", 0), '\t', length(_SA_NOALLOC))
    end
end
