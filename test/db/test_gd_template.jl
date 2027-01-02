# ORIGINAL: LB4 b1's gate for the template database (src/gd_template.jl; loader_boot design LD4 and H3) — upstream has one GD per process and no copy of it, so there is no swipl counterpart to compare with.
# test/db/test_gd_template.jl — the H3 rows (design evidence/r2/design/loader_boot.md §5 H3):
#   * the copy of a database state equals it (a DIGEST of the generation, the atom count, the flag table, the module table,
#     every procedure's flags and clause count) and shares NO mutable object with it (`_aliased_objects`, with a
#     negative control: a shallow rebuild of the struct, and one with the atom table shared, are both caught);
#   * the identities inside a database hold in its copy (`modules_user` is an entry of `modules`, `=/2` is the system module's
#     procedure, the definitions hold the copy's supervisors);
#   * ASSERT INTO A COPY: a clause, a new atom, a flag, a module, an operator and a source file each change the copy
#     and leave the TEMPLATE and a SIBLING copy unchanged (digests compared; the copy's digest must change, so the
#     comparison is not vacuous); a copy of a mutated copy is independent too;
#   * the cached working directory (`paths_CWDdir`, policy `:reset`): a copy of a template that cached directory A, made in
#     directory B, holds the start-up value and answers B (LB4 b2, audit D-0408 item 4);
#   * the registry: the template is built once per process and term type, a build that raises registers nothing, a reset
#     builds again; the stream tables: a closed slot is kept, a live stream refuses the copy.
# NOT RUN when written (edit-only, 2026-11-01): every row is "UNVERIFIED on the kernel: gate decides".
# The boot-time bench of H3 (30 interleaved runs) is not a row: evidence/LB4B1/bench_note.md.
using Test, LogicKernel
include(joinpath(@__DIR__, "index_testlib.jl"))
# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))

# the payload the booted constructor needs: the boot files carry strings and big numbers (LB4 b2 turns the boot on)
const _P = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_ps(n) = lk_sym(_P, Symbol(n))
_pe(f, xs::_P...) = mk_expr(_P, _P[_ps(f), xs...])
_pg(v) = lk_gnd(_P, v)

# ── the alias check: the mutable objects of a database graph (test code: the walk is typed by what it finds) ──
# Skipped by the walk: values with no identity worth tracking (bits, symbols, strings, types, modules).
_alias_skip(x) =
    isbits(x) ||
    x isa Union{Symbol, String, Module, DataType, Union, UnionAll, Core.SimpleVector}

# A field read that names its order on an `@atomic` field (THR-LS1c: `gd._generation`, `ld.alerted`), a plain one elsewhere.
_getf(x, i::Int) =
    Base.isfieldatomic(typeof(x), i) ? getfield(x, i, :acquire) : getfield(x, i)
_getf(x, f::Symbol) = _getf(x, Base.fieldindex(typeof(x), f))

# Every mutable object reachable from `root` through fields and array elements (strings, symbols and types left out).
# Explicit stack: a clause list is a linked list as long as the predicate.
function _reachable_mutables(root)
    seen = Base.IdSet{Any}()   # allow-any: the objects of a database graph have every type
    stack = Any[root]   # allow-any: as above
    while !isempty(stack)
        x = pop!(stack)
        _alias_skip(x) && continue
        x isa Memory && isempty(x) && continue   # the empty Memory of a type is one shared instance: no database owns it
        # the children of every leaf term made in this process: one empty vector per term type, never changed (src/default_term.jl)
        x isa Vector{<:LK.Term} && isempty(x) && x === LK._no_children(eltype(x)) &&
            continue
        if ismutable(x)
            x in seen && continue
            push!(seen, x)
        end
        if x isa Memory
            isbitstype(eltype(x)) && continue
            for i in eachindex(x)
                isassigned(x, i) && push!(stack, x[i])
            end
        else
            for i in 1:nfields(x)
                isdefined(x, i) && push!(stack, _getf(x, i))
            end
        end
    end
    return seen
end

# The mutable objects reachable from both `a` and `b` (two database states): empty for a template and its copy, and for two copies.
function _aliased_objects(a, b)
    ra = _reachable_mutables(a)
    rb = _reachable_mutables(b)
    shared = Any[]   # allow-any: as above
    for x in ra
        x in rb && push!(shared, x)
    end
    return shared
end

