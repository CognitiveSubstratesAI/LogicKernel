# ORIGINAL: TAIL1's rows — fifteen small names of swipl-devel 18168e629eab (the pin) written in src/: pl-op.c `copyOperatorSymbol`, `freeOperatorSymbol`
# (92-111), pl-idgset.c `lock_set`, `unlock_set` (79-97, the O_PLMT branch after IDG1), pl-setup.c `freeStacks`, `initAltSignalStack`, `agc_handler`,
# pl-modul.c `unallocList`, `unallocProcedureSymbol`, pl-string.c `addUTF8Buffer`, `backSkipUTF8`, pl-termhash.c `push_var`, `push_attvar`, pl-thread.c
# `_syscall0` (as `gettid`) and `dummy_handler`. They are file statics, table hooks and signal handlers that swipl 10.1.20 cannot be asked about from
# Prolog, so the expected values are the C at the pin, hand-written, each testset naming the lines it follows (the convention of test_locgap1.jl).
# test/core_lang/test_tail1.jl — on every term type:
#   * copyOperatorSymbol: the copy has the key atom, the three types and the three priorities of the record, each kind distinct so a swapped index is seen;
#     freeOperatorSymbol answers nothing; lock_set answers `nothing` without `lingering` and a held stripe with it, unlock_set releases it (IDG1: the O_PLMT branch, rows moved from the macros);
#   * freeStacks!: stacks with content (a term reference, a variable cell on the global stack, a trail entry) are all empty with every top 0, twice the same,
#     and `allocStacks!` + `emptyStacks!` make an engine that can make a term reference again;
#   * initAltSignalStack: SIGSTKSZ bytes, the answer false (no handler is installed here, see the DIVERGES), a second call makes a new buffer;
#     agc_handler: the answer is `AGC_wanted() && !blocked`; unallocList empties the list; unallocProcedureSymbol (only when `unallocProcedure!` is defined:
#     it is proc1's) releases an unshared procedure;
#   * addUTF8Buffer / backSkipUTF8: the UTF-8 bytes of 1-, 2-, 3- and 4-byte characters appended to a non-empty buffer, and the way back from the end;
#   * push_var / push_attvar: the walk's number of the variable is recorded; gettid: the kernel's thread id (against /proc on Linux); dummy_handler: the flag;
#   * the two trie names that are NOT written, declared EQUIVALENT (D-1443: the construct file:line and a probe row each, below): pl-trie.c `move_buffer`
#     (the construct is src/pl-trie.jl:3073-3074, a state that is a record of the pool from the first call, so nothing is moved to a heap state at a retry)
#     and `grow_codes` (src/pl-trie.jl:3334-3342 `add_vmi!`/`add_vmi_d!`, `push!` onto a Vector that grows by itself).
# NOT HERE: `dummy_handler` and `_syscall0` are `#if`-ed out of the Linux build of the C (a timer-wait build; a libc with no `gettid`), so no swipl run reaches them.
# Mutation-tested by tools/mutants/TAIL1.py.
# UNVERIFIED on the kernel: gate decides (nothing in this file was run when it was written).
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _TL = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_tl_ld(::Type{T}) where {T} = LK.PL_local_data{T}(LK.PL_global_data{T}())

@testset "copyOperatorSymbol (pl-op.c:92-102), freeOperatorSymbol (:104-111): the record copied field by field, the name's reference" begin
    # UNVERIFIED on the kernel: gate decides
    T = _TL
    key = lk_sym(T, :tail1_op)
    # the three types and the three priorities differ, so a swapped index shows
    op = (key, (UInt8(1), UInt8(2), UInt8(3)), (Int16(100), Int16(200), Int16(300)))
    atoms = LK.do_init_atoms!(LK.atoms_t())
    syms = LK.atom_symbols{T}()
    w = LK._registered_atom_word!(atoms, syms, key)           # the caller's own reference
    refs() = LK.ATOM_REF_COUNT(@atomic LK.fetchAtomArray(atoms, LK.indexAtom(w)).references)
    r0 = refs()
    cp = LK.copyOperatorSymbol(atoms, syms, key, op)          # *o2 = *op
    @test refs() == r0 + 1                                    # PL_register_atom(name)
    @test cp[1] === op[1]
    @test cp[2] == (UInt8(1), UInt8(2), UInt8(3))
    @test cp[3] == (Int16(100), Int16(200), Int16(300))
    @test cp === op                                           # element by element; `==` on a term is refused (alt_term.jl)
    @test cp isa LK._operator{T}
    # an operator with only one kind set (the others OP_INHERIT = 0)
    op2 = (key, (UInt8(0), UInt8(0), UInt8(7)), (Int16(0), Int16(0), Int16(700)))
    cp2 = LK.copyOperatorSymbol(atoms, syms, key, op2)
    @test cp2[2] == (UInt8(0), UInt8(0), UInt8(7)) &&
        cp2[3] == (Int16(0), Int16(0), Int16(700))
    # freeOperatorSymbol: PL_unregister_atom(name); freeHeap is the garbage collector's, the record is as it was
    @test refs() == r0 + 2
    @test LK.freeOperatorSymbol(atoms, syms, key, op) === nothing
    @test refs() == r0 + 1
    @test op[3] == (Int16(100), Int16(200), Int16(300))
