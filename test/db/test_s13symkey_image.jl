# ORIGINAL: S13SYMKEY — a database that comes out of a package image; upstream's saved state holds no address (pl-qlf.c saveXR, loadXR).
# test/db/test_s13symkey_image.jl — a symbol's key is an address of one process (src/default_term.jl `_sym_key`), so a booted database
# that one process kept and another one loads must get the keys of the new process: `adopt_global_data` (src/gd_template.jl). A test in one
# process cannot see it (test_gd_template.jl's rows passed while no predicate was found in an image's database), so here
#   * a child Julia compiles a package that holds a booted database, with a mutex, a queue, a thread's alias and a thread class by name,
#   * another child loads that image and writes one line per fact.
# Negative controls: the image's database and a plain copy of it hold keys of the other process, and a plain copy finds no `is/2`.
# The answers of the session are swipl 11.1.0's (af9e2e7e), `swipl -q -f none -F none --no-packs -g GOAL -t halt`.
using Test, LogicKernel
include(joinpath(@__DIR__, "..", "child_run.jl"))

# The two children run DefaultTerm only (the type whose database the package keeps): this file is of no other term type.

const _PACKAGE = """
name = "S13SymkeyImage"
uuid = "6f0c3e1e-93c5-4f0f-8f57-0e6a5f3f7a11"
version = "0.1.0"

[deps]
LogicKernel = "$(Base.PkgId(LogicKernel).uuid)"
"""

const _IMAGE = raw"""
module S13SymkeyImage
using LogicKernel
const K = LogicKernel
const T = K.DefaultTerm

"A booted database that also names a mutex, a queue, a thread and a thread class."
function make()
    gd = K.boot_global_data(T)
    ld = K.PL_local_data{T}(gd, K.ENC_UTF8)
    ts = gd.thread
    sym(s) = K.mk_sym(T, Symbol(s))
    named(s) = (K._registered_atom_word!(gd.atoms, gd.atom_symbols, sym(s), ld); K.sym_key(sym(s)))
    K.mutexCreate(ld, sym("s13_mutex"))
    if ts.queue_table === nothing
        ts.queue_table = K.newHTable(16, nothing, K.QueueFreeHook{T}(ts.queue_refs))
    end
    q = K.message_queue{T}()
    K.init_message_queue!(q, 0)
    q.type = K.QTYPE_QUEUE
    q.id = sym("s13_queue")
    K.addHTable(ts.queue_table, named("s13_queue"), UInt64(K.registry_add!(ts.queue_refs, q)))
    ts.thread_table[named("s13_thread")] = UInt64(7)
    ts.debug_classes[named("s13_class")] = true
    K.drop_boot_std_streams!(gd, ld)
    K.releaseReservedAtoms(ld)
    K.releaseLocalAtoms(ld)
    kept = K.copy_global_data(gd)                       # without the engine
    K.TLD_set_LD(nothing)
    return kept
end

"What the database holds, by name: the same in every process."
function digest(gd)
    rows = String[]
    for m in gd.modules
        name = K.is_blob(m.atom) ? "<blob>" : K.sym_text(m.atom)
        for p in values(m.procedures)
            d = p.definition
            n = K.is_blob(d.name) ? "<blob>" : K.sym_text(d.name)
            push!(rows, "$name:$n/$(d.arity) $(d.flags) $(Int(d.impl_clauses.number_of_clauses))")
        end
        push!(rows, "$name exports $(length(m.public_)) $(length(m.public_order)) operators $(length(m.operators))")
    end
    return sort!(rows)
end

const GD = make()
const COUNTER = K._KERNEL_VAR_COUNTER[]
const DIGEST = digest(GD)
end
"""

const _GOAL =
    raw"atom_length(abc,N), X is N*2, writeln(X), findall(P-T,current_op(P,T,is),L), writeln(L), " *
    raw"catch(nope(1),error(F,_),true), writeq(F), nl, writeq(- 1 + (a:-b)), nl, " *
    raw"append(A,[c],[a,b,c]), writeln(A), writeq([[],'[]',{},'{}'(x)]), nl, " *
    raw"forall(member(G,[(true;fail),(fail->true;true),\+fail]),(G->writeln(yes);writeln(no))), " *
    raw"op(700,xfx,===>), Y=..[===>,a,b], writeq(Y), nl, assertz(s13f(1)), s13f(Z), writeln(Z)"
# swipl 11.1.0's answers to `_GOAL`
const _ANSWERS =
    "6\n[700-xfx]\nexistence_error(procedure,nope/1)\n- 1+(a:-b)\n[a,b]\n[[],'[]',{},{x}]\n" *
    "yes\nyes\nyes\na===>b\n1\n"