# what an observer of the database can tell: ONE extractor for every side of every comparison below
function gd_digest(gd::LK.PL_global_data{T}) where {T}
    rows = Tuple[]
    push!(rows, (:generation, LK.global_generation(gd)))
    # the live atoms and files, not the tops of their arrays: a new one may take the place of one the boot's collections freed (reserveAtom, registerSourceFile)
    live(i) = LK.ATOM_IS_VALID(@atomic LK.fetchAtomArray(gd.atoms, i).references)
    push!(rows, (:atoms, count(live, 1:((@atomic gd.atoms.highest) - 1))))
    push!(rows, (:flags, length(gd.prolog_flag.entries), gd.prolog_flag.mask))
    push!(rows, (:files, count(sf -> sf.magic == LK.SF_MAGIC, gd.files_array)))
    for m in gd.modules
        push!(
            rows,
            (
                :module,
                m.index,
                sym_key(m.atom),
                length(m.procedures),
                length(m.operators),
                copy((@atomic :acquire m.supers)),
                m.flags
            )
        )
        for k in sort!(collect(keys(m.procedures)))
            d = m.procedures[k].definition
            push!(
                rows,
                (
                    :procedure,
                    m.index,
                    k,
                    d.flags,
                    Int(d.impl_clauses.number_of_clauses),
                    d.impl_foreign_function
                )
            )
        end
    end
    return rows
end

# the six ways a test changes a database state, each returning nothing; every one changes the digest (asserted below)
function lb4b1_mutations()
    return Pair{Symbol, Function}[
        :clause => function (c)
            db = IxDB{_P}(c, LK._bare_local_data(c))                # S2a3: the engine binds the process streams at creation; a database copied afterwards must hold none
            p = ix_pred(_P, :lb4b1_fact, 1; dynamic=true, db=db)
            ix_assertz!(p, _pe(:lb4b1_fact, _pg(1)))
            return nothing
        end,
        :atom => function (c)
            LK._atom_word!(c.atoms, c.atom_symbols, _ps(:lb4b1_atom))
            return nothing
        end,
        :flag => function (c)
            LK.setPrologFlag(c, "lb4b1_flag", LK.FT_BOOL, true, 0)
            return nothing
        end,
        :module => function (c)
            LK._lookupModule!(c.modules, c.modules_system.code_data, _ps(:lb4b1_mod))
            return nothing
        end,
        :operator => function (c)
            LK.defOperator!(
                c, nothing, LK.MODULE_user(c), _ps(:lb4b1_op), LK.OP_XFX, Int16(700), true
            )
            return nothing
        end,
        :source_file => function (c)
            sf = LK.lookupSourceFile(c, _ps(:lb4b1_file), true)
            sf === nothing || LK.releaseSourceFile(sf)
            return nothing
        end
    ]
end

const TMPL = LK.PL_global_data{_P}()
const D0 = gd_digest(TMPL)

@testset "the copy equals the template and shares nothing with it" begin
    c = LK.copy_global_data(TMPL)
    @test c !== TMPL && c isa LK.PL_global_data{_P}
    @test gd_digest(c) == D0
    @test length(D0) > 100                                          # non-vacuous: hundreds of built-in procedures
    nmut = 0
    for f in fieldnames(typeof(TMPL))
        a, b = _getf(TMPL, f), _getf(c, f)
        al = _aliased_objects(a, b)
        @test isempty(al)                                           # field $f shares no mutable object
        isempty(_reachable_mutables(a)) || (nmut += 1)
    end
    @test nmut > 20                                                 # most fields hold mutable state: the loop saw them
    @test all(k in fieldnames(typeof(TMPL)) for k in keys(LK.GD_COPY_POLICY))   # no stale name in the policy table
    ra, rb = _reachable_mutables(TMPL), _reachable_mutables(c)
    @test length(ra) == length(rb) > 3 * length(TMPL.modules_system.procedures)   # the same graph, and a large one
    @test isempty(_aliased_objects(TMPL, c))
    @test isempty(_aliased_objects(c, LK.copy_global_data(TMPL)))        # two copies: nothing in common
end