end

@testset "lock_set, unlock_set (pl-idgset.c:79-97, the O_PLMT branch; IDG1): no lock without `lingering`, a held stripe with it" begin
    # UNVERIFIED on the kernel: gate decides
    ld = _tl_ld(_TL)
    set = LK.idg_set{Int}()
    @test LK.lock_set(ld, set, nothing) === nothing           # pl-idgset.c:90 `return NULL` (lingering NULL: nothing to lock)
    @test LK.unlock_set(nothing) === nothing                  # :94-96 `if ( m )`: nothing to release for NULL
    m = LK.lock_set(ld, set, :owner)                          # :82-88: the stripe mutex, locked
    @test m isa ReentrantLock && islocked(m)
    @test LK.unlock_set(m) === nothing
    @test !islocked(m)                                        # :95 simpleMutexUnlock(m)
end

@testset "freeStacks (pl-setup.c): every stack empty, every top 0; twice the same; the stacks can be made again" begin
    # UNVERIFIED on the kernel: gate decides
    T = _TL
    ld = _tl_ld(T)
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_variable(ld, t)                            # a cell on the global stack
    LK._vword!(ld, LK.mk_gnd(T, 1.5))                         # a value on the global stack: its table entry and its box
    @test !isempty(ld.vtable) && !isempty(ld.vbox)
    LK._trail_push!(ld, UInt64(1))                            # a trail entry
    resize!(ld.astack, 4)
    ld.aTop = 2
    # counts and tops that freeStacks resets (set by hand: no frame or query is open here)
    ld.lTop = max(ld.lTop, 1)
    ld.nframes = 2
    ld.nchoices = 1
    ld.nfliframes = 1
    ld.nqueries = 1
    ld.trail_size = 9
    @test ld.gTop != 0 && !isempty(ld.gstack)
    @test ld.lTop != 0 && ld.nframes != 0 && ld.nchoices != 0 && ld.nfliframes != 0 &&
        ld.nqueries != 0
    @test ld.trail_size != 0 && ld.aTop != 0
    @test !isempty(ld.slots) && !isempty(ld.trail) && !isempty(ld.astack)
    @test LK.freeStacks!(ld) === nothing                      # if ( gBase ) .. if ( tBase ) .. if ( aBase )
    @test isempty(ld.gstack) && isempty(ld.vtable) && isempty(ld.vbox) && ld.gTop == 0
    @test isempty(ld.slots) && isempty(ld.slot_values) && ld.lTop == 0
    @test ld.nframes == 0 && ld.nchoices == 0 && ld.nfliframes == 0 && ld.nqueries == 0
    @test isempty(ld.trail) && ld.trail_size == 0
    @test isempty(ld.astack) && ld.aTop == 0
    # a second call: the guards (`if ( gBase )`) keep it a no-op
    @test LK.freeStacks!(ld) === nothing
    @test isempty(ld.gstack) && isempty(ld.slots) && isempty(ld.trail) && isempty(ld.astack)
    @test ld.gTop == 0 && ld.lTop == 0 && ld.aTop == 0 && ld.trail_size == 0
    # the stacks are made again
    @test LK.allocStacks!(ld)
    LK.emptyStacks!(ld)
    @test LK.PL_new_term_ref(ld) != 0
    # a thread with nothing on its stacks: no error, every top stays 0
    ld2 = _tl_ld(T)
    LK.freeStacks!(ld2)
    @test isempty(ld2.gstack) && ld2.gTop == 0 && ld2.lTop == 0
