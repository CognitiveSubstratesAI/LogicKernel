# ORIGINAL: white-box rows of the clause and file-open group of the save side of pl-qlf.c that QLFB8 ported in src/pl-qlf.jl: saveWicClause (the
# instruction and operand loops, pl-qlf.c:2901-3108), openPredicateWic, writeWicHeader (3145-3196), qlfOpen, qlfClose, qlfSaveSource (3737-3797,
# 3996-4009), qlfStartModule, qlfStartSubModule, qlfStartFile, qlfEndPart (4013-4090). No swipl-devel counterpart for a static C function of
# pl-qlf.c, so a row calls the Julia function. TWO kinds of row: (1) the ROUND TRIP per instruction family: a clause is compiled (`compileClause`),
# saved by `saveWicClause` after a predicate header written by `saveXRFunctor` (one writer state, so the XR ids of the reader's table agree), and read
# by `loadPredicate`: the loaded clause's `codes`, `literals`, `procedures`, variable counts and unit flag must equal the compiled one's; (2) EXACT
# BYTES worked out BY HAND from the C text at the pin 18168e629eab (`git show 18168e629eab:src/pl-qlf.c`), a comment per row naming the line's
# logic. The byte forms are those of test_qlfb_save.jl: qlfPutInt64(n) = the zig-zag of n in 7-bit groups, the LOW group first, 0x80 on the LAST
# byte; a string is its length by qlfPutInt64 then its bytes; qlfPutDouble the eight bytes of the IEEE word, least significant first; the XR codes
# XR_REF 0, ATOM 3, FUNCTOR 4, FILE 9, MODULE 10, NULL 14. The pin's number of an instruction is its index in `_PIN_VMI_NAMES` (pl-vmi.c order, from 0).
# UNVERIFIED on the kernel: the gate decides (nothing in this file was run when written); an expected value that is a guess is marked "GUESS", and
# a family row asserts that its instruction is in the compiled code (a GUESS at what the compiler emits).
using Test, LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const LK = LogicKernel
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))      # `fatal_text`: the process end, behind the halt seam
include(joinpath(@__DIR__, "rules_common.jl"))        # `_R`, `_rs`, `_rg`, `_rv`, `_rf`, `_rnil`, `_rcons`, `_rlist`, `_RDB`, `_radd!`, `_rops`, `_rcanonical`

"What `f(w)` answers and the bytes it wrote to a memory stream."
function _s8_fd(f)
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    w = LK.Sopenmem(bufp, sizep, "w")
    r = f(w)
    LK.Sclose(w)
    return (r, sizep[] == 0 ? UInt8[] : bufp[][1:sizep[]])
end

"What `f(state)` answers and the bytes it wrote; `state` is a writer's state (XR administration started) on a memory stream."
function _s8_run(f; obfuscate::Int=0)
    return _s8_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        st.obfuscate = obfuscate
        LK.initXR(st)
        f(st)
    end
end

_s8_bytes(f) = _s8_fd(f)[2]
_s8_code(cs...) = UInt8[UInt8(c) for c in cs]
_s8_in(bytes::Vector{UInt8}) = LK.Sopen_string(copy(bytes), length(bytes), "r")
_s8_u32(n::Integer) = _s8_bytes(w -> LK.qlfPutUInt32(UInt32(n), w))
_s8_i64(n::Integer) = _s8_bytes(w -> LK.qlfPutInt64(Int64(n), w))
_s8_f64(x::Float64) = _s8_bytes(w -> LK.qlfPutDouble(x, w))
"A string of the state file: its length by qlfPutInt64, then its bytes."
_s8_str(s::String) = _s8_bytes(w -> LK.qlfPutString(s, LK.STR_NOLEN, w))
"The pin's number of the instruction `name` (its index in pl-vmi.c order, from 0)."
_s8_pin(name::Symbol) = findfirst(==(name), LK._PIN_VMI_NAMES) - 1

"""
The XR entries the writer makes, simulated by hand from savedXRConstant/saveXR (pl-qlf.c:2525-2633): the first time a name is seen an entry, the next
time `XR_REF` and its id; a functor takes its id BEFORE its name's atom does. `(atom=f(text), func=f(text, arity))`.
"""
function _s8_xr()
    seen = Dict{Tuple, Int}()
    n = Ref(0)
    function atom(s::String)
        k = (:a, s)
        haskey(seen, k) && return vcat(UInt8[0], _s8_u32(seen[k]))
        n[] += 1
        seen[k] = n[]
        return vcat(UInt8[3], _s8_str(s))
    end
    function func(s::String, ar::Integer)
        k = (:f, s, Int(ar))
        haskey(seen, k) && return vcat(UInt8[0], _s8_u32(seen[k]))
        n[] += 1
        seen[k] = n[]
        return vcat(UInt8[4], atom(s), _s8_i64(ar))
    end
    return (atom=atom, func=func)
end

"A state of `_R` reading `bytes`, with a load state that moved nothing and a fresh XR table (as test_qlfb.jl's `_qx_state`)."
function _s8_rstate(bytes::Vector{UInt8}; version::Int=72)
    st = LK.wic_state{_R}()
    st.wicFd = _s8_in(bytes)
    st.saved_version = version
    st.wicFile = "x.qlf"
    st.load_state = LK.qlf_state{_R}("", "", false, nothing, nothing)
    LK.pushXrIdTable(st)
    return st
end

"The atom (symbol) `s` of the term type."
_s8_atom(s) = LK.mk_sym(_R, Symbol(s))

"The definition of the procedure `name/ar` of `user`."
_s8_defof(db, name, ar) = LK.lookupProcedure(_s8_atom(name), ar, db.user).definition

"""
The bytes of the record of a predicate `name/ar`, as `loadPredicate` reads it: the functor entry, the flags 0, the clause `cl` and `X`. ONE writer state
writes all three, so the ids of the reader's table agree with the saver's.
"""
function _s8_record(db, cl, name::String, ar::Integer; obfuscate::Int=0)
    ld = db.ld
    _, bytes = _s8_run(; obfuscate=obfuscate) do st
        LK.saveXRFunctor(
            ld, st, LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _s8_atom(name)), ar)
        )
        LK.qlfPutUInt32(UInt32(0), st.wicFd)
        LK.saveWicClause(ld, st, cl)
        LK.Sputc(Int('X'), st.wicFd)
        nothing
    end
    return bytes
end