@testset "the alias check catches a shared table (negative control)" begin
    n = nfields(TMPL)
    fields = Any[_getf(TMPL, i) for i in 1:n]
    shallow = typeof(TMPL)(fields...)                               # every field the template's own
    al = _aliased_objects(TMPL, shallow)
    # everything reachable from the template except the template object itself (`shallow` is a new object)
    @test length(al) == length(_reachable_mutables(TMPL)) - 1
    @test !any(x -> x === TMPL, al)
    c = LK.copy_global_data(TMPL)
    cf = Any[_getf(c, i) for i in 1:n]
    cf[Base.fieldindex(typeof(TMPL), :atoms)] = TMPL.atoms
    half = typeof(TMPL)(cf...)                                      # a copy that shares only the atom table
    al = _aliased_objects(TMPL, half)
    @test any(x -> x === TMPL.atoms, al)
    @test !any(x -> x === TMPL.modules_user, al)
    @test !any(x -> x === TMPL.prolog_flag, al)
end

@testset "the identities inside a database hold in its copy" begin
    c = LK.copy_global_data(TMPL)
    for (gd, name) in ((TMPL, "template"), (c, "copy"))
        @test gd.modules_user === gd.modules[gd.modules_user.index]
        @test gd.modules_system === gd.modules[gd.modules_system.index]
        @test (@atomic :acquire gd.modules_user.supers) == [gd.modules_system.index]
        eq = LK.isCurrentProcedure(sym_key(_ps(:(=))), 2, gd.modules_system)
        @test eq !== nothing                                        # found on both sides: non-vacuous
        @test gd.procedures_equals2 === eq
        @test eq.definition.code_data.exit === gd.code_data.exit
    end
    @test c.modules_user !== TMPL.modules_user && c.modules_system !== TMPL.modules_system
    @test c.procedures_equals2 !== TMPL.procedures_equals2
    @test c.code_data.exit !== TMPL.code_data.exit
    @test c.atoms !== TMPL.atoms && c.prolog_flag !== TMPL.prolog_flag
end

@testset "assert into a copy: the template and a sibling copy are unchanged" begin
    for (name, mutate) in lb4b1_mutations()
        c1 = LK.copy_global_data(TMPL)
        c2 = LK.copy_global_data(TMPL)                              # the sibling, made before
        mutate(c1)
        @test gd_digest(c1) != D0                                   # the mutation DID change its database ($name)
        @test gd_digest(TMPL) == D0                                 # the template did not
        @test gd_digest(c2) == D0                                   # nor the sibling
        @test gd_digest(LK.copy_global_data(TMPL)) == D0            # nor does a copy made after
        c3 = LK.copy_global_data(c1)                                # a copy of a mutated copy
        d1 = gd_digest(c1)
        @test gd_digest(c3) == d1
        for (_, other) in lb4b1_mutations()
            other(c3)
        end
        @test gd_digest(c1) == d1                                   # c3's changes stay in c3
        @test gd_digest(TMPL) == D0
    end
    c = LK.copy_global_data(TMPL)
    db = IxDB{_P}(c, LK.PL_local_data{_P}(c))
    p = ix_pred(_P, :lb4b1_fact, 1; dynamic=true, db=db)
    ix_assertz!(p, _pe(:lb4b1_fact, _pg(1)))
    @test p.def.impl_clauses.number_of_clauses == 1
    key = sym_key(_ps(:lb4b1_fact))
    @test LK.isCurrentProcedure(key, 1, LK.MODULE_user(c)) === p.proc
    @test LK.isCurrentProcedure(key, 1, LK.MODULE_user(TMPL)) === nothing
end

@testset "the stream tables: a closed slot is kept, a live stream refuses the copy" begin
    gd = LK.setupProlog(_P)                                         # unbooted: its stream table is empty (a booted copy's has the standard slots)
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test s !== nothing
    @test LK.getStreamContext(gd, s) == 1
    @test length(gd.stream_table) == 1
    @test_throws ErrorException LK.copy_global_data(gd)             # a live stream
    gd.stream_table[1] = nothing                                    # closed: the slot stays, empty
    c = LK.copy_global_data(gd)
    @test length(c.stream_table) == 1 && c.stream_table[1] === nothing
    @test c.stream_table !== gd.stream_table
    @test isempty(c.stream_filenames) && isempty(c.stream_aliases)
    @test typeof(c.stream_filenames) == typeof(gd.stream_filenames)
end