end

@testset "initAltSignalStack (pl-setup.c): SIGSTKSZ bytes, no handler installed, the answer false" begin
    # UNVERIFIED on the kernel: gate decides
    @test LK.SIGSTKSZ == 8192                                  # <bits/sigstack.h> of Linux x86-64 and aarch64
    st = LK.alt_signal_stack()
    @test st.alt_stack === nothing
    @test LK.initAltSignalStack(st) === false
    @test st.alt_stack isa Vector{UInt8} && length(st.alt_stack) == LK.SIGSTKSZ
    first_buf = st.alt_stack
    @test LK.initAltSignalStack(st) === false                  # LD->signal.alt_stack = malloc(SIGSTKSZ) again
    @test length(st.alt_stack) == 8192 && st.alt_stack !== first_buf
end

@testset "agc_handler (pl-setup.c): the collector is called when one is wanted and the collector is not blocked" begin
    # UNVERIFIED on the kernel: gate decides
    ld = _tl_ld(_TL)
    @test ld.gc.status.blocked == 0
    @test LK.agc_handler(ld, 0, true) === true                 # AGC_wanted() && !gc_status.blocked
    @test LK.agc_handler(ld, 0, false) === false               # nothing wanted
    ld.gc.status.blocked = 1
    @test LK.agc_handler(ld, 0, true) === false                # blocked
    @test LK.agc_handler(ld, 0, false) === false
    ld.gc.status.blocked = 2
    @test LK.agc_handler(ld, 0, true) === false
    ld.gc.status.blocked = 0
    @test LK.agc_handler(ld, 0, true) === true
end

@testset "unallocList (pl-modul.c): the cells are freed, the list is empty" begin
    # UNVERIFIED on the kernel: gate decides
    v = [1, 2, 3]
    @test LK.unallocList(v) === nothing                        # for(; c; c=n) { n = c->next; freeHeap(c, sizeof(*c)); }
    @test isempty(v)
    @test LK.unallocList(Int[]) === nothing                    # NULL: the loop does not run
end

@testset "unallocProcedureSymbol (pl-modul.c): unallocProcedure of the table's value (needs proc1's unallocProcedure!)" begin
    # UNVERIFIED on the kernel: gate decides
    if isdefined(LK, :unallocProcedure!)
        T = _TL
        gd = LK.PL_global_data{T}()
        proc = LK.lookupProcedure(lk_sym(T, :tail1_p), 0, LK.MODULE_user(gd))
        def = proc.definition
        @test def.module_ != 0
        @test LK.unallocProcedureSymbol(gd, sym_key(lk_sym(T, :tail1_p)), proc) === nothing
        @test def.module_ == 0                                 # unallocProcedure: no other procedure shares it, `def->module = NULL`
    else
        @test hasmethod(
            LK.unallocProcedureSymbol, Tuple{LK.PL_global_data{_TL}, Any, LK.Procedure{_TL}}
        )
    end
end

@testset "addUTF8Buffer, backSkipUTF8 (pl-string.c): utf8_put_char into a buffer; the way back with utf8_backskip_char" begin
    # UNVERIFIED on the kernel: gate decides
    b = UInt8[0x21]                                            # a non-empty buffer
    for c in Int[0x41, 0xe9, 0x20ac, 0x1f600]              # pl-string.c addUTF8Buffer(Buffer b, int c)
        LK._string_addUTF8Buffer(b, c)
    end
    # expected: utf8_put_char's bytes (RFC 3629), hand-written
    @test b == UInt8[0x21, 0x41, 0xc3, 0xa9, 0xe2, 0x82, 0xac, 0xf0, 0x9f, 0x98, 0x80]
    # the way back from the end, 1-based: the 4-byte character starts at index 8
    @test LK._string_backSkipUTF8(b, 1, length(b) + 1) == (8, 0x1f600)
    @test LK._string_backSkipUTF8(b, 1, 8) == (5, 0x20ac)
    @test LK._string_backSkipUTF8(b, 1, 5) == (3, 0xe9)
    @test LK._string_backSkipUTF8(b, 1, 3) == (2, 0x41)
    @test LK._string_backSkipUTF8(b, 1, 2) == (1, 0x21)
    # `start` stops the skip over continuation bytes (`s > start`): the index is `start`
    @test LK._string_backSkipUTF8(b, 9, length(b) + 1)[1] == 9
    # the two entries agree with pl-read.jl's, whose definitions they are
    b2 = UInt8[]
    LK.addUTF8Buffer(b2, Int(0x20ac))
    @test b2 == UInt8[0xe2, 0x82, 0xac]
    @test LK._string_backSkipUTF8(b2, 1, 4) == LK.backSkipUTF8(b2, 1, 4) == (1, 0x20ac)