const _READER = raw"""
using LogicKernel, S13SymkeyImage
const K = LogicKernel
const T = K.DefaultTerm
const IMG = S13SymkeyImage
fact(name, value) = println("FACT ", name, "=", value)
sym(s) = K.mk_sym(T, Symbol(s))
key(s) = K.sym_key(sym(s))

"Is every value of an `X` a number that is no key (a key is a UInt64)?"
plain(X) = !(UInt64 <: X) && X <: Union{Base.BitInteger, Base.IEEEFloat, Bool, Char}

"The words reachable from `root` that are a key of `old`, and the symbols whose key is not this process's."
function stale(root, old)
    hits = Dict{String, Int}()
    wrong = 0
    seen = Base.IdSet{Any}()
    stack = Any[(root, "")]
    while !isempty(stack)
        x, place = pop!(stack)
        if x isa UInt64
            x in old && (hits[place] = get(hits, place, 0) + 1)
            continue
        end
        x isa Union{Symbol, String, Module, DataType, Union, UnionAll, Core.SimpleVector} && continue
        if ismutable(x)
            x in seen && continue
            push!(seen, x)
        end
        if x isa T
            again = x.kind === K.SYM && !x.blob && !K.is_text_blob(x)
            again && x.key != K.sym_key(x.reserved ? K.mk_reserved_symbol(T, x.name) : K.mk_sym(T, x.name)) && (wrong += 1)
            x.kind === K.GND && x.keyed && x.key != K.gnd_value_key(x.gval) && (wrong += 1)
        end
        if x isa Dict                                   # its pairs: an empty slot keeps the bits of the key it had
            for (k, v) in x
                push!(stack, (k, place), (v, place))
            end
            continue
        end
        if x isa K.name_table                           # as a Dict: its pairs, not the free slots of its memory
            for (k, v) in x
                push!(stack, (k, place), (v, place))
            end
            continue
        end
        if x isa K.key_order                            # its keys: the memory after them was never written (GitHub, 31 December)
            foreach(k -> push!(stack, (k, place)), x)
            continue
        end
        if x isa Array                                  # its elements, not the unused end of its memory
            plain(eltype(x)) && continue
            for i in eachindex(x)
                isassigned(x, i) && push!(stack, (x[i], place))
            end
            continue
        end
        if x isa Core.GenericMemory
            plain(eltype(x)) && continue
            for i in eachindex(x)
                isassigned(x, i) || continue
                push!(stack, (x isa Memory ? x[i] : (@atomic x[i]), place))
            end
            continue
        end
        for i in 1:nfields(x)
            isdefined(x, i) || continue
            v = Base.isfieldatomic(typeof(x), i) ? getfield(x, i, :acquire) : getfield(x, i)
            push!(stack, (v, v isa Union{Memory, Tuple} ? place : "$(nameof(typeof(x))).$(fieldname(typeof(x), i))"))
        end
    end
    return hits, wrong
end

"The answers of a session on `gd`."
function session(gd, goal)
    ld = K.PL_local_data{T}(gd)
    gd.halt_exit = false
    out, err = IOBuffer(), IOBuffer()
    K.set_standard_stream!(ld, K.SNO_USER_INPUT, IOBuffer(""))
    K.set_standard_stream!(ld, K.SNO_USER_OUTPUT, out)
    K.set_standard_stream!(ld, K.SNO_USER_ERROR, err)
    status = K.main(gd, ld, ["swipl", "-q", "-f", "none", "-F", "none", "--no-packs", "-g", goal, "-t", "halt"]; os_signals=false)
    return status, String(take!(out)), String(take!(err))
end

function facts(goal)
    raw = IMG.GD
    Threads.atomic_max!(K._KERNEL_VAR_COUNTER, IMG.COUNTER)
    names = K._symbol_keys(raw)
    old = setdiff(Set(keys(names)), values(names))
    fact("moved", !isempty(old))
    is2(gd) = K.isCurrentProcedure(key("is"), 2, K.MODULE_system(gd)) !== nothing
    hits, wrong = stale(raw, old)
    fact("raw_stale", !isempty(hits) && wrong > 0)
    plain = K.copy_global_data(raw)
    hits, wrong = stale(plain, old)
    fact("plain_tables_stale", !isempty(hits))
    fact("plain_terms_right", wrong == 0)
    fact("plain_is2", is2(plain))

    gd = K.adopt_global_data(raw)
    hits, wrong = stale(gd, old)
    fact("stale", isempty(hits) ? "none" : join(("$k:$v" for (k, v) in hits), ' '))
    fact("wrong_terms", wrong)
    fact("raw_unchanged", IMG.digest(raw) == IMG.DIGEST && raw.modules_user.name in keys(names))
    fact("digest", IMG.digest(gd) == IMG.DIGEST)
    fact("is2", is2(gd))
    fact("undefined4", K.isCurrentProcedure(key("\$undefined_procedure"), 4, K.MODULE_system(gd)) !== nothing)
    fact("modules", all(m -> K.isCurrentModule(gd.modules, m.atom) === m, values(gd.modules.names)) &&
        length(gd.modules.names) == length(raw.modules.names))
    fact("procedures", all(all(get(m.procedures, (K.sym_key(p.definition.name), p.definition.arity), nothing) === p
        for p in values(m.procedures)) for m in gd.modules))
    fact("exports", all(all(haskey(m.public_, k) for k in m.public_order) for m in gd.modules))
    fact("operators", all(all(get(m.operators, K.sym_key(op[1]), nothing) === op && K.maybeOperatorName(gd, K.sym_key(op[1]))
        for op in values(m.operators)) for m in gd.modules))
    fact("not_an_operator", count(i -> K.maybeOperatorName(gd, key("s13_no_op_$i")), 1:200) < 100)
    fact("files", !isempty(gd.files_table) && all(sf -> gd.files_table[K.sym_key(sf.name)] === sf, values(gd.files_table)))
    ts = gd.thread
    m = K.lookupHTable(ts.mutex_table, key("s13_mutex"))
    fact("mutex", m != 0 && K.sym_text(ts.mutex_refs[Int(m)].id) == "s13_mutex")
    q = K.lookupHTable(ts.queue_table, key("s13_queue"))
    fact("queue", q != 0 && K.sym_text(ts.queue_refs[Int(q)].id) == "s13_queue")
    fact("thread", get(ts.thread_table, key("s13_thread"), UInt64(0)) == 7)
    fact("class", get(ts.debug_classes, key("s13_class"), false))
    status, out, err = session(gd, goal)
    fact("status", status)
    fact("err", repr(err))
    fact("out", repr(out))
    # the package's own state: the workload keeps it in LogicKernel's image, made by another process than this
    states = K._GD_TEMPLATES.states
    fact("own_state", haskey(states, T))
    if haskey(states, T)
        state = states[T]
        own = K.gd_template(T)
        fact("own_is2", is2(own))
        fact("own_kept", states[T] === state && own !== state.gd)
        fact("own_pid", K.current_prolog_flag(own, "pid").i == getpid())
    end
end
Base.invokelatest(facts, ARGS[1])
"""