# The record of thread 1 names the main engine (`_set_main_engine!`); the engine belongs to the source, so the copy's record holds none.
@testset "the main engine: the copy's record of thread 1 holds none, the source keeps its own" begin
    gd = LK.setupProlog(_P)
    ld = LK._bare_local_data(gd)                                    # without initIO: a database with the standard streams open refuses the copy
    LK._TLD_set_main!(gd, ld)
    LK._set_main_engine!(gd, ld)
    main = gd.thread.infos[1]
    @test main.thread_data === ld
    c = LK.copy_global_data(gd)
    cmain = c.thread.infos[1]
    @test cmain !== main && cmain.thread_data === nothing
    @test main.thread_data === ld                                   # the source is untouched
    for f in (:pl_tid, :status, :stack_limit, :class, :debug, :detached)
        @test isequal(getfield(cmain, f), getfield(main, f))
    end
    @test cmain.statistics !== main.statistics
    @test !(ld in _reachable_mutables(c)) && !(gd in _reachable_mutables(c))
    @test count(x -> x isa LK.PL_local_data, _reachable_mutables(c)) == 0   # nor a copy of the engine
    @test LK.GET_LD(gd) === ld && LK.GET_LD(c) === nothing          # the copy attaches no task
    cld = LK.PL_local_data{_P}(c)                                   # the copy enters an engine of its own
    @test LK.GET_LD(c) === cld && LK.GET_LD(gd) === nothing         # and the task that made it is its main thread (S13MAINLD)
    LK._set_main_engine!(c, cld)
    @test cmain.thread_data === cld && main.thread_data === ld
    # a copy that throws leaves the source's record as it was
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    gd.stream_aliases[UInt64(7)] = s
    @test_throws ErrorException LK.copy_global_data(gd)
    @test main.thread_data === ld
    # the identities of the record survive: one source record, one copy
    stay = IdDict()
    y = Base.deepcopy_internal(main, stay)
    @test Base.deepcopy_internal(main, stay) === y && y.thread_data === nothing
end

# The two stream DICTS refuse a live stream as well (the vector's check above never reaches them): a template whose
# `stream_table` is empty and whose alias / filename dict holds an IOSTREAM must refuse the copy, not copy it as an empty dict.
@testset "the stream dicts: a live stream in the aliases or the filenames refuses the copy" begin
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test s !== nothing
    ga = LK.setupProlog(_P)
    @test isempty(ga.stream_table) && isempty(ga.stream_aliases) &&
        isempty(ga.stream_filenames)
    ga.stream_aliases[UInt64(7)] = s
    @test length(ga.stream_aliases) == 1
    @test_throws ErrorException LK.copy_global_data(ga)             # the alias dict holds a live stream
    gf = LK.setupProlog(_P)
    gf.stream_filenames[s] = _pg(1)
    @test length(gf.stream_filenames) == 1 && isempty(gf.stream_table)
    @test_throws ErrorException LK.copy_global_data(gf)             # the filename dict holds a live stream
    empty!(ga.stream_aliases)                                       # emptied: the same database copies, with empty dicts
    c = LK.copy_global_data(ga)
    @test isempty(c.stream_aliases) && c.stream_aliases !== ga.stream_aliases
    @test typeof(c.stream_aliases) == typeof(ga.stream_aliases)
end

# The cached working directory is start-up state, not the template's (pl-os.c:989 sets GD->paths.CWDdir = NULL at start,
# :1864-1866 stores it at the first PL_cwd; `GD_COPY_POLICY`'s `:reset`). `working_directory/2` (boot/syspred.pl:1243) asks
# '$cwd'/1, which is PL_cwd(ld) (src/os/pl-files.jl pl_cwd1_va): the row asks PL_cwd on the copy's own engine.
# What lets the row fail: (1) the template's cache is read back non-empty and A's before the copy (a template that never
# cached would make the keep-the-field mutant invisible); (2) the copy's cache must be "" (setupProlog's value, read off a
# fresh setupProlog database, not typed twice) and its answer B's, which differs from A's (two distinct real directories,
# checked); a copy that keeps the field answers A and carries A's text in its field.
@testset "the cached working directory is start-up state: a copy answers the directory it is asked in" begin
    start = pwd()
    a = realpath(mktempdir())
    b = realpath(mktempdir())
    try
        @test a != b
        tmpl = LK.copy_global_data(TMPL)                            # a stand-in template: the registry's own stays untouched
        ldt = LK._bare_local_data(tmpl)                             # S2a3: a full engine registers the user streams, and `tmpl` is copied below (a template holds none)
        ldt.GD = tmpl
        cd(a)                                                       # the template's directory
        @test LK.PL_cwd(ldt) == a * "/"
        @test tmpl.paths_CWDdir == a * "/"                          # cached in the template's field: non-empty, A's
        cd(b)                                                       # the process moves on
        c = LK.copy_global_data(tmpl)
        @test c.paths_CWDdir == LK.setupProlog(_P).paths_CWDdir == ""    # the start-up value, as the constructor gives it
        @test tmpl.paths_CWDdir == a * "/"                          # the template keeps its own cache
        ldc = LK.PL_local_data{_P}(c)
        ldc.GD = c
        @test LK.PL_cwd(ldc) == b * "/"                             # the copy answers B
        @test c.paths_CWDdir == b * "/"                             # and caches it in its own field
        @test LK.PL_cwd(ldt) == a * "/"                             # the template, asked again, still answers its cache
    finally
        cd(start)
    end
    @test LK.GD_COPY_POLICY.paths_CWDdir === :reset
    @test all(
        k in keys(LK.GD_COPY_RESET) for
        k in keys(LK.GD_COPY_POLICY) if LK.GD_COPY_POLICY[k] === :reset
    )
    @test all(k in fieldnames(typeof(TMPL)) for k in keys(LK.GD_COPY_RESET))
