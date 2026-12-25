# ORIGINAL: white-box rows of LB14's first slice of the target's branch-local slot sharing (swipl-devel af9e2e7e): the clause flag CL_SHARED_SLOTS
# (pl-incl.h:1175, 0x0800) and field `shared_base` (pl-incl.h:1587), and the state file's side of them in pl-qlf.c: CLAUSE_SHARED_SLOTS 0x10
# (pl-qlf.c:231), clauseFlags (2901), saveWicClause (2936-2937: `qlfPutUInt32(clause->shared_base)` right after the flags), loadClauseFlags
# (1420-1438: the base is read when the flag is set, also with `skip`, and stored only without it) and loadPredicate (1490: `shared_base = 0`,
# 1491-1492: prolog_vars and variables are `(clsize_t) qlfGetUInt32(fd)`, the pin's `(unsigned short)` cast is gone). No swipl-devel counterpart for
# a static C function (swipl cannot be asked for one), so a row calls the Julia function; the expected bytes are worked out BY HAND from the C text
# (`git show af9e2e7e:src/pl-qlf.c`), a comment per row naming the line's logic. The byte forms are those of test_qlfb_save2.jl: qlfPutUInt32(n)
# is n in 7-bit groups, the LOW group first, 0x80 on the LAST byte (so 3 is 0x83, 0x11 is 0x91); XR_FILE '-' is [9, '-'], its XR_REF [0, 0x81].
# UNVERIFIED on the kernel: the gate decides (nothing in this file was run when written).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
const _R_PAYLOAD = Union{Int64, Float64, String, BigInt, Rational{BigInt}}
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_RDB`, `_radd!`

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _lb_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"What `f(state)` answers and the bytes it wrote; `state` is a writer's state (XR administration started) on a memory stream."
function _lb_run(f; obfuscate::Int=0)
    return _lb_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        st.obfuscate = obfuscate
        LK.initXR(st)
        f(st)
    end
end

_lb_u32(n::Integer) = _lb_fd(w -> LK.qlfPutUInt32(UInt32(n), w))[2]
_lb_i64(n::Integer) = _lb_fd(w -> LK.qlfPutInt64(Int64(n), w))[2]
_lb_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")
_lb_atom(s) = LK.mk_sym(_R, Symbol(s))

"A state of `_R` reading `bytes`, with a load state that moved nothing and a fresh XR table (as test_qlfb_save2.jl's `_s8_rstate`)."
function _lb_rstate(bytes::Vector{UInt8}; version::Int=72)
    st = LK.wic_state{_R}()
    st.wicFd = _lb_in(bytes)
    st.saved_version = version
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

"The definition of the procedure `name/ar` of `user`."
_lb_defof(db, name, ar) = LK.lookupProcedure(_lb_atom(name), ar, db.user).definition

"The bytes of the record of the predicate `name/ar` holding the clause `cl`, as `loadPredicate` reads it: the functor entry, the flags 0, the clause, `X`."
function _lb_record(db, cl, name::String, ar::Integer)
    ld = db.ld
    _, bytes = _lb_run() do st
        LK.saveXRFunctor(
            ld, st, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _lb_atom(name)), ar)
        )
        LK.qlfPutUInt32(UInt32(0), st.wicFd)
        LK.saveWicClause(ld, st, cl)
        LK.Sputc(Int('X'), st.wicFd)
        nothing
    end
    return bytes
end

"Save `cl` as the record of `lname/ar` and load it: the clause `loadPredicate` made (the first of `lname/ar`)."
function _lb_load(db, cl, lname::String, ar::Integer)
    ld = db.ld
    ld.modules_source = db.user.index
    st = _lb_rstate(vcat(_lb_record(db, cl, lname, ar), UInt8[0x55]))
    LK.loadPredicate(ld, st, false) || error("loadPredicate failed for $lname")
    LK.Sgetc(st.wicFd) == 0x55 || error("loadPredicate of $lname did not stop after the X")
    return _lb_defof(db, lname, ar).impl_clauses.first_clause.clause
end

@testset "the constants: CL_SHARED_SLOTS 0x0800 (pl-incl.h:1175), CLAUSE_SHARED_SLOTS 0x10 (pl-qlf.c:231), clean of the other bits" begin
    @test LK.CL_SHARED_SLOTS === UInt32(0x0800)
    @test LK.CLAUSE_SHARED_SLOTS === UInt32(0x10)
    # no other clause flag owns the bit (pl-incl.h:1162-1176: 0x0001 .. 0x0400 and CL_DEF_REF 0x1000)
    others = (
        LK.CL_ERASED, LK.UNIT_CLAUSE, LK.HAS_BREAKPOINTS, LK.GOAL_CLAUSE, LK.COMMIT_CLAUSE,
        LK.DBREF_CLAUSE, LK.CL_BODY_CONTEXT, LK.SSU_COMMIT_CLAUSE, LK.SSU_CHOICE_CLAUSE,
        LK.CL_HEAD_TERMS
    )
    @test !isempty(others)
    @test all(f -> (f & LK.CL_SHARED_SLOTS) == 0, others)
    # no other state-file clause flag owns the bit (pl-qlf.c:226-231)
    qothers = (
        LK.CLAUSE_UNIT_CLAUSE, LK.CLAUSE_SSU_COMMIT, LK.CLAUSE_SSU_CHOICE,
        LK.CLAUSE_HEAD_TERMS
    )
    @test all(f -> (f & LK.CLAUSE_SHARED_SLOTS) == 0, qothers)
end

@testset "Clause.shared_base: the field is a clsize_t, 0 in every clause the kernel builds; sizeofClause stays (code_size narrows, shared_base fills its word)" begin
    @test fieldtype(LK.clause{_R, LK.definition{_R}}, :shared_base) === LK.clsize_t
    @test LK.clsize_t === UInt32
    db = _RDB()
    fact = _radd!(db, _rf("lb14_f", _rg(5)))
    @test fact.shared_base == 0 && (fact.flags & LK.CL_SHARED_SLOTS) == 0
    rule = _radd!(db, _rf("lb14_r", _rv(1)), _rf("lb14_f", _rv(1)))
    @test rule.shared_base == 0 && (rule.flags & LK.CL_SHARED_SLOTS) == 0
    # pl-incl.h:1581-1588 at the target: ..., code_size (4 bytes), shared_base (4 bytes), codes[]: the two share the 8 bytes `code code_size` had
    @test LK.sizeofClause(0) == 8 && LK.sizeofClause(3) == 11
    # a clause read from a state file starts with shared_base 0 (pl-qlf.c:1490)
    cl2 = _lb_load(db, fact, "lb14_loaded", 1)
    @test cl2.shared_base == 0 && (cl2.flags & LK.CL_SHARED_SLOTS) == 0
end

@testset "clauseFlags (pl-qlf.c:2901): CL_SHARED_SLOTS to CLAUSE_SHARED_SLOTS 0x10, with the other bits as before" begin
    db = _RDB()
    cl = _radd!(db, _rf("lb14_cf", _rg(1)))
    cl.flags = LK.CL_SHARED_SLOTS
    @test LK.clauseFlags(cl) == 0x10
    cl.flags = LK.UNIT_CLAUSE | LK.CL_SHARED_SLOTS
    @test LK.clauseFlags(cl) == 0x11
    cl.flags = LK.SSU_COMMIT_CLAUSE | LK.CL_HEAD_TERMS | LK.CL_SHARED_SLOTS
    @test LK.clauseFlags(cl) == 0x1a
    cl.flags = ~UInt32(LK.CL_SHARED_SLOTS)                       # every flag but the one: bit 0x10 stays clear
    @test (LK.clauseFlags(cl) & 0x10) == 0
    cl.flags = UInt32(0)
    @test LK.clauseFlags(cl) == 0
    @test LK.clauseFlags(cl) isa UInt32
end

@testset "saveWicClause exact bytes (pl-qlf.c:2936-2937): shared_base follows the flags exactly when CL_SHARED_SLOTS is set" begin
    db = _RDB()
    ld = db.ld
    cl = _radd!(db, _rf("lb14_x1", _rg(5)), nothing)
    @test cl.codes[1] == LK.H_SMALLINT && cl.codes[end] == LK.I_EXITFACT &&
        length(cl.codes) == 3
    pin(name) = findfirst(==(name), LK._PIN_VMI_NAMES) - 1
    instr = vcat(_lb_u32(LK.V_H_INTEGER), _lb_i64(5), _lb_u32(pin(:I_EXITFACT)))
    head = vcat(UInt8['C'], _lb_u32(0), UInt8[9, UInt8('-')], UInt8[0, 0x81])   # the line, the owner file (XR_FILE '-' id 1), the source file (XR_REF 1)
    counts = vcat(_lb_u32(cl.prolog_vars), _lb_u32(cl.variables))
    # a flagged clause: the counts, the flags 0x01|0x10 = 0x11 (one byte 0x91), then the base 3 (one byte 0x83), then the instructions
    cl.flags = LK.UNIT_CLAUSE | LK.CL_SHARED_SLOTS
    cl.shared_base = 3
    r, bytes = _lb_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test r === nothing
    @test bytes == vcat(head, counts, UInt8[0x91], UInt8[0x83], instr)
    @test bytes[(length(head) + length(counts) + 1):(length(head) + length(counts) + 2)] ==
        UInt8[0x91, 0x83]
    # a base of 200 is the two-byte varint (200 = 0x48 + 1*128: low group 0x48, last byte 0x81 | 0x80 = 0x81)
    cl.shared_base = 200
    r, bytes = _lb_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes == vcat(head, counts, UInt8[0x91], _lb_u32(200), instr)
    @test length(_lb_u32(200)) == 2
    # without the flag the base is not written, whatever the field holds (the C guards the put with `ison(clause, CL_SHARED_SLOTS)`)
    cl.flags = LK.UNIT_CLAUSE
    cl.shared_base = 3
    r, bytes = _lb_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes == vcat(head, counts, UInt8[0x81], instr)
    cl.shared_base = 0
    r2, bytes2 = _lb_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes2 == bytes
end

@testset "loadClauseFlags (pl-qlf.c:1420-1438): the base is read when the flag is set, also with skip; stored only without skip" begin
    db = _RDB()
    cl = _radd!(db, _rf("lb14_lf", _rg(1)))
    fl(x) = _lb_u32(x)
    # flags 0x10 then the base 7, then a marker byte: the flag sets CL_SHARED_SLOTS alone (the flags REPLACE the clause's), the base is stored
    cl.flags = UInt32(0xffff)
    cl.shared_base = 0
    st = _lb_rstate(vcat(fl(0x10), fl(7), UInt8[0x55]))
    LK.loadClauseFlags(st, cl, false)
    @test cl.flags == LK.CL_SHARED_SLOTS
    @test cl.shared_base == 7
    @test LK.Sgetc(st.wicFd) == 0x55                              # both numbers consumed, nothing more
    # the other bits together with it: 0x01|0x08|0x10 = UNIT_CLAUSE | CL_HEAD_TERMS | CL_SHARED_SLOTS
    st = _lb_rstate(vcat(fl(0x19), fl(300), UInt8[0x55]))
    LK.loadClauseFlags(st, cl, false)
    @test cl.flags == (LK.UNIT_CLAUSE | LK.CL_HEAD_TERMS | LK.CL_SHARED_SLOTS)
    @test cl.shared_base == 300
    @test LK.Sgetc(st.wicFd) == 0x55
    # skip: the base is read (the stream advances) but neither the flags nor the base are stored
    cl.flags = UInt32(0xffff)
    cl.shared_base = 9
    st = _lb_rstate(vcat(fl(0x10), fl(7), UInt8[0x55]))
    LK.loadClauseFlags(st, cl, true)
    @test cl.flags == 0xffff && cl.shared_base == 9
    @test LK.Sgetc(st.wicFd) == 0x55
    # no CLAUSE_SHARED_SLOTS: no base follows, the field stays, the byte after the flags is the marker
    cl.shared_base = 9
    st = _lb_rstate(vcat(fl(0x01), UInt8[0x55]))
    LK.loadClauseFlags(st, cl, false)
    @test cl.flags == LK.UNIT_CLAUSE && cl.shared_base == 9
    @test LK.Sgetc(st.wicFd) == 0x55
end

@testset "saveWicClause / loadPredicate round trip: shared_base and CL_SHARED_SLOTS survive; prolog_vars and variables are a full clsize_t" begin
    db = _RDB()
    cl = _radd!(db, _rf("lb14_rt", _rg(5)), nothing)
    cl.flags |= LK.CL_SHARED_SLOTS
    cl.shared_base = 2
    cl2 = _lb_load(db, cl, "lb14_rt_a", 1)
    @test (cl2.flags & LK.CL_SHARED_SLOTS) != 0
    @test cl2.shared_base == 2
    @test cl2.codes == cl.codes && !isempty(cl2.codes)
    @test (cl2.flags & LK.UNIT_CLAUSE) == (cl.flags & LK.UNIT_CLAUSE)
    # counts past 16 bits: the pin's reader cast them to unsigned short, the target's does not; 70001 = 0x11171 would read as 4465
    cl.shared_base = 70000
    cl.prolog_vars = LK.clsize_t(70001)
    cl.variables = LK.clsize_t(70002)
    cl3 = _lb_load(db, cl, "lb14_rt_b", 1)
    @test cl3.shared_base == 70000
    @test cl3.prolog_vars == 70001 && cl3.variables == 70002
    @test 70001 % UInt16 == 4465                                  # the value the old cast gave: the row can tell the two readers apart
    # a clause without the flag round-trips with base 0
    cl.flags = cl.flags & ~LK.CL_SHARED_SLOTS
    cl.prolog_vars = LK.clsize_t(1)
    cl.variables = LK.clsize_t(1)
    cl4 = _lb_load(db, cl, "lb14_rt_c", 1)
    @test cl4.shared_base == 0 && (cl4.flags & LK.CL_SHARED_SLOTS) == 0
end