end

@testset "push_var, push_attvar (pl-termhash.c): the variable's number is recorded, the answer true" begin
    # UNVERIFIED on the kernel: gate decides
    T = _TL
    state = LK.sha1_state(LK.HASH_SHA1)
    v1 = mk_var(T, LK.fresh_var_keys!(1))
    v2 = mk_var(T, LK.fresh_var_keys!(1))
    v3 = mk_var(T, LK.fresh_var_keys!(1))
    @test isempty(state.vars)
    state.var_count[] = 1                                      # the caller counts first (`var_count++`)
    @test LK.push_var(v1, state) === true
    @test state.vars[var_key(v1)] == 0                         # the first variable is number 0
    state.var_count[] = 2
    @test LK.push_var(v2, state) === true
    @test state.vars[var_key(v2)] == 1
    @test state.vars[var_key(v1)] == 0 && length(state.vars) == 2
    state.var_count[] = 3
    @test LK.push_attvar(v3, state) === true                   # the same record as push_var's
    @test state.vars[var_key(v3)] == 2 && length(state.vars) == 3
end

@testset "gettid (pl-thread.c:129-133, `_syscall0(pid_t, gettid)`): the kernel's thread id of the calling thread" begin
    # UNVERIFIED on the kernel: gate decides
    if Sys.islinux()
        @test LK.SYS_gettid == (Sys.ARCH === :x86_64 ? 186 : 178)   # __NR_gettid of <asm/unistd.h>
        id = LK.gettid()
        @test id isa Int32 && id > 0
        stat = read("/proc/thread-self/stat", String)
        @test id == parse(Int32, first(split(stat)))               # field 1 of the stat of the calling thread
        @test LK.gettid() == id                                    # the same thread, the same id
    else
        @test_skip false
    end
end

@testset "dummy_handler (pl-thread.c:1126-1140): the alarm of the shutdown wait sets exit_wait_timeout" begin
    # UNVERIFIED on the kernel: gate decides
    st = LK.exit_wait_state()
    @test st.exit_wait_timeout === false                       # static bool exit_wait_timeout = false
    @test LK.dummy_handler(st, 14) === nothing                 # exit_wait_timeout = true
    @test st.exit_wait_timeout === true
    @test LK.dummy_handler(st, 14) === nothing                 # idempotent
    @test st.exit_wait_timeout === true
end

# ---- the two EQUIVALENT trie names (D-1443): a probe row each, through a program ----

"The first integer answer of every solution of `name/1` of the program text `src` (at most 2000)."
function _tl_rows(::Type{T}, src::String, name::Symbol)::Vector{Any} where {T}
    path = tempname() * ".pl"
    write(path, src)
    gd = LK.PL_global_data{T}()
    ld = LK.PL_local_data{T}(gd)
    st, _ = LK.load_file!(gd, ld, path)
    rm(path; force=true)
    st === :ok || return Any[:load_failed]
    proc = LK.isCurrentProcedure(sym_key(lk_sym(T, name)), 1, LK.MODULE_user(gd))
    (proc === nothing || !LK.isDefinedProcedure(gd, proc)) && return Any[:undefined]
    sols = Any[]
    fid = LK.PL_open_foreign_frame(ld)
    a = LK.PL_new_term_refs(ld, 1)
    LK.putSlotValue!(ld, a + 1, mk_var(T, LK.fresh_var_keys!(1)), LK.PutVarMap())
    qid = LK.PL_open_query(
        gd, ld, nothing, LK.PL_Q_CATCH_EXCEPTION | LK.PL_Q_EXT_STATUS, proc, a
    )
    n = 0
    while (n += 1) <= 2000
        rc = LK.PL_next_solution(gd, ld, qid)
        if rc == LK.PL_S_TRUE || rc == LK.PL_S_LAST
            r = lk_answers(ld, a)[1]
            push!(sols, kind(r) === GND ? lk_value(r) : :not_a_number)
            rc == LK.PL_S_LAST && break
        else
            push!(sols, rc == LK.PL_S_EXCEPTION ? :exception : :done)
            break
        end
    end
    LK.PL_close_query(ld, qid)
    LK.PL_close_foreign_frame(ld, fid)
    return sols