"Save `cl` as the record of `lname/ar` and load it: the clause `loadPredicate` made (the first of `lname/ar`)."
function _s8_load(db, cl, lname::String, ar::Integer)
    ld = db.ld
    ld.modules_source = db.user.index
    bytes = _s8_record(db, cl, lname, ar)
    st = _s8_rstate(vcat(bytes, UInt8[0x55]))
    ok = LK.loadPredicate(ld, st, false)
    ok || error("loadPredicate failed for $lname")
    LK.Sgetc(st.wicFd) == 0x55 || error("loadPredicate of $lname did not stop after the X")
    return _s8_defof(db, lname, ar).impl_clauses.first_clause.clause
end

"The canonical texts of the literals of a clause."
_s8_lits(cl) = [_rcanonical(x) for x in cl.literals]

"""
The instructions and operands of `cl` with each procedure operand (CA1_PROC, CA1_LPROC) replaced by the procedure it names and each literal index of a
CA1_DATA operand by the canonical text of its literal. A clause loaded from a state file holds one procedure-table entry and one literal per operand;
the compiler's shares the entry of an `I_DEPART` with the `I_LCALL` that `lco` emits for it (pl-comp.jl:1887) and one literal for equal atoms
(the C6b operand of pl-comp.jl:1513-1524, a DIVERGES: upstream's operand is the procedure pointer / the atom word itself, equal on both sides).
"""
function _s8_resolved(cl)
    out = Any[]
    pc = LK.Code(cl, 1)
    while pc.pc <= length(cl.codes)
        op = LK.decode(pc)
        info = LK.codeTable(op)
        push!(out, op)
        for k in 1:info.arguments
            w = cl.codes[pc.pc + k]
            t = info.argtype[k]
            if t == LK.CA1_PROC || t == LK.CA1_LPROC
                push!(out, cl.procedures[Int(w)])
            elseif t == LK.CA1_DATA &&
                (op == LK.H_ATOM || op == LK.B_ATOM || op == LK.L_ATOM)
                li = LK.atom_literal(w)                       # the packed operand: literal index, atom index
                push!(
                    out, (li == 0 ? nothing : _rcanonical(cl.literals[li]), w & 0xffffffff)
                )
            elseif t == LK.CA1_DATA
                push!(out, w == 0 ? nothing : _rcanonical(cl.literals[Int(w)]))
            else
                push!(out, w)
            end
        end
        pc = LK.stepPC(pc)
    end
    return out
end

"""
Compile `head :- body` (a fact for `body` nothing), save it, load it as `lname`, and check the loaded clause against the compiled one; `ops` are the
instructions the row is about, which must be in the compiled code (GUESS at what the compiler emits).
"""
function _s8_family(db, label::String, head::_R, body, ops)
    cl = _radd!(db, head, body)
    @test cl !== nothing
    present = _rops(cl)
    for op in ops
        @test (UInt64(op) in present)
    end
    ar = kind(head) === SYM ? 0 : nchildren(head) - 1
    cl2 = _s8_load(db, cl, "qrl_" * label, ar)
    @test _s8_resolved(cl2) == _s8_resolved(cl)
    @test !isempty(_s8_resolved(cl))                        # both sides non-empty
    @test unique(cl2.procedures) == unique(cl.procedures)
    @test _s8_lits(cl2) == _s8_lits(cl)
    @test cl2.prolog_vars == cl.prolog_vars && cl2.variables == cl.variables
    @test (cl2.flags & LK.UNIT_CLAUSE) == (cl.flags & LK.UNIT_CLAUSE)
    return cl
end

# ── the round trip per instruction family of saveWicClause (pl-qlf.c:2901-3108) ──────────────────────────────────────────────────────────

@testset "saveWicClause / loadPredicate round trip: head arguments (H_ATOM, H_SMALLINT, H_FLOAT, H_STRING B and W, H_MPZ, functors, lists, variables)" begin
    db = _RDB()
    a, b = _rs("a"), _rs("b")
    X, Y, Z = _rv(1), _rv(2), _rv(3)
    # atoms and small integers (the tagged range, negative too): H_ATOM, H_SMALLINT -> V_H_INTEGER and back
    _s8_family(
        db,
        "hd_atom_int",
        _rf("qr1", a, _rg(5), _rg(-3), b, _rg(0)),
        nothing,
        (LK.H_ATOM, LK.H_SMALLINT, LK.I_EXITFACT)
    )
    # a float, byte strings (the empty one, an ASCII one, a U+00E9 one: `B`), a wide one (`W`: U+20AC and an astral code point)
    _s8_family(db, "hd_float", _rf("qr2", _rg(1.5), _rg(-0.0)), nothing, (LK.H_FLOAT,))
    _s8_family(
        db, "hd_str_b", _rf("qr3", _rg("abc"), _rg(""), _rg("hé")), nothing, (LK.H_STRING,)
    )
    _s8_family(
        db, "hd_str_w", _rf("qr4", _rg("a€"), _rg("\U0001F600")), nothing, (LK.H_STRING,)
    )
    # integers beyond the tagged range but inside Int64: H_MPZ, the GMP number of qlf_mpz_load (a true big integer is no value of this term type: GUESS)
    hi = Int64(LK.PLMAXTAGGEDINT) + 1
    lo = Int64(LK.PLMINTAGGEDINT) - 1
    _s8_family(
        db,
        "hd_mpz",
        _rf("qr5", _rg(hi), _rg(lo), _rg(typemax(Int64)), _rg(typemin(Int64))),
        nothing,
        (LK.H_MPZ,)
    )
    # the ends of the tagged range are still H_SMALLINT
    _s8_family(
        db,
        "hd_tagged_ends",
        _rf("qr6", _rg(Int64(LK.PLMAXTAGGEDINT)), _rg(Int64(LK.PLMINTAGGEDINT))),
        nothing,
        (LK.H_SMALLINT,)
    )
    # compounds, lists, [] and variables: H_FUNCTOR (CA1_FUNC), H_LIST, H_NIL, H_POP, H_VAR / H_FIRSTVAR / H_VOID (CA1_VAR)
    _s8_family(db, "hd_struct",
        _rf(
            "qr7",
            _rf("f", a, X),
            _rcons(X, Y),
            _rf("g", _rf("h", _rg(1)), _rnil()),
            Y,
            _rv(9)
        ), nothing,
        (LK.H_FUNCTOR, LK.H_LIST, LK.H_NIL, LK.H_POP))
end