end

@testset "the registry builds once per process and term type" begin
    LK.reset_gd_templates!()
    n1, n2 = Ref(0), Ref(0)
    b1 = () -> (n1[] += 1; LK.setupProlog(_P))                 # an unbooted build: the registry counts builds, whatever they make
    other = LK.Term{Float64} == _P ? LK.Term{Int64} : LK.Term{Float64}   # a second term type
    b2 = () -> (n2[] += 1; LK.setupProlog(other))
    @test !LK.gd_template_built(_P) && !LK.gd_template_built(other)
    t1 = LK.gd_template(_P, b1)
    @test LK.gd_template(_P, b1) === t1 && n1[] == 1                # built once
    @test LK.gd_template_built(_P) && !LK.gd_template_built(other)  # the other type is not built by the first
    u1 = LK.PL_global_data_from_template(_P, b1)
    u2 = LK.PL_global_data_from_template(_P, b1)
    @test n1[] == 1 && u1 !== t1 && u1 !== u2                       # a copy per request, not the template
    @test gd_digest(u1) == gd_digest(t1) == gd_digest(u2)
    t2 = LK.gd_template(other, b2)
    @test t2 isa LK.PL_global_data{other} && n2[] == 1 && n1[] == 1
    @test LK.gd_template(other, b2) === t2 && n2[] == 1
    @test LK.gd_template(_P, b1) === t1                             # per type: the first is still its own
    LK.reset_gd_templates!()
    @test !LK.gd_template_built(_P) && !LK.gd_template_built(other)
    @test gd_digest(u1) == gd_digest(t1)                            # a copy already made is unaffected
    t3 = LK.gd_template(_P, b1)
    @test n1[] == 2 && t3 !== t1                                    # built again after the reset
    LK.reset_gd_templates!()
    @test_throws ErrorException LK.gd_template(_P, () -> error("boot failed"))
    @test !LK.gd_template_built(_P)                                 # a build that raised registered nothing
    @test !islocked(LK._GD_TEMPLATES.lock)                          # the lock is released (a ReentrantLock re-locks in the same task, so test it)
    @test LK.gd_template(_P, b1) isa LK.PL_global_data{_P}          # and left the lock free
    LK.reset_gd_templates!()
end

# tools/lint_globals.jl allowlists `_GD_TEMPLATES` as written once per term type and read-only afterwards (audit D-0291 item 4):
# this row fails if an entry is replaced or mutated after its build.
@testset "the registry is not mutated after init" begin
    LK.reset_gd_templates!()
    reg = LK._GD_TEMPLATES
    t = LK.gd_template(_P, () -> LK.setupProlog(_P))
    d0 = gd_digest(t)
    @test length(d0) > 100                                          # non-vacuous
    keys0 = collect(keys(reg.templates))
    @test keys0 == [_P]
    for (_, mutate!) in lb4b1_mutations()                           # every way a database changes, applied to copies
        mutate!(LK.PL_global_data_from_template(_P))
    end
    @test LK.gd_template(_P) === t                                  # the entry is never replaced by a request
    @test reg.templates[_P] === t && collect(keys(reg.templates)) == keys0
    @test gd_digest(t) == d0                                        # nor mutated through the databases made from it
    @test LK.gd_template(_P, () -> error("the entry exists: this build must not run")) === t
    @test !islocked(reg.lock)
    LK.reset_gd_templates!()