end

const _TL_PROGRAM = """
fill(N, N, _) :- !.
fill(I, N, Tr) :- I1 is I+1, trie_insert(Tr, f(I1), I1), fill(I1, N, Tr).
% move_buffer's probe: the state of an enumeration survives its retries; two live at once, each its own
mv1(R) :- trie_new(T), fill(0, 300, T), findall(V, trie_gen(T, _, V), Vs),
    length(Vs, N), sum_list(Vs, S), R is N*1000000+S.
mv2(R) :- trie_new(T), fill(0, 4, T),
    findall(x, (trie_gen(T, K1, _), trie_gen(T, K2, _), K1 @< K2), L), length(L, R).
mv3(R) :- trie_new(T), fill(0, 3, T), trie_gen(T, f(1), V), trie_gen(T, f(2), W), R is V*10+W.
% grow_codes' probe: a compiled trie of 1000 keys holds far more than the 512 codes of its first allocation
gc1(R) :- trie_new(T), fill(0, 1000, T), findall(I, trie_gen_compiled(T, f(I), _), Is),
    length(Is, N), sum_list(Is, S), R is N*1000000+S.
gc2(R) :- trie_new(T), fill(0, 1000, T), findall(I, trie_gen_compiled(T, f(I), _), Is),
    min_list(Is, Lo), max_list(Is, Hi), R is Lo*10000+Hi.
"""

@testset "move_buffer (pl-trie.c:4049, EQUIVALENT: src/pl-trie.jl:3073-3074 `alloc_foreign_state!`): an enumeration's state outlives its retries" begin
    # UNVERIFIED on the kernel: gate decides
    T = _TL
    # 300 answers through retries of one state: the count and the sum of every value, in one findall
    @test first(_tl_rows(T, _TL_PROGRAM, :mv1)) == 300 * 1000000 + sum(1:300)
    # two states live at once (the inner one is retried inside each answer of the outer): the pairs K1 @< K2 of 4 keys
    @test first(_tl_rows(T, _TL_PROGRAM, :mv2)) == 6
    # two enumerations, the first with a choice point still open when the second runs
    @test first(_tl_rows(T, _TL_PROGRAM, :mv3)) == 12
end

@testset "grow_codes (pl-trie.c:4518, EQUIVALENT: src/pl-trie.jl:3334-3342 `add_vmi!`/`add_vmi_d!`): the code grows past 512, 1024, 2048 words in order" begin
    # UNVERIFIED on the kernel: gate decides
    T = _TL
    tr = LK.trie_create(T)
    st = LK.init_trie_compile_state(tr)
    # 2600 codes, one and two words at a time, across the thresholds of grow_codes (sz = max(cmax, 512), doubled while ctop + minfree > sz)
    for i in 1:1000
        LK.add_vmi!(st, LK.code(i))
    end
    for i in 1:800
        LK.add_vmi_d!(st, LK.code(i), LK.code(7 * i))
    end
    @test length(st.codes) == 1000 + 2 * 800
    @test st.codes[1:1000] == LK.code.(1:1000)                 # nothing lost or moved when the buffer grew
    @test st.codes[1001] == LK.code(1) && st.codes[1002] == LK.code(7)
    @test st.codes[end - 1] == LK.code(800) && st.codes[end] == LK.code(5600)
    @test all(
        st.codes[1000 + 2 * i - 1] == LK.code(i) &&
            st.codes[1000 + 2 * i] == LK.code(7 * i) for i in 1:800
    )
    # the compiled form of a trie of 1000 keys answers every key (its code is far over 512 words)
    r = _tl_rows(T, _TL_PROGRAM, :gc1)
    @test first(r) == 1000 * 1000000 + sum(1:1000)
    @test first(_tl_rows(T, _TL_PROGRAM, :gc2)) == 1 * 10000 + 1000
end