@testset "saveWicClause / loadPredicate round trip: body arguments and calls (B_*, I_CALL, I_DEPART with a procedure, I_CALLM with a module)" begin
    db = _RDB()
    a = _rs("a")
    X, Y = _rv(1), _rv(2)
    # the arguments of a call: B_ARGVAR, B_ATOM, B_SMALLINT, B_FLOAT, B_STRING, B_FUNCTOR, B_NIL, B_LIST, B_VAR; the call itself I_DEPART (the last one)
    _s8_family(db, "bd_args",
        _rf("qb1", X),
        _rf(
            "qc",
            X,
            a,
            _rg(3),
            _rg(2.5),
            _rg("s"),
            _rf("f", X, Y),
            _rnil(),
            _rlist(_rg(1)),
            Y
        ),
        (
            LK.I_ENTER,
            LK.B_ATOM,
            LK.B_SMALLINT,
            LK.B_FLOAT,
            LK.B_STRING,
            LK.B_FUNCTOR,
            LK.I_DEPART
        ))
    _s8_family(
        db,
        "bd_mpz",
        _rf("qb2", X),
        _rf("qc", _rg(Int64(LK.PLMAXTAGGEDINT) + 1), X),
        (LK.B_MPZ,)
    )
    # two calls then a last call of the predicate itself: I_CALL, I_DEPART, each with its entry in `procedures`
    cl = _s8_family(
        db,
        "bd_calls",
        _rf("qb3", X),
        _rconj(_rf("qc", X), _rf("qd", X, _rg(1)), _rf("qb3", X)),
        (LK.I_CALL, LK.I_DEPART)
    )
    @test length(cl.procedures) >= 3
    # a module-qualified call: CA1_MODULE (the module's index in the database's table) and CA1_PROC
    _s8_family(db, "bd_callm", _rf("qb4", X),
        _rconj(_rf(":", _rs("qmod8"), _rf("qe", X)), _rf(":", _rs("qmod8"), _rf("qf", X))),
        (LK.I_CALLM, LK.I_DEPARTM))
    # unification and comparison: the CA1_DATA operand of B_UNIFY_FC / B_UNIFY_VC / B_EQ_VC / B_NEQ_VC is the plain literal index (GUESS at the instructions)
    _s8_family(db, "bd_unify",
        _rf("qb5", X, Y),
        _rconj(
            _rf("=", X, a),
            _rf("=", Y, _rg(5)),
            _rf("==", X, _rs("b")),
            _rf("\\==", Y, _rg(2)),
            _rf("=", X, Y),
            _rf("qc", X)
        ),
        (LK.I_ENTER,))
end

@testset "saveWicClause / loadPredicate round trip: jumps and labels (C_IFTHENELSE, C_OR, C_NOT, C_SOFTIF, C_CUT: CA1_JUMP, V_LABEL)" begin
    db = _RDB()
    X = _rv(1)
    q(n, args...) = _rf(n, args...)
    _s8_family(
        db,
        "j_ite",
        _rf("qj1", X),
        _ror(_rit(_rf("=", X, _rs("a")), q("qc", _rg(1))), q("qd", _rg(2))),
        (LK.C_IFTHENELSE,)
    )
    _s8_family(db, "j_or", _rf("qj2", X), _ror(q("qc", X), q("qd", X)), (LK.C_OR,))
    _s8_family(db, "j_not", _rf("qj3", X), _rnot(q("qc", X)), (LK.C_NOT,))
    _s8_family(
        db,
        "j_softcut",
        _rf("qj4", X),
        _ror(_rf("*->", q("qc", X), q("qd", X)), q("qe", X)),
        (LK.C_SOFTIF,)
    )
    _s8_family(
        db, "j_cut", _rf("qj5", X), _rconj(q("qc", X), _rs("!"), q("qd", X)), (LK.I_ENTER,)
    )
    # nested: a jump over a jump
    _s8_family(db, "j_nested", _rf("qj6", X),
        _ror(_rit(q("qc", X), _ror(q("qd", X), q("qe", X))), _rit(q("qf", X), q("qg", X))),
        (LK.C_OR,))
end

@testset "saveWicClause / loadPredicate round trip: arithmetic compiled under optimise (A_ENTER, A_INTEGER, A_MPZ, A_DOUBLE, A_FUNC0/1/2, A_VAR, A_IS, A_LT)" begin
    db = _RDB()
    LK.setPrologFlagMask!(db.ld, LK.PLFLAG_OPTIMISE)
    X, Y = _rv(1), _rv(2)
    isx(e) = _rf("is", X, e)
    try
        _s8_family(
            db,
            "a_add",
            _rf("qa1", Y, X),
            isx(_rf("+", Y, _rg(1))),
            (LK.A_ENTER, LK.A_INTEGER, LK.A_IS)
        )
        _s8_family(
            db, "a_func0", _rf("qa2", Y, X), isx(_rf("+", _rs("pi"), Y)), (LK.A_FUNC0,)
        )
        _s8_family(db, "a_func1", _rf("qa3", Y, X), isx(_rf("sin", Y)), (LK.A_FUNC1,))
        _s8_family(
            db, "a_func2", _rf("qa4", Y, X), isx(_rf("max", Y, _rg(3))), (LK.A_FUNC2,)
        )
        _s8_family(
            db, "a_double", _rf("qa5", Y, X), isx(_rf("*", Y, _rg(2.5))), (LK.A_DOUBLE,)
        )
        _s8_family(
            db,
            "a_mpz",
            _rf("qa6", Y, X),
            isx(_rf("+", Y, _rg(Int64(LK.PLMAXTAGGEDINT) + 1))),
            (LK.A_MPZ,)
        )
        _s8_family(
            db,
            "a_cmp",
            _rf("qa7", Y, X),
            _rconj(_rf("<", Y, _rg(3)), _rf("=:=", X, _rg(1.0))),
            (LK.A_CMP_VI, LK.A_EQ)
        )
        _s8_family(
            db,
            "a_nested",
            _rf("qa8", Y, X),
            isx(_rf("+", _rf("*", Y, _rf("abs", _rg(-2))), _rf("min", Y, _rg(7)))),
            (LK.A_ENTER,)
        )
    finally
        LK.clearPrologFlagMask!(db.ld, LK.PLFLAG_OPTIMISE)
    end
end