@testset "a database of another process's package image has this process's keys" begin
    mktempdir() do dir
        pkg = joinpath(dir, "env", "S13SymkeyImage")
        mkpath(joinpath(pkg, "src"))
        depot = mkpath(joinpath(dir, "depot"))
        write(joinpath(pkg, "Project.toml"), _PACKAGE)
        write(joinpath(pkg, "src", "S13SymkeyImage.jl"), _IMAGE)
        reader = joinpath(dir, "reader.jl")
        write(reader, _READER)
        sep = Sys.iswindows() ? ';' : ':'
        child(args...) = addenv(
            `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) $args`,
            "LOGICKERNEL_TERM" => "reference",
            "JULIA_LOAD_PATH" => join([LOAD_PATH; joinpath(dir, "env")], sep),
            "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], sep)     # the image goes into the first depot
        )
        # the process that boots the database ends before the one that reads it starts
        made = lk_read_child(
            "test_s13symkey_image",
            child(
                "-e",
                "Base.compilecache(Base.identify_package(\"S13SymkeyImage\")); print(\"made\")"
            );
            seconds=1500.0
        )
        @test made == "made"
        text = lk_read_child("test_s13symkey_image", child(reader, _GOAL); seconds=1500.0)
        facts = Dict{String, String}()
        for line in eachline(IOBuffer(text))
            startswith(line, "FACT ") || continue
            name, value = split(chopprefix(line, "FACT "), '='; limit=2)
            facts[name] = value
        end
        @test facts["moved"] == "true"                          # else the rows below say nothing
        @test facts["raw_stale"] == "true"
        @test facts["plain_tables_stale"] == "true"
        @test facts["plain_is2"] == "false"
        @test facts["plain_terms_right"] == "true"              # a copied term makes its key from its name
        @test facts["stale"] == "none"                          # no key of the other process is left anywhere
        @test facts["wrong_terms"] == "0"
        @test facts["raw_unchanged"] == "true"
        @testset "$name" for name in (
            "digest", "is2", "undefined4", "modules", "procedures", "exports", "operators",
            "not_an_operator", "files", "mutex", "queue", "thread", "class"
        )
            @test facts[name] == "true"
        end
        @test facts["status"] == "0"
        @test facts["err"] == repr("")
        @test facts["out"] == repr(_ANSWERS)
        # without the workload (LocalPreferences.toml) the package keeps no state
        if facts["own_state"] == "true"
            @test facts["own_is2"] == "true"
            @test facts["own_kept"] == "true"
            @test facts["own_pid"] == "true"
        end
    end
end