end

# ── S13START2: the state kept in the package image (src/gd_template.jl `keep_boot_state!`, `_state_or_boot`) ─────────────
# Upstream's state is a file written when the system is built. The expected rows here are those of a boot from the sources in
# this process: a database taken over must be that, with this process's values.

# every flag as one row: what a test of the first state compares (the value of a term flag is a record and is left out)
function flag_rows(gd::LK.PL_global_data{T}) where {T}
    rows = [
        (LK.sym_text(k), e.flags, e.i, e.f, repr(e.a)) for
        (k, e) in (
            (gd.prolog_flag.names[i], gd.prolog_flag.entries[i]) for
            i in 1:length(gd.prolog_flag.entries)
        ) if e !== nothing
    ]
    return sort!(rows)
end

operator_count(gd) =
    sum(length(m.operators === nothing ? () : m.operators) for m in gd.modules)

@testset "a kept state gives the database of a boot, in this process" begin
    reg = LK._GD_TEMPLATES
    kept = get(reg.states, _P, nothing)
    LK.reset_gd_templates!()
    booted = LK.boot_global_data(_P)
    reg.templates[_P] = booted
    LK.keep_boot_state!(_P)
    state = reg.states[_P]
    @test state.home == LK._plhome() && !isempty(state.files)
    @test LK._state_current(state, LK._plhome())
    @test !LK._state_current(state, joinpath(LK._plhome(), "elsewhere"))   # another home: boot
    (path, time, size) = state.files[1]
    state.files[1] = (path, time + 1.0, size)
    @test !LK._state_current(state, LK._plhome())                          # a changed source file: boot
    state.files[1] = (path, time, size + 1)
    @test !LK._state_current(state, LK._plhome())
    state.files[1] = (path, time, size)

    LK.setPrologFlag(state.gd, "pid", LK.FT_INTEGER | LK.FF_READONLY, 1)    # as if booted by another process
    LK.reset_gd_templates!()
    taken = LK.gd_template(_P)
    @test taken !== state.gd && taken !== booted                            # a copy with this process's keys (S13SYMKEY)
    @test isempty(_aliased_objects(taken, state.gd))
    @test reg.states[_P] === state                                          # the state stays for a later template
    @test LK.current_prolog_flag(state.gd, "pid").i == 1                            # and is as it was kept
    @test flag_rows(taken) == flag_rows(booted)                             # `pid` among them: set again
    @test operator_count(taken) == operator_count(booted)
    rows(gd) = filter(r -> !(r[1] in (:generation, :atoms)), gd_digest(gd))
    @test rows(taken) == rows(booted)
    @test count(!isnothing, taken.stream_table) == 0
    @test count(!isnothing, taken.thread.infos) == count(!isnothing, booted.thread.infos)
    @test LK._KERNEL_VAR_COUNTER[] >= state.var_counter
    # S13START4: the command's database is one copy of the kept state, and makes no template
    LK.reset_gd_templates!()
    own = LK.process_global_data(_P)
    @test !LK.gd_template_built(_P)
    @test own !== state.gd && isempty(_aliased_objects(own, state.gd))
    @test flag_rows(own) == flag_rows(booted)
    @test rows(own) == rows(booted)
    @test LK.current_prolog_flag(state.gd, "pid").i == 1                            # the kept state is as it was
    again = LK.PL_global_data{_P}()                                         # a later request: a template, as before
    @test LK.gd_template_built(_P) && isempty(_aliased_objects(again, own))
    @test rows(LK.process_global_data(_P)) == rows(booted)                  # with a template built: its copy
    kept_rows = gd_digest(taken)
    a, b = LK.PL_global_data{_P}(), LK.PL_global_data{_P}()
    for (_, mutate!) in lb4b1_mutations()
        mutate!(a)
    end
    @test gd_digest(b) == gd_digest(taken)                                  # two databases share no changed thing
    @test gd_digest(taken) == kept_rows                                     # nor is the template they are copied from
    @test isempty(_aliased_objects(taken, a)) && isempty(_aliased_objects(taken, b))
    kept === nothing ? delete!(reg.states, _P) : (reg.states[_P] = kept)
    LK.reset_gd_templates!()
end