@testset "saveWicClause: I_CONTEXT (CA1_MODULE), operand kinds with no writer, a clause that ends inside an instruction" begin
    db = _RDB()
    ld = db.ld
    fact(name) = _radd!(db, _rf(name, _rs("a")), nothing)
    # I_CONTEXT and the module's index: the clause comes back with the instruction after its I_ENTER (compileClause emits it there, pl-comp.c:2142-2162,
    # and assertDefinition's argKey refuses a clause that starts with it, pl-comp.c:6150)
    cl = _radd!(db, _rf("qs1", _rs("a")), _rf("qs1b", _rs("a")))
    ie = findfirst(==(LK.I_ENTER), cl.codes)
    @test ie !== nothing
    splice!(cl.codes, (ie + 1):ie, [LK.I_CONTEXT, LK.code(db.user.index)])
    cl2 = _s8_load(db, cl, "qrl_ctx", 1)
    @test _s8_resolved(cl2) == _s8_resolved(cl)
    @test cl2.codes[ie + 1] == LK.I_CONTEXT
    @test cl2.codes[ie + 2] == LK.code(db.user.index)
    # the saved bytes: the instruction's pin number and the module entry (XR_MODULE 10, the module's name, the id 1 and 2)
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl))
    ctx = vcat(_s8_u32(_s8_pin(:I_CONTEXT)), UInt8[10], _s8_code(3), _s8_str("user"))
    @test any(
        i -> bytes[i:(i + length(ctx) - 1)] == ctx, 1:(length(bytes) - length(ctx) + 1)
    )
    # a module operand 0 is NULL: XR_NULL
    cl = fact("qs2")
    pushfirst!(cl.codes, LK.I_CONTEXT, LK.code(0))
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl))
    nullctx = vcat(_s8_u32(_s8_pin(:I_CONTEXT)), UInt8[14])
    @test any(
        i -> bytes[i:(i + length(nullctx) - 1)] == nullctx,
        1:(length(bytes) - length(nullctx) + 1)
    )
    # the wrapper supervisors and T_DELAY: an operand with no writer (CA1_CLAUSEREF, CA1_TRIE_NODE), the C's `fatalError`
    for name in (:S_CALLWRAPPER, :S_TABLED, :T_DELAY)
        kop = LK.code(findfirst(e -> e.name === name, LK._CODE_TABLE) - 1)            # the opcode is the table index minus one
        cl = fact("qs3")
        pushfirst!(cl.codes, kop, fill(LK.code(0), LK.codeTable(kop).arguments)...)
        @test startswith(
            fatal_text(() -> _s8_run(st -> LK.saveWicClause(ld, st, cl)), ld),
            "No support for VM argtype "
        )
    end
    # an operand kind the loader cannot read either (CA1_FOREIGN, CA1_CLAUSEREF, CA1_TRIE_NODE): an `error` naming the instruction
    bad = findfirst(1:length(LK._CODE_TABLE)) do i
        e = LK._CODE_TABLE[i]
        any(k -> k in (LK.CA1_FOREIGN, LK.CA1_CLAUSEREF), e.argtype) &&
            LK._KERNEL_PIN_OPS[i] >= 0 && e.name !== :H_SMALLINT &&
            e.name !== :B_SMALLINT && e.name !== :A_INTEGER
    end
    @test bad !== nothing                    # GUESS: the table has such an instruction (I_FCALL*, S_* of a supervisor)
    if bad !== nothing
        kop = LK.code(bad - 1)
        cl = fact("qs4")
        pushfirst!(cl.codes, kop, fill(LK.code(0), LK.codeTable(kop).arguments)...)
        @test startswith(
            fatal_text(() -> _s8_run(st -> LK.saveWicClause(ld, st, cl)), ld),
            "No support for VM argtype "
        )
    end
    # a clause that ends inside an instruction: I_CALL has one operand word
    cl = fact("qs5")
    empty!(cl.codes)
    push!(cl.codes, LK.I_CALL)
    msg = try
        _s8_run(st -> LK.saveWicClause(ld, st, cl))
        ""
    catch e
        sprint(showerror, e)
    end
    @test occursin("ends inside the instruction I_CALL", msg)
end

@testset "saveWicClause / loadPredicate round trip: the operands of the trie instructions and the W forms" begin
    # A compiled trie holds the functor word, the atom word and the tagged integer themselves (src/pl-vmi.jl OPERANDS). The file has the
    # functor, the atom and the plain integer, as the C's; the loader gives the run loop's operands back (an atom as the packed one).
    db = _RDB()
    ld = db.ld
    foo = LK._atom_word!(ld, _s8_atom("qs_tfoo"))
    f = LK.code(LK.lookupFunctorDef(ld.functors, foo, 2))
    small(n) = LK.consInt(Int64(n))
    # The first instruction is T_TRIE_GEN2, as in every clause of a trie: assertDefinition asks argKey about it, whatever the arity
    # (pl-proc.c:1417), and argKey knows no other trie instruction (pl-comp.c:5524).
    raw = LK.code[
        LK.T_TRIE_GEN2, LK.T_FUNCTOR, f, LK.T_TRY_FUNCTOR, 2, f, LK.T_SMALLINT, small(-5),
        LK.T_TRY_SMALLINT, 2, small(7),
        LK.B_SMALLINTW, reinterpret(LK.code, Int64(-7)), LK.T_ATOM, LK.code(foo), LK.I_EXIT
    ]
    @test (LK.code(foo) >> 32) == 0                             # the atom word itself, not a packed operand
    # the jumps (2) reach an instruction, T_TRY_SMALLINT and T_ATOM: a label is written only where one starts
    cl = _radd!(db, _rs("qs_trie"), nothing)
    empty!(cl.codes)
    append!(cl.codes, raw)
    got = _s8_load(db, cl, "qs_trie2", 0)
    @test got.codes[1:14] == raw[1:14]
    @test LK.atom_operand_word(got.codes[15]) == foo && got.codes[16] == LK.I_EXIT
    @test _s8_lits(got) == ["qs_tfoo"]                          # the atom's literal only: a functor of T_FUNCTOR has none
    # the integer of T_SMALLINT in the file is the plain one: zig-zag of -5, not of its tagged word
    _, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl))
    @test findfirst(vcat(_s8_u32(_s8_pin(:T_SMALLINT)), _s8_i64(-5)), bytes) !== nothing
end

# ── exact bytes of saveWicClause (pl-qlf.c:2901-2972) ─────────────────────────────────────────────────────────────────────────────────

@testset "saveWicClause exact bytes: the record C, the line, the two files, the counts and flags, then the instructions" begin
    db = _RDB()
    ld = db.ld
    cl = _radd!(db, _rf("qx1", _rg(5)), nothing)
    @test cl.codes[1] == LK.H_SMALLINT && cl.codes[end] == LK.I_EXITFACT &&
        length(cl.codes) == 3        # GUESS: [H_SMALLINT, 5, I_EXITFACT]
    counts(flags) = vcat(_s8_u32(cl.prolog_vars), _s8_u32(cl.variables), _s8_u32(flags))
    instr = vcat(
        _s8_u32(LK.V_H_INTEGER), _s8_i64(5),                         # H_SMALLINT is the pseudo op V_H_INTEGER and the value (qlfPutInt64)
        _s8_u32(_s8_pin(:I_EXITFACT))                               # the pin's number
    )
    tail = vcat(counts(LK.clauseFlags(cl)), instr)
    @test (LK.clauseFlags(cl) & LK.CLAUSE_UNIT_CLAUSE) != 0
    # no source files (owner_no, source_no 0): saveXRSourceFile(NULL) is XR_FILE '-' the first time (id 1), then XR_REF 1
    cl.line_no = 7
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl))
    @test r === nothing
    @test bytes == vcat(UInt8['C'], _s8_u32(7), UInt8[9, UInt8('-')], UInt8[0, 0x81], tail)
    # the obfuscated state writes line 0 and no files, whatever the clause holds
    sf = LK.lookupSourceFile(db.gd, _s8_atom("/q8/clause.pl"), true)
    sf.isfile = true
    sf.system = false
    sf.mtime = 12.5
    cl.owner_no = UInt32(sf.index)
    cl.source_no = UInt32(sf.index)
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes == vcat(UInt8['C'], _s8_u32(0), UInt8[9, UInt8('-')], UInt8[0, 0x81], tail)
    # with the files: the line, the entry of the source file (XR_FILE, its status 'u', its name's atom, its time: id 1 and 2) twice: the owner then the source
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl))
    @test bytes == vcat(
        UInt8['C'], _s8_u32(7), UInt8[9, UInt8('u'), 3], _s8_str("/q8/clause.pl"),
        _s8_f64(12.5), UInt8[0, 0x81], tail
    )
    # the flags are the state file's (clauseFlags), not the kernel's: a clause with no unit flag writes none
    cl.flags = cl.flags & ~UInt32(LK.UNIT_CLAUSE)
    @test LK.clauseFlags(cl) == 0
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    @test bytes == vcat(
        UInt8['C'], _s8_u32(0), UInt8[9, UInt8('-')], UInt8[0, 0x81], counts(0), instr
    )
    # a last call: the operand of I_LCALL and of I_DEPART is CA1_LPROC, written as the functor's entry only (XR_FUNCTOR, its name's atom, the arity), not an
    # XR_PRED. The compiler's `lco` emits the I_LCALL (pl-comp.jl:1887) and the I_DEPART names the same procedure: the first writes the entry, the second
    # is an XR_REF to its id. The source file '-' of the clause took the id 1 before them (the first row above), the functor is 2.
    cl = _radd!(db, _rf("qx2", _rv(1)), _rf("qx3", _rv(1)))
    r, bytes = _s8_run(st -> LK.saveWicClause(ld, st, cl); obfuscate=1)
    x = _s8_xr()
    x.atom("the source file entry: XR_FILE '-', id 1")
    full = x.func("qx3", 1)                                                   # saveXRFunctor of the definition's name and arity (CA1_LPROC)
    ref = x.func("qx3", 1)                                                    # the second time: XR_REF
    has(needle) = any(
        i -> bytes[i:(i + length(needle) - 1)] == needle,
        1:(length(bytes) - length(needle) + 1)
    )
    @test has(vcat(_s8_u32(_s8_pin(:I_LCALL)), full))
    @test has(vcat(_s8_u32(_s8_pin(:I_DEPART)), ref))
    @test !has(vcat(_s8_u32(_s8_pin(:I_DEPART)), full))                      # the entry is not written twice
end

# ── openPredicateWic and writeWicHeader (pl-qlf.c:3145-3196) ───────────────────────────────────────────────────────────────────────────

@testset "openPredicateWic (pl-qlf.c:3145-3167): P in the source module, O and the module elsewhere, the same predicate once, X before the next" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    sclass = _s8_atom("development")
    qp = _s8_defof(db, "qp8", 2)
    qq = _s8_defof(db, "qq8", 1)
    m8 = LK.lookupModule(db.gd, _s8_atom("qmod8"))
    qr = LK.lookupProcedure(_s8_atom("qr8"), 3, m8).definition
    for d in (qp, qq, qr)
        @test (
            d.flags & (
                LK.P_LOCKED | LK.HIDE_CHILDS | LK.P_DYNAMIC | LK.P_NON_TERMINAL | LK.P_DET |
                LK.P_MULTIFILE
            )
        ) == 0
    end
    qp.flags |= LK.P_MULTIFILE | LK.P_DET
    mode = LK.PRED_MULTIFILE | LK.PRED_DET
    @test LK.predicateFlags(qp, sclass) == mode
    x = _s8_xr()
    # the first predicate: `P` (its module is the source module), the functor's entry and the flags
    r, bytes = _s8_run() do st
        LK.openPredicateWic(ld, st, qp, sclass)
        @test st.currentPred === qp
        n1 = Int(LK.Stell(st.wicFd))
        LK.openPredicateWic(ld, st, qp, sclass)                       # the same definition: nothing written
        @test Int(LK.Stell(st.wicFd)) == n1
        LK.openPredicateWic(ld, st, qq, sclass)                       # another one: X closes the first
        @test st.currentPred === qq
        LK.openPredicateWic(ld, st, qr, sclass)                       # a predicate of another module: X, O, the module's name
        @test st.currentPred === qr
        nothing
    end
    @test r === nothing
    @test bytes == vcat(
        UInt8['P'], x.func("qp8", 2), _s8_u32(mode),
        UInt8['X', 'P'], x.func("qq8", 1), _s8_u32(0),
        UInt8['X', 'O'], x.atom("qmod8"), x.func("qr8", 3), _s8_u32(0)
    )
    # the class `kernel` makes the predicate a system one whatever its flags: PRED_SYSTEM | PRED_HIDE_CHILDS
    x = _s8_xr()
    r, bytes = _s8_run(st -> LK.openPredicateWic(ld, st, qq, _s8_atom("kernel")))
    @test bytes ==
        vcat(UInt8['P'], x.func("qq8", 1), _s8_u32(LK.PRED_SYSTEM | LK.PRED_HIDE_CHILDS))
    # a definition with no module is an error (upstream's def->module is never NULL)
    qz = _s8_defof(db, "qz8", 0)
    saved = qz.module_
    @test_throws ErrorException begin
        qz.module_ = 0
        try
            _s8_run(st -> LK.openPredicateWic(ld, st, qz, sclass))
        finally
            qz.module_ = saved
        end
    end
end

# WHITE BOX: V11.0.4:src/pl-qlf.c:3171-3212, 3226 (swipl-devel 5a0e251b8)
@testset "openPredicateWic: P only if the open part is of the source module too, else O and the module" begin
    db = _RDB()
    ld = db.ld
    m8 = LK.lookupModule(db.gd, _s8_atom("qmod8"))
    q8(n) = LK.lookupProcedure(_s8_atom(n), 0, m8).definition
    sclass = _s8_atom("development")
    mark(st, d) = begin
        n = Int(LK.Stell(st.wicFd))
        LK.openPredicateWic(ld, st, d, sclass)
        n
    end
    at = Int[]
    r, bytes = _s8_run() do st
        ld.modules_source = m8.index
        push!(at, mark(st, q8("qa8")))                  # no part is open: P
        LK.closePredicateWic(st)
        ld.modules_source = db.user.index
        @test LK.qlfStartSubModule(ld, st, db.user)     # a part of `user`
        ld.modules_source = m8.index                    # as expand_goal/2 does for qmod8:Goal
        push!(at, mark(st, q8("qb8")))                  # O
        LK.closePredicateWic(st)
        @test LK.qlfStartSubModule(ld, st, m8)          # a part of qmod8 inside it
        push!(at, mark(st, q8("qc8")))                  # P
        LK.closePredicateWic(st)
        @test LK.qlfEndPart(st)
        push!(at, mark(st, q8("qd8")))                  # the part of `user` again: O
        LK.closePredicateWic(st)
        @test st.part_module.module_ == db.user.index && st.part_module.parent === nothing
        LK.push_part_module(st, m8.index)
        LK.free_part_modules(st)
        @test st.part_module === nothing
        LK.pop_part_module(st)                          # with no part open: nothing
        @test st.part_module === nothing
        nothing
    end
    @test r === nothing
    @test [Char(bytes[n + 1]) for n in at] == ['P', 'O', 'P', 'O']
end

@testset "writeWicHeader (pl-qlf.c:3180-3196): the magic and a NUL, the version, the VM signature, the home; the XR administration started" begin
    db = _RDB()
    ld = db.ld
    # the version 73 is [0x12, 0x81] (zig-zag 146; as the file swipl 11.1.0 writes) and the signature 0x8f19cc89 is [0x12, 0x32, 0x4e, 0x71, 0x91] (as test_qlfb.jl's _QB_MAGIC)
    vs = UInt8[0x12, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
    @test LK.PL_QLF_VERSION == 73 && LK.VM_SIGNATURE == 0x8f19cc89
    magic = vcat(codeunits(LK.saveMagic), UInt8[0])
    db.gd.defaults_home = "/q8/home"
    r, bytes = _s8_fd() do w
        st = LK.wic_state{_R}()
        st.wicFd = w
        rr = LK.writeWicHeader(ld, st)
        @test st.savedXRTable !== nothing && st.savedXRTableId == 0 &&
            st.currentPred === nothing && st.currentSource === nothing
        rr
    end
    @test r === true
    @test bytes == vcat(magic, vs, _s8_str("/q8/home"))
    # no home: the text "<no home>"
    db.gd.defaults_home = nothing
    r, bytes = _s8_fd(w -> (st=LK.wic_state{_R}(); st.wicFd=w; LK.writeWicHeader(ld, st)))
    @test bytes == vcat(magic, vs, _s8_str("<no home>"))
    # the saved header is what the reader's qlfIsCompatible accepts (the state magic)
    st = LK.wic_state{_R}()
    st.wicFd = _s8_in(bytes)
    @test LK.qlfIsCompatible(ld, st, LK.saveMagic) && st.saved_version == 73
end

# ── qlfOpen / qlfClose, the part writers (pl-qlf.c:3737-3797, 3996-4090) ───────────────────────────────────────────────────────────

@testset "qlfSaveSource (pl-qlf.c:3996-4009, qlfSaveFileHash :1921): the content hash of a file that exists is written" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    mktempdir() do d0
        f = joinpath(realpath(d0), "h8.pl")
        write(f, "a")
        sf = LK.lookupSourceFile(db.gd, _s8_atom(f), true)
        sf.isfile = true
        sf.system = false
        sf.mtime = 2.5
        # qlfSaveFileHash is `qlfPutInt64((int64_t)atomFileContentHash(name))` (pl-qlf.c:1921-1925); the hash is FNV-1a 64
        # of the bytes "a", the published vector 0xaf63dc4c8601ec8c (as test_qlf2_classa.jl's hashStreamContent row).
        # The mutant writes the 0 of a missing file, which the row of the next testset keeps covering.
        h = reinterpret(Int64, 0xaf63dc4c8601ec8c)
        @test _s8_i64(h) != _s8_i64(0)
        r, bytes = _s8_run(st -> LK.qlfSaveSource(st, sf))
        @test r === true
        @test bytes == vcat(
            UInt8['F'], _s8_str(f), _s8_i64(h), _s8_f64(2.5), UInt8[UInt8('u')]
        )
    end
end

@testset "qlfSaveSource / qlfStartFile / qlfStartSubModule / qlfEndPart (pl-qlf.c:3996-4009, 4057-4090): exact bytes, the open predicate closed first" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    sf = LK.lookupSourceFile(db.gd, _s8_atom("/q8/src.pl"), true)
    sf.isfile = true
    sf.system = false
    sf.mtime = 2.5
    # 'F', the name (a string, not an XR entry), the content hash of the file (0: the file is not there), the modification time, the status byte
    r, bytes = _s8_run(st -> LK.qlfSaveSource(st, sf))
    @test r === true
    @test bytes == vcat(
        UInt8['F'], _s8_str("/q8/src.pl"), _s8_i64(0), _s8_f64(2.5), UInt8[UInt8('u')]
    )
    # the status: file/system 'u' 's', not a file 'U' 'S'
    for (isf, sys, c) in ((true, true, 's'), (false, false, 'U'), (false, true, 'S'))
        sf.isfile, sf.system = isf, sys
        _, b = _s8_run(st -> LK.qlfSaveSource(st, sf))
        @test b[end] == UInt8(c)
    end
    sf.isfile, sf.system = true, false
    # the source becomes the current one
    _s8_run(st -> (LK.qlfSaveSource(st, sf); @test st.currentSource === sf))
    # source marks: one per source written, the stream position before the entry
    _s8_run() do st
        LK.initSourceMarks(st)
        LK.Sputc(Int('Q'), st.wicFd)
        LK.qlfSaveSource(st, sf)
        LK.qlfSaveSource(st, sf)
        @test st.source_mark_head !== nothing && st.source_mark_head.file_index == 1
        @test st.source_mark_head.next === st.source_mark_tail &&
            st.source_mark_tail.file_index > 1
    end
    # qlfStartFile: 'Q' and the entry of the file
    r, bytes = _s8_run(st -> LK.qlfStartFile(ld, st, sf))
    @test r === true &&
        bytes == vcat(
        UInt8['Q', 'F'], _s8_str("/q8/src.pl"), _s8_i64(0), _s8_f64(2.5), UInt8[UInt8('u')]
    )
    # qlfStartSubModule: closes the open predicate (X), then 'M' and the module's name (an XR atom)
    m = LK.lookupModule(db.gd, _s8_atom("qmod8b"))
    def = _s8_defof(db, "qp8b", 0)
    x = _s8_xr()
    r, bytes = _s8_run() do st
        LK.openPredicateWic(ld, st, def, _s8_atom("development"))
        n = Int(LK.Stell(st.wicFd))
        rr = LK.qlfStartSubModule(ld, st, m)
        @test st.currentPred === nothing
        rr
    end
    @test r === true
    @test bytes ==
        vcat(UInt8['P'], x.func("qp8b", 0), _s8_u32(0), UInt8['X', 'M'], x.atom("qmod8b"))
    # without an open predicate: 'M' alone
    x = _s8_xr()
    r, bytes = _s8_run(st -> LK.qlfStartSubModule(ld, st, m))
    @test bytes == vcat(UInt8['M'], x.atom("qmod8b"))
    # qlfEndPart: X for the part, after the open predicate's own X
    r, bytes = _s8_run(st -> LK.qlfEndPart(st))
    @test r === true && bytes == UInt8['X']
    x = _s8_xr()
    r, bytes = _s8_run() do st
        LK.openPredicateWic(ld, st, def, _s8_atom("development"))
        LK.qlfEndPart(st)
    end
    @test bytes == vcat(UInt8['P'], x.func("qp8b", 0), _s8_u32(0), UInt8['X', 'X'])
    # qlfStartFile also closes the open predicate
    x = _s8_xr()
    r, bytes = _s8_run() do st
        LK.openPredicateWic(ld, st, def, _s8_atom("development"))
        LK.qlfStartFile(ld, st, sf)
    end
    @test bytes == vcat(
        UInt8['P'],
        x.func("qp8b", 0),
        _s8_u32(0),
        UInt8['X', 'Q', 'F'],
        _s8_str("/q8/src.pl"),
        _s8_i64(0),
        _s8_f64(2.5),
        UInt8[UInt8('u')]
    )
end

@testset "qlfStartModule (pl-qlf.c:4013-4055): Q, M, the name, the file and line or '-', C and the class, S per super, E per export, X" begin
    db = _RDB()
    ld = db.ld
    gd = db.gd
    ld.modules_source = db.user.index
    m = LK.lookupModule(gd, _s8_atom("qmod8c"))
    cls = String(LK.sym_text(m.class))
    supers = [String(LK.sym_text(gd.modules[s].atom)) for s in (@atomic :acquire m.supers)]
    # no file, no supers/exports of its own beyond the table's: Q M <name> '-' C <class> S<super>... X
    x = _s8_xr()
    expect = vcat(UInt8['Q', 'M'], x.atom("qmod8c"), UInt8['-', 'C'], x.atom(cls))
    for s in supers
        expect = vcat(expect, UInt8['S'], x.atom(s))
    end
    expect = vcat(expect, UInt8['X'])
    r, bytes = _s8_run(st -> LK.qlfStartModule(ld, st, m))
    @test r === true && bytes == expect
    # a file and a line: the source entry (F...) and the line by qlfPutInt64, instead of '-'
    sf = LK.lookupSourceFile(gd, _s8_atom("/q8/mod.pl"), true)
    sf.isfile = true
    sf.system = false
    sf.mtime = 2.5
    m.file = sf.index
    m.line_no = 12
    LK.exportProcedure(m, LK.lookupProcedure(_s8_atom("ex8"), 2, m))
    LK.exportProcedure(m, LK.lookupProcedure(_s8_atom("ey8"), 0, m))
    x = _s8_xr()
    expect = vcat(UInt8['Q', 'M'], x.atom("qmod8c"), UInt8['F'], _s8_str("/q8/mod.pl"),
        _s8_i64(0), _s8_f64(2.5), UInt8[UInt8('u')], _s8_i64(12),
        UInt8['C'], x.atom(cls))
    for s in supers
        expect = vcat(expect, UInt8['S'], x.atom(s))
    end
    # FOR_TABLE(m->public): the exports come in the order of a table of eight buckets (PUBLICHASHSIZE) by their functor words
    ht = LK.newHTable(8)
    for (name, arity) in (("ex8", 2), ("ey8", 0))
        w = LK.lookupFunctorDef(ld.functors, LK._atom_word!(ld, _s8_atom(name)), arity)
        LK.addHTable(ht, w, UInt64(arity == 2 ? 1 : 2))
    end
    e = LK.newTableEnum(ht)
    for _ in 1:2
        found, _, i = LK.advanceTableEnum(e)
        @test found
        expect = vcat(expect, UInt8['E'], i == 1 ? x.func("ex8", 2) : x.func("ey8", 0))
    end
    LK.freeTableEnum(e)
    expect = vcat(expect, UInt8['X'])
    r, bytes = _s8_run(st -> LK.qlfStartModule(ld, st, m))
    @test r === true && bytes == expect
    # the open predicate is closed first (X before Q)
    def = _s8_defof(db, "qp8c", 0)
    r, bytes = _s8_run() do st
        LK.openPredicateWic(ld, st, def, _s8_atom("development"))
        LK.qlfStartModule(ld, st, m)
    end
    @test findfirst(==(UInt8('Q')), bytes) > findfirst(==(UInt8('X')), bytes)
end

@testset "qlfOpen / qlfClose (pl-qlf.c:3737-3797): the file, its header and the absolute name; the source marks as the trailer; errors" begin
    db = _RDB()
    ld = db.ld
    ld.modules_source = db.user.index
    vs = UInt8[0x12, 0x81, 0x12, 0x32, 0x4e, 0x71, 0x91]
    mktempdir() do d
        path = joinpath(d, "q8.qlf")
        t = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t, _s8_atom(path))
        st = LK.qlfOpen(ld, t)
        @test st isa LK.wic_state{_R}
        @test st.wicFile == path && st.mkWicFile == path && st.wicFd !== nothing
        @test st.has_source_marks && st.savedXRTable !== nothing &&
            st.savedXRTableId == 0 && st.parent === nothing
        hdr = vcat(codeunits(LK.qlfMagic), UInt8[0], vs, _s8_str(path))         # GUESS: the absolute name of an absolute path is the path
        # a file part: 'Q' and the entry of a source; the mark is the position of the entry's 'F' (just after the 'Q')
        sf = LK.lookupSourceFile(db.gd, _s8_atom("/q8/open.pl"), true)
        sf.isfile = true
        sf.system = false
        sf.mtime = 2.5
        @test LK.qlfStartFile(ld, st, sf)
        mark = length(hdr) + 1
        @test st.source_mark_head !== nothing && st.source_mark_head.file_index == mark
        @test LK.qlfClose(ld, st)
        @test st.wicFd === nothing && st.wicFile === nothing && st.mkWicFile === nothing &&
            st.savedXRTable === nothing
        @test ld.qlf_write_state === nothing
        bytes = read(path)
        be(n) = UInt8[(n >> 24) & 0xff, (n >> 16) & 0xff, (n >> 8) & 0xff, n & 0xff]
        @test bytes == vcat(
            hdr,
            UInt8['Q', 'F'],
            _s8_str("/q8/open.pl"),
            _s8_i64(0),
            _s8_f64(2.5),
            UInt8[UInt8('u')],
            be(mark),
            be(1)
        )
        # the file is a state the reader accepts: the magic, the version and the signature
        rst = LK.wic_state{_R}()
        rst.wicFd = _s8_in(bytes)
        @test LK.qlfIsCompatible(ld, rst, LK.qlfMagic) && rst.saved_version == 73
        # an empty file part: the trailer is the count 0
        path2 = joinpath(d, "q8b.qlf")
        t2 = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t2, _s8_atom(path2))
        st2 = LK.qlfOpen(ld, t2)
        @test LK.qlfClose(ld, st2)
        @test read(path2) ==
            vcat(codeunits(LK.qlfMagic), UInt8[0], vs, _s8_str(path2), UInt8[0, 0, 0, 0])
        # the open predicate is closed by qlfClose: X before the trailer
        path3 = joinpath(d, "q8c.qlf")
        t3 = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t3, _s8_atom(path3))
        st3 = LK.qlfOpen(ld, t3)
        def = _s8_defof(db, "qp8d", 0)
        LK.openPredicateWic(ld, st3, def, _s8_atom("development"))
        @test LK.qlfClose(ld, st3)
        x = _s8_xr()
        @test read(path3) == vcat(
            codeunits(LK.qlfMagic),
            UInt8[0],
            vs,
            _s8_str(path3),
            UInt8['P'],
            x.func("qp8d", 0),
            _s8_u32(0),
            UInt8['X'],
            UInt8[0, 0, 0, 0]
        )
        # a path that cannot be written (the directory is not there): NULL with the permission error raised
        bad = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, bad, _s8_atom(joinpath(d, "nodir", "x.qlf")))
        @test LK.qlfOpen(ld, bad) === nothing
        @test !isfile(joinpath(d, "nodir", "x.qlf"))
        LK.PL_clear_exception(ld)
        # a state with a parent: closing it makes the parent the state being written (`LD->qlf.write_state = state->parent`)
        path4 = joinpath(d, "q8d.qlf")
        t4 = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t4, _s8_atom(path4))
        st4 = LK.qlfOpen(ld, t4)
        parent4 = LK.wic_state{_R}()
        st4.parent = parent4
        ld.qlf_write_state = st4
        @test LK.qlfClose(ld, st4)
        @test ld.qlf_write_state === parent4
        ld.qlf_write_state = nothing
        # no parent: the state being written is NULL again
        path5 = joinpath(d, "q8e.qlf")
        t5 = LK.PL_new_term_ref(ld)
        LK.PL_put_atom(ld, t5, _s8_atom(path5))
        st5 = LK.qlfOpen(ld, t5)
        ld.qlf_write_state = st5
        @test LK.qlfClose(ld, st5)
        @test ld.qlf_write_state === nothing
    end
end

# KILL3 row for QLFB8-P3 (`_qlf_literal_bigint`: `integer_is_int64(lit) ? BigInt(int64_value(lit)) : bigint_value(lit)` with the test inverted). The H_MPZ row above
# writes numbers inside Int64 only: for those `bigint_value` gives the same BigInt as `BigInt(int64_value(..))`, so the inverted test passes. A literal beyond Int64 takes
# the `bigint_value` arm, which the inverted test sends to `int64_value` of a number that is no Int64 (pl-qlf.c:3026-3040: `put_mpz_size`/`put_mpz_bits` of the GMP number
# whatever its size). The reference type holds BigInt.
@testset "saveWicClause / loadPredicate round trip: head arguments beyond Int64 (H_MPZ with a true big integer; QLFB8-P3)" begin
    db = _RDB()
    big64 = big(typemax(Int64)) + 1
    small64 = big(typemin(Int64)) - 1
    cl = _s8_family(
        db,
        "hd_bigmpz",
        _rf("qr9", _rg(big64), _rg(small64), _rg(big(10)^40), _rg(-(big(10)^40))),
        nothing,
        (LK.H_MPZ,)
    )
    # the row is not vacuous: the compiled clause holds literals that are integers and no Int64
    nbig = count(
        l -> LK.number_kind(l) == LK.NUM_INTEGER && !LK.integer_is_int64(l), cl.literals
    )
    @test nbig >= 1
    # one more clause that mixes an Int64 beyond the tagged range with a big one, in this order, so the two arms of the test both run in one literal list
    _s8_family(
        db,
        "hd_bigmix",
        _rf(
            "qr10",
            _rg(Int64(LK.PLMAXTAGGEDINT) + 1),
            _rg(big(2)^100),
            _rg(Int64(LK.PLMINTAGGEDINT) - 1)
        ),
        nothing,
        (LK.H_MPZ,)
    )
end
