# UPSTREAM: swipl-devel src/pl-incl.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-data.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-global.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-builtin.h @ b610936f1d70
# UPSTREAM: swipl-devel src/SWI-Prolog.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-bag.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-gmp.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-arith.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-proc.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-comp.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-op.c @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-prologflag.h @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-prologflag.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-rec.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-rec.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-flag.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-event.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-event.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-copyterm.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-gvar.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-tabling.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-tabling.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-allocpool.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-wrap.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-trie.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-trie.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-indirect.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-transaction.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-transaction.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-thread.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-idgset.h @ b610936f1d70
# UPSTREAM: swipl-devel src/os/pl-table.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-coverage.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-coverage.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-prof.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-mutex.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-thread.c @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-alloc.h @ b610936f1d70
# UPSTREAM: swipl-devel src/pl-modul.c @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  1985-2026, University of Amsterdam,
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: CWI, Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — pl-data.h: access-only (d755bdc4), ported; pl-gmp.h: access-only (d755bdc4); pl-arith.c: access-only (d755bdc4) and the ported backports 1582e8b3, a8e64f93; pl-proc.c: ported (b94d7de5 commit 3, 38281d6b commit 2, ea1b569b backport); pl-op.c: the ported backport 1772f406; pl-prologflag.c: flags validate_api and the tabling restraint flags ported, 1412ce49 ported; pl-rec.c: access-only (d755bdc4); pl-gvar.c: access-only (d755bdc4); pl-tabling.h: no TP_*/table_props line changed, the struct hunks are the TAB1 row (cfile:pl-tabling.c). Also re-cited: pl-global.h: the tabling fields and LD->profile are in src/pl-global.jl; SWI-Prolog.h: PLVERSION ported; PL_get_arg_values, PL_get_list_slice are in src/pl-fli.jl.
# THE SHARED DECLARATIONS the clause store and its indexes are built from: SWI-Prolog's structs
# `arg_info`, `clause`, `clause_ref`, `clause_bucket`, `clause_index`, `clause_list`, `definition`
# and `clause_choice`, with their field names, and the constants and word layout they use.
#
# How C maps to Julia here:
#   * A C pointer typedef (`ClauseIndex`, `ClauseRef`, …) is the mutable struct itself — Julia
#     structs are references. A NULL pointer is `nothing`.
#   * Structs that point at each other are parameterised to break the cycle, and the aliases at
#     the end (`ClauseRef{T}`, `ClauseIndex{T}`, …) close it again for a term type `T`; each alias
#     is a concrete type.
#   * A NULL-terminated array of indexes is a `Vector`; a `DEAD_INDEX` slot in it is `nothing`.
#   * Bit-fields are plain fields; upstream masks them explicitly where it assigns them, and so
#     does the port.

# ── scalar types ────────────────────────────────────────────────────────────────────────────────
# PORT: pl-incl.h word
"A machine word — an index key (pl-incl.h `word`)."
const word = UInt64
# PORT: pl-incl.h iarg_t
"An index argument position (pl-incl.h `iarg_t`)."
const iarg_t = UInt8
# PORT: pl-incl.h gen_t
"A logical-update generation (pl-incl.h `gen_t`)."
const gen_t = UInt64
# PORT: pl-incl.h code
"A VM code word: an instruction or one of its operands (pl-incl.h `code`)."
const code = UInt64
# PORT: pl-incl.h clsize_t
"A count of variables (frame slots) in a clause (pl-incl.h `clsize_t`)."
const clsize_t = UInt32

# PORT: pl-incl.h Code
# DIVERGES: a pointer into a code array is the array and a 1-based index into it — and the clause's
# LITERAL TABLE travels with it (decision 2, since V1 L2): where upstream's operand IS an atom, a functor
# or an inline number, the kernel's operand is an index into `literals` (src/pl-comp.jl § literals),
# so whatever reads code — `argKey`, the decompiler — reads the literal through the position.
"""
A position in VM code (pl-incl.h `Code`, a `code*`): `codes[pc]` is the word it points at, and
`literals` the table its literal operands index.
"""
struct Code{T}
    codes::Vector{code}
    literals::Vector{T}
    pc::Int
end

# ── generations, insertion points, clause and predicate flags ───────────────────────────────────
# PORT: pl-incl.h GEN_TRANSACTION_BASE
"First generation of the transaction range (pl-incl.h)."
const GEN_TRANSACTION_BASE = 0x8000000000000000
# PORT: pl-incl.h GEN_MAX
"The largest global generation; a live clause's `generation_erased` (pl-incl.h)."
const GEN_MAX = GEN_TRANSACTION_BASE - 1
# PORT: pl-incl.h GEN_INFINITE
"The generation that never comes: a goal clause's `generation_erased` (pl-incl.h)."
const GEN_INFINITE = typemax(gen_t)
# PORT: pl-incl.h GEN_INVALID
"The invalid generation: `LD->reload.generation` while no file is being reloaded (pl-incl.h)."
const GEN_INVALID = gen_t(0)
# PORT: pl-incl.h CL_START
"Insertion point: the start of the clause list — `asserta` (pl-incl.h)."
const CL_START = 1
# PORT: pl-incl.h CL_END
"Insertion point: the end of the clause list — `assertz` (pl-incl.h)."
const CL_END = 2
# PORT: pl-incl.h GP_FIND
"`get_procedure`: find the procedure anywhere — the module, then its super modules (pl-incl.h)."
const GP_FIND = Int(0)
# PORT: pl-incl.h GP_FINDHERE
"`get_procedure`: find the procedure in this module only (pl-incl.h)."
const GP_FINDHERE = Int(1)
# PORT: pl-incl.h GP_EXISTENCE_ERROR
"`get_procedure`: raise `existence_error(procedure, Descr)` when it is not found (pl-incl.h)."
const GP_EXISTENCE_ERROR = Int(0x800)
# PORT: pl-incl.h GP_CREATE
"`get_procedure`: create the procedure in this module (pl-incl.h)."
const GP_CREATE = Int(2)
# PORT: pl-incl.h GP_DEFINE
"`get_procedure`: define a procedure (pl-incl.h)."
const GP_DEFINE = Int(4)
# PORT: pl-incl.h GP_RESOLVE
"`get_procedure`: find the definition a dynamic call runs, created undefined when none is visible (pl-incl.h)."
const GP_RESOLVE = Int(5)
# PORT: pl-incl.h GP_HOW_MASK
"`get_procedure`: the bits saying how to find the procedure (pl-incl.h)."
const GP_HOW_MASK = Int(0x0ff)
# PORT: pl-incl.h GP_NAMEARITY
"`unify_definition` flag: write the predicate indicator `Name/Arity`, not a head (pl-incl.h)."
const GP_NAMEARITY = Int(0x100)
# PORT: pl-incl.h GP_HIDESYSTEM
"`unify_definition` flag: do not qualify a predicate of a system module (pl-incl.h)."
const GP_HIDESYSTEM = Int(0x200)
# PORT: pl-incl.h GP_QUALIFY
"`unify_definition` flag: always module-qualify (pl-incl.h)."
const GP_QUALIFY = Int(0x1000)
# PORT: pl-incl.h GP_TYPE_QUIET
"`get_head_functor` flag: fail without raising on a culprit of the wrong type (pl-incl.h)."
const GP_TYPE_QUIET = Int(0x400)
# PORT: pl-incl.h GP_NOT_QUALIFIED
"`get_functor` mode: demand an unqualified name/arity: the term is not stripped of a module (pl-incl.h)."
const GP_NOT_QUALIFIED = Int(0x2000)
# PORT: pl-incl.h GP_REF
# SYNC: 11.1.0 ff01f74d8
"`get_procedure`: the procedure is counted, see `releaseProcedureRef` (pl-incl.h)."
const GP_REF = Int(0x4000)
# PORT: pl-incl.h GF_PROCEDURE
"`get_functor` mode: check the arity against the maximum procedure arity (pl-incl.h)."
const GF_PROCEDURE = Int(0x2)
# PORT: pl-incl.h GF_NAMEARITY
"`get_functor` mode: accept only `Name/Arity` (pl-incl.h)."
const GF_NAMEARITY = Int(0x4)
# PORT: pl-incl.h TMP_PTR_SIZE
"The number of temporary handles `pushWordAsTermRef` hands out (pl-incl.h)."
const TMP_PTR_SIZE = 4
# PORT: pl-incl.h CL_ERASED
"Clause flag: the clause was erased (pl-incl.h)."
const CL_ERASED = UInt32(0x0001)
# PORT: pl-incl.h HAS_BREAKPOINTS
"Clause flag: the clause has break-points in the break table (pl-incl.h)."
const HAS_BREAKPOINTS = UInt32(0x0004)
# PORT: pl-incl.h DBREF_CLAUSE
"Clause flag: the clause has a database reference, a clause blob (pl-incl.h)."
const DBREF_CLAUSE = UInt32(0x0020)
# PORT: pl-incl.h DBREF_ERASED_CLAUSE
"Clause flag: the clause was freed while it had a database reference, whose release finishes it (pl-incl.h)."
const DBREF_ERASED_CLAUSE = UInt32(0x0040)
# PORT: pl-incl.h UNIT_CLAUSE
"Clause flag: the clause has no body (pl-incl.h)."
const UNIT_CLAUSE = UInt32(0x0002)
# PORT: pl-incl.h GOAL_CLAUSE
"Clause flag: a temporary clause compiled for `call/1` of a control construct (pl-incl.h; dummy for meta-calling)."
const GOAL_CLAUSE = UInt32(0x0008)
# PORT: pl-incl.h COMMIT_CLAUSE
"Clause flag: the clause will commit — its body starts with `!` (pl-incl.h)."
const COMMIT_CLAUSE = UInt32(0x0010)
# PORT: pl-incl.h sizeofClause
# DIVERGES: in positions (words), where upstream's is in bytes — `offsetof(struct clause, codes[n])`,
# 64 bytes of fields on a 64-bit build (pl-incl.h:1502-1519) and one `code` word per VM word. Only a
# goal clause's frame reads it (its code lives on the local stack upstream, so it moves `lTop`).
"The size of a clause of `n` code words, in positions (pl-incl.h)."
sizeofClause(n::Int)::Int = 8 + n
# PORT: pl-incl.h SIZEOF_CREF_CLAUSE
# DIVERGES: in positions: `offsetof(clause_ref, value.clause) + sizeof(Clause)`, 24 bytes on a 64-bit
# build (pl-incl.h:1567-1579).
"The size of a clause reference holding one clause, in positions (pl-incl.h)."
const SIZEOF_CREF_CLAUSE = 3
# PORT: pl-incl.h CL_BODY_CONTEXT
"Clause flag: the module context of the body differs from the predicate's — the body starts with `I_CONTEXT` (pl-incl.h; MOD3a)."
const CL_BODY_CONTEXT = UInt32(0x0080)
# PORT: pl-incl.h SSU_COMMIT_CLAUSE
"Clause flag: an SSU clause `Head => Body` (pl-incl.h)."
const SSU_COMMIT_CLAUSE = UInt32(0x0100)
# PORT: pl-incl.h SSU_CHOICE_CLAUSE
"Clause flag: an SSU clause `Head ?=> Body` (pl-incl.h)."
const SSU_CHOICE_CLAUSE = UInt32(0x0200)
# PORT: pl-incl.h CL_HEAD_TERMS
"Clause flag: the head contains terms used in the body — a unification moved into it (pl-incl.h)."
const CL_HEAD_TERMS = UInt32(0x0400)
# PORT: pl-incl.h CL_SHARED_SLOTS
"Clause flag: the branch-local variables of the alternatives of a disjunction share frame slots, from `clause.shared_base` (pl-incl.h, target af9e2e7e)."
const CL_SHARED_SLOTS = UInt32(0x0800)
# PORT: pl-incl.h CL_DEF_REF
# SYNC: 11.1.0 ff01f74d8
"Clause flag: counted in `predicate.clause_refs` (pl-incl.h)."
const CL_DEF_REF = UInt32(0x1000)
# PORT: pl-incl.h CLAUSE_TYPE_MASK
"The clause flags that say which neck a clause has: a fact, `=>` or `?=>` (pl-incl.h)."
const CLAUSE_TYPE_MASK = UNIT_CLAUSE | SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE
# PORT: pl-incl.h CLAUSE_SSU_FLAGS
"The clause flags of an SSU clause, `=>` or `?=>` (pl-incl.h)."
const CLAUSE_SSU_FLAGS = SSU_COMMIT_CLAUSE | SSU_CHOICE_CLAUSE
# PORT: pl-incl.h set
# Used for every record another thread may reach: a definition (S13GCT4), a trie and its nodes, the tabling properties, a record and its list,
# a thread's handle, a module (S13PKLOCK3). A record of one thread (a frame, `compileInfo`, a reload) writes `s.flags |= a`.
"Set the bits `a` in `s.flags`, atomically (pl-incl.h)."
set(s, a::Unsigned)::Nothing = (ATOMIC_OR(s, Val(:flags), a); nothing)

# PORT: pl-incl.h clear
"Clear the bits `a` in `s.flags`, atomically (pl-incl.h)."
function clear(s::S, a::Unsigned)::Nothing where {S}
    ATOMIC_AND(s, Val(:flags), ~(a % fieldtype(S, :flags)))     # the complement in the field's own width
    return nothing
end

# PORT: pl-incl.h FLAG64
"Predicate flag bit `i`, 1-based (pl-incl.h `FLAG64`)."
FLAG64(i::Int)::UInt64 = UInt64(1) << (i - 1)
# PORT: pl-incl.h P_SHRUNKPOW2
"Predicate flag: shrunk below a power of two — see `reconsider_index!` (pl-incl.h)."
const P_SHRUNKPOW2 = FLAG64(5)
# PORT: pl-incl.h P_FOREIGN
"Predicate flag: implemented in C (pl-incl.h)."
const P_FOREIGN = FLAG64(6)
# PORT: pl-incl.h P_NONDET
"Predicate flag: a non-deterministic foreign predicate (pl-incl.h)."
const P_NONDET = FLAG64(7)
# PORT: pl-incl.h P_VARARG
"Predicate flag: a foreign predicate called with `t0, ac, ctx` (pl-incl.h)."
const P_VARARG = FLAG64(8)
# PORT: pl-incl.h P_FOREIGN_CREF
"Predicate flag: a foreign predicate whose non-deterministic context is a clause (pl-incl.h)."
const P_FOREIGN_CREF = FLAG64(9)
# PORT: pl-incl.h P_DYNAMIC
"Predicate flag: dynamic predicate (pl-incl.h)."
const P_DYNAMIC = FLAG64(10)
# PORT: pl-incl.h P_THREAD_LOCAL
"Predicate flag: thread-local predicate (pl-incl.h)."
const P_THREAD_LOCAL = FLAG64(11)
# PORT: pl-incl.h P_LOCALISED
"Predicate flag: a thread-local instance of a `P_THREAD_LOCAL` predicate (pl-incl.h; THR-T14: set by `localiseDefinition`)."
const P_LOCALISED = FLAG64(12)
# PORT: pl-incl.h P_DISCONTIGUOUS
"Predicate flag: clauses are not together (pl-incl.h)."
const P_DISCONTIGUOUS = FLAG64(14)
# PORT: pl-incl.h P_MULTIFILE
"Predicate flag: clauses are in multiple files (pl-incl.h)."
const P_MULTIFILE = FLAG64(15)
# PORT: pl-incl.h P_ISO
"Predicate flag: part of the ISO standard (pl-incl.h)."
const P_ISO = FLAG64(17)
# PORT: pl-incl.h P_LOCKED
"Predicate flag: locked as a system predicate (pl-incl.h)."
const P_LOCKED = FLAG64(18)
# PORT: pl-incl.h P_TRANSPARENT
"Predicate flag: inherits the calling module (pl-incl.h)."
const P_TRANSPARENT = FLAG64(20)
# PORT: pl-incl.h P_META
"Predicate flag: has a `meta_predicate` declaration (pl-incl.h; MOD4)."
const P_META = FLAG64(21)
# PORT: pl-incl.h P_MFCONTEXT
"Predicate flag: its clauses' bodies set their context module (`I_CONTEXT`) — a body module other than the predicate's, or a multifile predicate (pl-incl.h \"Used for Goal@Module\"; MOD3a)."
const P_MFCONTEXT = FLAG64(22)
# PORT: pl-incl.h P_DIRTYREG
"Predicate flag: registered as dirty (pl-incl.h)."
const P_DIRTYREG = FLAG64(23)
# PORT: pl-incl.h P_ERASED
"Predicate flag: the predicate has been destroyed, its definition waits for clause GC (pl-incl.h; PROC6, `destroyDefinition!`)."
const P_ERASED = FLAG64(24)
# PORT: pl-incl.h HIDE_CHILDS
"Predicate flag: hide the children from the tracer (pl-incl.h; set on built-ins, read only by the debugger)."
const HIDE_CHILDS = FLAG64(25)
# PORT: pl-incl.h TRACE_ME
"Predicate flag: can be debugged (pl-incl.h; the debugger's, never set here — see `registerBuiltins!`)."
const TRACE_ME = FLAG64(27)
# PORT: pl-incl.h P_LOCKED_SUPERVISOR
"Predicate flag: fixed supervisor (pl-incl.h)."
const P_LOCKED_SUPERVISOR = FLAG64(31)
# PORT: pl-incl.h P_REDEFINED
"Predicate flag: overrules a definition (pl-incl.h)."
const P_REDEFINED = FLAG64(33)
# PORT: pl-incl.h P_SIG_ATOMIC
"Predicate flag: do not call handleSignals (pl-incl.h)."
const P_SIG_ATOMIC = FLAG64(34)
# PORT: pl-incl.h P_TRANSACT
"Predicate flag: subject to transactions (pl-incl.h)."
const P_TRANSACT = FLAG64(35)
# PORT: pl-incl.h P_AUTOLOAD
"Predicate flag: an explicit `autoload/2` import (pl-incl.h)."
const P_AUTOLOAD = FLAG64(29)
# PORT: pl-incl.h PROC_DEFINED
"The predicate flags that make a predicate defined without clauses (pl-incl.h)."
const PROC_DEFINED =
    P_DYNAMIC | P_FOREIGN | P_MULTIFILE | P_DISCONTIGUOUS | P_LOCKED_SUPERVISOR
# PORT: pl-incl.h P_MODIFIED
"Predicate flag: the clause list is modified (pl-incl.h)."
const P_MODIFIED = FLAG64(36)
# PORT: pl-incl.h P_RELOADING
"Predicate flag: being reloaded (pl-incl.h — an alias of `P_MODIFIED`)."
const P_RELOADING = P_MODIFIED
# PORT: pl-incl.h P_NEW
"p_reload flag (reconsult): a new predicate, none of its clauses is from an earlier load (pl-incl.h:1129)."
const P_NEW = FLAG64(37)
# PORT: pl-incl.h P_NO_CLAUSES
"p_reload flag (reconsult): a foreign or thread-local predicate, which holds no clauses to match (pl-incl.h:1130)."
const P_NO_CLAUSES = FLAG64(38)
# PORT: pl-incl.h P_CHECK_SSU
"p_reload flag (reconsult): check that `=>` and `:-` clauses are not mixed (pl-incl.h:1131)."
const P_CHECK_SSU = FLAG64(39)
# PORT: pl-incl.h P_SHIFT_BARRIER
# SYNC 11.0.4: 0434f6498
"Predicate flag: `shift/1` cannot capture through it (pl-incl.h)."
const P_SHIFT_BARRIER = FLAG64(40)
# PORT: pl-incl.h FILE_ASSIGNED
"Predicate flag: assigned to a source file (pl-incl.h)."
const FILE_ASSIGNED = FLAG64(32)
# PORT: pl-incl.h P_CLAUSABLE
"Predicate flag: clause/2 always works (pl-incl.h)."
const P_CLAUSABLE = FLAG64(2)
# PORT: pl-incl.h P_DET
"Predicate flag: the predicate is deterministic (pl-incl.h)."
const P_DET = FLAG64(28)
# PORT: pl-incl.h SPY_ME
"Predicate flag: a spy point is placed (pl-incl.h)."
const SPY_ME = FLAG64(26)
# PORT: pl-incl.h P_VOLATILE
"Predicate flag: clauses are not saved (pl-incl.h)."
const P_VOLATILE = FLAG64(13)
# PORT: pl-incl.h P_WAITED_FOR
"Predicate flag: a thread waits for a change of this predicate, `thread_wait/2` (pl-incl.h)."
const P_WAITED_FOR = FLAG64(30)
# PORT: pl-incl.h P_NOPROFILE
"Predicate flag: profile children, not me (pl-incl.h)."
const P_NOPROFILE = FLAG64(19)
# PORT: pl-incl.h P_PUBLIC
"Predicate flag: called from somewhere (pl-incl.h)."
const P_PUBLIC = FLAG64(16)
# PORT: pl-incl.h P_NON_TERMINAL
"Predicate flag: a grammar rule (Name//Arity) (pl-incl.h)."
const P_NON_TERMINAL = FLAG64(4)
# PORT: pl-incl.h P_QUASI_QUOTATION_SYNTAX
"Predicate flag: a quasi-quotation syntax (pl-incl.h)."
const P_QUASI_QUOTATION_SYNTAX = FLAG64(3)
# PORT: pl-incl.h P_SSU_DET
"Predicate flag: single sided unification: det (pl-incl.h)."
const P_SSU_DET = FLAG64(1)
# PORT: pl-incl.h PROC_WEAK
"Procedure flag: an implicit import (pl-incl.h)."
const PROC_WEAK = UInt32(0x0001)
# PORT: pl-incl.h PROC_MULTISOURCE
"Procedure flag: assigned to more than one source file (pl-incl.h)."
const PROC_MULTISOURCE = UInt32(0x0002)
# PORT: pl-incl.h PROC_IMPORTED
"Procedure flag: the procedure is imported (pl-incl.h); set by `import/1` on a procedure that was undefined."
const PROC_IMPORTED = UInt32(0x0004)
# SYNC: 11.1.0 ff01f74d8: the flags of procedure GC (src/pl-proc.jl)
# PORT: pl-incl.h PROC_VOLATILE
"Procedure flag: undefined, may be collected (pl-incl.h)."
const PROC_VOLATILE = UInt32(0x0008)
# PORT: pl-incl.h PROC_DESTROY
"Procedure flag: being collected; see src/pl-proc.jl (pl-incl.h)."
const PROC_DESTROY = UInt32(0x0010)
# PORT: pl-incl.h PROC_ORPHAN
"Procedure flag: its module was freed; see `unallocProcedure!` (pl-incl.h)."
const PROC_ORPHAN = UInt32(0x0020)
# PORT: pl-incl.h PROC_FREED
"Procedure flag: the orphan is being freed (pl-incl.h)."
const PROC_FREED = UInt32(0x0040)
# PORT: pl-incl.h PROC_PINNED
"Procedure flag: never collected; see src/pl-proc.jl (pl-incl.h)."
const PROC_PINNED = UInt32(0x0080)
# PORT: pl-incl.h PROC_CANDIDATE
"Procedure flag: in the candidates of procedure GC (pl-incl.h)."
const PROC_CANDIDATE = UInt32(0x0100)
# PORT: pl-incl.h SINGLETON_CHECK
"Style check: singleton variables, as read/1 reports them (pl-incl.h)."
const SINGLETON_CHECK = 0x0002
# PORT: pl-incl.h MULTITON_CHECK
"Style check: `_X` variables used more than once (pl-incl.h)."
const MULTITON_CHECK = 0x0004
# PORT: pl-incl.h CHARSET_CHECK
"Style check: warn on unquoted non-ASCII characters (pl-incl.h; `checkASCII` in the reader)."
const CHARSET_CHECK = 0x0020
# PORT: pl-incl.h DISCONTIGUOUS_STYLE
"Style check: warn on a discontiguous predicate (pl-incl.h)."
const DISCONTIGUOUS_STYLE = 0x0008
# PORT: pl-incl.h SEMSINGLETON_CHECK
"Style check: semantic singletons — in a branch, in `\\+`, a `_Name` used twice (pl-incl.h; the compiler's)."
const SEMSINGLETON_CHECK = 0x0040
# PORT: pl-incl.h NOEFFECT_CHECK
"Style check: goals with no effect (pl-incl.h; the compiler's)."
const NOEFFECT_CHECK = 0x0080
# PORT: pl-incl.h VARBRANCH_CHECK
"Style check: warn on unbalanced variables (pl-incl.h; the compiler's)."
const VARBRANCH_CHECK = 0x0100
# (the meta-argument specifiers, pl-incl.h:2220-2229 at the pin; `0..9`: "Extra meta arguments")
# PORT: pl-incl.h MA_META
"Meta-argument specifier `:`: a module-sensitive argument (pl-incl.h; MOD4)."
const MA_META = UInt8(10)
# PORT: pl-incl.h MA_VAR
"Meta-argument specifier `-`: the argument is unbound on entry (pl-incl.h)."
const MA_VAR = UInt8(11)
# PORT: pl-incl.h MA_ANY
"Meta-argument specifier `?` (and `meta_predicate`'s `*`): any argument (pl-incl.h; MOD4)."
const MA_ANY = UInt8(12)
# PORT: pl-incl.h MA_NONVAR
"Meta-argument specifier `+`: the argument is bound on entry (pl-incl.h; MOD4)."
const MA_NONVAR = UInt8(13)
# PORT: pl-incl.h MA_HAT
"Meta-argument specifier `^`: a goal under `Var^` (bagof/setof; pl-incl.h; MOD4)."
const MA_HAT = UInt8(14)
# PORT: pl-incl.h MA_DCG
"Meta-argument specifier `//`: a DCG body (pl-incl.h; MOD4)."
const MA_DCG = UInt8(15)
# PORT: pl-incl.h MA_NEEDS_TRANSPARENT
"Whether meta-argument specifier `m` makes its predicate transparent and is qualified (`0..9`, `:`, `^`, `//`; pl-incl.h; MOD4)."
MA_NEEDS_TRANSPARENT(m::UInt8)::Bool =
    m < 0x0a || m == MA_META || m == MA_HAT || m == MA_DCG

# ── index limits ────────────────────────────────────────────────────────────────────────────────
# PORT: pl-incl.h MAX_MULTI_INDEX
"Most arguments one index combines (pl-incl.h)."
const MAX_MULTI_INDEX = 4
# PORT: pl-incl.h MAXINDEXARG
"Highest argument position considered for indexing (pl-incl.h)."
const MAXINDEXARG = 254
# PORT: pl-incl.h MAXINDEXDEPTH
"Deepest nesting of a deep index (pl-incl.h)."
const MAXINDEXDEPTH = 7
# PORT: pl-incl.h END_INDEX_POS
"Terminates a deep-index position path (pl-incl.h)."
const END_INDEX_POS = 0xff

# ── the word layout of index keys (pl-data.h, pl-incl.h) ────────────────────────────────────────
# Keys are words laid out as SWI lays out atoms and functors, so `isFunctor` tells a functor key
# from every other key exactly as upstream does (see `indexOfWord` in src/pl-index.jl).
# The WORD layout is swipl-devel bb4ccf71's and 0bf03c7f's, with `isPtrInt`, `consPtrInt` and `TAGEX_PTRINT` below. A pointer integer at the
# term level is `is_pointer_integer`/`mk_pointer` (src/term_interface.jl).
# PORT: pl-data.h LMASK_BITS
"""
Total number of low bits of a cell that hold its kind and the GC bits (pl-data.h): tag 0-2, storage 3-4, the variant bit 5,
MARK_MASK 6, FIRST_MASK 7; the value starts at bit 8 (swipl-devel bb4ccf71; 7 at the pin 18168e62).
"""
const LMASK_BITS = 8
# PORT: pl-data.h TAG_MASK
"Mask of the tag bits (pl-data.h)."
const TAG_MASK = UInt64(0x00000007)
# PORT: pl-data.h TAG_VAR
"Tag of a variable (pl-data.h)."
const TAG_VAR = UInt64(0x00000000)
# PORT: pl-data.h TAG_ATOM
"Tag of an atom — and, with `STG_GLOBAL`, of a functor (pl-data.h)."
const TAG_ATOM = UInt64(0x00000005)
# PORT: pl-data.h MARK_MASK
"The GC mark bit, bit 6 (pl-data.h); variant_sha1 sets it in the words it numbers variables with."
const MARK_MASK = UInt64(0x1) << 6
# PORT: pl-data.h STG_MASK
"Mask of the storage bits (pl-data.h)."
const STG_MASK = UInt64(0x3) << 3
# PORT: pl-data.h VARIANT_BIT
"""
The variant bit, bit 5 (pl-data.h): it tells kinds apart that share a tag and storage, such as integers and rationals
(`KIND_MPQ`) or a small integer and a pointer integer (`TAGEX_PTRINT`). `tagex` includes it.
"""
const VARIANT_BIT = UInt64(0x1) << 5
# PORT: pl-data.h TAGEX_MASK
"The bits of a cell that `tagex` keeps: tag, storage and the variant bit (pl-data.h)."
const TAGEX_MASK = TAG_MASK | STG_MASK | VARIANT_BIT
# PORT: pl-data.h STG_STATIC
"Storage: static (pl-data.h)."
const STG_STATIC = UInt64(0x0) << 3
# PORT: pl-data.h STG_GLOBAL
"Storage: global stack; with `TAG_ATOM` it marks a functor (pl-data.h)."
const STG_GLOBAL = UInt64(0x1) << 3
# PORT: pl-data.h F_ARITY_BITS
"Bits of a functor word holding an inline arity (pl-data.h)."
const F_ARITY_BITS = 5
# PORT: pl-data.h F_ARITY_MASK
"Mask of the inline arity (pl-data.h)."
const F_ARITY_MASK = UInt64((1 << F_ARITY_BITS) - 1)
# PORT: pl-data.h tagex
"The kind of the cell `w`: its tag, storage and variant bits (pl-data.h; `TAGEX_MASK`)."
tagex(w::word)::word = w & TAGEX_MASK
# PORT: pl-data.h isFunctor
"True when the key `w` is a functor (pl-data.h)."
isFunctor(w::word)::Bool = tagex(w) == (TAG_ATOM | STG_GLOBAL)
# PORT: pl-incl.h MK_ATOM
"""
The atom word of atom number `n` (pl-incl.h). At V10.1.20 upstream's body is `consTagged(n, TAGEX_ATOM)`
(`(n << LMASK_BITS) | (TAG_ATOM | STG_STATIC)`, pl-data.h): the same word, structure only, d755bdc4.
"""
MK_ATOM(n::UInt64)::word = (n << LMASK_BITS) | TAG_ATOM | STG_STATIC
# PORT: pl-data.h indexAtom
"The index of atom word `w` in the atom table (pl-data.h)."
indexAtom(w::word)::Int = Int(w >> LMASK_BITS)
# PORT: pl-data.h atomValue
# DIVERGES: the atom table is an argument (`GD->atoms`: one per database, src/pl-atom.jl). In the check mode of the atom GC
# (`atoms.check_freed`, off by default) the word of a freed atom is an error; the test goes away with the mode (`check_freed_atom`).
"The atom (src/pl-atom.jl `atom`) that word `w` names in the table `atoms` (pl-data.h)."
@inline function atomValue(atoms, w::word)
    a = fetchAtomArray(atoms, indexAtom(w))
    atoms.check_freed && check_freed_atom(a)
    return a
end
# PORT: pl-data.h indexFunctor
"The index of functor word `w` in the functor table (pl-data.h)."
indexFunctor(w::word)::Int = Int(w >> (LMASK_BITS + F_ARITY_BITS))
# PORT: pl-data.h valueFunctor
# DIVERGES: the functor table is an argument (`GD->functors`: one per database, src/pl-funct.jl).
"The definition (src/pl-funct.jl `functorDef`) that functor word `w` names (pl-data.h)."
valueFunctor(functors, w::word) = fetchFunctorArray(functors, indexFunctor(w))
# PORT: pl-data.h _arityFunc_
"The arity bits of functor word `w`: the arity, or `F_ARITY_MASK` when it is the table's (pl-data.h)."
_arityFunc_(w::word)::Int = Int((w >> LMASK_BITS) & F_ARITY_MASK)
# PORT: pl-data.h arityFunctor
# DIVERGES: the functor table is an argument, read only for an arity of `F_ARITY_MASK` or more.
"The arity of functor word `w` (pl-data.h): inline below `F_ARITY_MASK`, else from the table."
arityFunctor(functors, w::word)::Int =
    _arityFunc_(w) == F_ARITY_MASK ? valueFunctor(functors, w).arity : _arityFunc_(w)
# PORT: pl-data.h isAtomFunctor
"Whether functor word `w` has arity 0 (pl-data.h)."
isAtomFunctor(functors, w::word)::Bool = arityFunctor(functors, w) == 0
# PORT: pl-data.h nameFunctor
"The name (an atom word) of functor word `w` (pl-data.h)."
nameFunctor(functors, w::word)::UInt64 = valueFunctor(functors, w).name
# PORT: pl-data.h MK_FUNCTOR
"The functor word of functor number `n` with arity `a` (pl-data.h)."
MK_FUNCTOR(n::UInt64, a::UInt64)::word =
    (((n << F_ARITY_BITS) | a) << LMASK_BITS) | TAG_ATOM | STG_GLOBAL
# PORT: pl-incl.h PLMINTAGGEDINT
"""
The smallest integer a word holds tagged — inline, `STG_INLINE` (pl-incl.h; 64-bit words). Upstream's body at V10.1.20
is `1 << (TAGGED_INT_BITS-1)` with `TAGGED_INT_BITS = WORDBITSIZE-LMASK_BITS` (pl-data.h): the same value, structure only.
"""
const PLMINTAGGEDINT = -(Int64(1) << (64 - LMASK_BITS - 1))
# PORT: pl-incl.h PLMAXTAGGEDINT
"The largest integer a word holds tagged (pl-incl.h)."
const PLMAXTAGGEDINT = -PLMINTAGGEDINT - 1
# PORT: pl-incl.h PLMINTAGGEDINT32
"""
The smallest integer a 32-bit word holds tagged (pl-incl.h): the range of old 32-bit versions, FIXED at `1<<24` since
V10.1.20 (`term_hash/2` values depend on it), whatever `LMASK_BITS` is (it was `32 - LMASK_BITS - 1` for 7).
"""
const PLMINTAGGEDINT32 = -(Int64(1) << 24)
# PORT: pl-incl.h PLMAXTAGGEDINT32
"The largest integer a 32-bit word holds tagged (pl-incl.h); `variant_hash/2` masks with it."
const PLMAXTAGGEDINT32 = -PLMINTAGGEDINT32 - 1
# PORT: pl-incl.h ATOM_RESERVE_BATCH
"""
Atom slots a thread reserves at once (pl-incl.h, V10.1.20). Read by pl-atom.c's `reserveAtom` and pl-global.h's
`LD->atoms.reserved` (`reserveAtom(atoms, ld)`, src/pl-atom.jl). Pinned at 64 by test/core_lang/test_atom_table.jl.
"""
const ATOM_RESERVE_BATCH = 64

# ── the words of the stacks (pl-data.h; L1b stage C1) ───────────────────────────────────────────
# The rest of pl-data.h's word layout, for the stacks that hold words from stage C2 on (the
# workspace's L1_plan/stageC_design.md). A pointer is a 1-based POSITION in the stack the storage
# bits name — `STG_GLOBAL` the global stack, `STG_LOCAL` the local stack (`consPtr`, `valPtr`). The
# kernel already has type tests of six of these names on a TERM (below, V6b1/V6b2: `isAtom`,
# `isRational`, `isFloat`, `isString`, `isTerm`, `isTaggedInt`), so their tests on a WORD are named
# with a `W` (`isAtomW`, …): a method on `word` of the same function let JET's whole-package
# analysis follow a word into the term-level code (19 reports, CI on 7fa3df4). They take upstream's
# names when the term-level tests go (L1f).
# PORT: pl-data.h TAG_ATTVAR
"Tag of an attributed variable (pl-data.h)."
const TAG_ATTVAR = UInt64(0x00000001)
# PORT: pl-data.h TAG_FLOAT
"Tag of a floating point number (pl-data.h)."
const TAG_FLOAT = UInt64(0x00000002)
# PORT: pl-data.h TAG_INTEGER
"Tag of an integer: tagged small int, or an indirect big integer or rational (pl-data.h)."
const TAG_INTEGER = UInt64(0x00000003)
# PORT: pl-data.h TAG_STRING
"Tag of a string (pl-data.h)."
const TAG_STRING = UInt64(0x00000004)
# PORT: pl-data.h TAG_COMPOUND
"Tag of a compound term (pl-data.h)."
const TAG_COMPOUND = UInt64(0x00000006)
# PORT: pl-data.h TAG_REFERENCE
"Tag of a reference pointer (pl-data.h)."
const TAG_REFERENCE = UInt64(0x00000007)
# PORT: pl-data.h STG_LOCAL
"Storage: local stack (pl-data.h)."
const STG_LOCAL = UInt64(0x2) << 3
# PORT: pl-data.h STG_RESERVED
"Storage: reserved (pl-data.h)."
const STG_RESERVED = UInt64(0x3) << 3
# PORT: pl-data.h STG_INLINE
"Storage of an inline value: `STG_STATIC` (pl-data.h)."
const STG_INLINE = STG_STATIC
# PORT: pl-data.h FIRST_MASK
"The GC first-mark bit, bit 7 (pl-data.h)."
const FIRST_MASK = UInt64(0x2) << 6
# PORT: pl-data.h KIND_MPQ
"""
The kind of a rational's indirect: `TAG_INTEGER` with the variant bit (pl-data.h). The kind of an indirect is its
`tagex` without the storage, see `indKind`.
"""
const KIND_MPQ = TAG_INTEGER | VARIANT_BIT
# PORT: pl-data.h indKind
"""
The kind of an indirect, from a cell or a header: its `tagex` without the storage, i.e. the tag or `KIND_MPQ`
(pl-data.h). Code that copies an indirect keeps the kind with it, not with `tag`.
"""
indKind(w::word)::word = tagex(w) & ~STG_MASK
# PORT: pl-data.h INDHDR_BIT
"The storage bit set in every indirect header on the global stack and in no other cell there (pl-data.h): `STG_LOCAL`."
const INDHDR_BIT = STG_LOCAL
# PORT: pl-data.h isMarkedOrIndHdr
"Whether the cell `w` has a GC bit set or is the guard of an indirect; GC scans the global stack downward by it (pl-data.h)."
isMarkedOrIndHdr(w::word)::Bool = (w & (MARK_MASK | FIRST_MASK | INDHDR_BIT)) != 0
# PORT: pl-data.h nonFunctorKey
"A hash key changed so that it differs from any functor word: the storage bit of `STG_GLOBAL` cleared (pl-data.h)."
nonFunctorKey(k::word)::word = k & ~consTagged(0, STG_GLOBAL)
# PORT: pl-data.h tag
"The tag bits of `w` (pl-data.h)."
tag(w::word)::word = w & TAG_MASK
# PORT: pl-data.h storage
"The storage bits of `w` (pl-data.h)."
storage(w::word)::word = w & STG_MASK
# PORT: pl-data.h hasTag
"Whether the tag of `w` is `t`: the coarse type, the variant bit and the storage ignored (pl-data.h)."
hasTag(w::word, t::word)::Bool = tag(w) == t
# PORT: pl-data.h CELL_VAL_SHIFT
"""
The lowest bit of the value of a small integer or index cell (pl-data.h). Multiplicative hashes of cells shift it out
first, so consecutive values step by 1 (`hashIndex`, `child_hash`).
"""
const CELL_VAL_SHIFT = LMASK_BITS
# PORT: pl-data.h valInt
"The integer a tagged-integer word holds (pl-data.h): an arithmetic shift."
valInt(w::word)::Int64 = reinterpret(Int64, w) >> LMASK_BITS
# PORT: pl-data.h valUInt
"The unsigned value above the tag and storage bits of `w` (pl-data.h)."
valUInt(w::word)::UInt64 = w >> LMASK_BITS
# PORT: pl-data.h EXBIT
"Bit `w` of the extended-tag bitmap (pl-data.h)."
EXBIT(w::word)::UInt64 = UInt64(1) << w
# PORT: pl-data.h INDIRECT_BM
"The extended tags of an indirect: an integer, rational, float or string on a stack (pl-data.h)."
const INDIRECT_BM =
    EXBIT(STG_GLOBAL | TAG_INTEGER) | EXBIT(STG_LOCAL | TAG_INTEGER) |
    EXBIT(STG_GLOBAL | KIND_MPQ) | EXBIT(STG_LOCAL | KIND_MPQ) |
    EXBIT(STG_GLOBAL | TAG_FLOAT) | EXBIT(STG_LOCAL | TAG_FLOAT) |
    EXBIT(STG_GLOBAL | TAG_STRING) | EXBIT(STG_LOCAL | TAG_STRING)
# PORT: pl-data.h isIndirect
"Whether `w` points at an indirect — a big integer, a float or a string (pl-data.h)."
isIndirect(w::word)::Bool = EXBIT(tagex(w)) & INDIRECT_BM != 0
# PORT: pl-data.h isVar
"Whether `w` is an unbound variable: the word 0 (pl-data.h)."
isVar(w::word)::Bool = w == word(0)
# PORT: pl-data.h isAtom as isAtomW
"Whether `w` is an atom, not a functor (pl-data.h; `tagex`, so a functor word is not one)."
isAtomW(w::word)::Bool = tagex(w) == (TAG_ATOM | STG_STATIC)
# PORT: pl-data.h isRational as isRationalW
"Whether `w` is an integer or a rational (pl-data.h)."
isRationalW(w::word)::Bool = tag(w) == TAG_INTEGER
# PORT: pl-data.h isFloat as isFloatW
"Whether `w` is a float (pl-data.h)."
isFloatW(w::word)::Bool = tag(w) == TAG_FLOAT
# PORT: pl-data.h isString as isStringW
"Whether `w` is a string (pl-data.h)."
isStringW(w::word)::Bool = tag(w) == TAG_STRING
# PORT: pl-data.h isTerm as isTermW
"Whether `w` is a compound term (pl-data.h)."
isTermW(w::word)::Bool = tag(w) == TAG_COMPOUND
# PORT: pl-data.h isTaggedInt as isTaggedIntW
"""
Whether `w` is a small integer or a pointer integer (pl-data.h): both hold their value inline, so the variant bit is
ignored (0bf03c7f). `isPtrInt` tells them apart.
"""
isTaggedIntW(w::word)::Bool = (w & (TAG_MASK | STG_MASK)) == (TAG_INTEGER | STG_INLINE)
# PORT: pl-data.h isPtrInt
"Whether `w` is a pointer integer: a small integer with the variant bit, never identical to the plain integer of the same value (pl-data.h)."
isPtrInt(w::word)::Bool = tagex(w) == TAGEX_PTRINT
# PORT: pl-data.h consPtrInt
"The pointer-integer word of `i`: `consInt(i)` with the variant bit (pl-data.h)."
consPtrInt(i::Int64)::word = consInt(i) | VARIANT_BIT
# PORT: pl-data.h isConst
"Whether `w` is an atom or a tagged small integer (pl-data.h)."
isConst(w::word)::Bool = isAtomW(w) || isTaggedIntW(w)
# PORT: pl-data.h isRef
"Whether `w` is a reference pointer (pl-data.h)."
isRef(w::word)::Bool = tag(w) == TAG_REFERENCE
# PORT: pl-data.h isAttVar
"Whether `w` is an attributed variable (pl-data.h)."
isAttVar(w::word)::Bool = tag(w) == TAG_ATTVAR
# PORT: pl-data.h needsRef
"Whether `w` must be reached through a reference: a variable or attributed variable (pl-data.h, O_ATTVAR)."
needsRef(w::word)::Bool = tag(w) <= TAG_ATTVAR
# PORT: pl-data.h consInt
"The tagged-integer word of `n` (pl-data.h); `valInt` gives `n` back only within the tagged range."
consInt(n::Int64)::word = (reinterpret(word, n) << LMASK_BITS) | TAG_INTEGER
# PORT: pl-data.h consUInt
"The tagged-integer word of the unsigned `n` (pl-data.h)."
consUInt(n::UInt64)::word = (n << LMASK_BITS) | TAG_INTEGER
# PORT: pl-data.h PADBITS
"Bits of an indirect header holding its pad count (pl-data.h; 8-byte words)."
const PADBITS = 3
# PORT: pl-data.h PADMASK
"Mask of an indirect header's pad count (pl-data.h)."
const PADMASK = UInt64(sizeof(word) - 1)
# PORT: pl-data.h mkIndHdr
"The header word of an indirect of `size` data words of kind `tag` (a tag, or `KIND_MPQ`; pl-data.h)."
mkIndHdr(size::Int, tag::word)::word =
    (UInt64(size) << (LMASK_BITS + PADBITS)) | tag | STG_LOCAL
# PORT: pl-data.h wsizeofInd
"The number of data words of the indirect whose header is `w` (pl-data.h)."
wsizeofInd(w::word)::Int = Int(w >> (LMASK_BITS + PADBITS))
# PORT: pl-data.h padHdr
"The pad bytes of a blob indirect's header `iw`: 1-7, and 0 means 8 (pl-data.h)."
padHdr(iw::word)::Int =
    (iw >> LMASK_BITS) & PADMASK != 0 ? Int((iw >> LMASK_BITS) & PADMASK) : sizeof(word)
# PORT: pl-data.h mkPadHdr
"The pad-count bits of a blob header for `n` pad bytes (pl-data.h)."
mkPadHdr(n::Int)::word = (UInt64(n) & PADMASK) << LMASK_BITS
# PORT: pl-data.h mkBlobHdr
"The header of a blob indirect of `n` data words, `pad` pad bytes and tag `tag` (pl-data.h)."
mkBlobHdr(n::Int, pad::Int, tag::word)::word = mkIndHdr(n, tag) | mkPadHdr(pad)
# PORT: pl-gmp.h mpz_size_stack
"""
The size word of an MPZ or MPQ number of `sz` limbs (negative: a negative number) on a stack (pl-gmp.h): the signed limb
count. The cell kind (`KIND_MPQ`) tells an MPZ from an MPQ; swipl-devel bb4ccf71 removed `MP_RAT_MASK` and `mpq_size_stack`.
"""
mpz_size_stack(sz::Int32)::word = reinterpret(word, Int64(sz))
# PORT: pl-gmp.h mpz_stack_size
"The limb count (signed) a size word holds (pl-gmp.h): `(int)(sword)w`."
mpz_stack_size(w::word)::Int32 = reinterpret(Int32, w % UInt32)
# PORT: pl-data.h TAG_TRAILMASK
"The tag bit of a trail entry (pl-data.h)."
const TAG_TRAILMASK = UInt64(0x1)
# PORT: pl-data.h TAG_TRAILADDR
"A trail entry that is an address: the cell to reset (pl-data.h)."
const TAG_TRAILADDR = UInt64(0x0)
# PORT: pl-data.h TAG_TRAILVAL
"A trail entry that is a value: the old value of the address entry below it (pl-data.h)."
const TAG_TRAILVAL = UInt64(0x1)
# PORT: pl-data.h tagTrailPtr
# DIVERGES: a global-stack POSITION shifted past the entry's tag and stack bits (`_trail_addr`,
# src/pl-inline.jl), where upstream tags the address itself (a word-aligned pointer's free bit 0).
"The value entry naming the old value saved at global position `p` (pl-data.h)."
tagTrailPtr(p::Int)::word = (UInt64(p) << 3) | TAG_TRAILVAL
# PORT: pl-data.h isTrailVal
"Whether trail entry `e` is a value entry (pl-data.h)."
isTrailVal(e::word)::Bool = e & TAG_TRAILVAL != 0
# PORT: pl-data.h trailValP
# DIVERGES: the global POSITION of the saved value (see `tagTrailPtr`).
"The global position of the old value value entry `e` names (pl-data.h)."
trailValP(e::word)::Int = Int(e >> 3)

# ── unification: return codes, the occurs-check flag, backtrack marks ──────────────────────────
# PORT: pl-incl.h boolex_t
# DIVERGES: only the codes the ported unifier, clause compiler and stack shifter return: `ARGUMENT_OVERFLOW` (the argument stack
# doubles, src/pl-alloc.jl) and `MEMORY_OVERFLOW` (an allocation Julia cannot make is its `OutOfMemoryError`) are not ported.
"Success, failure, a stack overflow, or \"needs the compound algorithm\" (pl-incl.h `boolex_t`)."
@enum boolex_t::Int8 begin
    BOOLEX_TRUE = 1             # logical success (= `true`)
    BOOLEX_FALSE = 0            # logical failure (= `false`)
    LOCAL_OVERFLOW = -1         # Local stack overflow
    GLOBAL_OVERFLOW = -2        # Global stack overflow (L1f f2)
    TRAIL_OVERFLOW = -3         # Trail stack overflow
    STACK_OVERFLOW = -5         # total stack limit overflow
    CHECK_INTERRUPT = -7        # Procedure was signalled (G1-C: the analysis' interrupt test, pl-comp.c:971-974)
    DO_COMPOUND = -8            # need more general algorithm
    NOT_CALLABLE = -9           # pl-comp.c
    MAX_ARITY_OVERFLOW = -10    # pl-comp.c
end

# PORT: pl-incl.h stack_overflow_action
"How `outOfStack` delivers a stack overflow (pl-incl.h): raised, or thrown to `PL_throw`'s catcher."
@enum stack_overflow_action::UInt8 begin
    STACK_OVERFLOW_RAISE
    STACK_OVERFLOW_THROW
end

# PORT: pl-incl.h occurs_check_t
"The `occurs_check` Prolog flag (pl-incl.h `occurs_check_t`); SWI's default is `OCCURS_CHECK_FALSE`."
@enum occurs_check_t::UInt8 begin
    OCCURS_CHECK_FALSE = 0      # allow rational trees
    OCCURS_CHECK_TRUE           # fail if rational tree would result
    OCCURS_CHECK_ERROR          # exception if rational tree would result
end

# PORT: pl-incl.h mark
# DIVERGES: heights, where upstream holds pointers: `globaltop` is the height of the global stack
# of cell variables (src/pl-global.jl, L1a), `saved_bar` the `LD->mark_bar` the mark replaced.
"""
A backtrack mark (pl-incl.h `struct mark`): the heights of the trail and the global stack when it
was taken, and the `mark_bar` it replaced.
"""
struct mark
    trailtop::Int               # top of the trail stack
    globaltop::Int              # top of the global stack
    saved_bar::Int              # LD->mark_bar before this mark
end

# PORT: pl-incl.h NOT_A_MARK
"The `trailtop` of a mark that must never be undone to (pl-incl.h; `~(word)0` as a trail height)."
const NOT_A_MARK = -1

# PORT: pl-incl.h NO_MARK_BAR
# DIVERGES: a height, `typemax(Int)` for upstream's `(Word)~0`: above every cell, so every binding
# of a cell variable is trailed while `LD->mark_bar` is set to it.
"The `mark_bar` that makes every binding trailed (pl-incl.h `NO_MARK_BAR`)."
const NO_MARK_BAR = typemax(Int)

# ── the structs ─────────────────────────────────────────────────────────────────────────────────
# PORT: pl-incl.h arg_info
"Per-argument indexing information of a clause list (pl-incl.h `arg_info`)."
mutable struct arg_info
    speedup::Float32        # Computed speedup
    list::Bool              # Index using lists
    ln_buckets::UInt8       # lg2(bucket count) (max 4G buckets) — a 5-bit field upstream
    assessed::Bool          # Value was assessed
    meta::UInt8             # Meta-argument info
end
arg_info() = arg_info(0.0f0, false, 0x00, false, 0x00)

# PORT: pl-incl.h procedure
# DIVERGES: D is the predicate's type — `definition{T}` — a parameter only to break the struct
# cycle with `clause`. `source_no` since R1f (the source file that defines it, 0: none).
"A procedure (pl-incl.h `struct procedure`): the predicate a functor names in a module."
mutable struct procedure{D}
    definition::D           # definition of procedure
    @atomic flags::UInt32   # PROC_* (SYNC: 11.1.0 ff01f74d8: other threads compare-and-swap it)
    @atomic references::UInt32  # # counted references (SYNC: 11.1.0 ff01f74d8)
    source_no::UInt32       # Source file it was defined in
end
# DIVERGES (no upstream function): a new procedure has no counted reference.
procedure{D}(definition::D, flags::UInt32, source_no::UInt32) where {D} =
    procedure{D}(definition, flags, UInt32(0), source_no)

# ORIGINAL: `deepcopy` of a procedure, as `module_t`'s below: Base's own method names no order for the `@atomic` fields.
function Base.deepcopy_internal(p::procedure{D}, stay::IdDict) where {D}
    haskey(stay, p) && return stay[p]::procedure{D}
    y = procedure{D}(p.definition, (@atomic p.flags), (@atomic p.references), p.source_no)
    stay[p] = y                                         # first: a clause may lead back to its procedure
    y.definition = Base.deepcopy_internal(p.definition, stay)::D
    return y
end

# PORT: pl-incl.h clause
# DIVERGES: besides its VM code the clause keeps its LITERAL TABLE (`literals`, decision 2, since V1 L2):
# the terms its literal operands index, each exactly as it stood in the clause — upstream's operands
# hold the atom, functor or number itself — and its PROCEDURE TABLE (`procedures`, since V1): the
# procedures its call operands (`I_CALL`, `I_DEPART`, …) index, where upstream's operand is the
# `Procedure` pointer itself (user, 2026-10-04: decoding stays local to the clause, as with the
# literals). The source-file fields (`line_no`, `source_no`, `owner_no`) since R1f; no `tr_erased_no` (transactions); `code_size` is the
# length of `codes`. `shared_base` is the target's field (af9e2e7e pl-incl.h:1587): upstream's `code_size` narrows to `clsize_t` and
# `shared_base` takes the other half of that word, so `sizeofClause` stays 8 words + the code. D is the predicate's type — `definition{T}` — a parameter only to break the
# struct cycle.
# `references` is upstream's reference count (S13HOLD): what a holder keeps by it is not the memory, which is Julia's, but the atoms, functors,
# procedures and modules the clause refers to, which our own collectors take back once `freeClause!` released them. `acquire_clause`,
# `release_clause!`, `freeClauseRef!`, `lingerClauseRef!` and `gcClauseRefs` are in src/pl-proc.jl.
# DIVERGES: the reference of a predicate's own index is not counted (`_index_clause_ref`, src/pl-proc.jl, which has the seven places): these indexes are cleaned with its clause list, and
# who walks a replaced one is a frame, whose generation keeps the clause, or holds the predicate with `acquire_def`. The count is the clause list's
# reference, those of the indexes inside the lists of a list index, which clause GC does not clean, and those of the wrapper supervisors, the delayed events, the transaction tables and an assert that runs.
# `reclaimRetracted` is `(void)0` in a release build. The totals `erased` and `erased_size` are `gd.clauses_erased` and `gd.clauses_erased_size`.
"""
A clause (pl-incl.h `struct clause`): its predicate, generations, frame size, flags, VM code, and
the literals and procedures that code refers to.
"""
mutable struct clause{T, D}
    predicate::D                    # Predicate I belong to
    generation_created::gen_t       # generation.created
    generation_erased::gen_t        # generation.erased
    variables::clsize_t             # # of variables for frame
    prolog_vars::clsize_t           # # real Prolog variables
    flags::UInt32                   # Flag field holding CL_* flags
    codes::Vector{code}             # VM codes of clause
    literals::Vector{T}             # the terms the codes' literal operands index
    procedures::Vector{procedure{D}}    # the procedures the codes' call operands index
    line_no::UInt32                 # Source line-number
    source_no::UInt32               # Index of source-file
    owner_no::UInt32                # Index of owning source-file
    shared_base::clsize_t           # First shared slot (CL_SHARED_SLOTS); 0 when the flag is clear
    references::UInt32              # # references that hold me (see `acquire_clause`)
end

# ORIGINAL (S13HOLD): a new clause, which nothing refers to yet (upstream: `clause.references = 0`).
clause{T, D}(
    predicate, created, erased, variables, prolog_vars, flags, codes, literals, procedures,
    line_no, source_no, owner_no, shared_base
) where {T, D} = clause{T, D}(
    predicate, created, erased, variables, prolog_vars, flags, codes, literals,
    procedures,
    line_no, source_no, owner_no, shared_base, UInt32(0)
)

# DIVERGES: a clause is hashed by its address, as upstream's `newHTablePW` tables (`tr->clauses`, pl-transaction.c:120)
# key by the pointer; the default `hash` of a mutable struct calls `objectid`, a runtime call that AllocCheck reports as allocating
# (ci/tx1m4: `Allocating runtime call to "jl_object_id" in ./runtime_internals.jl:901`, reached from `visibleClause`). Equality stays `===`.
Base.hash(cl::clause, h::UInt)::UInt = hash(UInt(pointer_from_objref(cl)), h)

"The start of `cl`'s code (upstream's `PC = cl->codes`), with its literal table."
Code(cl::clause{T}, pc::Int) where {T} = Code{T}(cl.codes, cl.literals, pc)

# PORT: pl-incl.h clause_ref
"""
A cell in a clause chain (pl-incl.h `struct clause_ref`). `key` is upstream's `d.key`. The value
is EITHER one clause (`clause`) OR — in a list index — a clause list (`clauses`), as upstream's
`value` union is.
"""
mutable struct clause_ref{C, L}
    next::Union{Nothing, clause_ref{C, L}}  # Next in list
    key::word                               # d.key — Index key
    clause::Union{Nothing, C}               # value.clause — Single clause value
    clauses::Union{Nothing, L}              # value.clauses — Clause list (in hash-tables)
end

# PORT: pl-incl.h clause_bucket
# DIVERGES (representation only): `key` is atomic: upstream reads it through a `volatile` pointer where another thread may reset it (pl-index.c 1005).
"A bucket of a clause index (pl-incl.h `struct clause_bucket`)."
mutable struct clause_bucket{R}
    head::Union{Nothing, R}     # Head of clause list
    tail::Union{Nothing, R}     # Tail of clause list
    @atomic key::word           # Unrestricted key if no collisions
    dirty::UInt32               # # of garbage clauses
end
clause_bucket{R}() where {R} = clause_bucket{R}(nothing, nothing, word(0), UInt32(0))

# The anonymous struct `GD->clause_index` (pl-global.h:420-425): the parameters of the clause indexing, settable through the
# `ci_*` flags (`ci_set_flag`). Here and not in src/pl-global.jl because `index_context` (src/pl-index.jl) holds it. DIVERGES:
# C's `int` fields are `Int`s holding a value in C `int`'s range (`PL_get_integer_ex` checks it); a comparison with an unsigned
# count converts as C does (`% UInt32`, src/pl-index.jl).
"The parameters of the clause indexing of one database (pl-global.h `GD->clause_index`)."
mutable struct clause_index_conf
    min_speedup::Float32                            # minimal speedup for an index
    max_var_fraction::Float32                       # largest fraction of clauses with a variable
    min_speedup_ratio::Float32                      # minimal #clauses/speedup
    max_lookahead::Int                              # clauses looked ahead for an alternative
    min_clauses::Int                                # index only above this many clauses
end
clause_index_conf() = clause_index_conf(0.0f0, 0.0f0, 0.0f0, 0, 0)    # initClauseIndexing! sets them

# PORT: pl-incl.h clause_index
# SYNC: 11.1.0 bc07dc370
"A hash index over one or more arguments (pl-incl.h `struct clause_index`)."
mutable struct clause_index{R}
    buckets::UInt32                                 # # entries
    size::UInt32                                    # # clauses
    resize_above::UInt32                            # consider resize > #clauses
    resize_below::UInt32                            # consider resize < #clauses
    dirty::UInt32                                   # # chains that are dirty
    is_list::Bool                                   # Index with lists
    incomplete::Bool                                # Index is incomplete
    invalid::Bool                                   # Index is invalid
    keeps_erased::Bool                              # Filled with the erased clauses
    skipped_tr::Bool                                # Skipped clause erased in transaction
    args::NTuple{MAX_MULTI_INDEX, iarg_t}           # Indexed arguments
    position::NTuple{MAXINDEXDEPTH + 1, iarg_t}     # Deep index position
    speedup::Float32                                # Estimated speedup
    skipped_erased::gen_t                           # Erased clauses not in the index
    @atomic good_from::Int64                        # (Near) perfect for goals from gen
    entries::Union{Nothing, Vector{clause_bucket{R}}}   # chains holding the clauses
end

# PORT: pl-incl.h clause_list
"The clauses of a predicate — or of one key of a list index — with their indexes (pl-incl.h)."
mutable struct clause_list{C}
    @atomic args::Union{Nothing, Vector{arg_info}}          # Meta and indexing info
    first_clause::Union{Nothing, clause_ref{C, clause_list{C}}}     # clause list of procedure
    last_clause::Union{Nothing, clause_ref{C, clause_list{C}}}      # last clause of list
    clause_indexes::Union{
        Nothing, Vector{Union{Nothing, clause_index{clause_ref{C, clause_list{C}}}}}
    }                                                       # Hash index(es)
    number_of_clauses::UInt32                               # number of associated clauses
    erased_clauses::UInt                                    # number of erased clauses in set
    number_of_rules::UInt32                                 # number of real rules
    unindexed::Bool                                         # no index possible
    fixed_indexes::Bool                                     # Do not search for alternatives
    pindex_verified::Bool                                   # Primary index is verified
    jiti_tried::iarg_t                                      # number of times we tried to find
    primary_index::iarg_t                                   # Index used to link clauses
end
clause_list{C}() where {C} = clause_list{C}(
    nothing, nothing, nothing, nothing, UInt32(0), UInt(0), UInt32(0), false, false,
    false,
    0x00, 0x00
)

# PORT: pl-global.h PL_code_data
# DIVERGES: the shared supervisors only (`supervisors`, built by `initSupervisors`), and ONE PER
# DATABASE where upstream has one per process: the kernel has no module-level mutable state. A
# definition and its module reach their database's copy (`code_data`). A shared block is known by its
# identity, where upstream reads a length word of 0 before it; each is upstream's `[I, I_EXIT]`.
"The shared supervisor code blocks of a database (pl-global.h `PL_code_data.supervisors`)."
struct PL_code_data
    exit::Vector{code}          # I_EXIT
    virgin::Vector{code}        # S_VIRGIN
    undef::Vector{code}         # S_UNDEF
    dynamic::Vector{code}       # S_DYNAMIC
    incr_dynamic::Vector{code}  # S_INCR_DYNAMIC (TAB1 TB6)
    thread_local::Vector{code}  # S_THREAD_LOCAL (S13BRK2)
    multifile::Vector{code}     # S_MULTIFILE
    staticp::Vector{code}       # S_STATIC
    wrapper::Vector{code}       # S_WRAP: the supervisor of a closure's copy of a wrapped predicate (TAB1-min)
    trie_gen::Vector{code}      # S_TRIE_GEN: trie_gen_compiled/2,3 (TR4)
    # ORIGINAL (S13RULE1E): held while a supervisor of the database is replaced: from the store of the new one until the old one lingers.
    # `supervisor_crefs` takes it when it finds no table. No other lock is taken under it.
    supervisor_lock::ReentrantLock
end

# ── event lists (pl-event.h, pl-copyterm.h), since R2's EV1 ─────────────────────────────────────────
# PORT: pl-event.h pl_event_type as PLEV_ABORT
# DIVERGES: Int constants in upstream's order (the repo's precedent, `RECORDA`: an `@enum` would need a `_enum_hash` entry).
"`PLEV_ABORT`: the `abort` event, raised when execution is cut short (pl-event.h `pl_event_type`)."
const PLEV_ABORT = 0
"`PLEV_ERASED_CLAUSE`: a clause was erased (pl-event.h)."
const PLEV_ERASED_CLAUSE = 1
"`PLEV_ERASED_RECORD`: a record was erased (pl-event.h)."
const PLEV_ERASED_RECORD = 2
"`PLEV_BREAK`: a break-point was set (pl-event.h)."
const PLEV_BREAK = 3
"`PLEV_BREAK_EXISTS`: an existing break-point (pl-event.h)."
const PLEV_BREAK_EXISTS = 4
"`PLEV_NOBREAK`: a break-point was cleared (pl-event.h)."
const PLEV_NOBREAK = 5
"`PLEV_RETRACTNOBREAK`: a break-point was cleared by clause GC (pl-event.h)."
const PLEV_RETRACTNOBREAK = 6
"`PLEV_FRAMEFINISHED`: a watched frame was discarded (pl-event.h)."
const PLEV_FRAMEFINISHED = 7
"`PLEV_UNTABLE`: stop tabling some predicate (pl-event.h)."
const PLEV_UNTABLE = 8
"`PLEV_THREAD_START`: a thread started (pl-event.h)."
const PLEV_THREAD_START = 9
"`PLEV_THREAD_EXIT`: a thread has finished (pl-event.h)."
const PLEV_THREAD_EXIT = 10
"`PLEV_THIS_THREAD_EXIT`: this thread has finished (pl-event.h)."
const PLEV_THIS_THREAD_EXIT = 11

# PORT: pl-event.h EV_CALLBACK_BOOL
"`event_callback.flags`: the C function returns a bool (pl-event.h)."
const EV_CALLBACK_BOOL = UInt32(0x0)
# PORT: pl-event.h EV_CALLBACK_VOID
"`event_callback.flags`: the C function returns void (pl-event.h)."
const EV_CALLBACK_VOID = UInt32(0x1)
# PORT: pl-event.h EV_CALLBACK_REMOVED
# SYNC 11.0.4: 969ea5d59
"`event_callback.flags`: removed while calling (pl-event.h)."
const EV_CALLBACK_REMOVED = UInt32(0x2)
# PORT: pl-event.h P_EVENT_ROLLBACK
"`predicate_update_event` flag: the update is rolled back (pl-event.h)."
const P_EVENT_ROLLBACK = UInt32(0x0001)

# PORT: pl-copyterm.h fastheap_term
# DIVERGES: the indirects are the term type's values in a vector of their own (`values`; a cell names its value by number), where
# upstream copies their words behind the term's (`data[term_len..data_len)`): an indirect is a value-table entry here, not words
# on the stack. `data_len` is upstream's count, the cells and one box for each value.
"A term copied off the stacks for quick copying back (pl-copyterm.h `fastheap_term`): see `term_to_fastheap`."
struct fastheap_term{T}
    data_len::Int                                       # total cells
    term_len::Int                                       # tagged cells; then indirects
    flags::UInt32                                       # FH_*
    data::Vector{word}                                  # the actual data
    values::Vector{T}                                   # (the indirects)
end

# PORT: pl-event.h event_callback
# DIVERGES: D is the predicate's type, `definition{T}` (a parameter only to break the struct cycle, as `procedure`'s);
# `name` is `nothing` for NULL_ATOM; `module_` is the module's INDEX (0: NULL), `procedure` is `nothing` for NULL;
# `function_` (a C function, `PL_thread_at_exit`'s) is an index (1-based) into the database's `event_hook.functions`, which
# holds the Julia function and the closure value (`closure.pointer`) (0: none); `closure` is `closure.term`; `next` is the
# position in the list's vector while the callback is in it, and the field `next` once it is removed (`remove_event_callback`).
# SYNC 11.0.4: 969ea5d59
"A listener of an event (pl-event.h `struct event_callback`)."
mutable struct event_callback{T, D}
    name::Union{Nothing, T}                             # Name of the callback
    module_::Int                                        # context module
    procedure::Union{Nothing, procedure{D}}             # procedure to use
    function_::Int                                      # C-function (0: none)
    closure::Union{Nothing, fastheap_term{T}}           # closure
    argc::Int                                           # #context args
    flags::UInt32                                       # EV_CALLBACK_*
    next::Union{Nothing, event_callback{T, D}}          # next in chain, of a removed callback
    function event_callback{T, D}(
        name, module_, procedure, function_, closure, argc, flags
    ) where {T, D}
        return new{T, D}(
            name, module_, procedure, function_, closure, argc, flags, nothing
        )
    end
end

# KERNEL-ONLY (no upstream struct of its own: the `function` and `closure.pointer` fields of pl-event.h `event_callback`): the C function pointer is a Julia callable and the `void *` closure any value, each typed by a parameter of the struct (`F`, `C`: the `PL_extension{F}` convention, no `Any` field); the function takes the database and
# the local data as its first two arguments (upstream reads them from the thread's `LD`: there is no thread-local here), then the
# closure, then the event's term references (`argv+1`, `argv+2`) for a callback of `argc` 1 or 2.
"The C function of an event listener and its closure (pl-event.h `event_callback.function`, `closure.pointer`)."
struct event_function{F, C}
    fn::F                                               # the function (void (*)(void *) etc.): its own (singleton) type
    closure::C                                          # closure.pointer: its own type
end

# PORT: pl-event.h event_list
# DIVERGES: a vector of the callbacks, the first handler first (upstream's `head` ... `tail` chain); the recursive mutex
# `lock` is a `ReentrantLock` (also reentrant). `removed` is a vector too (upstream: a chain over `event_callback.removed`).
# SYNC 11.0.4: 969ea5d59
"The listeners of one event (pl-event.h `struct event_list`), in the order they are called."
mutable struct event_list{T, D}
    callbacks::Vector{event_callback{T, D}}             # head, … , tail
    const removed::Vector{event_callback{T, D}}         # Removed while calling
    calling::Int                                        # #active call_event_list()
    const lock::ReentrantLock                           # lock (recursiveMutex)
    event_list{T, D}() where {T, D} = event_list{T, D}(event_callback{T, D}[])
    function event_list{T, D}(callbacks::Vector{event_callback{T, D}}) where {T, D}
        return new{T, D}(callbacks, event_callback{T, D}[], 0, ReentrantLock())
    end
end

# PORT: pl-tabling.h TP_TABLED
"`table_props.flags`: the predicate is tabled (pl-tabling.h)."
const TP_TABLED = UInt32(0x0001)
# PORT: pl-tabling.h TP_MONOTONIC
"`table_props.flags`: monotonic tabling (pl-tabling.h)."
const TP_MONOTONIC = UInt32(0x0002)
# PORT: pl-tabling.h TP_SHARED
"`table_props.flags`: shared tabling (pl-tabling.h)."
const TP_SHARED = UInt32(0x0004)
# PORT: pl-tabling.h TP_OPAQUE
"`table_props.flags`: declared opaque (pl-tabling.h)."
const TP_OPAQUE = UInt32(0x0008)
# PORT: pl-tabling.h TP_LAZY
"`table_props.flags`: lazy (monotonic) tabling (pl-tabling.h)."
const TP_LAZY = UInt32(0x0010)
# PORT: pl-tabling.h TP_INCREMENTAL
"`table_props.flags`: incremental tabling (pl-tabling.h)."
const TP_INCREMENTAL = UInt32(0x0020)
# PORT: pl-tabling.h TP_VARIANT
"`table_props.flags`: plain variant tabling, supervisor `S_TABLED` (pl-tabling.h)."
const TP_VARIANT = UInt32(0x0040)

# PORT: pl-tabling.h SUB_PATTERNS_NONE
# SYNC 11.0.4: 156a6ed00 (`sub_pattern_type`)
"`table_props.sub_type`: no flat table recorded (pl-tabling.h)."
const SUB_PATTERNS_NONE = 0
# PORT: pl-tabling.h SUB_PATTERNS_WORD
"`table_props.sub_type`: the masks are the bits of `sub_bits` (pl-tabling.h)."
const SUB_PATTERNS_WORD = 1
# PORT: pl-tabling.h SUB_PATTERNS_LIST
"`table_props.sub_type`: the masks are the list `sub_list` (pl-tabling.h)."
const SUB_PATTERNS_LIST = 2

# PORT: pl-tabling.h sub_pattern_node
# SYNC 11.0.4: 156a6ed00
"A mask of bound arguments in the list of a predicate wider than `SUB_PATTERN_WORD_ARITY` (pl-tabling.h)."
mutable struct sub_pattern_node
    const next::Union{Nothing, sub_pattern_node}        # Next (older) pattern
    const bound::Int                                    # # bound arguments
    const mask::Vector{UInt64}                          # (arity+63)/64 words
end

# PORT: pl-tabling.h table_props
# DIVERGES: the sizes (`size_t`, with `(size_t)-1` for "none" or `infinite`) are the `Int` of the same 64 bits (`_get_size_bits`), so -1
# is "none" and a limit is compared through `% UInt`; `lazy_queue` (a `Buffer`) is no field: upstream sets it to NULL when the record is made and
# never reads it.
# SYNC 11.0.4: 66e539327 156a6ed00 (the fields `sub_*`: subsumptive tabling). The union `sub_patterns` is the two fields `sub_bits` and
# `sub_list`; `sub_type` says which one holds the masks.
"The tabling properties of a predicate (pl-tabling.h `struct table_props`): `TP_*` flags, the abstraction limits and the patterns of its tables."
mutable struct table_props
    flags::UInt32                                       # TP_* flags
    abstract::Int                                       # IDG abstraction (-1: none)
    subgoal_abstract::Int                               # Subgoal abstraction (-1: none)
    answer_abstract::Int                                # Answer abstraction (-1: none)
    max_answers::Int                                    # Answer count limit (-1: none)
    start_id::UInt32                                    # Index in the start node arrays
    sub_unknown::Bool                                   # Tables sub_patterns misses
    sub_type::Int                                       # Representation of sub_patterns (SUB_PATTERNS_*)
    @atomic sub_bits::UInt64                            # Masks of arity <= 6
    @atomic sub_list::Union{Nothing, sub_pattern_node}  # Masks of a wider predicate
end
# ORIGINAL: upstream's `clear_table_props()` values for a new `table_props` (pl-tabling.c get_predicate_table_props
# allocates and clears it).
table_props() = table_props(
    UInt32(0), -1, -1, -1, -1, UInt32(0), false, SUB_PATTERNS_NONE, UInt64(0), nothing
)
# PORT: pl-tabling.h SUB_PATTERN_WORD_ARITY
# SYNC 11.0.4: 66e539327
"The widest predicate whose 2^arity masks fit the word `sub_bits` (pl-tabling.h)."
const SUB_PATTERN_WORD_ARITY = 6

# PORT: pl-incl.h MAX_BLOCKS
"The number of blocks of a thread-local definition vector: block `b` holds the thread ids `2^b` to `2^(b+1)-1` (pl-incl.h)."
const MAX_BLOCKS = 20

# PORT: pl-incl.h definition_chain as definition_chain
# (pl-incl.h:1783-1786 at the pin; THR-T14)
"One cell of the chain of the thread-local definitions a thread has localised (pl-incl.h `struct definition_chain`)."
mutable struct definition_chain{D}
    definition::Union{Nothing, D}                       # definition: chain on definition (nothing: unregistered)
    next::Union{Nothing, definition_chain{D}}           # next: next in chain
end

"One slot of `local_definitions.blocks`: the block of definitions for the thread ids of one power-of-two range (THR-T14)."
mutable struct ldef_block{D}
    @atomic v::Union{Nothing, Vector{Union{Nothing, D}}}    # blocks[b]: nothing until a thread of that range localises
end

# PORT: pl-incl.h local_definitions as local_definitions
# (pl-incl.h:1756-1759 at the pin; THR-T14)
# DIVERGES: a block is a Julia vector in an atomic slot (`ldef_block`), so that the publication of a block is the
# compare-and-swap of `localDefinition` (pl-wam.c) and a reader sees the block whole; `blocks` is the array of the
# `MAX_BLOCKS` slots (upstream: `Definition *blocks[MAX_BLOCKS]`), a block of size `bs = 2^b` is indexed by `tid - bs + 1` (upstream
# offsets the pointer by `-bs` and indexes by `tid`). `preallocated[7]` (the storage of blocks 0, 1 and 2, thread ids 1 to 7) is
# not kept as a separate array: `new_ldef_vector` makes those three blocks, as `INIT_DYN_ARRAY` points them at it.
"The thread-local instances of one predicate by thread id, in blocks of doubling size (pl-incl.h `struct local_definitions`)."
struct local_definitions{D}
    blocks::Vector{ldef_block{D}}                       # blocks[b + 1]: block b
end

# ORIGINAL: a supervisor and the clause references its `CA1_CLAUSEREF` operands index. Upstream's operand is the reference itself, so whoever
# holds the code has its clauses, also after another thread replaced the supervisor. Here a thread that runs `codes` needs the references
# that belong to THIS vector: they are found by it, and code and references are one object, read with one load (`supervisor_crefs`, src/pl-wrap.jl).
"The clause references `crefs` the operands of the supervisor `codes` index; a vector of them."
mutable struct supervisor_table{CR} <: AbstractVector{CR}
    const codes::Vector{code}
    const crefs::Vector{CR}
end
supervisor_table(codes::Vector{code}, t::supervisor_table{CR}) where {CR} =
    t.codes === codes ? t : supervisor_table{CR}(codes, t.crefs)
Base.size(t::supervisor_table)::Tuple{Int} = size(t.crefs)
Base.IndexStyle(::Type{<:supervisor_table}) = IndexLinear()
@inline Base.getindex(t::supervisor_table, i::Int) = t.crefs[i]
@inline Base.setindex!(t::supervisor_table, cref, i::Int) =
    (t.crefs[i]=cref; t)

# PORT: pl-alloc.h linger_list
# DIVERGES: TYPE: a record of upstream's four members, as a linked list through `next`; `generation` is the global generation the
# object was lingered in (`gen_t`). `object` is the object's `objectid` (a supervisor's codes: their `supervisor_table`, see below) and `unalloc` the `LINGER_*` number of the function
# upstream stores (`void (*unalloc)(void *)`), the same table-index idiom as `impl_foreign_function`: the five functions the
# lingering of a definition uses (pl-index.c `vfree_clause_list_ref`, `unalloc_index_array`, `unalloc_ci`; pl-wrap.c
# `free_wrapper_cref`; pl-supervisor.c `free_codes_ptr`) return heap blocks to the allocator, which Julia's garbage collector owns. A cell holds the
# object where its function has more to give back. The first and the third release an index with clause lists, or one inside a list: its cells
# hold their clauses (`_index_clause_ref`, src/pl-proc.jl). For another index the cell has 1 if its table is realised, else 0, what `unalloc_ci`
# adds to `indexes_destroyed`; it does not keep the index alive. `free_codes_ptr` also gives back the two atom references of a wrapper supervisor: its cell holds
# the codes with their clause references (a thread that still runs them finds these here), and `free_lingering!` empties the cell when they are freed. As upstream, a cell is
# linked and unlinked with a compare-and-swap. `free_wrapper_cref` gives back the hold of a replaced wrapper's supervisor on the
# wrapper clause (SYNC: 10.1.21): its cell holds that clause, whose type is the parameter `C`.
"A cell of a definition's lingering list (pl-alloc.h `struct linger_list`): when and what lingered."
mutable struct linger_list{C}
    @atomic next::Union{Nothing, linger_list{C}}            # Next lingering object
    generation::gen_t                                       # Linger generation
    object::Union{
        UInt, supervisor_table{clause_ref{C, clause_list{C}}}, C,
        clause_index{clause_ref{C, clause_list{C}}}, clause_ref{C, clause_list{C}}
    }                                                       # The lingering data (its `objectid`, its number of index tables, a supervisor's codes, a wrapper clause, an index, or a clause list)
    unalloc::Int                                            # actually free the object (a `LINGER_*` number)
end

# PORT: pl-incl.h definition
# DIVERGES: `functor` (a pointer into SWI's functor table) is its word `functor`, which the definition holds, and its parts — the name's
# `sym_key`, the arity, and the name itself (`name`, the symbol: an error term names the predicate); `impl` holds the `clauses` member of upstream's union and, since V5a2, its
# `foreign.function` as `impl_foreign_function`, the built-in's index in the dispatch table
# (decision 5: "the operand is the table index"; src/pl-ext.jl) — two fields, as Julia has no union
# of a clause list and an integer; the wrapped member is the closure's (src/pl-wrap.jl), the thread-local member (`impl.local.local`) is the field `local_` (THR-T14). `codes`, the supervisor, keeps its
# clause-reference operands in a side table, `codes_crefs`, as a clause's code keeps its literals:
# the operand is an index into it. `code_data` reaches the database's shared supervisors.
# DIVERGES (since V5c; user, 2026-10-07): `module_` (`module` is a Julia keyword) is the module's
# INDEX in the database's module
# table (`PL_global_data.modules`), where upstream holds a pointer: a module record holds its
# procedures, hence their definitions, and Julia cannot declare two mutually recursive struct
# types. An index is as cheap to follow as the pointer on the hot paths that read it; the module's
# name stays on its record, for error contexts.
"A predicate (pl-incl.h `struct definition`)."
mutable struct definition{T}
    functor_name::UInt64                                    # functor->name, as a sym_key
    arity::Int                                              # functor->arity
    impl_clauses::clause_list{clause{T, definition{T}}}     # impl.clauses
    flags::UInt64                                           # booleans (P_*)
    const name::T                                           # functor->name, the symbol
    codes::Vector{code}                                     # Executable code
    codes_crefs::supervisor_table{
        clause_ref{clause{T, definition{T}}, clause_list{clause{T, definition{T}}}}
    }
    const code_data::PL_code_data                           # PL_code_data (the database's)
    impl_foreign_function::Int                              # impl.foreign.function (0: none)
    module_::Int                                            # module (an index: see below)
    # SYNC 11.0.4: 3e6d374f2: upstream's union of `shared` and `local_tid`; the field is both, read by `isOwnLocalDefinition` as the latter
    shared::Int                                             # #procedures sharing this def; P_LOCALISED: owning thread or 0
    @atomic filling::UInt32                                 # #clause indexes being filled
    @atomic lingering::Union{Nothing, linger_list{clause{T, definition{T}}}}    # Associated lingering objects (STRUCT-C; nothing: NULL)
    events::Union{Nothing, event_list{T, definition{T}}}    # Forward update events (EV1; nothing: NULL)
    tabling::Union{Nothing, table_props}                    # Extended properties for tabling (TAB1-min; nothing: NULL)
    last_modified::gen_t                                    # Generation I was last modified (THR-A29)
    last_erased::gen_t                                      # Generation I last erased a clause
    @atomic erased_args::Union{Nothing, Vector{arg_info}}   # Assessments of old goals (nothing: NULL)
    local_::Union{Nothing, local_definitions{definition{T}}}    # impl.local.local: the localised instances of a P_THREAD_LOCAL predicate (THR-T14; nothing: NULL)
    # SYNC: 11.1.0 ff01f74d8
    clause_refs::Int                                        # 1 + #CL_DEF_REF clauses
    functor_ref::Bool                                       # Holds a counted functor reference
    functor::word                                           # functor->functor (0: made without a functor table, see `newDefinition`)
end
# SYNC: 11.1.0 fa69b38e5, bc07dc370 (`filling`, `last_erased`, `erased_args`)
# DIVERGES (no upstream function): `filling`, `lingering`, `events`, `tabling`, `last_modified`, `last_erased`, `erased_args` and `local_` are NULL (0) in a new
# definition, as upstream's memset: the
# constructors of the definition's other fields do not name them. `lingering` stands between `shared`/`module` and `events` as in
# upstream's order (pl-incl.h:1834).
definition{T}(
    functor_name, arity, impl_clauses, flags, name, codes, codes_crefs, code_data,
    impl_foreign_function,
    module_, shared
) where {T} = definition{T}(
    functor_name, arity, impl_clauses, flags, name, codes,
    supervisor_table(codes, codes_crefs), code_data,
    impl_foreign_function,
    module_, shared, UInt32(0), nothing, nothing, nothing, gen_t(0), gen_t(0), nothing,
    nothing,
    1,                                                      # def->clause_refs = 1
    false, word(0)                                          # functor_ref, functor: `newDefinition` sets them
)

# PORT: pl-mutex.h counting_mutex
# (pl-mutex.h:151-159 at the pin)
# DIVERGES (TH1-B, representation only): (1) the type is declared here, not in src/pl-thread.jl, because the field types of
# `module_t.mutex` and `PL_global_data.mutexes` must exist before those structs. (2) `mutex` is a `ReentrantLock` (upstream: a `simpleMutex`);
# `owner` is the task that holds it (`nothing`: free), which `PL_LOCK` reads to turn a relock into an error. (3) `next` and
# `prev` (the chain of allocated mutexes) are not kept: the table is a vector. (4) `Base.deepcopy_internal` gives a copy of the
# database its own unlocked mutex of the same name and the counters at 0: a lock object is never shared between two databases.
"A counted mutex (pl-mutex.h `struct counting_mutex`): the lock, its name, how often it was taken, how many holds are open and how often taking it collided."
mutable struct counting_mutex
    mutex::ReentrantLock                                # mutex itself (made anew by `reinit_threads_after_fork`)
    const name::String                                  # name of the mutex
    count::UInt64                                       # # times locked
    lock_count::UInt32                                  # # holds open (upstream's comment reads "times unlocked")
    collisions::UInt32                                  # # contentions
    @atomic owner::Union{Nothing, Task}                 # the task holding the lock
end
counting_mutex(name::AbstractString) =
    counting_mutex(ReentrantLock(), String(name), UInt64(0), UInt32(0), UInt32(0), nothing)

function Base.deepcopy_internal(cm::counting_mutex, stay::IdDict)
    haskey(stay, cm) && return stay[cm]::counting_mutex
    y = counting_mutex(cm.name)
    stay[cm] = y
    return y
end

# PORT: pl-thread.h thread_dcell
# DIVERGES (representation only; THR-A26): `ld` is held as the `AbstractLocalData` of the thread (`PL_local_data` is defined after this file; the readers
# assert the type); `next` and `prev` are references, `nothing` for NULL. The cell is a mutable record, as upstream's malloc'd one.
"A cell of the doubly linked list of the threads waiting on a module (pl-thread.h `struct thread_dcell`)."
mutable struct thread_dcell
    ld::AbstractLocalData                               # The thread
    next::Union{Nothing, thread_dcell}                  # next in chain
    prev::Union{Nothing, thread_dcell}                  # previous in chain
end

# PORT: pl-thread.h thread_wait_area
# DIVERGES (THR-A26): the synchronisation fold of src/pl-thread.jl: `mutex` is a `ReentrantLock` (upstream: a `simpleMutex`) and `cond` a
# `Threads.Condition` over that same lock (upstream: a `pthread_cond_t` that is waited on with `mutex`). The head and tail are `nothing` for NULL.
"The data a module keeps for the threads waiting on it, `thread_wait/2` and `thread_update/2` (pl-thread.h `struct thread_wait_area`)."
mutable struct thread_wait_area
    const mutex::ReentrantLock                          # mutex
    const cond::Threads.Condition                       # cond (over `mutex`)
    w_head::Union{Nothing, thread_dcell}                # waiting thread head
    w_tail::Union{Nothing, thread_dcell}                # waiting thread tail
end
function thread_wait_area()
    m = ReentrantLock()
    return thread_wait_area(m, Threads.Condition(m), nothing, nothing)
end

# PORT: pl-incl.h list_cell
# DIVERGES: TYPE: parametric in the value (`void *value` upstream; the module's lingering list holds `definition`s): an immutable cell,
# a linked list through `next` (nothing: NULL). A cell is never changed after it is linked, as upstream's. The kernel's other
# `ListCell` list, `module.supers`, is a `Vector{Int}` replaced whole (see `module_t`). MEMORY/THREAD: the cell holds the definition, so the garbage collector keeps it until
# the list is dropped (`freeLingeringDefinitions`), as upstream keeps it until `unallocModule`; a second thread that still runs a
# lingered definition reads a live object (upstream lingers the definition for the same purpose).
"A cell of a singly linked list (pl-incl.h `struct list_cell`): the module's lingering definitions."
struct list_cell{V}
    value::V                                                # object in the cell
    next::Union{Nothing, list_cell{V}}                      # next in chain
end

# SYNC: 11.1.0 77c3148da: the block of module and procedure GC
# PORT: pl-incl.h MG_PINNED
"Module GC flag: never collected (pl-incl.h)."
const MG_PINNED = UInt32(0x1)
# PORT: pl-incl.h MG_CANDIDATE
"Module GC flag: in the candidates of module GC (pl-incl.h)."
const MG_CANDIDATE = UInt32(0x2)
# PORT: pl-incl.h MG_DESTROY
"Module GC flag: being collected (pl-incl.h)."
const MG_DESTROY = UInt32(0x4)
# PORT: pl-incl.h MG_TEMPORARY
"Module GC flag: the pins are dropped by `'\$destroy_module'/1` (pl-incl.h)."
const MG_TEMPORARY = UInt32(0x8)
# PORT: pl-incl.h gc_code_level as GC_CODE_FALSE
# The value of the Prolog flag `gc_code`; each level includes the lower ones.
"`gc_code` is `false`: no clause GC (debugging) (pl-incl.h)."
const GC_CODE_FALSE = -1
"`gc_code` is `clause`, the default: clause GC (pl-incl.h)."
const GC_CODE_CLAUSE = 0
"`gc_code` is `procedure`: also procedure GC (pl-incl.h)."
const GC_CODE_PROCEDURE = 1
"`gc_code` is `module`: also module GC (pl-incl.h)."
const GC_CODE_MODULE = 2

# ORIGINAL (S13HOLD3): `functor_atoms{T}` (src/pl-funct.jl) is defined after the atom table and the functor table, which come after this file.
"The supertype of `functor_atoms`, the functor table a module's new definitions take their functor from."
abstract type AbstractFunctorAtoms end

# PORT: pl-global.h gc as code_gc_sync
# DIVERGES (representation): upstream has two structs `gc`, in `GD->modules` and in `GD->procedures`, and `GD->clauses.gc_level`. Their
# members that name no procedure or module are here, one record per database that every module names (`module_t.code_gc`); the lists are
# `code_gc_lists` (below). A `simpleMutex` is a `ReentrantLock`. No `free`, `pending` and `free_mutex` of the procedures: upstream never
# frees a collected `struct procedure`, so that a thread which read it from the table without a lock does not read freed memory, and
# therefore reuses it. A Julia object lives as long as somebody reads it, so a collected procedure is left to Julia's collector.
"What module and procedure GC of one database share: the level, the mutexes and the counts (pl-global.h)."
mutable struct code_gc_sync
    @atomic gc_level::Int                               # clauses.gc_level: gc_code_level; flag gc_code
    const modules_mutex::ReentrantLock                  # modules.gc.mutex: Sync with lookups
    @atomic modules_created::Int                        # modules.gc.created: Volatile created since last GC
    @atomic modules_destroyed::Int                      # modules.gc.destroyed: Temporary destroyed since last GC
    modules_collected::Int64                            # modules.gc.collected: Total collected
    const procedures_mutex::ReentrantLock               # procedures.gc.mutex: Sync with lookups
    @atomic procedures_created::Int                     # procedures.gc.created: Volatile created since last GC
    procedures_collected::Int64                         # procedures.gc.collected: Total collected
    @atomic procedures_disabled::Int                    # procedures.gc.disabled: Do not collect if > 0 (profiler) (SYNC 11.0.4: 79a3eb92a)
    @atomic statistics_modules::Int                     # statistics.modules: # modules in the system
    @atomic statistics_predicates::Int                  # statistics.predicates: # predicates (definitions) in the system
    functor_atoms::Union{Nothing, AbstractFunctorAtoms} # (the functor table, for `newDefinition`; nothing: a module table without a database)
end
code_gc_sync() = code_gc_sync(
    GC_CODE_CLAUSE, ReentrantLock(), 0, 0, 0, ReentrantLock(), 0, 0, 0, 0, 0, nothing
)

# ORIGINAL: a copy of a database gets mutexes of its own.
function Base.deepcopy_internal(s::code_gc_sync, stay::IdDict)
    haskey(stay, s) && return stay[s]::code_gc_sync
    y = code_gc_sync(
        (@atomic s.gc_level), ReentrantLock(), (@atomic s.modules_created),
        (@atomic s.modules_destroyed), s.modules_collected, ReentrantLock(),
        (@atomic s.procedures_created), s.procedures_collected,
        (@atomic s.procedures_disabled), (@atomic s.statistics_modules),
        (@atomic s.statistics_predicates), nothing
    )
    stay[s] = y
    y.functor_atoms = Base.deepcopy_internal(s.functor_atoms, stay)     # the copied database's own tables, by way of `stay`
    return y
end

# ── pl-table.h's structs (moved here from src/os/pl-table.jl: `ld_coverage`, `module_t` and `module_table` hold a `Table`) ─────────────────────────────

# PORT: pl-table.h kvs as KVS
# SYNC: 11.1.0
# DIVERGES: `entries` holds the two words of a `struct symbol` beside each other, each with atomic access: the name of entry `i` is
# `entries[2i + 1]`, its value `entries[2i + 2]` (upstream swaps one word of the struct in place, a field of an immutable has no
# address in Julia; there is no `symbol` type). `resizing` is a `Bool`, the `next` and `prev` pointers are `nothing` for NULL.
"A map of key-value pairs of one size (pl-table.h `struct kvs`): the tables of a resize form a chain."
mutable struct KVS
    const len::Int                          # size of key-value map
    @atomic resizing::Bool                  # true while resizing
    @atomic copied::Bool                    # all entries are copied to `next` (SYNC: 10.1.21)
    @atomic accesses::Int                   # number of accesses
    @atomic next::Union{Nothing, KVS}       # next map
    @atomic prev::Union{Nothing, KVS}       # last map
    const entries::AtomicMemory{UInt64}     # array of hash symbols, two words each
end

# PORT: pl-table.h table as Table
# DIVERGES: `copy_symbol` and `free_symbol` are Julia callables (or `nothing`), the types `CS` and `FS` of the table: a
# hook is fixed when the table is made (`newHTable(len, copy_symbol, free_symbol)`, `PL_new_hash_table`), not assigned
# after as upstream's `t->free_symbol = ...` does, so each field is concrete and a hook call is a static call (the
# precedent: `PL_extension{F}`, src/SWI-Prolog.jl). A table without hooks is a `Table{Nothing, Nothing}`.
# `copy_symbol(n, v)` RETURNS the value to store (upstream's `void (*)(table_key_t n, table_value_t *v)` rewrites `*v`);
# `free_symbol(n, v)` is `void (*)(table_key_t n, table_value_t v)`. Where upstream assigns a hook again
# (`cleanupPrologFlags`, `cleanupModules`), the port's cleanup calls that function on every entry.
"A (numeric) hash table, word -> word (pl-table.h `struct table`)."
mutable struct Table{CS, FS}
    @atomic size::Int                               # # symbols in the table
    @atomic cleanup::Bool                           # true when KVS cleanup in progress
    copy_symbol::CS                                 # `nothing` or the callable that copies a value
    free_symbol::FS                                 # `nothing` or the callable that releases an entry
    @atomic kvs::KVS                                # map of key-value pairs
end

# `free_cov_symbol` (pl-coverage.c), the free hook of a coverage table, declared here for the type of `coverage.table`;
# its method is in src/pl-coverage.jl.
function free_cov_symbol end

"The table of a coverage record: `free_cov_symbol` is its only hook (pl-coverage.c)."
const CovTable = Table{Nothing, typeof(free_cov_symbol)}

# PORT: pl-table.h table_enum as TableEnum
"An enumerator of a table (pl-table.h `struct table_enum`): its map and the index of the next entry."
mutable struct TableEnum{CS, FS}
    table::Table{CS, FS}            # Table we are working on
    kvs::KVS                        # kvs we are iterating over
    idx::Int                        # Index of current symbol-chain
end

# ORIGINAL (S13ORDER2): the key words of one of upstream's tables whose records the kernel keeps by another key: a table without hooks,
# with upstream's start size and hash, filled where upstream adds and emptied where upstream deletes. A walk over it meets the keys in
# upstream's order as far as the words are upstream's: a built-in atom, a functor made of them, a small integer. The number of any
# other atom depends on what was read before it.
"The keys of a table of upstream's, for the order of an enumeration."
const KeyTable = Table{Nothing, Nothing}

# PORT: pl-incl.h MODULEHASHSIZE
"The buckets a new module table has (pl-incl.h)."
const MODULEHASHSIZE = 128
# PORT: pl-incl.h FLAGHASHSIZE
"The buckets a new table of flag/3 has (pl-incl.h)."
const FLAGHASHSIZE = 16

# ORIGINAL (S13ORDER2): upstream's redo context of these enumerations is the `TableEnum` pointer itself; here a record of `ld.table_enums`.
"The state of an enumeration that is a walk over a `KeyTable` and nothing more."
mutable struct table_walk
    e::Union{Nothing, TableEnum{Nothing, Nothing}}
end
table_walk() = table_walk(nothing)

# ORIGINAL (S13PTAB): the type of `module_t.procedures`, for upstream's `Table` from functor to procedure (`m->procedures`,
# os/pl-table.c). src/os/pl-table.jl ports that table word to word; here a value is a Julia object, so the table is written as `trie_table`
# is: a read takes no lock and allocates nothing, a writer holds `lock`. As upstream, a name once written to a slot of a KVS keeps the
# slot, a deleted entry loses its value only, and a full KVS is copied to a larger one.
# DIVERGES: upstream's writers compare-and-swap and help each other to copy; here the one writer copies the entries and then stores `kvs`
# (release). A reader takes `used[i]` (acquire) before `names[i]` and `values[i]`, which the writer stored first. A reader that still holds
# the old KVS answers as before the change. An enumeration walks the KVS it began with: an entry added meanwhile may be missing, as
# upstream's. Hash and growth are those of `Dict` (the type before this one), so the order of an enumeration stays what it was.
# A copy of a database gets a table and a lock of its own.
# Since S13MODLK the key type is a parameter: `module_t.operators` (atom to operator, `m->operators`) is a `name_table{UInt64}`.
"The slots of a `name_table` (upstream's `KVS`)."
mutable struct name_kvs{K, P}
    const names::Memory{K}                              # the names; read only where `used` is set
    const used::AtomicMemory{UInt8}                     # 1: the slot has its name, for as long as the KVS lives
    const values::AtomicMemory{Union{Nothing, P}}       # the values; nothing: the entry was deleted
    filled::Int                                         # # slots with a name (read and written under the table's lock)
end
function name_kvs{K, P}(len::Int) where {K, P}
    used = AtomicMemory{UInt8}(undef, len)
    for i in 1:len
        @atomic :monotonic used[i] = 0x00
    end
    return name_kvs{K, P}(
        Memory{K}(undef, len), used,
        AtomicMemory{Union{Nothing, P}}(undef, len), 0
    )
end

"Values by name: a write takes the lock, a read takes none."
mutable struct name_table{K, P} <: AbstractDict{K, P}
    @atomic kvs::name_kvs{K, P}                         # the slots in use
    @atomic count::Int                                  # # entries
    const lock::ReentrantLock                           # the writers'
end
name_table{K, P}() where {K, P} =
    name_table{K, P}(name_kvs{K, P}(16), 0, ReentrantLock())

"The procedures of a module by functor (`m->procedures`, `m->public`)."
const procedure_table{P} = name_table{Tuple{UInt64, Int}, P}
"The slots of a `procedure_table`."
const procedure_kvs{P} = name_kvs{Tuple{UInt64, Int}, P}

# ORIGINAL (S13PTAB): the slot where the search for `name` begins (the length is a power of two).
(_procedure_home(kvs::name_kvs{K}, name::K)::Int) where {K} =
    ((hash(name) % Int) & (length(kvs.used) - 1)) + 1

# ORIGINAL (S13PTAB): the slot that has `name`, or minus the free slot that ends the search (a KVS always has one).
function _procedure_slot(kvs::name_kvs{K}, name::K)::Int where {K}
    i = _procedure_home(kvs, name)
    while (@atomic :acquire kvs.used[i]) != 0x00
        kvs.names[i] == name && return i
        i = (i & (length(kvs.used) - 1)) + 1
    end

    return -i
end

# ORIGINAL (S13PTAB): fill the free slot `i`; `used` last, so a reader that sees it sees the name and the value.
function _procedure_fill!(
    kvs::name_kvs{K, P}, i::Int, name::K, value::P
)::Nothing where {K, P}
    kvs.names[i] = name
    @atomic :release kvs.values[i] = value
    @atomic :release kvs.used[i] = 0x01
    kvs.filled += 1
    return nothing
end

# ORIGINAL (S13PTAB): give the table a KVS of `len` slots (at least) with its entries; the caller holds the lock.
function _procedure_grow!(t::name_table{K, P}, len::Int)::name_kvs{K, P} where {K, P}
    kvs = @atomic :acquire t.kvs
    new_kvs = name_kvs{K, P}(nextpow(2, max(16, len)))
    for i in 1:length(kvs.used)
        (@atomic :acquire kvs.used[i]) == 0x00 && continue
        value = @atomic :acquire kvs.values[i]
        value === nothing && continue                   # deleted: not copied
        name = kvs.names[i]
        _procedure_fill!(new_kvs, -_procedure_slot(new_kvs, name), name, value)
    end
    @atomic :release t.kvs = new_kvs
    return new_kvs
end

# ORIGINAL (S13PTAB): associate `name` with `value`, whatever it had; the caller holds the lock.
function _procedure_put!(
    t::name_table{K, P}, name::K, value::P
)::Nothing where {K, P}
    kvs = @atomic :acquire t.kvs
    i = _procedure_slot(kvs, name)
    n = @atomic :acquire t.count
    if i > 0
        deleted = (@atomic :acquire kvs.values[i]) === nothing
        @atomic :release kvs.values[i] = value
        deleted && (@atomic :release t.count = n + 1)
        return nothing
    end

    while (-i - _procedure_home(kvs, name)) & (length(kvs.used) - 1) >=
          max(16, length(kvs.used) >> 6)                # a long search: a larger KVS, as `Dict`
        kvs = _procedure_grow!(t, length(kvs.used) * (n > 64000 ? 2 : 4))
        i = _procedure_slot(kvs, name)
    end
    _procedure_fill!(kvs, -i, name, value)
    @atomic :release t.count = n + 1
    if kvs.filled * 3 > length(kvs.used) * 2            # more than 2/3 full, deleted entries included
        _procedure_grow!(t, (n + 1) * (n + 1 > 64000 ? 2 : 4))
    end
    return nothing
end

# ORIGINAL (S13PTAB): `addHTable` (os/pl-table.c) on this table; the method on a `Table` of words is the port (src/os/pl-table.jl).
"""
    addHTable(t, name, value) -> P

Add `name` with `value` if `name` is not in the table: `value` if it was added, else the value `name` already had.
"""
function addHTable(t::name_table{K, P}, name::K, value::P)::P where {K, P}
    lock(t.lock)
    try
        old = get(t, name, nothing)
        old === nothing || return old
        _procedure_put!(t, name, value)
    finally
        unlock(t.lock)
    end

    return value
end

function Base.get(t::name_table{K}, name::K, default) where {K}
    kvs = @atomic :acquire t.kvs                        # no lock: the slots of one KVS throughout
    i = _procedure_slot(kvs, name)
    i > 0 || return default
    value = @atomic :acquire kvs.values[i]
    return value === nothing ? default : value
end
Base.haskey(t::name_table{K}, name::K) where {K} = get(t, name, nothing) !== nothing
function Base.getindex(t::name_table{K, P}, name::K)::P where {K, P}
    value = get(t, name, nothing)
    value === nothing && throw(KeyError(name))
    return value
end
function Base.setindex!(
    t::name_table{K, P}, value::P, name::K
)::name_table{K, P} where {K, P}
    lock(t.lock)
    try
        _procedure_put!(t, name, value)
    finally
        unlock(t.lock)
    end

    return t
end
# `deleteHTable` (os/pl-table.c) on this table: the value the entry had, which only one of two threads that delete it gets.
function Base.pop!(t::name_table{K}, name::K, default) where {K}
    lock(t.lock)
    try
        kvs = @atomic :acquire t.kvs
        i = _procedure_slot(kvs, name)
        i > 0 || return default
        value = @atomic :acquire kvs.values[i]
        value === nothing && return default
        @atomic :release kvs.values[i] = nothing
        @atomic :release t.count = (@atomic :acquire t.count) - 1
        return value
    finally
        unlock(t.lock)
    end
end
function Base.delete!(
    t::name_table{K, P}, name::K
)::name_table{K, P} where {K, P}
    pop!(t, name, nothing)
    return t
end

Base.length(t::name_table) = @atomic :acquire t.count
# the number may change while the entries are read: `collect` must not take it for the length of the answer
Base.IteratorSize(::Type{<:name_table}) = Base.SizeUnknown()
Base.IteratorSize(
    ::Type{<:Base.KeySet{<:Union{UInt64, Tuple{UInt64, Int}}, <:name_table}}
) = Base.SizeUnknown()
Base.IteratorSize(::Type{<:Base.ValueIterator{<:name_table}}) = Base.SizeUnknown()
function Base.iterate(t::name_table)
    kvs = @atomic :acquire t.kvs
    return iterate(t, (kvs, 1))
end
function Base.iterate(
    ::name_table{K, P}, state::Tuple{name_kvs{K, P}, Int}
) where {K, P}
    kvs, i = state
    while i <= length(kvs.used)
        if (@atomic :acquire kvs.used[i]) != 0x00
            value = @atomic :acquire kvs.values[i]
            value === nothing ||
                return Pair{K, P}(kvs.names[i], value), (kvs, i + 1)
        end
        i += 1
    end

    return nothing
end

function Base.deepcopy_internal(t::name_table{K, P}, stay::IdDict) where {K, P}
    haskey(stay, t) && return stay[t]::name_table{K, P}
    y = name_table{K, P}()
    stay[t] = y                                         # first: a procedure may lead back to its table
    for (name, value) in t
        y[name] = Base.deepcopy_internal(value, stay)::P
    end

    return y
end

# ORIGINAL (S13MODLK): `clearHTableWP` (os/pl-table.c) on this table: an enumeration that began before walks the entries as they were.
function Base.empty!(t::name_table{K, P})::name_table{K, P} where {K, P}
    lock(t.lock)
    try
        @atomic :release t.kvs = name_kvs{K, P}(16)
        @atomic :release t.count = 0
    finally
        unlock(t.lock)
    end

    return t
end

# ORIGINAL (S13MODLK): the type of `module_t.public_order`. A writer holds the lock of the table whose keys these are (`m.public_.lock`); a
# read takes none and walks the keys that were there when it began. A key is stored before `filled` (release) counts it.
"The keys of a `key_order`, as far as they are stored."
mutable struct key_log{K}
    const names::Memory{K}                              # the keys; read only up to `filled`
    @atomic filled::Int                                 # # keys stored
end
"Keys in the order they were added: a writer holds the lock of their table, a read takes none."
mutable struct key_order{K}
    @atomic log::key_log{K}                             # the keys in use
end
key_order{K}() where {K} = key_order{K}(key_log{K}(Memory{K}(undef, 16), 0))

function Base.push!(o::key_order{K}, name::K)::key_order{K} where {K}
    log = @atomic :acquire o.log
    n = @atomic :acquire log.filled
    if n == length(log.names)                           # full: a larger copy, published when it is complete
        names = Memory{K}(undef, 2 * n)
        copyto!(names, 1, log.names, 1, n)
        names[n + 1] = name
        @atomic :release o.log = key_log{K}(names, n + 1)
        return o
    end
    log.names[n + 1] = name
    @atomic :release log.filled = n + 1
    return o
end
function Base.filter!(f::F, o::key_order{K})::key_order{K} where {F, K}
    kept = key_order{K}()
    for name in o
        f(name) && push!(kept, name)
    end
    @atomic :release o.log = (@atomic :acquire kept.log)
    return o
end
function Base.empty!(o::key_order{K})::key_order{K} where {K}
    @atomic :release o.log = key_log{K}(Memory{K}(undef, 16), 0)
    return o
end
Base.eltype(::Type{key_order{K}}) where {K} = K
Base.IteratorSize(::Type{<:key_order}) = Base.SizeUnknown()     # as `name_table`: a key may be added meanwhile
function Base.length(o::key_order)::Int
    log = @atomic :acquire o.log
    return @atomic :acquire log.filled
end
Base.isempty(o::key_order) = length(o) == 0
function Base.iterate(o::key_order)
    log = @atomic :acquire o.log
    n = @atomic :acquire log.filled
    return iterate(o, (log, n, 1))
end
function Base.iterate(::key_order{K}, state::Tuple{key_log{K}, Int, Int}) where {K}
    log, n, i = state
    i <= n || return nothing
    return log.names[i], (log, n, i + 1)
end

function Base.deepcopy_internal(o::key_order{K}, stay::IdDict) where {K}
    haskey(stay, o) && return stay[o]::key_order{K}
    y = key_order{K}()
    stay[o] = y
    for name in o
        push!(y, name)
    end

    return y
end

# PORT: pl-incl.h module as module_t
# DIVERGES: a MUTABLE struct with upstream's fields (MOD1; audit D-0149, MQ1: `set_module/1`,
# `add_import_module/3` and the flags of `set_prolog_flag/2` write a module after it is made). Per field:
# `name` is the name's `sym_key` and `atom` the name itself (upstream's `atom_t` is both); `index` (no
# upstream field) is the module's position in the database's module table, which a definition holds as its
# module (see `definition`: Julia cannot declare two mutually recursive struct types); `class` is an atom;
# `file` is the source file's INDEX (`sourceFile.index`; 0: none) for the same reason; `procedures` and
# `public_` (`public` is a contextual keyword of Julia 1.11) are keyed by the FUNCTOR — upstream's
# `functor_t`, here the name's `sym_key` and the arity — and `public_order` (no upstream field) lists the public table's keys in the order they were added, as
# `'\$module_property'(M, exports(L))` answers them (upstream's answer follows its hash table: D-0149 item 1);
# `supers` are the super modules' indices, where upstream holds a list of pointers that is read without a lock
# (S13SUPERS): DIVERGES: the vector is never changed in place; a writer stores a new one (`@atomic :release`) and a
# reader takes one (`@atomic :acquire`) and walks that one, so it does not see a change made during its walk (a
# module's supers number one or two); `operators` (since R1b) is the module's operator table,
# keyed by the name's `sym_key`: each entry is pl-op.c's `operator` record — `type[3]`, `priority[3]`, by
# `OP_PREFIX`, `OP_INFIX`, `OP_POSTFIX` — with its key atom, as a tuple (the record is pl-op.c's,
# src/pl-op.jl); it is created with the module, where upstream allocates it at the first `op/3`;
# `code_data` (no upstream field) is the database's shared supervisors, which a new procedure starts with
# (`SUPERVISOR(virgin)`). `line_no` is an `Int` (upstream: `unsigned int`).
# Since THR-A26: `wait` (`module->wait`, the `thread_wait_area`, `nothing` until `thread_wait/2` or `thread_update/2` makes it). DIVERGES: it is
# made by a check-and-set under `L_MISC` (`ensure_wait_area_module`), where upstream compare-and-swaps it.
# `lingering` (since STRUCT-D, at upstream's place, between `supers` and `code_size`: pl-incl.h:2252 `ListCell lingering`) is the list of
# the definitions this module replaced by importing and nothing shares any more (`lingerDefinition`, pl-proc.c:174), a `list_cell` list
# of the definitions themselves, nothing for NULL; `freeLingeringDefinitions` (`unallocModule`) unallocates and drops it. The
# DEFINITION's own `lingering` list is another member, ported since STRUCT-C (see `definition`).
# `mutex` (S13MODLK; pl-modul.c:93 `allocSimpleMutex`) is what `LOCKMODULE` takes (src/pl-thread.jl); it is the last field here.
# Still without code: `hook` (`O_PROLOG_HOOK`). `code_size` and
# `code_limit` are in bytes, as upstream: procedures, definitions and clauses are added and subtracted at upstream's sites
# (a clause loaded from a QLF state is not added, as upstream), with `ATOMIC_ADD` and `ATOMIC_SUB` as there.
# Named `module_t` (SWI-Prolog.h's own name for a module): `module` is a Julia keyword
# and `Module` Core's.
"A module (pl-incl.h `struct module`): its name, class, file, procedures, exports, supers and flags."
# SYNC: 11.1.0 77c3148da: `references` is gone; `source_refs`, `gc_flags`, `gc_references` and `definitions` belong to module GC
# (src/pl-modul.jl), and `code_gc` (no upstream field) is the database's `code_gc_sync`, so that a function which gets only a module
# (`isCurrentProcedure`, `lookupProcedure`) reaches what is `GD->procedures.gc` and `GD->clauses.gc_level` upstream.
mutable struct module_t{T}
    const name::UInt64                                          # name of module, as a sym_key
    const atom::T                                               # name of module, the symbol
    const index::Int                                            # (its place in the module table)
    class::T                                                    # class of the module
    file::Int                                                   # file from which module is loaded
    const procedures::procedure_table{procedure{definition{T}}}  # predicates of the module (S13PTAB: read without a lock)
    const public_::procedure_table{procedure{definition{T}}}     # public predicates associated (S13MODLK: read without a lock)
    const public_order::key_order{Tuple{UInt64, Int}}           # (the public table's keys, in order added; written under `public_.lock`)
    const operators::name_table{UInt64, Tuple{T, NTuple{3, UInt8}, NTuple{3, Int16}}}  # local operator table (S13MODLK: read without a lock)
    @atomic supers::Vector{Int}                                 # Import predicates from here (never changed in place)
    lingering::Union{Nothing, list_cell{definition{T}}}         # Lingering definitions (STRUCT-D; nothing: NULL)
    code_size::Int                                              # #Bytes used for its procedures
    code_limit::Int                                             # Limit for code_size
    level::Int                                                  # Distance to root (root=0)
    line_no::Int                                                # Source line-number
    flags::UInt32                                               # booleans (M_*, UNKNOWN_*)
    var_prefix::Int                                             # var_prefix flag char (0: none)
    last_modified::gen_t                                        # Generation I was last modified
    @atomic source_refs::UInt32                                 # #source files that list me
    @atomic gc_flags::UInt32                                    # MG_* flags; see module GC
    @atomic gc_references::UInt32                               # Counted references; see module GC
    @atomic definitions::Int                                    # #Definitions with ->module == me
    const code_gc::code_gc_sync                                 # (the database's; see above)
    const code_data::PL_code_data                               # the database's shared supervisors
    wait::Union{Nothing, thread_wait_area}                      # Manage waiting threads (THR-A26)
    const mutex::counting_mutex                                 # Mutex to lock module (S13MODLK)
    operator_names::Union{Nothing, KeyTable}                    # (the atoms of `operators` as `m->operators` holds them; nothing: NULL; S13ORDER2)
end
# DIVERGES (no upstream function): `wait` is NULL in a new module, as upstream's memset: the constructors name every other field.
# A module may be named by a blob (`'$set_source_module'(Stream)`): its mutex then has the name of the blob's type, where upstream
# copies the bytes of the blob; the name is for the lock statistics only (S13MODLK).
module_t{T}(
    name, atom, index, class, file, procedures, public_, public_order, operators, supers,
    lingering,
    code_size, code_limit, level, line_no, flags, var_prefix, last_modified,
    gc_flags, code_gc, code_data
) where {T} = module_t{T}(
    name, atom, index, class, file, procedures, public_, public_order, operators,
    supers, lingering,
    code_size, code_limit, level, line_no, flags, var_prefix, last_modified,
    UInt32(0), gc_flags, UInt32(0), 0, code_gc, code_data, nothing,
    counting_mutex(is_blob(atom) ? String(blob_type(atom)) : sym_text(atom)),   # m->mutex = allocSimpleMutex(PL_atom_chars(m->name))
    nothing                                                                     # m->operators = NULL
)

# ORIGINAL: LK-ONLY — the number of block slots of a `module_blocks`: blocks double in size, so 32 hold any module count.
const MODULE_BLOCKS = 32

# ORIGINAL: LK-ONLY — the module records by index (S13GDMOD). Upstream has no such index: a `Module` is a pointer, so a reader needs
# nothing. Here a definition holds an index and `gd.modules[i]` reads it without a lock while a thread that holds `L_MODULE` adds: a
# `Vector` that `push!` may move is not safe for that. Block `k` (from 0, `blocks[k + 1]`) holds the indices `2^k .. 2^(k+1)-1`; a block
# never moves and `blocks` is never resized. `count` is stored with release order after the entry and its block, and read with acquire.
# One writer at a time. `empty!` only sets the count to 0: the blocks keep their records until they are written again.
# Since S13QREFS also the type of the registries whose numbers stand in for the C's pointers (`queue_refs`, `mutex_refs`, …): their
# writers are many threads, which add with `registry_add!` (under `lock`); `refs[i] = x` replaces a published entry and needs no lock,
# as a slot never moves.
"""
Records by number: a table of blocks that never move, read without a lock while one writer at a time `push!`es.
"""
mutable struct module_blocks{M} <: AbstractVector{M}
    const blocks::Vector{Union{Nothing, Vector{M}}}             # never resized
    @atomic count::Int                                          # # records
    const lock::ReentrantLock                                   # the writers' of `registry_add!`; a leaf lock
end

# ORIGINAL: LK-ONLY — an empty `module_blocks`.
module_blocks{M}() where {M} =
    module_blocks{M}(
        fill!(Vector{Union{Nothing, Vector{M}}}(undef, MODULE_BLOCKS), nothing), 0,
        ReentrantLock()
    )

# ORIGINAL: LK-ONLY — the published count.
Base.size(a::module_blocks) = (@atomic(:acquire, a.count),)

# ORIGINAL: LK-ONLY — linear indexing.
Base.IndexStyle(::Type{<:module_blocks}) = IndexLinear()

# ORIGINAL: LK-ONLY — the record `i`. The acquire read is not a bounds check that `@inbounds` may drop: it orders the block reads.
function Base.getindex(a::module_blocks{M}, i::Int)::M where {M}
    n = @atomic :acquire a.count
    (i - 1) % UInt < n % UInt || throw(BoundsError(a, i))
    k = MSB(i)
    return (a.blocks[k + 1]::Vector{M})[i - (1 << k) + 1]
end

# ORIGINAL: LK-ONLY — add a record at the end. The caller is the only writer (`L_MODULE`).
function Base.push!(a::module_blocks{M}, m::M) where {M}
    i = (@atomic :monotonic a.count) + 1
    k = MSB(i)
    block = a.blocks[k + 1]
    if block === nothing
        block = Vector{M}(undef, 1 << k)
        a.blocks[k + 1] = block
    end
    block[i - (1 << k) + 1] = m
    @atomic :release a.count = i                                # publish
    return a
end

# ORIGINAL: LK-ONLY — no records.
function Base.empty!(a::module_blocks)
    @atomic :release a.count = 0
    return a
end

# ORIGINAL: LK-ONLY — replace the published record `i`; the block does not move, so a concurrent add loses nothing.
function Base.setindex!(a::module_blocks{M}, x, i::Int) where {M}
    n = @atomic :acquire a.count
    (i - 1) % UInt < n % UInt || throw(BoundsError(a, i))
    k = MSB(i)
    (a.blocks[k + 1]::Vector{M})[i - (1 << k) + 1] = x
    return a
end

# ORIGINAL: LK-ONLY — add `x` to a registry several threads add to: its number, which no other thread gets (upstream: the pointer).
"Add `x` at the end of `a` under its lock and return its number."
function registry_add!(a::module_blocks{M}, x)::Int where {M}
    lock(a.lock)
    try
        push!(a, x)
        return @atomic :monotonic a.count
    finally
        unlock(a.lock)
    end
end

# ORIGINAL: LK-ONLY — a copy of a database gets a table and a lock of its own. Base's method reads every field with a plain
# `getfield`, which names no order for the `@atomic` field `count`.
function Base.deepcopy_internal(a::module_blocks{M}, stay::IdDict) where {M}
    haskey(stay, a) && return stay[a]::module_blocks{M}
    y = module_blocks{M}()
    stay[a] = y                                         # first: a record may name the table
    for x in a
        # a dynamic call: a direct one takes inference from a module through every type of the database
        push!(y, Base.invokelatest(Base.deepcopy_internal, x, stay)::M)
    end

    return y
end

# PORT: pl-modul.c module_candidate
# SYNC: 11.1.0 77c3148da
"A candidate for module GC (pl-modul.c `struct module_candidate`)."
mutable struct module_candidate{T}
    const module_::module_t{T}
    next::Union{Nothing, module_candidate{T}}
end

# PORT: pl-proc.c proc_candidate
# SYNC: 11.1.0 ff01f74d8
"A candidate for procedure GC (pl-proc.c `struct proc_candidate`)."
mutable struct proc_candidate{T}
    const procedure_::procedure{definition{T}}                  # The volatile procedure
    const module_::module_t{T}                                  # Module it was created in
    next::Union{Nothing, proc_candidate{T}}
end

# PORT: pl-global.h gc as code_gc_lists
# SYNC: 11.1.0 77c3148da
# DIVERGES (representation): the lists of the two structs `gc` (see `code_gc_sync`). `modules_free` and `modules_pending` hold the INDICES
# of collected modules: the record is not reused (its name is `const`, and a thread that still holds it reads `MG_DESTROY` there for
# ever), its place in the module table is, as definitions and frames name a module by its index.
"The candidates of module and procedure GC of one database and the module indices to reuse (pl-global.h)."
mutable struct code_gc_lists{T}
    @atomic modules_candidates::Union{Nothing, module_candidate{T}} # modules.gc.candidates: Unpinned modules
    const modules_free::Vector{Int}                             # modules.gc.free: Collected, for reuse
    const modules_pending::Vector{Int}                          # modules.gc.pending: Collected, reuse after next GC
    const modules_free_mutex::ReentrantLock                     # modules.gc.free_mutex: Guards `free`
    @atomic procedures_candidates::Union{Nothing, proc_candidate{T}}    # procedures.gc.candidates: PROC_VOLATILE procedures
end
code_gc_lists{T}() where {T} =
    code_gc_lists{T}(nothing, Int[], Int[], ReentrantLock(), nothing)

# ORIGINAL: a copy of a database gets lists and a mutex of its own.
function Base.deepcopy_internal(l::code_gc_lists{T}, stay::IdDict) where {T}
    haskey(stay, l) && return stay[l]::code_gc_lists{T}
    y = code_gc_lists{T}(
        nothing, copy(l.modules_free), copy(l.modules_pending), ReentrantLock(), nothing
    )
    stay[l] = y
    @atomic y.modules_candidates =
        Base.deepcopy_internal(
            (@atomic l.modules_candidates), stay
        )::Union{
            Nothing, module_candidate{T}
        }
    @atomic y.procedures_candidates =
        Base.deepcopy_internal(
            (@atomic l.procedures_candidates), stay
        )::Union{
            Nothing, proc_candidate{T}
        }
    return y
end

# PORT: pl-global.h modules as module_table
# SYNC: 11.1.0 77c3148da: `gc_sync` and `gc` are `GD->modules.gc` and `GD->procedures.gc`.
# DIVERGES: upstream's `GD->tables.modules` (a hash table by name, made by pl-modul.c `initModules`) is a
# `module_blocks` here (above; a module's `index` is its place; a module is never removed from it: definitions
# hold the index, and `destroyModule` takes the NAME out of `names`) and the name index, `names`, which is
# upstream's hash table (D-0149 MQ1/M2): a `name_table` from the name to the module (S13MODNAME), read
# without a lock while a thread that holds `L_MODULE` adds. It is an `AbstractVector`, so `gd.modules[i]`, `length(gd.modules)`
# and iteration are the array's, read without a lock too (S13GDMOD); the name lookup (src/pl-modul.jl
# `isCurrentModule`) reads `names`. `order` has the names' atom words, each with the module's index: `'$current_module'/2` walks it, as
# upstream walks its table (S13ORDER2).
"The modules of a database (pl-modul.c `GD->tables.modules`): in creation order, and by name."
struct module_table{T} <: AbstractVector{module_t{T}}
    modules::module_blocks{module_t{T}}                         # (in creation order)
    names::name_table{UInt64, module_t{T}}                      # name (a sym_key) → the module (lookupHTableWP)
    gc_sync::code_gc_sync                                       # modules.gc, procedures.gc: what names no module
    gc::code_gc_lists{T}                                        # modules.gc, procedures.gc: the lists
    order::KeyTable                                             # name (an atom word) → the module's index; written under `L_MODULE`
end
module_table{T}() where {T} = module_table{T}(
    module_blocks{module_t{T}}(), name_table{UInt64, module_t{T}}(), code_gc_sync(),
    code_gc_lists{T}(), newHTable(MODULEHASHSIZE)
)
Base.size(t::module_table) = size(t.modules)
Base.IndexStyle(::Type{<:module_table}) = IndexLinear()
Base.getindex(t::module_table, i::Int) = t.modules[i]

# PORT: pl-incl.h MENUM_TEMP
"`module_enum.flags`: also enumerate the temporary modules (pl-incl.h)."
const MENUM_TEMP = 0x1

# PORT: pl-incl.h module_enum
# DIVERGES: a record of the local data's pool (`ld.module_enums`, a `foreign_state_pool`), its index the `REDO_PTR`
# context (`PL_retry_address`). `tenum` walks `module_table.order`
# (src/pl-modul.jl `advanceModuleEnum`); `gc_ref` is the INDEX of the module the enumeration holds a counted
# reference to, 0 for NULL (the reference keeps the index from being reused).
# SYNC: 11.1.0 77c3148da
"The state of `'\$current_module'/2` between answers (pl-incl.h `struct module_enum`)."
mutable struct module_enum
    tenum::Union{Nothing, TableEnum{Nothing, Nothing}}          # tenum: the walk over `module_table.order` (nothing: not begun)
    gc_ref::Int                                                 # gc_ref: Counted reference; see module GC (0: none)
    flags::Int                                                  # MENUM_TEMP, or 0
end
module_enum() = module_enum(nothing, 0, 0)

# PORT: pl-incl.h OP_MAXPRIORITY
"The highest operator priority (pl-incl.h)."
const OP_MAXPRIORITY = 1200
# PORT: pl-incl.h OP_PREFIX
"An operator's kind: prefix (pl-incl.h); its index into an operator record's arrays, 0-based."
const OP_PREFIX = 0
# PORT: pl-incl.h OP_INFIX
"An operator's kind: infix (pl-incl.h)."
const OP_INFIX = 1
# PORT: pl-incl.h OP_POSTFIX
"An operator's kind: postfix (pl-incl.h)."
const OP_POSTFIX = 2
# PORT: pl-incl.h OP_MASK
"The kind's bits in an operator type (pl-incl.h)."
const OP_MASK = 0x0f
# PORT: pl-incl.h OP_FX
"Operator type `fx` (pl-incl.h)."
const OP_FX = UInt8(0x10 | OP_PREFIX)
# PORT: pl-incl.h OP_FY
"Operator type `fy` (pl-incl.h)."
const OP_FY = UInt8(0x20 | OP_PREFIX)
# PORT: pl-incl.h OP_XF
"Operator type `xf` (pl-incl.h)."
const OP_XF = UInt8(0x30 | OP_POSTFIX)
# PORT: pl-incl.h OP_YF
"Operator type `yf` (pl-incl.h)."
const OP_YF = UInt8(0x40 | OP_POSTFIX)
# PORT: pl-incl.h OP_XFX
"Operator type `xfx` (pl-incl.h)."
const OP_XFX = UInt8(0x50 | OP_INFIX)
# PORT: pl-incl.h OP_XFY
"Operator type `xfy` (pl-incl.h)."
const OP_XFY = UInt8(0x60 | OP_INFIX)
# PORT: pl-incl.h OP_YFX
"Operator type `yfx` (pl-incl.h)."
const OP_YFX = UInt8(0x70 | OP_INFIX)

# PORT: pl-incl.h M_SYSTEM
"Module flag: a system module (pl-incl.h)."
const M_SYSTEM = UInt32(0x00000001)
# PORT: pl-incl.h M_CHARESCAPE
"Module syntax flag: character escapes in quoted text (pl-incl.h)."
const M_CHARESCAPE = UInt32(0x00000002)
# PORT: pl-incl.h DBLQ_CHARS
"Module syntax flag: `\"ab\"` reads as `[a, b]` (pl-incl.h)."
const DBLQ_CHARS = UInt32(0x00000004)
# PORT: pl-incl.h DBLQ_ATOM
"Module syntax flag: `\"ab\"` reads as `'ab'` (pl-incl.h)."
const DBLQ_ATOM = UInt32(0x00000008)
# PORT: pl-incl.h DBLQ_STRING
"Module syntax flag: `\"ab\"` reads as a string (pl-incl.h)."
const DBLQ_STRING = UInt32(0x00000010)
# PORT: pl-incl.h DBLQ_MASK
"The double-quote flags (pl-incl.h)."
const DBLQ_MASK = DBLQ_CHARS | DBLQ_ATOM | DBLQ_STRING
# PORT: pl-incl.h BQ_STRING
"Module syntax flag: `` `ab` `` reads as a string (pl-incl.h)."
const BQ_STRING = UInt32(0x00000020)
# PORT: pl-incl.h BQ_CODES
"Module syntax flag: `` `ab` `` reads as `[97, 98]` (pl-incl.h)."
const BQ_CODES = UInt32(0x00000040)
# PORT: pl-incl.h BQ_CHARS
"Module syntax flag: `` `ab` `` reads as `[a, b]` (pl-incl.h)."
const BQ_CHARS = UInt32(0x00000080)
# PORT: pl-incl.h BQ_MASK
"The back-quote flags (pl-incl.h)."
const BQ_MASK = BQ_STRING | BQ_CODES | BQ_CHARS
# PORT: pl-incl.h RAT_COMPAT
"Rational syntax `1r3` only (pl-incl.h)."
const RAT_COMPAT = UInt32(0)
# PORT: pl-incl.h RAT_NATURAL
"Rational syntax `1/3` too (pl-incl.h)."
const RAT_NATURAL = UInt32(0x00000100)
# PORT: pl-incl.h RAT_MASK
"The rational syntax flags (pl-incl.h)."
const RAT_MASK = RAT_NATURAL
# PORT: pl-incl.h VARTAG_DICT
"Module syntax flag: `_{...}` reads as a dict with a variable tag (pl-incl.h)."
const VARTAG_DICT = UInt32(0x00000000)
# PORT: pl-incl.h VARTAG_DYNDICT
"Module syntax flag: `_{...}` reads as `#{...}` (pl-incl.h)."
const VARTAG_DYNDICT = UInt32(0x00000200)
# PORT: pl-incl.h VARTAG_ATTVAR
"Module syntax flag: `_{...}` reads as an attributed variable (pl-incl.h)."
const VARTAG_ATTVAR = UInt32(0x00000400)
# PORT: pl-incl.h VARTAG_ERROR
"Module syntax flag: `_{...}` is a syntax error (pl-incl.h)."
const VARTAG_ERROR = UInt32(0x00000600)
# PORT: pl-incl.h VARTAG_WARNING
"Module syntax flag: `_{...}` reads as a dict and warns (pl-incl.h)."
const VARTAG_WARNING = UInt32(0x00000800)
# PORT: pl-incl.h VARTAG_MASK
"The variable-tag flags (pl-incl.h)."
const VARTAG_MASK = UInt32(0x00000e00)
# PORT: pl-incl.h O_RATIONAL_SYNTAX
"The default rational syntax (pl-incl.h)."
const O_RATIONAL_SYNTAX = RAT_COMPAT
# PORT: pl-incl.h M_WAITED_FOR
"Module flag: a thread waits on this module, `thread_wait/2` (pl-incl.h)."
const M_WAITED_FOR = UInt32(0x00020000)
# PORT: pl-incl.h M_RDSTRING_TERM
"Read flag: read/1 and friends demand a term (pl-incl.h)."
const M_RDSTRING_TERM = UInt32(0x00040000)

# PORT: pl-incl.h strnumstat
"The outcome of reading a number (pl-incl.h)."
@enum strnumstat::Int8 begin
    NUM_ERROR = 0           # Syntax error
    NUM_OK = 1              # Ok
    NUM_FUNDERFLOW = -1     # Float underflow
    NUM_FOVERFLOW = -2      # Float overflow
    NUM_IOVERFLOW = -3      # Integer overflow
    NUM_CONSTRANGE = -4     # numeric constant out of range
end

# PORT: pl-incl.h clause_choice
"Where a clause search resumes (pl-incl.h `struct clause_choice`)."
mutable struct clause_choice{R}
    cref::Union{Nothing, R}     # Next clause reference
    key::word                   # Search key
end
# (NF2: a record of clause/2's state pool, `foreign_state_pool`, is made empty)
clause_choice{R}() where {R} = clause_choice{R}(nothing, word(0))

# ── the pointer typedefs, closed over a term type `T` (pl-incl.h) ───────────────────────────────
# PORT: pl-incl.h Clause
"A clause of terms `T` (pl-incl.h `Clause`)."
const Clause{T} = clause{T, definition{T}}

# PORT: pl-comp.c break_point
# DIVERGES: the clause's position is its `offset`, 0-based as the Prolog `'$break_at'/3` sees it, where upstream's table is keyed by
# the instruction's address; `saved_instruction` is the word the break replaced. The table is `gd.comp_breakpoints`, a vector in
# the order the break-points were set (upstream: a hash table, `GD->comp.breakpoints`). `serial` is ours: it grows along the vector, so
# an enumeration (`'$current_break'/2`) goes on at the right entry when one before it was cleared, as upstream's `TableEnum` does.
"""
One break-point (pl-comp.c `break_point`): the clause, the offset of the instruction and the instruction the
break replaced.
"""
struct break_point{T}
    clause::Clause{T}                   # Associated clause
    offset::Int                         # Offset of the instruction
    saved_instruction::code             # The instruction saved
    serial::Int                         # its place in the order the break-points were set (0: put in the table by hand)
end
break_point{T}(clause, offset, saved_instruction) where {T} =
    break_point{T}(clause, offset, saved_instruction, 0)
# PORT: pl-incl.h ClauseList
"A clause list of terms `T` (pl-incl.h `ClauseList`)."
const ClauseList{T} = clause_list{Clause{T}}
# PORT: pl-incl.h ClauseRef
"A clause reference of terms `T` (pl-incl.h `ClauseRef`)."
const ClauseRef{T} = clause_ref{Clause{T}, ClauseList{T}}
# PORT: pl-incl.h ClauseBucket
"A clause-index bucket of terms `T` (pl-incl.h `ClauseBucket`)."
const ClauseBucket{T} = clause_bucket{ClauseRef{T}}
# PORT: pl-incl.h ClauseIndex
"A clause index of terms `T` (pl-incl.h `ClauseIndex`)."
const ClauseIndex{T} = clause_index{ClauseRef{T}}
# PORT: pl-incl.h Definition
"A predicate of terms `T` (pl-incl.h `Definition`)."
const Definition{T} = definition{T}

# ── thread_wait/2 and thread_update/2: the per-thread data (THR-A26; the code is src/pl-thread.jl) ─────────────────────────────
# PORT: pl-thread.h twf_type
"What a wait channel listens on (pl-thread.h `twf_type`): any change, a module, a predicate."
@enum twf_type::Int8 begin
    TWF_DB = 0
    TWF_MODULE = 1
    TWF_PREDICATE = 2
end

# PORT: pl-thread.h thread_wait_channel
# DIVERGES (representation only): `obj` is the union of upstream's `any`, `module` and `predicate` as a Julia union (`nothing`: NULL); `signalled` is a
# `Bool` (upstream: `int`), `flags` a `UInt32` of the `TWF_*` bits, `generation` a `gen_t`. A channel is a MUTABLE record because
# `signal_waiting_thread` sets `signalled` in the buffer's copy; `add_wch` stores a copy, as `addBuffer` does.
"One thing a thread waits for, `thread_wait/2` (pl-thread.h `struct thread_wait_channel`): its type, flags, the generation seen and the module or predicate."
mutable struct thread_wait_channel{T}
    type::twf_type                                      # TWF_*
    signalled::Bool                                     # Is signalled
    flags::UInt32                                       # TWF_ASSERT/RETRACT
    generation::gen_t                                   # Overall generation
    obj::Union{Nothing, module_t{T}, definition{T}}     # Module or Definition (obj.any)
end
# ORIGINAL: the zeroed struct `= {0}` of upstream's declarations.
thread_wait_channel{T}() where {T} =
    thread_wait_channel{T}(TWF_DB, false, UInt32(0), gen_t(0), nothing)

# PORT: pl-thread.c module_cell
# (pl-thread.c:6660-6664 at the pin; the type is here because `thread_wait_for.updating` holds it)
"A cell of the chain of the modules `thread_update/2` is updating in one thread (pl-thread.c `struct module_cell`)."
mutable struct module_cell{T}
    module_::module_t{T}                                # module (`module` is a Julia keyword)
    prev::Union{Nothing, module_cell{T}}                # prev
end

# PORT: pl-thread.h thread_wait_for
# DIVERGES (representation only): `channels` is a `Vector` where upstream has a `buffer` of channels (`discardBuffer`, `emptyBuffer` are `empty!`).
"The data one thread keeps for `thread_wait/2` and `thread_update/2` (pl-thread.h `struct thread_wait_for`): its channels, its cell in a wait area and the modules it updates."
mutable struct thread_wait_for{T}
    channels::Vector{thread_wait_channel{T}}            # channels we listen on
    signalled::Bool                                     # are we signalled?
    registered::Union{Nothing, thread_dcell}            # cell in thread_wait_area
    updating::Union{Nothing, module_cell{T}}            # thread_update/2 modules
    locked::Union{Nothing, module_t{T}}                 # we hold locked.wait.mutex (SYNC: 10.1.21)
end
thread_wait_for{T}() where {T} =
    thread_wait_for{T}(thread_wait_channel{T}[], false, nothing, nothing, nothing)

# ── transactions: the data (TX1a; the code is src/pl-transaction.jl) ────────────────────────────
# PORT: pl-transaction.h TR_TRANSACTION
"The `flags` of a transaction: a transaction (commits when its goal succeeds; pl-transaction.h)."
const TR_TRANSACTION = UInt32(0x0001)
# PORT: pl-transaction.h TR_SNAPSHOT
"The `flags` of a transaction: a snapshot (always discarded; pl-transaction.h)."
const TR_SNAPSHOT = UInt32(0x0002)
# PORT: pl-transaction.h TR_BULK
"The `flags` of a transaction: the update events are raised at commit, in generation order (pl-transaction.h)."
const TR_BULK = UInt32(0x0004)
# PORT: pl-transaction.h GEN_TR_ASSERT_ERASE
"The generation of a clause asserted and erased in a transaction that commits (pl-transaction.h)."
const GEN_TR_ASSERT_ERASE = gen_t(2)
# PORT: pl-transaction.h GEN_TR_DISCARD_ASSERT
"The generation of a clause asserted in a transaction that is discarded (pl-transaction.h)."
const GEN_TR_DISCARD_ASSERT = gen_t(3)
# PORT: pl-transaction.h GEN_TR_DISCARD_ASSERT_ERASE
"The generation of a clause asserted and erased in a transaction that is discarded (pl-transaction.h)."
const GEN_TR_DISCARD_ASSERT_ERASE = gen_t(4)
# PORT: pl-incl.h GEN_TRANSACTION_SIZE
"The size of the generation range one transaction reserves, 2^32 (pl-incl.h)."
const GEN_TRANSACTION_SIZE = gen_t(0x0000000100000000)
# PORT: pl-thread.h TWF_ASSERT
"`setLastModifiedPredicate`'s flag: a clause was added (pl-thread.h)."
const TWF_ASSERT = UInt32(0x0001)
# PORT: pl-thread.h TWF_RETRACT
"`setLastModifiedPredicate`'s flag: a clause was retracted (pl-thread.h)."
const TWF_RETRACT = UInt32(0x0002)

# PORT: pl-transaction.c tr_gen_t
# DIVERGES: `UInt64`, upstream's `uintptr_t`: the value of an entry of the changed-clauses table (`GEN_ASSERTA`, `GEN_ASSERTZ`,
# `GEN_NESTED_RETRACT`, or the local offset of the erased generation) and of the changed-predicates table (the local offset of
# the last modification, shifted left by two, with the `TWF_*` flags in the low bits).
"The value of an entry of a transaction's tables (pl-transaction.c `tr_gen_t`)."
const tr_gen_t = UInt64
# PORT: pl-transaction.c GEN_ASSERTA
"The table value of a clause asserted at the start of its predicate in this transaction (pl-transaction.c)."
const GEN_ASSERTA = typemax(tr_gen_t) - tr_gen_t(2)
# PORT: pl-transaction.c GEN_ASSERTZ
"The table value of a clause asserted at the end of its predicate in this transaction (pl-transaction.c)."
const GEN_ASSERTZ = typemax(tr_gen_t) - tr_gen_t(3)
# PORT: pl-transaction.c GEN_NESTED_RETRACT
"The table value of a clause an enclosing transaction asserted and this one retracted (pl-transaction.c)."
const GEN_NESTED_RETRACT = typemax(tr_gen_t) - tr_gen_t(4)

# PORT: pl-tabling.h TT_TBL_INVALIDATE
"The flag of an entry of `tbl_trail.tables`: the table is invalidated when the transaction rolls back (pl-tabling.h)."
const TT_TBL_INVALIDATE = 1
# PORT: pl-tabling.h TT_ANSWER
# DIVERGES: the enum `tbl_trail_type` (whose one constant at the pin is `TT_ANSWER`) is `Int` constants.
"The type of an entry of `tbl_trail.actions`: a monotonic answer added in the transaction (pl-tabling.h `TT_ANSWER`)."
const TT_ANSWER = 1
# PORT: pl-tabling.h tbl_trail_answer
# DIVERGES: `atrie` is the answer trie's index in `gd.tries` (a `trie *` is an `Int`, see `idg_node`; 0: NULL, set by
# `tt_abolish_table`), `answer` a node id of that trie (0: NULL).
"One monotonic answer added in a transaction (pl-tabling.h `struct tbl_trail_answer`)."
mutable struct tbl_trail_answer
    type::Int                                               # TT_ANSWER
    atrie::Int                                              # the answer trie (index in gd.tries; 0: none)
    answer::Int                                             # the answer node (a node id; 0: none)
end
# PORT: pl-tabling.h tbl_trail
# DIVERGES: `actions` is a `Vector` of the (single) action type where upstream's `buffer` holds size-suffixed records, walked
# from the top (the kernel walks `reverse`); `tables` maps the table's symbol atom word to its `TT_*` flags (`Dict`: insertion
# order where upstream's is the hash's, which no result depends on).
"What a transaction did to the tables: the affected tables and the answers it added (pl-tabling.h `struct tbl_trail`)."
mutable struct tbl_trail
    tables::Dict{word, Int}                                 # Affected tables (symbol atom -> TT_* flags)
    actions::Vector{tbl_trail_answer}                       # Actions to undo
end
tbl_trail() = tbl_trail(Dict{word, Int}(), tbl_trail_answer[])

# PORT: pl-transaction.c tr_stack
# DIVERGES: `table_trail` is the parent's changes to tables (TAB1 TB9). `clauses` and `predicates` are `Dict`s,
# upstream's `TablePW` (a pointer-to-word hash table: `Dict` keeps the insertion order where upstream's order is the
# pointer hash's, which no result depends on: the one that does, `transaction_updates`, sorts by generation).
"One level of the transaction stack: what the enclosing transaction had when a nested one started (pl-transaction.c)."
mutable struct tr_stack{T}
    parent::Union{Nothing, tr_stack{T}}                     # parent transaction
    gen_nest::gen_t                                         # Saved nesting generation
    generation::gen_t                                       # Parent generation
    clauses::Union{Nothing, Dict{Clause{T}, tr_gen_t}}      # Parent changed clauses
    predicates::Union{Nothing, Dict{Definition{T}, tr_gen_t}}   # Parent changed predicates
    table_trail::Union{Nothing, tbl_trail}                  # Parent changes to tables
    id::Int                                                 # Parent goal (a term_t; 0: none)
    flags::UInt32                                           # TR_* flags
end

# PORT: pl-global.h transaction as ld_transaction
# DIVERGES: `table_trail` is `Nothing` (NULL) until the first table change of the transaction (TAB1 TB9). `id` is a `term_t` (0: none). `gen_base` is `GEN_INFINITE` outside a
# transaction (`initPrologLocalData`: pl-setup.c:204).
"The transaction state of one thread (pl-global.h `LD->transaction`)."
mutable struct ld_transaction{T}
    generation::gen_t                                       # Current generation (0: no transaction)
    gen_start::gen_t                                        # Start generation
    gen_base::gen_t                                         # Start of my generation space
    gen_max::gen_t                                          # Highest generation (the end of my space)
    gen_nest::gen_t                                         # Nesting generation
    flags::UInt32                                           # TR_* flags
    id::Int                                                 # Identifier of the transaction goal (a term_t; 0: none)
    clauses::Union{Nothing, Dict{Clause{T}, tr_gen_t}}      # Clauses that were changed
    predicates::Union{Nothing, Dict{Definition{T}, tr_gen_t}}   # Predicates that were changed
    table_trail::Union{Nothing, tbl_trail}                  # Changes to tables (tabling)
    stack::Union{Nothing, tr_stack{T}}                      # Stack of nested transactions
end
ld_transaction{T}() where {T} =
    ld_transaction{T}(
        gen_t(0),
        gen_t(0),
        GEN_INFINITE,
        gen_t(0),
        gen_t(0),
        UInt32(0),
        0,
        nothing,
        nothing,
        nothing,
        nothing
    )

# PORT: pl-transaction.c current_transaction as tr_enum
# DIVERGES: the redo state of `current_transaction/1` is a record of the local data's pool (`ld.transaction_enums`,
# `foreign_state_pool`), its index the `REDO_PTR` context, where upstream's context is the `tr_stack` pointer itself; the record
# holds that stack level. A pool record is REUSED: the first redo sets `stack` again.
"The state of `current_transaction/1` between answers: the stack level whose goal is answered next (pl-transaction.c)."
mutable struct tr_enum{T}
    stack::Union{Nothing, tr_stack{T}}
end
tr_enum{T}() where {T} = tr_enum{T}(nothing)

# PORT: pl-wrap.h closure
# DIVERGES (since TAB1-min; audit D-0388 item 5, Q1 (a), owner WRAP1): upstream's `struct closure` holds a COPY of the
# whole `struct definition` in a blob, with the `impl` union's `wrapped` member (`predicate`, `supervisor`) overlaying the
# clause list. A Julia record holds the copy (`def`, whose `impl_clauses` is an empty list, as nothing reads the union's
# other members through a closure) and the union's `wrapped` member as the fields `predicate`, `supervisor` and
# `supervisor_crefs` (the side table of that supervisor, see `definition.codes_crefs`). The blob's payload is the record's
# number in `gd.closure_refs` (src/pl-wrap.jl), as the clause blob's (src/pl-dbref.jl).
"A closure (pl-wrap.h `struct closure`): the copy of a wrapped predicate that calls its wrapper's `S_WRAP` supervisor."
mutable struct closure{T}
    def::definition{T}                                  # def: the copy of the wrapped predicate's definition
    predicate::definition{T}                            # def.impl.wrapped.predicate
    supervisor::Vector{code}                            # def.impl.wrapped.supervisor
    supervisor_crefs::supervisor_table{ClauseRef{T}}    # (the clause references the supervisor's operands index)
    wrapper::Union{Nothing, Clause{T}}                  # the clause the wrapper supervisor that names me holds (nothing: none; see `unregisterWrappedSupervisor`)
end
# PORT: pl-data.h TAGEX_VAR
"The extended tag of a numbered trie variable (pl-data.h `TAGEX_VAR`): `TAG_VAR|STG_STATIC`."
const TAGEX_VAR = TAG_VAR | STG_STATIC
# PORT: pl-data.h TAGEX_INDIRECT_FLOAT
"The extended tag of a float indirect (pl-data.h): `TAG_FLOAT|STG_GLOBAL`."
const TAGEX_INDIRECT_FLOAT = TAG_FLOAT | STG_GLOBAL
# PORT: pl-data.h TAGEX_COUNT
"The number of tagex values: `tagex` is in `0:TAGEX_COUNT-1` (pl-data.h; 32 before the variant bit)."
const TAGEX_COUNT = 64
# PORT: pl-data.h TAGEX_INDIRECT_INT
"The extended tag of an MPZ (int64) integer indirect (pl-data.h): `TAG_INTEGER|STG_GLOBAL`."
const TAGEX_INDIRECT_INT = TAG_INTEGER | STG_GLOBAL
# PORT: pl-data.h TAGEX_INDIRECT_MPQ
"The extended tag of a rational indirect (pl-data.h): `KIND_MPQ|STG_GLOBAL`."
const TAGEX_INDIRECT_MPQ = KIND_MPQ | STG_GLOBAL
# PORT: pl-data.h TAGEX_PTRINT
"The extended tag of a pointer integer (pl-data.h): `TAG_INTEGER|STG_INLINE|VARIANT_BIT`."
const TAGEX_PTRINT = TAG_INTEGER | STG_INLINE | VARIANT_BIT
# PORT: pl-data.h TAGEX_INDIRECT_STRING
"The extended tag of a string indirect (pl-data.h): `TAG_STRING|STG_GLOBAL`."
const TAGEX_INDIRECT_STRING = TAG_STRING | STG_GLOBAL
# PORT: pl-data.h TAGEX_VARINFO
"The extended tag of a variable of the term being read (pl-data.h): `TAG_VAR|STG_RESERVED`."
const TAGEX_VARINFO = TAG_VAR | STG_RESERVED
# PORT: pl-data.h TAGEX_TRIE_RESERVED
"The extended tag of a reserved trie key (pl-data.h): `TAG_VAR|STG_LOCAL`."
const TAGEX_TRIE_RESERVED = TAG_VAR | STG_LOCAL
# PORT: pl-data.h TAGEX_TRIE_ATTVAR
"The extended tag of `<begin_attvar N>` (pl-data.h): `TAG_ATTVAR|STG_STATIC`."
const TAGEX_TRIE_ATTVAR = TAG_ATTVAR | STG_STATIC
# PORT: pl-data.h TAGEX_TRIE_ATTVAR_END
"The extended tag of `<end_attvar N>` (pl-data.h): `TAG_ATTVAR|STG_RESERVED`."
const TAGEX_TRIE_ATTVAR_END = TAG_ATTVAR | STG_RESERVED
# PORT: pl-data.h consTagged
"A cell with extended tag `tx` holding the number `n` (pl-data.h `consTagged`)."
consTagged(n::Integer, tx::word)::word = (UInt64(n) << LMASK_BITS) | tx
# PORT: pl-data.h valTagged
"The number a `consTagged` cell holds (pl-data.h `valTagged`)."
valTagged(w::word)::UInt64 = w >> LMASK_BITS

# PORT: pl-trie.h TRIE_MAGIC
"`trie.magic` of a live trie (pl-trie.h)."
const TRIE_MAGIC = Int32(0x4bcbcf87)
# PORT: pl-trie.h TRIE_CMAGIC
"`trie.magic` of a destroyed trie (pl-trie.h)."
const TRIE_CMAGIC = Int32(0x4bcbcf88)
# PORT: pl-trie.h TN_PRIMARY
"`trie_node.flags`: a primary value node (pl-trie.h)."
const TN_PRIMARY = UInt32(0x0001)
# PORT: pl-trie.h TN_SECONDARY
"`trie_node.flags`: a secondary value node (pl-trie.h)."
const TN_SECONDARY = UInt32(0x0002)
# PORT: pl-trie.h TN_PRUNED
"`trie_node.flags`: the node's path was pruned (pl-trie.h)."
const TN_PRUNED = UInt32(0x0004)
# PORT: pl-trie.h TN_IDG_DELETED
"`trie_node.flags`: IDG pre-evaluation (pl-trie.h)."
const TN_IDG_DELETED = UInt32(0x0008)
# PORT: pl-trie.h TN_IDG_ADDED
"`trie_node.flags`: IDG recovery (pl-trie.h)."
const TN_IDG_ADDED = UInt32(0x0010)
# PORT: pl-trie.h TN_IDG_UNCONDITIONAL
"`trie_node.flags`: IDG, previous conditional state (pl-trie.h)."
const TN_IDG_UNCONDITIONAL = UInt32(0x0020)
# PORT: pl-trie.h TN_IDG_AS_LAST
"`trie_node.flags`: IDG, answer subsumption node (pl-trie.h)."
const TN_IDG_AS_LAST = UInt32(0x0040)
# PORT: pl-trie.h TN_PINNED
"`trie_node.flags`: the node is never pruned (pl-trie.h)."
const TN_PINNED = UInt32(0x0080)
# PORT: pl-trie.h TN_CHUNKED
"`trie_node.flags`: the node was allocated in a node chunk (pl-trie.h)."
const TN_CHUNKED = UInt32(0x0100)
# PORT: pl-trie.h TN_DELAYINFO
"`trie_node.flags`: the answer has delay information (pl-trie.h)."
const TN_DELAYINFO = UInt32(0x0200)
# PORT: pl-trie.h TN_CHUNK_INDEX_SHIFT
"`trie_node.flags`: the node's index in its chunk is in the bits from here (pl-trie.h)."
const TN_CHUNK_INDEX_SHIFT = 16
# PORT: pl-trie.h TN_IDG_MASK
"`trie_node.flags`: the IDG bits (pl-trie.h)."
const TN_IDG_MASK = TN_IDG_DELETED | TN_IDG_ADDED | TN_IDG_UNCONDITIONAL | TN_IDG_AS_LAST
# PORT: pl-trie.h TRIE_ISSET
"`trie.flags`: the nodes have no value (pl-trie.h)."
const TRIE_ISSET = UInt32(0x0001)
# PORT: pl-trie.h TRIE_ISMAP
"`trie.flags`: the nodes have a value (pl-trie.h)."
const TRIE_ISMAP = UInt32(0x0002)
# PORT: pl-trie.h TRIE_ISSHARED
"`trie.flags`: a shared answer trie (pl-trie.h)."
const TRIE_ISSHARED = UInt32(0x0004)
# PORT: pl-trie.h TRIE_COMPLETE
"`trie.flags`: the answer trie is complete (pl-trie.h)."
const TRIE_COMPLETE = UInt32(0x0008)
# PORT: pl-trie.h TRIE_ABOLISH_ON_COMPLETE
"`trie.flags`: abolish the table when it completes (pl-trie.h)."
const TRIE_ABOLISH_ON_COMPLETE = UInt32(0x0010)
# PORT: pl-trie.h TRIE_ISTRACKED
"`trie.flags`: the changes of the trie are tracked (pl-trie.h)."
const TRIE_ISTRACKED = UInt32(0x0020)
# PORT: pl-trie.h TRIE_ISTABLE
"`trie.flags`: the trie is an answer table (pl-trie.h)."
const TRIE_ISTABLE = UInt32(0x0040)
# PORT: pl-trie.h TRIE_CONCURRENT
"`trie.flags`: concurrent writers (pl-trie.h); `trie_new/1` sets it. The flag is kept because it decides how nodes are allocated (individually, no chunks) and how a replaced children block is retired (`lingering`), and whether `lock_children` takes a stripe (src/pl-trie.jl)."
const TRIE_CONCURRENT = UInt32(0x0080)
# PORT: pl-trie.h TRIE_DISCARDABLE
"`trie.flags`: discard the nodes after compilation (pl-trie.h)."
const TRIE_DISCARDABLE = UInt32(0x0100)
# PORT: pl-trie.h TRIE_DISCARDED
"`trie.flags`: the nodes were discarded, the clause has the keys (pl-trie.h)."
const TRIE_DISCARDED = UInt32(0x0200)
# PORT: pl-trie.h TRIE_ISVARIANT
"`trie.flags`: the trie is a variant table (pl-trie.h)."
const TRIE_ISVARIANT = UInt32(0x0400)
# PORT: pl-trie.h TRIE_LOCAL
# SYNC: 10.1.21
"Flag of a private answer trie: its symbol is a local atom (pl-trie.h)."
const TRIE_LOCAL = UInt32(0x0800)

# PORT: pl-trie.h TRIE_ORPHANED
# SYNC: 10.1.21
"Flag of a `TRIE_LOCAL` trie the variant table released: the symbol owns it (pl-trie.h)."
const TRIE_ORPHANED = UInt32(0x1000)
# PORT: pl-trie.h TRIE_NEEDS_PRUNE
# SYNC 11.0.4: a7ed11c0f
"`trie.flags`: deleted nodes await `prune_trie` (pl-trie.h)."
const TRIE_NEEDS_PRUNE = UInt32(0x2000)

# PORT: pl-trie.h TRIE_ABSTRACTED
"`trie_lookup_abstract` result: ok, but abstracted (pl-trie.h)."
const TRIE_ABSTRACTED = 2
# PORT: pl-trie.h TRIE_LOOKUP_CONTAINS_ATTVAR
"`trie_lookup_abstract` result: the term holds an attributed variable (pl-trie.h)."
const TRIE_LOOKUP_CONTAINS_ATTVAR = -10
# PORT: pl-trie.h TRIE_LOOKUP_CYCLIC
"`trie_lookup_abstract` result: the term is cyclic (pl-trie.h)."
const TRIE_LOOKUP_CYCLIC = -11
# PORT: pl-trie.h TRIE_LOOKUP_NOT_FLAT
"`trie_lookup_flat`/`trie_insert_flat` result: the term is not flat (pl-trie.h)."
const TRIE_LOOKUP_NOT_FLAT = -12
# PORT: pl-trie.h TRIE_ARGS
"The number of arguments of the trie_lookup clause head (pl-trie.h)."
const TRIE_ARGS = 3
# PORT: pl-trie.h TRIE_VAR_OFFSET
"The offset of the variables in the trie_lookup clause (pl-trie.h)."
const TRIE_VAR_OFFSET = TRIE_ARGS + 4

# ORIGINAL (pl-trie.h, sizeof at the pin): the sizes the oracle observes through `'$trie_property'` (`size`), as upstream's
# constants: `sizeof(trie_node)` 40, `sizeof(trie)` 160 (with O_PLMT and O_TRIE_STATS on), `sizeof(trie_children_block)`
# 32 (six `unsigned` and `older`; the entries follow), `offsetof(trie_node_chunk, nodes)` 72 (checked with a C file that
# copies the structs of pl-trie.h at the pin). The Julia records are not that big; `stat_trie` (TR2) computes upstream's bytes.
# TRIECH: the same numbers are the bytes charged to the trie's allocation pool (pl-trie.c:238 `sizeof(*trie)`, :1087/:1105
# `sizeof(trie_node)`, :772 `block_size()`, :1113 a chunk's `bytes`). On 64-bit Linux (LP64: word, atom_t, pointer 8; `unsigned`, int 4):
#   trie_node           = value 8 + key 8 + parent 8 + children 8 + flags 4 (+4 padding)                               = 40
#   trie_child          = key 8 + child 8                                                                            = 16
#   trie_children_block = count, capacity, dead, index_bits, var_mask, attvar_mask (6 x 4) + older 8                   = 32
#   trie                = symbol 8 + magic, references, node_count, value_count, flags, tid (6 x 4) + root 40 + indirects 8
#                         + alloc_pool 8 + clause 8 + mem 8 + stats (4 x 4) + data (4 pointers, 32)
#                         + bytes 8 (SYNC 11.0.4: 40ffd489f; 152 before)                                           = 160
#   block_size(c, b)    = 32 + 16*c, and + 4*(1<<b) when b > 0
"`sizeof(trie_node)` at the pin (pl-trie.h): 40."
const SIZEOF_TRIE_NODE = 40
"`sizeof(trie)` at the pin (pl-trie.h): 160."
const SIZEOF_TRIE = 160
"`sizeof(trie_child)` (pl-trie.h): 16."
const SIZEOF_TRIE_CHILD = 16
"`sizeof(trie_children_block)` (pl-trie.h): 32, the entries not included."
const SIZEOF_TRIE_CHILDREN_BLOCK = 32
"`offsetof(trie_node_chunk, nodes)` (pl-trie.h): 72."
const OFFSETOF_TRIE_NODE_CHUNK_NODES = 72

# PORT: pl-trie.h trie_child
"One entry of a children block (pl-trie.h): the key and the child node's id (0: deleted, upstream's NULL)."
struct trie_child
    key::word                                           # key of the child
    child::Int                                          # the child's id in `trie.nodes`, or 0 if deleted
end

# PORT: pl-trie.h trie_children_block
# DIVERGES (audit D-0453 Q3): the entries and the open-addressing index are two vectors (upstream: one allocation, the
# index after the entries); `older` (the lingering list of a TRIE_CONCURRENT trie) is `trie.lingering`, a vector of block ids.
"A block of children of a trie node (pl-trie.h `trie_children_block`)."
mutable struct trie_children_block
    count::Int                                          # entries in use (live and dead)
    capacity::Int                                       # allocated entries
    dead::Int                                           # entries with child == 0
    var_mask::UInt32                                    # variables in this place
    attvar_mask::UInt32                                 # attributed variables in this place
    index_bits::Int                                     # 0: no index (linear search)
    entries::Vector{trie_child}                         # entries[capacity]
    index::Vector{UInt32}                               # 1<<index_bits slots holding the entry position+1 (0: empty)
end

# PORT: pl-allocpool.h alloc_pool
# DIVERGES: the pool is freed by Julia's collector, so `freed` only records that `free_alloc_pool` ran; `name` is a `String`. Upstream charges
# with an atomic addition; here the pool of the shared tables has a lock of its own, held for the addition only (the last in the lock order:
# a trie or an edge set charges the pool while it holds a stripe), a private pool has `nothing` and takes no lock.
"A memory pool with a limit (pl-allocpool.h `struct alloc_pool`): the table space charges its trie nodes to one."
mutable struct alloc_pool
    size::Int                                           # Current allocation
    limit::Int                                          # Limit
    name::String                                        # for appropriate error
    freed::Bool                                         # Pool is freed
    const lock::Union{Nothing, ReentrantLock}           # the lock of a pool that threads share
    reclaimable::Int                                    # Garbage awaiting atom-GC (SYNC 11.0.4: 40ffd489f)
end

# PORT: pl-trie.h trie_node_chunk
# DIVERGES: the chunk is bookkeeping for the sizes the oracle observes (`stat_trie`: `bytes`) and for the free-list
# discipline of `alloc_trie_node`; the nodes themselves live in `trie.nodes`, so `keys` holds the key of each of them for the atom-GC
# (`markAtomsInTries` scans `nodes[]` upstream): slot `i` is the key of the node with chunk index `i - 1`, as `trie_node.key`, 0 for a
# freed node. `free` is a node id. `used` is atomic: a key is written before `used` is released (upstream's MEMORY_RELEASE).
"A chunk of trie nodes (pl-trie.h `trie_node_chunk`)."
mutable struct trie_node_chunk
    next::Union{Nothing, trie_node_chunk}               # next (older) chunk of the trie
    free::Int                                           # free node ids, linked through `parent` (newest chunk only); 0: none
    gprev::Union{Nothing, trie_node_chunk}              # Global chunk list
    gnext::Union{Nothing, trie_node_chunk}
    pool::Union{Nothing, alloc_pool}                    # Pool we are allocated from
    flags::UInt16                                       # CHUNK_*
    scans::UInt16                                       # # atom-GC scans that found it full
    bytes::UInt32                                       # allocated bytes
    size::UInt32                                        # allocated nodes
    @atomic used::UInt32                                # used nodes
    live::UInt32                                        # nodes in use
    nfree::UInt32                                       # free nodes (newest chunk only)
    sweep_at::UInt32                                    # sweep at nfree (newest chunk only)
    const keys::Vector{word}                            # the keys of nodes[size]
end

# ORIGINAL: a copy of a database copies its chunks: they are linked in a list of any length (`gnext`), so the links are followed in a
# loop and not by a recursion for each chunk.
function Base.deepcopy_internal(c::trie_node_chunk, stay::IdDict)
    haskey(stay, c) && return stay[c]::trie_node_chunk
    todo = trie_node_chunk[c]
    group = trie_node_chunk[]
    while !isempty(todo)
        x = pop!(todo)
        haskey(stay, x) && continue
        stay[x] = trie_node_chunk(
            nothing, x.free, nothing, nothing, nothing, x.flags, x.scans, x.bytes, x.size,
            (@atomic :acquire x.used), x.live, x.nfree, x.sweep_at, copy(x.keys)
        )
        push!(group, x)
        for l in (x.next, x.gprev, x.gnext)
            l === nothing || push!(todo, l)
        end
    end
    copied = l -> l === nothing ? nothing : stay[l]::trie_node_chunk
    for x in group
        y = stay[x]::trie_node_chunk
        y.next = copied(x.next)
        y.gprev = copied(x.gprev)
        y.gnext = copied(x.gnext)
        x.pool === nothing || (y.pool = Base.deepcopy_internal(x.pool, stay))
    end
    return stay[c]::trie_node_chunk
end

# PORT: pl-global.h trie_chunks as trie_chunk_list
# DIVERGES (representation only): a struct of its own, a field of `PL_global_data`; the mutex is a `ReentrantLock`, and a copy of the
# database gets an unlocked one of its own (as `trie_stripes`).
"The node chunks of all tries, for the atom-GC (pl-global.h `trie_chunks`)."
mutable struct trie_chunk_list
    const mutex::ReentrantLock                          # Protects the list
    chunks::Union{Nothing, trie_node_chunk}             # All chunks (linked through `gnext`)
    zombies::Union{Nothing, trie_node_chunk}            # Freed while atom-GC is active (linked through `next`)
end
trie_chunk_list() = trie_chunk_list(ReentrantLock(), nothing, nothing)

function Base.deepcopy_internal(l::trie_chunk_list, stay::IdDict)
    haskey(stay, l) && return stay[l]::trie_chunk_list
    y = trie_chunk_list()
    stay[l] = y
    l.chunks === nothing || (y.chunks = Base.deepcopy_internal(l.chunks, stay))
    l.zombies === nothing || (y.zombies = Base.deepcopy_internal(l.zombies, stay))
    return y
end

# PORT: pl-trie.h trie_node
# DIVERGES (audit D-0453 Q3): `parent` and `children` are integers: a node id in `trie.nodes` (0 is NULL), and for
# `children` 0 (none), `(id<<1)|1` (a single child: upstream's TRIE_SINGLE_CHILD tag) or `bid<<1` (the block `trie.blocks[bid]`).
# `chunk` is the chunk the node was allocated in (upstream finds it from `flags>>TN_CHUNK_INDEX_SHIFT`).
"A node of a trie (pl-trie.h `trie_node`)."
mutable struct trie_node
    value::word                                         # value
    key::word                                           # key
    parent::Int                                         # the parent's id (0: the root); the free list's link of a freed chunk node
    children::Int                                       # trie_children
    flags::UInt32                                       # TN_*
    chunk::Union{Nothing, trie_node_chunk}              # the chunk of a TN_CHUNKED node
end

# ORIGINAL (S13TRIECAS): a growable vector that is read without a lock while a writer adds to it, as `trie_table`: the arenas of a trie.
# DIVERGES: upstream's nodes, blocks and indirects are heap pointers, which never move; a `Vector` that grows under a reader is no
# stand-in for them. `push!` fills a longer `storage` before it stores it and stores `count` last (release); a reader loads `count`, then
# `storage` (acquire). It has no lock: writers of one arena exclude each other (`lock_arena`, src/pl-trie.jl; `indirect_table.mutex`).
"A growable vector of `E` whose readers take no lock; one writer at a time."
mutable struct trie_arena{E} <: AbstractVector{E}
    @atomic storage::Memory{E}                          # the entries; places above `count` are not assigned
    @atomic count::Int                                  # the entries published
end
trie_arena{E}() where {E} = trie_arena{E}(Memory{E}(undef, 0), 0)
Base.size(a::trie_arena) = ((@atomic :acquire a.count),)
Base.IndexStyle(::Type{<:trie_arena}) = IndexLinear()
function Base.getindex(a::trie_arena{E}, i::Int)::E where {E}
    1 <= i <= (@atomic :acquire a.count) || throw(BoundsError(a, i))
    return (@atomic :acquire a.storage)[i]
end
function Base.setindex!(a::trie_arena{E}, x, i::Int) where {E}
    1 <= i <= (@atomic :acquire a.count) || throw(BoundsError(a, i))
    (@atomic :acquire a.storage)[i] = x
    return a
end
function Base.push!(a::trie_arena{E}, x) where {E}
    n = @atomic :acquire a.count
    s = @atomic :acquire a.storage
    if n == length(s)
        s2 = Memory{E}(undef, max(4, 2 * n))
        copyto!(s2, 1, s, 1, n)
        s2[n + 1] = x
        @atomic :release a.storage = s2
    else
        s[n + 1] = x
    end
    @atomic :release a.count = n + 1
    return a
end
"Keep the first `n` entries of `a` (`n` is not above its length) and drop the storage of the others."
function Base.resize!(a::trie_arena{E}, n::Integer) where {E}
    old = @atomic :acquire a.count
    0 <= n <= old || throw(ArgumentError("resize! of a trie_arena only shortens it"))
    n == old && return a
    s2 = Memory{E}(undef, n)
    copyto!(s2, 1, (@atomic :acquire a.storage), 1, n)
    @atomic :release a.count = Int(n)
    @atomic :release a.storage = s2
    return a
end
Base.empty!(a::trie_arena) = resize!(a, 0)

# ORIGINAL: `deepcopy` has no method for a struct with `@atomic` fields (as `trie_table`).
function Base.deepcopy_internal(a::trie_arena{E}, stay::IdDict) where {E}
    haskey(stay, a) && return stay[a]::trie_arena{E}
    y = trie_arena{E}()
    stay[a] = y                                         # before the entries: one of them may lead back here
    filled = @atomic :acquire a.count
    s = Base.deepcopy_internal((@atomic :acquire a.storage), stay)::Memory{E}
    @atomic :release y.storage = s
    @atomic :release y.count = filled
    return y
end

# PORT: pl-indirect.h indirect_table
# DIVERGES (audit D-0453 Q3): upstream hashes the bytes of the interned indirect (MurmurHash) and compares header and data;
# here the table holds the values (`values[i]` is upstream's indirect number `i`; the handle is `consTagged(i, tagex)`, as
# `create_indirect`) in buckets by `gnd_key`, compared with `gnd_equal`; a value whose `gnd_key` is `nothing` is a WILDCARD
# (in `wild`, searched with every lookup, and a lookup of such a value searches every value). No reference counts
# (a trie never releases a single indirect; the table dies with `clear_nodes`).
"The interned indirects of a trie (pl-indirect.h `indirect_table`)."
mutable struct indirect_table{T}
    const values::trie_arena{T}                         # the indirect values, number 1.. = index 1..
    const buckets::Dict{UInt64, Vector{Int}}            # gnd_key -> indexes in `values` (of the values with that key)
    const wild::Vector{Int}                             # indexes in `values` of the values whose gnd_key is `nothing` (WILDCARDS)
    const mutex::ReentrantLock                          # taken by `intern_indirect` (upstream: by the makers of a block or a bucket array only)
end

function Base.deepcopy_internal(t::indirect_table{T}, stay::IdDict) where {T}
    haskey(stay, t) && return stay[t]::indirect_table{T}
    values = Base.deepcopy_internal(t.values, stay)::trie_arena{T}
    buckets = Base.deepcopy_internal(t.buckets, stay)::Dict{UInt64, Vector{Int}}
    y = indirect_table{T}(values, buckets, copy(t.wild), ReentrantLock())    # a mutex of its own (as `trie_stripes`)
    stay[t] = y
    return y
end

# MOVED up from "recorded terms" below (TAB1 TR1): `trie{T}` holds the records of its values, a field type must be defined before it.
# PORT: pl-incl.h record
# DIVERGES: the code a vector (upstream: the bytes after the struct); `values`, the indirects the code
# names (`PL_REC_VALUE`, src/pl-rec.jl). NOT KEPT: `size` (the vector's) and `references` (a second holder,
# `PL_duplicate_record`, takes its own references on the atoms instead). `flags` holds what `compileTermToHeap` was
# given; `R_ERASED` and `R_DBREF` are the `recordRef`'s (a record is immutable). `nvars` and `flags` are 32 bits, as
# upstream's bit fields: a record in a findall bag takes the room it took without the flags.
"A term stored outside the stacks (pl-incl.h `struct record`): see `compileTermToHeap`."
struct record{T}
    gsize::Int                                          # Global stack size
    nvars::UInt32                                       # # variables in the term
    flags::UInt32                                       # R_EXTERNAL, R_DUPLICATE, R_NOLOCK
    code::Vector{UInt8}                                 # (the code)
    values::Vector{T}                                   # (the indirects)
end

# PORT: pl-incl.h ClauseChoice
"A clause choice of terms `T` (pl-incl.h `ClauseChoice`)."
const ClauseChoice{T} = clause_choice{ClauseRef{T}}
# PORT: pl-incl.h Procedure
"A procedure of terms `T` (pl-incl.h `Procedure`)."
const Procedure{T} = procedure{definition{T}}

# PORT: pl-event.c delayed_event
# DIVERGES: one record for the three shapes of upstream's union (`value.pc`, `value.clause`, `value.proc`): `clause` and
# `offset` for the break and erase events, `proc` for `PLEV_UNTABLE`; the unused ones are `nothing` or 0. No
# `acquire_clause` (a clause is kept alive by the reference here).
"An event raised while events are delayed, kept until `sendDelayedEvents` (pl-event.c `struct delayed_event`)."
struct delayed_event{T}
    type::Int                                           # PLEV_*
    clause::Union{Nothing, Clause{T}}                   # value.pc.clause / value.clause.clause
    offset::Int                                         # value.pc.offset
    proc::Union{Nothing, Procedure{T}}                  # value.proc.proc
end

# ── source files (pl-incl.h), since R1f ─────────────────────────────────────────────────────────

# PORT: pl-incl.h SF_MAGIC
"A live source file's magic number (pl-incl.h)."
const SF_MAGIC = 0x14a3c90f

# PORT: pl-incl.h SF_MAGIC_DESTROYING
"The magic number of a source file being destroyed (pl-incl.h)."
const SF_MAGIC_DESTROYING = 0x14a3c910

# PORT: pl-incl.h p_reload
# (swipl-devel cbf4e189, src/pl-incl.h:2122-2129)
# DIVERGES: `args` is `nothing` for NULL; `current_clause` is `nothing` for NULL. A reference to the definition, as upstream.
"The reload state of one predicate while its source file is reloaded (pl-incl.h `struct p_reload`)."
mutable struct p_reload{T}
    predicate::Definition{T}                            # definition we are working on
    generation::gen_t                                   # generation we update
    current_clause::Union{Nothing, ClauseRef{T}}        # currently reloading clause
    args::Union{Nothing, Vector{arg_info}}              # Meta info on arguments
    flags::UInt64                                       # new flags (P_DYNAMIC, etc.)
    number_of_clauses::UInt32                           # Number of clauses we've seen
end

# PORT: pl-incl.h m_reload
# (swipl-devel cbf4e189, src/pl-incl.h:2131-2135)
# DIVERGES: upstream's `TableWP public` (functor_t -> Procedure) is a Dict plus the keys in the order added, as the module's own public
# table (`module_t.public_`, `public_order`): representation only.
"The reload state of one module while its source file is reloaded (pl-incl.h `struct m_reload`)."
mutable struct m_reload{T}
    module_::module_t{T}                                # the module
    public_::Dict{Tuple{UInt64, Int}, Procedure{T}}     # new export list (functor -> Procedure)
    public_order::Vector{Tuple{UInt64, Int}}            # (the keys of `public_`, in order added)
end

# PORT: pl-incl.h sf_reload
# (swipl-devel cbf4e189, src/pl-incl.h:2137-2144)
# DIVERGES: `procedures` and `modules` (upstream's `TablePP`, pointer -> pointer) are identity-keyed dictionaries: representation only.
"The reload context of a source file being reloaded (pl-incl.h `struct sf_reload`)."
mutable struct sf_reload{T}
    procedures::IdDict{Procedure{T}, p_reload{T}}       # Procedure -> p_reload
    reload_gen::gen_t                                   # Magic gen for reloading
    pred_access_count::Int                              # Top of predicate access stack
    modules::IdDict{module_t{T}, m_reload{T}}           # Module -> m_reload
    number_of_clauses::UInt32                           # reload clause count
end

# PORT: pl-incl.h sourceFile
# DIVERGES: the file's procedures are a vector, the most recent LAST, where upstream's `ListCell`
# chain holds it FIRST; `modules` (R2 LB2) is a vector in upstream's order (it appends at the end);
# `reload` (R2 LB6a) is the LAST field, where upstream puts it after `modules` (the constructor has one call site,
# `lookupSourceFile_unlocked`), followed by `mutex` (`counting_mutex *`, upstream before `magic`); `name` is the file's atom;
# `references` is read and changed with `@atomic` (upstream: `ATOMIC_INC`, `ATOMIC_DEC` on the plain field).
"A source file (pl-incl.h `struct sourceFile`): its name, its procedures, the one being loaded."
mutable struct sourceFile{T}
    name::T                                             # name of source file
    mtime::Float64                                      # modification time when loaded
    ltime::Float64                                      # load time
    procedures::Vector{Procedure{T}}                    # List of associated procedures
    current_procedure::Union{Nothing, Procedure{T}}     # currently loading one
    magic::Int                                          # Magic number
    count::Int                                          # number of times loaded
    number_of_clauses::UInt32                           # number of clauses
    index::Int                                          # index number (1,2,...)
    @atomic references::UInt32                          # Reference count
    isfile::Bool                                        # Is a real file
    system::Bool                                        # system sourcefile: do not reload
    from_state::Bool                                    # Loaded from resource DB state
    resource::Bool                                      # Loaded from resource DB file
    modules::Vector{module_t{T}}                        # modules defined in this file (R2 LB2)
    reload::Union{Nothing, sf_reload{T}}                # Reloading context (R2 LB6a; nothing: NULL)
    const mutex::counting_mutex                         # Mutex to guard procedures
end

# ORIGINAL: the copy of a source file for a copy of its database. Base's own reads every field without an order, which Julia refuses for the
# `@atomic` count. The copy is entered in `stay` before its members are copied; its mutex is a new one of the same name.
function Base.deepcopy_internal(sf::sourceFile{T}, stay::IdDict) where {T}
    haskey(stay, sf) && return stay[sf]::sourceFile{T}
    y = sourceFile{T}(
        sf.name, sf.mtime, sf.ltime, Procedure{T}[], nothing, sf.magic, sf.count,
        sf.number_of_clauses, sf.index, (@atomic sf.references), sf.isfile, sf.system,
        sf.from_state, sf.resource, module_t{T}[], nothing,
        Base.deepcopy_internal(sf.mutex, stay)::counting_mutex
    )
    stay[sf] = y
    y.name = Base.deepcopy_internal(sf.name, stay)::T
    y.procedures = Base.deepcopy_internal(sf.procedures, stay)::Vector{Procedure{T}}
    y.current_procedure =
        Base.deepcopy_internal(sf.current_procedure, stay)::Union{Nothing, Procedure{T}}
    y.modules = Base.deepcopy_internal(sf.modules, stay)::Vector{module_t{T}}
    y.reload = Base.deepcopy_internal(sf.reload, stay)::Union{Nothing, sf_reload{T}}
    return y
end

# PORT: pl-incl.h SourceFile
"A source file of terms `T` (pl-incl.h `SourceFile`)."
const SourceFile{T} = sourceFile{T}

# ORIGINAL (R2 LB4 b2, the printing trap): compact `show`s, NOT ports (see `show(::IO, ::PL_global_data)`,
# src/pl-global.jl). A procedure, a predicate and a source file reach their database's graph (a clause's
# predicate, a file's procedures); these print the name and a few counts and follow no further reference.
# `_show_atom_text` is their reader of a name: a blob, whose text the interface refuses, prints as `<blob>`.
_show_atom_text(io::IO, name)::Nothing =
    (print(io, is_blob(name) ? "<blob>" : sym_text(name)); nothing)

# ORIGINAL (R2 LB4 b2): see above.
function Base.show(io::IO, def::definition{T}) where {T}
    print(io, "definition(")
    _show_atom_text(io, def.name)
    print(io, "/", def.arity, ", module=", def.module_)
    print(io, ", clauses=", def.impl_clauses.number_of_clauses, ")")
    return nothing
end

# ORIGINAL (R2 LB4 b2): see above.
function Base.show(io::IO, proc::procedure{definition{T}}) where {T}
    def = proc.definition
    print(io, "procedure(")
    _show_atom_text(io, def.name)
    print(io, "/", def.arity, ", source_no=", proc.source_no, ")")
    return nothing
end

# ORIGINAL (R2 LB4 b2): see above.
function Base.show(io::IO, sf::sourceFile{T}) where {T}
    print(io, "sourceFile(")
    _show_atom_text(io, sf.name)
    print(io, ", index=", sf.index, ", procedures=", length(sf.procedures))
    print(io, ", clauses=", sf.number_of_clauses, ", count=", sf.count, ")")
    return nothing
end

# ── the local stack: positions, frames, choice points, foreign frames (pl-incl.h; decision 3) ───
#
# ONE POSITION SPACE, as upstream has one local stack. A position is a word offset from `lBase`
# (`consTermRef`), from 0, so a position is also a `term_t` and a `fid_t`. The local stack's CELLS
# are `LD.slots` (position `p` is `slots[p + 1]`). A frame, a choice point or a foreign frame is a
# RECORD in LD's pool for its kind. The record holds its `base`, the position where upstream's struct
# starts, and it spans as many positions as upstream's struct has words. So every position is
# swipl's own (user, 2026-10-05): the differences between them that `prolog_current_frame/1` and
# `prolog_current_choice/1` report are the oracle for frame placement, reuse and popping. A record's
# fields live in the record; the slots of its header positions are never read.
#
# DIVERGES from this file's rule above: a `LocalFrame`, `Choice` or `FliFrame` pointer is an INDEX
# into its pool (0 = NULL), not a reference. A record is then known, as upstream knows it, by its
# place on the stack: every age test upstream makes by address compares `base` positions. The
# records are mutable and preallocated, reused per index (user, 2026-10-05). Upstream writes their
# fields one at a time, and growing the stack stays the only allocating path.

# The sizes of upstream's structs in words, in the default x86_64 Linux build: `O_PROFILE` is on
# there, so `prof_node` counts (a field of both records since VMID1), and `O_DEBUG` is off. They are
# derived from the structs (pl-incl.h:1815-1829, 1869-1885, 2036-2044). swipl 10.1.16 agrees on the
# frame: `p(A) :- …, q(A, _, _)` puts `q`'s frame 8 + 2 positions above `p`'s (`A` and the frame
# variable; the voids take no slot).
"`sizeof(struct localFrame)` in words: the positions a frame's header spans."
const SIZEOF_LOCALFRAME = 8
"`sizeof(struct choice)` in words: the positions a choice point spans."
const SIZEOF_CHOICE = 9
"`sizeof(struct fliFrame)` in words: the positions a foreign frame's header spans."
const SIZEOF_FLIFRAME = 6

# PORT: pl-incl.h ARGOFFSET
# DIVERGES: in positions (words), where upstream's is in bytes.
"Where a frame's arguments start, from its base (pl-incl.h): the size of its header."
const ARGOFFSET = SIZEOF_LOCALFRAME

# PORT: pl-incl.h VAROFFSET
"The frame offset of variable slot `var` (pl-incl.h): the header, then the slots."
VAROFFSET(var::Int)::code = code(var + ARGOFFSET)

# PORT: pl-incl.h VARNUM
"The variable slot of frame offset `i` (pl-incl.h); the inverse of `VAROFFSET`."
VARNUM(i::code)::Int = Int(i) - ARGOFFSET

# PORT: pl-incl.h MAXARITY
"The largest arity of a predicate (pl-incl.h)."
const MAXARITY = 1024

# PORT: pl-incl.h MINFOREIGNSIZE
"The term references a new foreign frame has room for at least (pl-incl.h)."
const MINFOREIGNSIZE = 32

# PORT: pl-incl.h LOCAL_MARGIN
# DIVERGES: in positions, where upstream's is in bytes.
"The space a call keeps free above `lTop`: a frame, its arguments and one choice point (pl-incl.h)."
const LOCAL_MARGIN = SIZEOF_LOCALFRAME + MAXARITY + SIZEOF_CHOICE

# PORT: pl-incl.h ALLOW_GC
# G1-GC safe point: the flag of a call that may run the stack collector; passed only at the sites docs/g1gc_safe_points.md rules SAFE.
"`ensureGlobalSpace` and friends may run the stack garbage collector (pl-incl.h)."
const ALLOW_GC = 1

# PORT: pl-incl.h ALLOW_SHIFT
"`growLocalSpace` may grow the stacks (pl-incl.h)."
const ALLOW_SHIFT = 2

# PORT: pl-incl.h GC_GLOBAL_OVERFLOW
"The reason bits of a collection (pl-incl.h `GC_*`): the global stack overflowed."
const GC_GLOBAL_OVERFLOW = 0x1
# PORT: pl-incl.h GC_GLOBAL_REQUEST
"Reason: the global stack asked for more room (pl-incl.h)."
const GC_GLOBAL_REQUEST = 0x100
# PORT: pl-incl.h GC_TRAIL_OVERFLOW
"Reason: the trail overflowed (pl-incl.h)."
const GC_TRAIL_OVERFLOW = 0x10000
# PORT: pl-incl.h GC_TRAIL_REQUEST
"Reason: the trail asked for more room (pl-incl.h)."
const GC_TRAIL_REQUEST = 0x1000000
# PORT: pl-incl.h GC_EXCEPTION
"Reason: a collection while an exception unwinds (pl-incl.h)."
const GC_EXCEPTION = 0x100000000
# PORT: pl-incl.h GC_USER
"Reason: `garbage_collect/0` and friends (pl-incl.h)."
const GC_USER = 0x10000000000

# PORT: pl-incl.h FR_HIDE_CHILDS
"Frame flag: the predicate's children are hidden, after `I_DEPART` (pl-incl.h)."
const FR_HIDE_CHILDS = UInt32(0x0001)
# PORT: pl-incl.h FR_SKIPPED
"Frame flag: the debugger skipped this frame (pl-incl.h)."
const FR_SKIPPED = UInt32(0x0002)
# PORT: pl-incl.h FR_MARKED
"Frame flag: marked by GC (pl-incl.h)."
const FR_MARKED = UInt32(0x0004)
# PORT: pl-incl.h FR_MARKED_PRED
"Frame flag: GC marked its predicate and clause (pl-incl.h)."
const FR_MARKED_PRED = UInt32(0x0008)
# PORT: pl-incl.h FR_NOTIFY
"Frame flag: notify its destruction, for the GUI debugger (pl-incl.h)."
const FR_NOTIFY = UInt32(0x0010)
# PORT: pl-incl.h FR_CAUGHT
"Frame flag: the frame caught an exception (pl-incl.h)."
const FR_CAUGHT = UInt32(0x0020)
# PORT: pl-incl.h FR_INBOX
"Frame flag: inside the box, for REDO in a built-in (pl-incl.h)."
const FR_INBOX = UInt32(0x0040)
# PORT: pl-incl.h FR_CONTEXT
"Frame flag: the frame's context module is set (pl-incl.h)."
const FR_CONTEXT = UInt32(0x0080)
# PORT: pl-incl.h FR_CLEANUP
"Frame flag: `setup_call_cleanup/4` (pl-incl.h)."
const FR_CLEANUP = UInt32(0x0100)
# PORT: pl-incl.h FR_INRESET
"Frame flag: continuations, inside `reset/3` (pl-incl.h)."
const FR_INRESET = UInt32(0x0200)
# PORT: pl-incl.h FR_SSU_DET
"Frame flag: demands determinism on `=>` rules (pl-incl.h)."
const FR_SSU_DET = UInt32(0x0400)
# PORT: pl-incl.h FR_DET
"Frame flag: declared det (pl-incl.h)."
const FR_DET = UInt32(0x0800)
# PORT: pl-incl.h FR_DETGUARD
"Frame flag: guarded for determinism (pl-incl.h)."
const FR_DETGUARD = UInt32(0x1000)
# PORT: pl-incl.h FR_DETGUARD_SET
"Frame flag: `FR_DETGUARD` was set on this frame (pl-incl.h)."
const FR_DETGUARD_SET = UInt32(0x2000)
# PORT: pl-incl.h FR_TBL_RESUMED
# SYNC 11.0.4: ebcaef9c1
"Frame flag: resumed by tabling, no cut (pl-incl.h)."
const FR_TBL_RESUMED = UInt32(0x4000)
# PORT: pl-incl.h FR_WATCHED
"Frame flags whose frame must be finished explicitly (pl-incl.h)."
const FR_WATCHED = FR_CLEANUP | FR_NOTIFY
# PORT: pl-incl.h FR_MAGIC_MASK
"The bits of a frame's flags that hold its magic (pl-incl.h)."
const FR_MAGIC_MASK = UInt32(0xffff0000)
# PORT: pl-incl.h FR_MAGIC_MASK2
"The bits of the magic that survive `killFrame` (pl-incl.h)."
const FR_MAGIC_MASK2 = UInt32(0xfff00000)
# PORT: pl-incl.h FR_MAGIC
"The magic in the flags of a live frame (pl-incl.h)."
const FR_MAGIC = UInt32(0xc9d50000)
# PORT: pl-incl.h FR_LCO_CLEAR
"Frame flags cleared when a frame is reused for the last call (pl-incl.h)."
const FR_LCO_CLEAR =
    FR_SKIPPED | FR_WATCHED | FR_CAUGHT | FR_HIDE_CHILDS | FR_CLEANUP | FR_SSU_DET |
    FR_TBL_RESUMED                                              # SYNC 11.0.4: ebcaef9c1
# PORT: pl-incl.h FR_CLEAR_NEXT
"Frame flags a child does not inherit (pl-incl.h)."
const FR_CLEAR_NEXT = FR_LCO_CLEAR | FR_DET | FR_DETGUARD
# PORT: pl-incl.h FR_CLEAR_ALWAYS
"Frame flags cleared on every new frame (pl-incl.h)."
const FR_CLEAR_ALWAYS = FR_CONTEXT | FR_DETGUARD_SET
# PORT: pl-incl.h FR_CLEAR_FLAGS
"Frame flags a new frame does not take from its parent (pl-incl.h)."
const FR_CLEAR_FLAGS = FR_CLEAR_NEXT | FR_CLEAR_ALWAYS

# PORT: pl-incl.h localFrame
# DIVERGES: a pool record (see above). `parent` is a frame index; `programPointer` is a `Code` —
# the clause's code and an index into it, as everywhere here. `context` (since MOD2) is the context
# module as an INDEX into the database's module table, as `definition.module_`; it is valid only
# while `FR_CONTEXT` is set (src/pl-wam.jl `contextModule`, `setContextModule!`), so a reused pool
# record's stale value is never read. `prof_node` (VMID1, pl-incl.h:1830 at swipl-devel 18168e629eab)
# is a node pointer of src/pl-prof.jl: an `Int` index into `ld.profile.node_table`, 0 = NULL. `fctx` (NF1) is what
# upstream keeps in a foreign frame's `clause` word: a non-deterministic foreign call's redo context,
# encoded as upstream's (`REDO_INT`, `REDO_PTR`; 0 = `FR->clause == NULL`) — a field of its own,
# because `clause` holds a clause reference (docs/architecture.md, "Non-deterministic built-ins").
# It shares `clause`'s slot in `SIZEOF_LOCALFRAME`.
"A frame on the local stack (pl-incl.h `struct localFrame`)."
mutable struct localFrame{T}
    base::Int                               # its position (upstream: its address)
    programPointer::Code{T}                 # pointer into program
    parent::Int                             # parent local frame (an index; 0 = NULL)
    clause::Union{Nothing, ClauseRef{T}}    # Current clause of frame
    predicate::Union{Nothing, Definition{T}} # Predicate we are running
    context::Int                            # context module of frame (an index; MOD2)
    generation::gen_t                       # generation of the database
    level::UInt32                           # recursion level
    flags::UInt32                           # packed long holding:
    prof_node::Int                          # Profiling node (a node pointer; 0 = NULL)
    fctx::UInt                              # (a foreign frame's `clause` word: the redo context)
end

# PORT: pl-incl.h choice_type
"What a choice point resumes (pl-incl.h `choice_type`)."
@enum choice_type::UInt8 begin
    CHP_JUMP = 0                # A jump due to ;
    CHP_CLAUSE                  # Next clause of predicate
    CHP_TOP                     # First (toplevel) choice
    CHP_CATCH                   # $catch initiated choice
    CHP_DEBUG                   # Enable redo
end

# PORT: pl-incl.h choice
# DIVERGES: a pool record (see above); `parent` is a choice index and `frame` a frame index.
# `value.clause` is the choice's OWN `clause_choice`, created with the record and reused with it —
# where upstream embeds the struct and hands out a pointer to it (user, 2026-10-05). `newChoice`
# resets it. `value.jump.pc` (since V9d, `C_OR`; `value.pc` before 10.1.19) is a field of its own,
# `value_pc`: an index into the code of the frame's clause, where upstream holds an address; set by
# `setJumpChoice!`. `trie_offset` is `value.jump.trie_offset` (TR4: the TrieOffset word a T_TRY_* choice point saves). The union's `foreign` member
# arrives with the non-deterministic built-ins (V9). `prof_node` (VMID1, pl-incl.h:1878) is a node
# pointer as the frame's. `unlinked` (since V9d, `*->`) marks a record `C_SOFTCUT` took out of
# the chain: upstream leaves such a choice point's struct on the local stack, unreachable, until
# `lTop` falls below it; here the record stays in the pool as long, and the mark is what lets the
# pools be CHECKED (below).
"A choice point on the local stack (pl-incl.h `struct choice`)."
mutable struct choice{T}
    base::Int                               # its position (upstream: its address)
    type::choice_type                       # CHP_*
    parent::Int                             # Alternative if I fail (an index; 0 = NULL)
    mark::mark                              # data mark for undo
    frame::Int                              # Frame I am related to (an index)
    prof_node::Int                          # Profiling node (a node pointer; 0 = NULL)
    const value_clause::ClauseChoice{T}     # value.clause — Next candidate clause
    value_pc::Int                           # value.pc — where a CHP_JUMP continues (an index)
    trie_offset::word                       # value.jump.trie_offset — TrieOffset of a T_TRY_* choice (TR4)
    unlinked::Bool                          # (taken out of the chain by C_SOFTCUT: see below)
end

# PORT: pl-incl.h fliFrame
# DIVERGES: a pool record (see above); `parent` is a foreign-frame index. `magic` is not kept: it
# exists under `O_DEBUG` only, and neither counts in `SIZEOF_FLIFRAME`.
"A foreign frame on the local stack (pl-incl.h `struct fliFrame`): the term references above it."
mutable struct fliFrame
    base::Int                               # its position (upstream: its address)
    size::Int                               # # slots on it
    no_free_before::Int                     # No free before this
    parent::Int                             # parent FLI frame (an index; 0 = NULL)
    mark::mark                              # data-stack mark
end

# PORT: pl-incl.h WAKEUP_STATE_WAKEUP
"Wakeup-state flag: the state contains a wakeup (pl-incl.h)."
const WAKEUP_STATE_WAKEUP = UInt32(0x1)
# PORT: pl-incl.h WAKEUP_STATE_EXCEPTION
"Wakeup-state flag: the state contains an exception (pl-incl.h)."
const WAKEUP_STATE_EXCEPTION = UInt32(0x2)
# PORT: pl-incl.h WAKEUP_STATE_SKIP_EXCEPTION
"Wakeup-state flag: do not restore the exception from the state (pl-incl.h)."
const WAKEUP_STATE_SKIP_EXCEPTION = UInt32(0x4)
# PORT: pl-incl.h WAKEUP_KEEP_URGENT_EXCEPTION
"Wakeup-state flag: keep the most urgent exception (pl-incl.h)."
const WAKEUP_KEEP_URGENT_EXCEPTION = UInt32(0x8)

# PORT: pl-incl.h ALERT_SIGNAL
"Alert bit: a signal is pending (pl-incl.h `ALERT_SIGNAL`)."
const ALERT_SIGNAL = Int32(0x001)

# PORT: pl-incl.h ALERT_PROFILE
"Alert bit: the profiler is active (pl-incl.h `ALERT_PROFILE`; VMID1, swipl-devel 18168e629eab)."
const ALERT_PROFILE = Int32(0x004)

# PORT: pl-incl.h ALERT_WAKEUP
# no code yet: the other `ALERT_*` bits (exit requests, …) — nothing here
# sets them; `LD->alerted` carries the signal and the wakeup bits (G1-C), since TX1e the undo bit, since P3 the two limit bits and
# since VMID1 the profile bit.
"Alert bit: the wakeup list is not empty (pl-incl.h `ALERT_WAKEUP`)."
const ALERT_WAKEUP = Int32(0x040)

# PORT: pl-incl.h ALERT_BUFFER
"Alert bit: foreign string buffers are on the stack (pl-incl.h `ALERT_BUFFER`)."
const ALERT_BUFFER = Int32(0x100)

# PORT: pl-incl.h ALERT_UNDO
"Alert bit: undo goals are scheduled (pl-incl.h `ALERT_UNDO`)."
const ALERT_UNDO = Int32(0x200)

# PORT: pl-thread.h ALERT_QUEUE_RD
# (pl-thread.h:212 at the pin; the `type` of `LD->thread.alert`, THR-T1)
"Alert channel type: the thread waits to read a message queue, on its `cond_var` (pl-thread.h `ALERT_QUEUE_RD`)."
const ALERT_QUEUE_RD = 1

# PORT: pl-thread.h ALERT_QUEUE_WR
# (pl-thread.h:213 at the pin; the `type` of `LD->thread.alert`, THR-T1)
"Alert channel type: the thread waits to write a message queue, on its `drain_var` (pl-thread.h `ALERT_QUEUE_WR`)."
const ALERT_QUEUE_WR = 2

# PORT: pl-thread.h ALERT_LOCK_CV
# (pl-thread.h:214-216 at the pin, under `#if STDC_CV_ALERT`; the `type` of `LD->thread.alert`, `thread_wait_signal`)
"Alert channel type: the thread waits for a signal on its alert condition (pl-thread.h `ALERT_LOCK_CV`)."
const ALERT_LOCK_CV = 3

# PORT: pl-incl.h ALERT_EXITREQ
"Alert bit: the thread is asked to exit, `thread.exit_requested` (pl-incl.h `ALERT_EXITREQ`; S13DIVWAM)."
const ALERT_EXITREQ = Int32(0x008)

# PORT: pl-incl.h ALERT_DEPTHLIMIT
"Alert bit: a depth limit is set (pl-incl.h `ALERT_DEPTHLIMIT`; P3, `call_with_depth_limit/3`)."
const ALERT_DEPTHLIMIT = Int32(0x010)

# PORT: pl-incl.h ALERT_INFERENCELIMIT
"Alert bit: an inference limit is set (pl-incl.h `ALERT_INFERENCELIMIT`; P3, `call_with_inference_limit/3`)."
const ALERT_INFERENCELIMIT = Int32(0x020)

# PORT: pl-incl.h ALERT_COVERAGE
# (COV1: set by `updateAlerted` while `ld.coverage.active != 0`; the VM's hooks that read it are piece B of the step.)
"Alert bit: the coverage collection is active (pl-incl.h `ALERT_COVERAGE`; COV1)."
const ALERT_COVERAGE = Int32(0x400)

# PORT: pl-incl.h CALL_PORT
"Port mask: the call port (pl-incl.h `CALL_PORT`; `Coverage()` and the debugger)."
const CALL_PORT = Int(0x001)
# PORT: pl-incl.h EXIT_PORT
"Port mask: the exit port (pl-incl.h `EXIT_PORT`)."
const EXIT_PORT = Int(0x002)
# PORT: pl-incl.h UNIFY_PORT
"Port mask: the unify port, after the head unification (pl-incl.h `UNIFY_PORT`)."
const UNIFY_PORT = Int(0x010)

# PORT: pl-incl.h DEPTH_NO_LIMIT
"The depth limit that never fires (pl-incl.h `DEPTH_NO_LIMIT`)."
const DEPTH_NO_LIMIT = typemax(UInt)                        # ((size_t)-1)

# PORT: pl-incl.h INFERENCE_NO_LIMIT
"The inference limit that never fires (pl-incl.h `INFERENCE_NO_LIMIT`: INT64_MAX)."
const INFERENCE_NO_LIMIT = typemax(Int)

# PORT: pl-incl.h wakeup_state
# DIVERGES: an immutable value `saveWakeup` returns, where upstream fills the caller's struct;
# `outofstack` is `LD->outofstack` (G1-C: the stack's name or `nothing`) as a one-byte CODE (`_stack_code`), so that
# the struct is bits-only: with a `Symbol` field `saveWakeup`'s value was a heap object, one allocation per call
# (G1 chunk 8a; findall/3's and bagof/3's cleanup calls it once, the pins of test_zero_exports.jl).
"What `saveWakeup` set aside (pl-incl.h `wakeup_state`): its foreign frame, `outofstack`, the flags."
struct wakeup_state
    fid::Int                                # foreign frame reference
    outofstack::UInt8                       # Stack we are out of, as `_stack_code` (0: none)
    flags::UInt32                           # WAKEUP_STATE_*
end

"`LD->outofstack` (`nothing` or the stack's name: `:local`, `:global`, `:trail`, `:stack` for `GD->combined_stack`) as the byte `wakeup_state` keeps."
function _stack_code(stack::Union{Nothing, Symbol})::UInt8
    stack === nothing && return 0x00
    stack === :local && return 0x01
    stack === :global && return 0x02
    stack === :trail && return 0x03
    stack === :stack && return 0x04
    error("_stack_code: no such stack: ", stack)
end

"The inverse of [`_stack_code`](@ref)."
function _stack_name(code::UInt8)::Union{Nothing, Symbol}
    code == 0x00 && return nothing
    code == 0x01 && return :local
    code == 0x02 && return :global
    code == 0x03 && return :trail
    code == 0x04 && return :stack
    error("_stack_name: no such stack code: ", code)
end

# The VM's argument pointer — upstream's `Word ARGP` register (pl-wam.c), which points at "the
# next cell" — as ONE concrete immutable value in its two forms (user, 2026-10-05), so the register,
# the argument stack and a query's saved registers have one type:
#   * ARGP_SLOT — a position on the local stack (`pos`): a frame's argument slot, or above `lTop`;
#   * ARGP_GLOBAL — a position on the global stack (`pos`), since L1c: an argument cell of a compound
#     there — written in write mode, read in read mode (`argTermP`) — as upstream's.
# `term` is read by neither form (any term, `ld.placeholder`): it carried the third form, a read-mode
# cursor into a TERM, which went with the keyed variables (L1f f3; its form number, 0x01, is unused).
"The VM's argument pointer (upstream's `Word ARGP`): a slot, or a cell of the global stack."
struct argp_t{T}
    form::UInt8
    pos::Int
    term::T
end
"`argp_t` form: a position on the local stack."
const ARGP_SLOT = 0x00
"`argp_t` form: cell `pos` of the global stack (L1c)."
const ARGP_GLOBAL = 0x02

# An argument-stack entry. Upstream pushes `(ARGP+1)|UMODE` — the mode in the pointer's low bit
# (vmi:777, 873-875).
"An argument-stack entry: the `ARGP` to resume at, and whether that is in write mode."
struct argstack_entry{T}
    argp::argp_t{T}
    uwrite::Bool
end

# PORT: pl-incl.h StackMagic
"A magic number in upstream's stack-magic family (pl-incl.h)."
StackMagic(n::Int)::UInt = UInt(n) | UInt(0x98765000)
# PORT: pl-incl.h QID_MAGIC
"The magic of an open query frame (pl-incl.h)."
const QID_MAGIC = StackMagic(1)
# PORT: pl-incl.h QID_CMAGIC
"The magic of a closed query frame (pl-incl.h)."
const QID_CMAGIC = StackMagic(2)

# `sizeof(struct queryFrame)` in words (the default build), and where its members lie, from its base:
# confirmed against upstream's headers and live in libswipl 10.1.16 (V4a research): the CHP_TOP
# choice point at 21, `saved_environment` 30, the top frame 31, the query's frame 39, its
# arguments from 47.
"`sizeof(struct queryFrame)` in words: the positions a query frame spans before its arguments."
const SIZEOF_QUERYFRAME = 47
"Where a query frame's CHP_TOP choice point lies, from its base (`offsetof(…, choice)` in words)."
const QF_CHOICE = 21
"Where a query frame's `saved_environment` lies, from its base."
const QF_SAVED_ENVIRONMENT = 30
"Where a query frame's top frame lies, from its base."
const QF_TOP_FRAME = 31
"Where a query frame's own frame lies, from its base."
const QF_FRAME = 39

# PORT: pl-incl.h QF_PARENT_ENV_OFFSET
"The words from `saved_environment` to the top frame: `parentFrame` of a top frame reads there (pl-incl.h)."
const QF_PARENT_ENV_OFFSET = QF_TOP_FRAME - QF_SAVED_ENVIRONMENT

# PORT: pl-incl.h except_class
"How urgent an exception is (pl-incl.h `except_class`): a raise replaces a pending ball of a lower class only."
@enum except_class::UInt8 begin
    EXCEPT_NONE = 0                 # no exception
    EXCEPT_OTHER                    # any other exception
    EXCEPT_ERROR                    # ISO error(Formal,Context)
    EXCEPT_RESOURCE                 # ISO error(resource_error(_), _)
    EXCEPT_TIMEOUT                  # time_limit_exceeded
    EXCEPT_UNWIND                   # unwind(Term)
    EXCEPT_ABORT                    # unwind(abort)
    EXCEPT_THREAD_EXIT              # unwind(thread_exit(Term))
    EXCEPT_HALT                     # unwind(halt(Code)
end

# PORT: pl-builtin.h FRG_FIRST_CALL
"Foreign control: the initial call (pl-builtin.h `frg_code`)."
const FRG_FIRST_CALL = 0
# PORT: pl-builtin.h FRG_CUTTED
"Foreign control: the context was cut (pl-builtin.h `frg_code`)."
const FRG_CUTTED = 1
# PORT: pl-builtin.h FRG_REDO
"Foreign control: a normal redo (pl-builtin.h `frg_code`)."
const FRG_REDO = 2
# PORT: pl-builtin.h FRG_RESUME
"Foreign control: resume from a yield (pl-builtin.h `frg_code`)."
const FRG_RESUME = 3

# PORT: pl-builtin.h foreign_context
# DIVERGES: no `engine` — a built-in is passed `ld` (decision 5's signature), so the field that is
# upstream's way to it has no use; `predicate` is `nothing` until a call sets it. Upstream's lives in
# the run loop's C-stack register file (`FNDET_CONTEXT`); here it is a field of the QUERY record,
# which is pooled, so a call allocates none (nested queries each own one, as each C frame does).
"The control argument of a foreign predicate (pl-builtin.h `struct foreign_context`; `control_t`)."
mutable struct foreign_context{T}
    control::Int                                    # FRG_* action
    context::UInt                                   # context value
    predicate::Union{Nothing, definition{T}}        # called Prolog predicate
end
# PORT: SWI-Prolog.h control_t
"The control argument a foreign predicate receives (SWI-Prolog.h `control_t`)."
const control_t{T} = foreign_context{T}

# PORT: pl-builtin.h FRG_REDO_MASK
"The low bits of a redo context word that say what it holds (pl-builtin.h)."
const FRG_REDO_MASK = UInt(0x03)
# PORT: pl-builtin.h FRG_REDO_BITS
"How many low bits of a redo context word are its tag (pl-builtin.h)."
const FRG_REDO_BITS = 2
# PORT: pl-builtin.h REDO_PTR
"Redo context tag: the built-in returned an address (pl-builtin.h) — here a state's pool index."
const REDO_PTR = UInt(0x00)
# PORT: pl-builtin.h YIELD_PTR
"Redo context tag: the built-in yielded an address (pl-builtin.h; `foreign_resume`, src/pl-wam.jl) — here a state's pool index."
const YIELD_PTR = UInt(0x01)
# PORT: pl-builtin.h REDO_INT
"Redo context tag: the built-in returned an integer (pl-builtin.h)."
const REDO_INT = UInt(0x02)

# ORIGINAL (NF1, design D3; audit D-0136 Q2) — upstream's `REDO_PTR` is the address of a state the
# built-in `malloc`s (`allocForeignState`); Julia cannot keep an object in a word. A built-in that keeps
# a heap state has a typed pool of its own in the local data: its records are made once and reused,
# so a redo allocates nothing and reads its state with no dynamic dispatch. The redo context word
# holds the record's index `i ≥ 1` as upstream's encoding holds the address: `i << FRG_REDO_BITS`.
"The states of one kind of non-deterministic built-in: the records, the free ones, how many are live."
mutable struct foreign_state_pool{S}
    states::Vector{S}
    free::Vector{Int}
    live::Int
end
foreign_state_pool{S}() where {S} = foreign_state_pool{S}(S[], Int[], 0)

# PORT: pl-incl.h queryFrame
# DIVERGES: a pool record (see above). Its embedded `choice`, `top_frame` and `frame` are records in
# their own pools at `base + QF_CHOICE`, `+ QF_TOP_FRAME` and `+ QF_FRAME`, held here by index, as
# are `parent`, `saved_bfr` and `saved_environment`; `saved_ltop` and `next_environment` are positions
# (`next_environment` is a local-stack top, as upstream's: `I_DEPART` stores `lTop` there; 0 = NULL),
# `exception` a term reference, `foreign_frame` a foreign-frame handle. `aSave` is the argument
# stack's height. `registers.pc`
# is a `Code`. `yield.term` is `yield_term`, a term reference (0 = none; an engine's I_YIELD sets it
# (S13YLD); the foreign-yield sentinels `YIELD_TERM_FOREIGN` and `YIELD_TERM_DEBUG` are constants of src/pl-wam.jl) and
# `yield.wstate` is `yield_wstate` (SMALLGAP5, the debugger's yield). Not kept, but counted in `SIZEOF_QUERYFRAME`: `qid` (the query is identified by its position,
# decision 1).
# `data` is the `data` array of upstream's `queryRef` (the qid's own record, made fresh by each `PL_open_query`): here the pool
# record keeps it and `PL_open_query` clears it.
"A query on the local stack (pl-incl.h `struct queryFrame`)."
mutable struct queryFrame{T}
    base::Int                       # its position (upstream: its address)
    magic::UInt                     # Magic code for security
    registers_fr::Int               # registers.fr (an index; 0 = NULL)
    registers_argp::argp_t{T}       # registers.argp
    registers_pc::Code{T}           # registers.pc
    next_environment::Int           # See D_BREAK and get_vmi_state() (a position; 0 = NULL)
    exception::Int                  # Exception term (a term reference; 0 = none)
    yield_term::Int                 # yield.term: Handle to exchange data (a term reference; 0 = none)
    foreign_frame::Int              # Frame after PL_next_solution() (a handle; 0 = none)
    flags::UInt32
    solutions::Int                  # # of solutions produced
    aSave::Int                      # saved argument-stack
    saved_bfr::Int                  # Saved choice-point (an index)
    saved_ltop::Int                 # Saved lTop
    parent::Int                     # Parent queryFrame (an index)
    choice::Int                     # First (dummy) choice-point (an index)
    saved_environment::Int          # Parent local-frame (an index)
    top_frame::Int                  # The (dummy) top local frame (an index)
    frame::Int                      # The initial frame (an index)
    saved_depth_limit::UInt         # LD->depth_info.limit a PL_Q_NODEBUG query replaced (P3)
    saved_depth_reached::UInt       # LD->depth_info.reached (P3)
    debugSave::Bool                 # debugstatus.debugging a PL_Q_NODEBUG query replaced (S13DL)
    flags_saved::UInt64             # the run-mode bits its flag mask had (S13DP)
    fndet_context::foreign_context{T}   # (the run loop's FNDET_CONTEXT; see foreign_context)
    data::Vector{Ptr{Cvoid}}        # queryRef.data: user data (`void *`), `PL_MAX_QUERY_DATA` slots (`PL_set_query_data`)
    yield_wstate::wakeup_state      # yield.wstate: what the debugger's yield set aside (SMALLGAP5; `debug_yield`)
end

# PORT: pl-incl.h argFrameP
# DIVERGES: on the frame's base position, where upstream's takes the frame's address — the same
# arithmetic. A position upstream casts to a frame (`argFrameP(lTop, 0)`) is passed as is.
"The position of argument `n` of the frame at position `f` (pl-incl.h)."
argFrameP(f::Int, n::Int)::Int = f + ARGOFFSET + n

# PORT: pl-incl.h varFrameP
"The position at frame offset `n` of the frame at position `f` (pl-incl.h)."
varFrameP(f::Int, n::Int)::Int = f + n

# PORT: pl-incl.h refFliP
"The position of term reference `n` of the foreign frame at position `f` (pl-incl.h)."
refFliP(f::Int, n::Int)::Int = f + SIZEOF_FLIFRAME + n

# PORT: pl-incl.h isFrame
"Whether `fr`'s flags carry the frame magic (pl-incl.h)."
isFrame(fr::localFrame)::Bool = (fr.flags & FR_MAGIC_MASK) == FR_MAGIC
# PORT: pl-incl.h killFrame
"Mark frame `fr` dead: clear the magic bits that do not survive (pl-incl.h)."
killFrame(fr::localFrame)::Nothing =
    (fr.flags &= ~(FR_MAGIC_MASK & ~FR_MAGIC_MASK2); nothing)

# PORT: pl-incl.h generationFrame
"The database generation frame `fr` runs in (pl-incl.h)."
generationFrame(fr::localFrame)::gen_t = fr.generation

# PORT: pl-incl.h levelFrame
"The recursion level of frame `fr` (pl-incl.h)."
levelFrame(fr::localFrame)::UInt32 = fr.level

# PORT: pl-incl.h setLevelFrame
"Set the recursion level of frame `fr` (pl-incl.h)."
function setLevelFrame(fr::localFrame, l::UInt32)::Nothing
    fr.level = l
    return nothing
end

# PORT: pl-incl.h setNextFrameFlags
"Frame `next` is a child of `fr`: one level deeper, `fr`'s flags but `FR_CLEAR_FLAGS` (pl-incl.h)."
function setNextFrameFlags(next::localFrame, fr::localFrame)::Nothing
    next.level = fr.level + UInt32(1)
    next.flags = fr.flags & ~FR_CLEAR_FLAGS
    return nothing
end

# PORT: pl-incl.h lcoSetNextFrameFlags2
"As `setNextFrameFlags`, keeping the flags a last call keeps (pl-incl.h)."
function lcoSetNextFrameFlags2(next::localFrame, fr::localFrame)::Nothing
    next.level = fr.level + UInt32(1)
    next.flags = fr.flags & ~(FR_LCO_CLEAR | FR_CLEAR_ALWAYS)
    return nothing
end

# PORT: pl-incl.h lcoSetNextFrameFlags
"Frame `fr` is reused for its last call (pl-incl.h)."
lcoSetNextFrameFlags(fr::localFrame)::Nothing = lcoSetNextFrameFlags2(fr, fr)

# PORT: pl-incl.h tcallSetNextFrameFlags
"Frame `fr` is reused in place by `I_TCALL` (pl-incl.h)."
function tcallSetNextFrameFlags(fr::localFrame)::Nothing
    fr.level = fr.level + UInt32(1)
    fr.flags = fr.flags & ~(FR_LCO_CLEAR | FR_DETGUARD_SET)
    return nothing
end

# PORT: pl-incl.h setFramePredicate
"Frame `fr` runs predicate `def` (pl-incl.h)."
function setFramePredicate(fr::localFrame{T}, def::Definition{T})::Nothing where {T}
    fr.predicate = def
    return nothing
end

# ── clause garbage collection: dirty predicates and predicate access (pl-incl.h) ────────────────
# PORT: pl-incl.h GLOBALLY_VISIBLE_CLAUSE
"True when clause `cl` is visible in generation `gen`, ignoring transactions (pl-incl.h)."
GLOBALLY_VISIBLE_CLAUSE(cl::clause, gen::gen_t)::Bool =
    cl.generation_created <= gen && cl.generation_erased > gen

# PORT: pl-incl.h PROC_DIRTY_GENS
"How many access generations a dirty predicate records before it keeps an interval (pl-incl.h)."
const PROC_DIRTY_GENS = 10
# PORT: pl-incl.h DDI_MARKING
"Dirty-definition flag: clause GC is actively using the record (pl-incl.h)."
const DDI_MARKING = UInt16(0x0001)
# PORT: pl-incl.h DDI_INTERVALS
"Dirty-definition flag: the record collects an interval, not single generations (pl-incl.h)."
const DDI_INTERVALS = UInt16(0x0002)

# PORT: pl-incl.h dirty_def_info
# DIVERGES: `access` is a vector of PROC_DIRTY_GENS generations rather than an inline array.
"""
A predicate with erased clauses, and the generations it is accessed in while clause GC runs
(pl-incl.h `struct dirty_def_info`).
"""
mutable struct dirty_def_info{T}
    count::UInt16                       # # captured generations
    flags::UInt16                       # DDI_*
    predicate::Definition{T}            # The dirty predicate
    access::Vector{gen_t}               # Accessed generations
end

# PORT: pl-incl.h definition_ref
"A predicate referenced at a generation by an ongoing enumeration (pl-incl.h `definition_ref`)."
struct definition_ref{T}
    predicate::Union{Nothing, Definition{T}}    # Referenced definition (NULL: a cleared entry)
    generation::gen_t                   # at generation
end

# PORT: pl-incl.h definition_refs
# DIVERGES: block `k` (from 0, `blocks[k + 1]`) holds the entries `2^k .. 2^(k+1)-1` from its own index 1 (upstream stores the block's
# address less its size). `preallocated[7]` is the first three blocks, made with the record. `top` is atomic: the owner stores it with
# release order after the entry and its block, so another thread that reads it finds both.
"""
The predicates the ongoing enumerations of an engine reference (pl-incl.h `definition_refs`): a stack in blocks of doubling size.
A block never moves once it is made, so the clause GC of another thread reads the stack while the owner pushes and pops.
"""
mutable struct definition_refs{T}
    const blocks::Vector{Union{Nothing, Vector{definition_ref{T}}}}     # never resized
    @atomic top::Int
end
function definition_refs{T}() where {T}
    blocks = Vector{Union{Nothing, Vector{definition_ref{T}}}}(nothing, MAX_BLOCKS)
    for k in 0:2                                            # INIT_DYN_ARRAY(refs)
        blocks[k + 1] = _definition_ref_block(T, k)
    end
    return definition_refs{T}(blocks, 0)
end

# ORIGINAL: `memset(newblock, 0, bs*sizeof(definition_ref))`.
"A new block `k` of `definition_refs`: `2^k` cleared entries."
_definition_ref_block(::Type{T}, k::Int) where {T} =
    fill(definition_ref{T}(nothing, gen_t(0)), 1 << k)

# ORIGINAL: the count of the references, for the assertions and the tests (upstream reads `refs->top`).
Base.length(refs::definition_refs)::Int = @atomic :acquire refs.top
Base.isempty(refs::definition_refs)::Bool = length(refs) == 0

# ── the type tests on a term (pl-data.h) ─────────────────────────────────────────────────────────
# Upstream's tests read a word's TAG; here they read the term interface's kinds (invariant 8: never
# a Julia type). Each takes a DEREFERENCED term, as upstream's take a word. A kernel-only grounded
# value (`NUM_OTHER`) is a non-text blob, as it sorts (`OTHER_BLOB_RANK`): atomic, and no other
# type; a compound with a non-symbol head (`$expr/n`) is a compound.

# PORT: pl-data.h canBind
# DIVERGES: no attributed variables, so an unbound variable is all that can bind.
"Whether `t` can be bound (pl-data.h `canBind`): an unbound variable."
canBind(t)::Bool = kind(t) === VAR

# PORT: pl-data.h isAtom
# DIVERGES: an atom is a symbol — text or reserved (`[]`) — or a kernel-only value (`NUM_OTHER`), a
# non-text blob, which SWI holds as an atom (`H_ATOM` compiles it so: see `addLiteral!`).
"Whether `t` is an atom (pl-data.h `isAtom`): a symbol, or a non-text blob."
isAtom(t)::Bool = kind(t) === SYM || number_kind(t) === NUM_OTHER

# PORT: pl-data.h isTaggedInt
# DIVERGES: no words: an `Int64` within the tagged range is what a tagged word holds; a larger one is
# an indirect, a big integer.
"Whether `t` is an integer held in a tagged word (pl-data.h `isTaggedInt`): the tagged range."
isTaggedInt(t)::Bool =
    number_kind(t) === NUM_INTEGER && integer_is_int64(t) &&
    PLMINTAGGEDINT <= int64_value(t) <= PLMAXTAGGEDINT

# PORT: pl-data.h isTextAtom
"Whether `t` is a text atom (pl-data.h `isTextAtom`): a symbol, not a reserved one such as `[]`, not a blob."
isTextAtom(t)::Bool = kind(t) === SYM && !is_reserved_symbol(t) && !is_blob(t)

# PORT: pl-data.h isCallableAtom
"Whether `t` is an atom a goal can be named by (pl-data.h `isCallableAtom`): a text atom, or `[]`."
isCallableAtom(t)::Bool = isTextAtom(t) || is_nil(t)

# PORT: pl-data.h isRational
"Whether `t` is a rational number (pl-data.h `isRational`): an integer or a rational."
isRational(t)::Bool = (k=number_kind(t); k === NUM_INTEGER || k === NUM_RATIONAL)

# PORT: pl-data.h isFloat
"Whether `t` is a float (pl-data.h `isFloat`)."
isFloat(t)::Bool = number_kind(t) === NUM_FLOAT

# PORT: pl-data.h isString
"Whether `t` is a string (pl-data.h `isString`)."
isString(t)::Bool = number_kind(t) === NUM_STRING

# PORT: pl-data.h isTerm
"Whether `t` is a compound term (pl-data.h `isTerm`)."
isTerm(t)::Bool = kind(t) === EXPR

# PORT: pl-data.h isInteger
"Whether `t` is an integer of any size (pl-data.h `isInteger`, `O_BIGNUM`: not a rational)."
isInteger(t)::Bool = number_kind(t) === NUM_INTEGER

# PORT: pl-data.h isNumber
"Whether `t` is a number (pl-data.h `isNumber`): a rational or a float."
isNumber(t)::Bool = isRational(t) || isFloat(t)

# PORT: pl-data.h isAtomic
"Whether `t` is atomic (pl-data.h `isAtomic`): neither a variable nor a compound."
isAtomic(t)::Bool = !canBind(t) && !isTerm(t)

# ── arithmetic (pl-incl.h), V6c ──────────────────────────────────────────────────────────────────
# PORT: pl-incl.h numtype
"The number types (pl-incl.h `numtype`), a TOTAL order: promotion goes up it."
@enum numtype::UInt8 begin
    V_INTEGER                       # integer (64-bit) value
    V_MPZ                           # mpz_t
    V_MPQ                           # mpq_t
    V_FLOAT                         # Floating point number (double)
end

# PORT: pl-incl.h number
# DIVERGES: one field per member of upstream's union — a Julia `Union` field would box the
# integer — so a member not in use keeps a value nobody reads. Pooled in the local data
# (src/pl-arith.jl), where upstream's are C locals.
"A number being computed with (pl-incl.h `number`): its type and its value."
mutable struct number
    type::numtype                   # type of number
    i::Int64                        # value as integer
    f::Float64                      # value as a floating point number
    mpz::BigInt                     # GMP integer
    mpq::Rational{BigInt}           # GMP rational
end
number() = number(V_INTEGER, 0, 0.0, BigInt(0), Rational{BigInt}(0))

# PORT: pl-arith.c between_state
# DIVERGES: a record in the local data's pool (`foreign_state_pool`), where upstream's is `malloc`'d.
"between/3's state between answers (pl-arith.c `between_state`): the last answer, the bound, `inf`."
mutable struct between_state
    low::number
    high::number
    hinf::Bool
end
between_state() = between_state(number(), number(), false)

# PORT: pl-proc.c retract_context
# DIVERGES: a record in the local data's pool (`foreign_state_pool`, `ld.retract_contexts`), where upstream's
# is `malloc`'d (`alloc_retract_context`); the first call's C-stack buffer is the local data's scratch record
# (`ld.retract_ctxbuf`). `def` is `nothing` only in a record never used.
"retract/1's state between answers (pl-proc.c `retract_context`): the predicate, where its clause search resumes, `RETRACT_*` flags."
mutable struct retract_context{T}
    def::Union{Nothing, Definition{T}}
    chp::ClauseChoice{T}
    flags::Int                              # RETRACT_* (SYNC: 11.1.0 2fbf7f01d)
end
retract_context{T}() where {T} = retract_context{T}(nothing, ClauseChoice{T}(), 0)

# PORT: pl-proc.c RETRACT_ALLOCATED
"Flag of a `retract_context`: by `alloc_retract_context!` (pl-proc.c)."
const RETRACT_ALLOCATED = 0x1
# PORT: pl-proc.c RETRACT_MOVED
"Flag of a `retract_context`: a second access object, see `retract_move_generation` (pl-proc.c)."
const RETRACT_MOVED = 0x2

# PORT: pl-op.c op_enum
# DIVERGES: a record in the local data's pool (`foreign_state_pool`, `ld.op_enums`), where upstream's is
# `allocHeapOrHalt`'d and its `buffer` an `initBuffer`'d malloc buffer: here a vector of upstream's `opdef`s
# (`(name, type, priority)`), emptied (not freed) when the state goes back to the pool.
"current_op/3's and `\$local_op/3`'s state between answers (pl-op.c `op_enum`): the matching operators and the next to try."
mutable struct op_enum{T}
    buffer::Vector{Tuple{T, UInt8, Int16}}
    index::Int
end
op_enum{T}() where {T} = op_enum{T}(Tuple{T, UInt8, Int16}[], 0)

# PORT: pl-op.c op_names as op_name_set
# SYNC: 11.1.0 ed5a27d60
# DIVERGES (representation only): upstream's is a static array of the process, one for its one `GD`; here a field of `PL_global_data`, as
# the operator tables it answers for. The words are an `AtomicMemory`: upstream sets a bit with `ATOMIC_OR`, and Julia wants the declaration.
"Bit set of atoms that are or have been an operator in any module (pl-op.c `op_names`); see `maybeOperatorName`."
struct op_name_set
    words::AtomicMemory{UInt32}                         # [OP_NAME_BITS/OP_NAME_WBITS]
end
"The empty set (upstream: static data, zero)."
function op_name_set()
    words = AtomicMemory{UInt32}(undef, OP_NAME_BITS ÷ OP_NAME_WBITS)
    for i in 1:length(words)
        @atomic :monotonic words[i] = UInt32(0)
    end
    return op_name_set(words)
end

# ORIGINAL: `deepcopy` has no method for an `AtomicMemory` (as for `atom_array`, src/pl-atom.jl). The keys of the copy's operator tables
# are the source's, so its bits are too.
function Base.deepcopy_internal(x::op_name_set, stay::IdDict)
    haskey(stay, x) && return stay[x]::op_name_set
    y = op_name_set()
    stay[x] = y
    for i in 1:length(x.words)
        @atomic :monotonic y.words[i] = @atomic x.words[i]
    end
    return y
end

# ── text processing (pl-incl.h), R1d ─────────────────────────────────────────────────────────────
# PORT: pl-incl.h CVT_status
"How a text conversion of a list went (pl-incl.h `CVT_status`)."
@enum CVT_status::UInt8 begin
    CVT_ok = 0                      # Conversion ok
    CVT_wide                        # Conversion needs wide characters
    CVT_partial                     # Input list is partial
    CVT_nolist                      # Input list is not a list
    CVT_nocode                      # List contains a non-code
    CVT_nochar                      # List contains a non-char
    CVT_representation              # List contains non-reprentable code
end

# PORT: pl-incl.h CVT_result
# DIVERGES: the culprit is the global POSITION of the element's cell (0: none yet), where upstream
# holds its word; a term reference takes it as `linkValI` reads a cell (`_slot_from_cell!`, f3b-5a).
"A list's text conversion: its status, and the cell of the element that stopped it (pl-incl.h)."
mutable struct CVT_result
    status::CVT_status
    culprit::Int                    # for CVT_nocode/CVT_nochar
end

# ── recorded terms (pl-incl.h) and the bags of findall/3 (pl-bag.c), since V9g-b ─────────────────
# ── the recorded database (pl-incl.h), since R2's D2 ─────────────────────────────────────────────
# PORT: pl-incl.h RL_DIRTY
"A record list has erased records still linked (pl-incl.h `RL_DIRTY`): `cleanRecordList` when no `recorded/3` runs over it."
const RL_DIRTY = UInt32(0x0001)
# PORT: pl-incl.h R_ERASED
"A record is erased (pl-incl.h `R_ERASED`)."
const R_ERASED = UInt32(0x0001)
# PORT: pl-incl.h R_EXTERNAL
"A record holds the text of its atoms, not their words (pl-incl.h `R_EXTERNAL`)."
const R_EXTERNAL = UInt32(0x0002)
# PORT: pl-incl.h R_DUPLICATE
"A record may have several holders, `PL_duplicate_record` (pl-incl.h `R_DUPLICATE`)."
const R_DUPLICATE = UInt32(0x0004)
# PORT: pl-incl.h R_DBREF
"A record has a database reference, a `record` blob (pl-incl.h `R_DBREF`)."
const R_DBREF = UInt32(0x0010)
# PORT: pl-incl.h R_NOLOCK
# DIVERGES: `unallocRecordList` sets it on the reference's `flags` (the kernel's `record` is immutable), which `freeRecordRef` reads.
"A record's atoms are not locked: `freeRecord` unregisters none (pl-incl.h `R_NOLOCK`)."
const R_NOLOCK = UInt32(0x0008)

# PORT: pl-rec.h record_az as RECORDA
# DIVERGES: Int constants (the repo's precedent, `DB_REF_CLAUSE`: an `@enum` would need a `_enum_hash` entry
# in the static-analysis manifest for two values).
"`PL_record_az`: add the record at the front of its key's list (pl-rec.h `RECORDA`)."
const RECORDA = 0
"`PL_record_az`: add the record at the end of its key's list (pl-rec.h `RECORDZ`)."
const RECORDZ = 1

# PORT: pl-incl.h recordRef
# DIVERGES: `flags` holds the RECORD's `R_ERASED`, `R_DBREF` and `R_NOLOCK` (upstream: `record->flags`; the kernel's
# `record` is immutable and only the recorded database's records carry these three); `record` is `nothing`
# after `freeRecordRef` (upstream: NULL when a blob still names the reference, else the reference is freed:
# Julia's GC frees what nothing names); `serial` the reference's number in `gd.record_refs`, the payload of
# its `record` blob (0: none yet; src/pl-dbref.jl). L is the list's type — `recordList{T}` — a parameter
# only to break the struct cycle (as `clause`'s D).
"A recorded term in its key's list (pl-incl.h `struct recordRef`): see src/pl-rec.jl."
mutable struct recordRef{T, L}
    list::L                                             # list I belong to
    next::Union{Nothing, recordRef{T, L}}               # next in list
    prev::Union{Nothing, recordRef{T, L}}               # previous in list
    record::Union{Nothing, record{T}}                   # the record itself
    flags::UInt32                                       # (record->flags: R_ERASED, R_DBREF, R_NOLOCK)
    serial::Int                                         # (the blob's payload, 0: none)
    # (allocHeapOrHalt in PL_record_az: `list` is set once the key's list is found, src/pl-rec.jl)
    function recordRef{T, L}(rec::record{T}) where {T, L}
        r = new{T, L}()
        r.next = nothing
        r.prev = nothing
        r.record = rec                                  # r->record = copy
        r.flags = UInt32(0)
        r.serial = 0
        return r
    end
end

# PORT: pl-incl.h recordList
# DIVERGES: no `next` (upstream's list of lists is unused since the hash table, `GD->recorded_db`); the key
# is the WORD (an atom, a tagged integer or a functor word, `getKeyEx`), as upstream's.
"The records of one key (pl-incl.h `struct recordList`): a doubly linked list, `references` the `recorded/3` calls running over it."
mutable struct recordList{T}
    firstRecord::Union{Nothing, recordRef{T, recordList{T}}}    # first record associated with key
    lastRecord::Union{Nothing, recordRef{T, recordList{T}}}     # last record associated with key
    const key::word                                             # key of record
    flags::UInt32                                               # RL_DIRTY
    references::Int                                             # choicepoints reference count
end
"`RecordList` (pl-incl.h): a pointer to a `recordList`."
const RecordList{T} = recordList{T}
"`RecordRef` (pl-incl.h): a pointer to a `recordRef`."
const RecordRef{T} = recordRef{T, recordList{T}}

# PORT: pl-rec.c recorded_state
# DIVERGES: a record of the local data's pool (`ld.recorded_states`, `foreign_state_pool`, design D3 of NF1),
# from the FIRST call on (upstream: on the C stack, copied to the heap by `save_state`); `e` walks
# `gd.record_names` (S13ORDER2), `nothing` when the key is bound (`e == NULL`).
"`recorded/3`'s state (pl-rec.c `recorded_state`): the key enumeration, the current record, whether it is saved."
mutable struct recorded_state{T}
    e::Union{Nothing, TableEnum{Nothing, Nothing}}      # enumerating over keys
    r::Union{Nothing, RecordRef{T}}                     # current record
    saved::Bool
end
recorded_state{T}() where {T} = recorded_state{T}(nothing, nothing, false)

# PORT: pl-proc.c TableEnum as cur_pred_enum
# DIVERGES: a record of the local data's pool (`ld.cur_pred_enums`, `foreign_state_pool`, design D3 of NF1), its index the
# `REDO_PTR` context; `keys` are the keys of the module's procedure table at the first call, in its order (upstream's hash
# order), each looked up again when its turn comes; `next` is the next index into `keys` (upstream's `TableEnum`).
"`'\$c_current_predicate'/2`'s state between answers: the procedure keys of the module and the place to resume at."
mutable struct cur_pred_enum
    keys::Vector{Tuple{UInt64, Int}}                    # the procedure table's keys (name key, arity)
    next::Int                                           # the next place in `keys`
end
cur_pred_enum() = cur_pred_enum(Tuple{UInt64, Int}[], 1)

# PORT: pl-proc.c cur_enum
# DIVERGES: a record of the local data's pool (`ld.cur_enums`, `foreign_state_pool`), its index the `REDO_PTR` context, where
# upstream's is `malloc`ed after being built on the C stack. `functor` is `has_functor` with `name` and `arity` (`name`
# `nothing`: NULL_ATOM, `arity` -1: any); `module_` and `super` are indices into the database's module table (0: NULL);
# `epred` is `epred_keys` and `epred_next` (as `cur_pred_enum`, 0 keys with `has_epred` false: NULL); `emod` is the index of a
# record of `ld.module_enums` (0: NULL). A pool record is REUSED: every field is set again by the first call.
"The state of `current_predicate/1` between answers (pl-proc.c `cur_enum`)."
mutable struct cur_enum{T}
    has_functor::Bool                                   # functor != 0
    name::Union{Nothing, T}                             # name: the name of the target predicate
    arity::Int                                          # arity: of the target predicate (-1: any)
    mref::Union{Nothing, module_t{T}}                   # mref: Counted reference; see module GC (SYNC: 11.1.0 77c3148da)
    module_::Int                                        # module: the module to search in (an index; 0: NULL)
    super::Int                                          # super: walking along the super-chain (an index; 0: NULL)
    has_epred::Bool                                     # epred != NULL
    epred_keys::Vector{Tuple{UInt64, Int}}              # epred: the procedure table's keys
    epred_next::Int                                     # epred: the next place in `epred_keys`
    emod::Int                                           # emod: the module enumeration (`ld.module_enums` index; 0: NULL)
end
cur_enum{T}() where {T} =
    cur_enum{T}(false, nothing, -1, nothing, 0, 0, false, Tuple{UInt64, Int}[], 1, 0)

# PORT: pl-bag.c findall_bag
# DIVERGES: the bags are a vector (the local data's `bags`, upstream's `bag_stack`), so a bag's
# `parent` is the element below it; `answers` is a vector of records (upstream's segmented stack).
# NOT KEPT: `records` (the memory pool the records are allocated from: Julia's GC), `answer_buf` (the
# segmented stack's first segment).
"One findall/3 in progress (pl-bag.c `struct findall_bag`): the answers recorded so far."
mutable struct findall_bag{T}
    magic::Int                          # FINDALL_MAGIC
    suspended::Bool                     # Used for findnsols/4
    suspended_solutions::Int            # Already handed out solutions
    solutions::Int                      # count # solutions
    gsize::Int                          # required size on stack
    answers::Vector{record{T}}          # list of answers
end

# ── the Prolog-flag table (R2 F1a; design evidence/r2/design/flags_rest.md D2, D3) ────────────────
# The types and constants of the flag table that the data structs of src/pl-global.jl name, so they must
# be defined before it (the functions are src/os/pl-prologflag.jl's). `FT_*` and `PLFLAG_*` are pl-incl.h's,
# the `FF_*` flags SWI-Prolog.h's and os/pl-prologflag.h's, `oneof` and `prolog_flag` os/pl-prologflag.h's,
# `prolog_flag_enum` os/pl-prologflag.c's. THE MASK: upstream's `LD->prolog_flag.mask` is two `unsigned int`s,
# `flag` the bit `(flag-1)%32` of word `(flag-1)/32`; the kernel's is ONE `UInt64`, bit `flag-1` — the same
# bits, the same numbers, a single load. The mask of a new local data is the database's
# (`PL_global_data.prolog_flag.mask`): upstream copies the creating thread's mask to every new thread
# (pl-thread.c), and the kernel has one database per set of local data.

# ── flag value types (pl-incl.h) ─────────────────────────────────────────────────────────────────
# PORT: pl-incl.h FT_ATOM
"Flag type: an atom (pl-incl.h `FT_ATOM`)."
const FT_ATOM = UInt32(0)
# PORT: pl-incl.h FT_BOOL
"Flag type: a Boolean, `true` or `false` (pl-incl.h `FT_BOOL`)."
const FT_BOOL = UInt32(1)
# PORT: pl-incl.h FT_INTEGER
"Flag type: an integer (pl-incl.h `FT_INTEGER`)."
const FT_INTEGER = UInt32(2)
# PORT: pl-incl.h FT_FLOAT
"Flag type: a float (pl-incl.h `FT_FLOAT`)."
const FT_FLOAT = UInt32(3)
# PORT: pl-incl.h FT_TERM
"Flag type: a term, held as a record (pl-incl.h `FT_TERM`)."
const FT_TERM = UInt32(4)
# PORT: pl-incl.h FT_INT64
"Flag type: an integer passed as `int64_t`; `setPrologFlag` stores it as `FT_INTEGER` (pl-incl.h `FT_INT64`)."
const FT_INT64 = UInt32(5)
# PORT: pl-incl.h FT_FROM_VALUE
"Flag type: determined from the value (pl-incl.h `FT_FROM_VALUE`)."
const FT_FROM_VALUE = UInt32(0x0f)
# PORT: pl-incl.h FT_MASK
"The bits of a flag's `flags` that hold its type (pl-incl.h `FT_MASK`)."
const FT_MASK = UInt32(0x0f)

# ── flag attributes (SWI-Prolog.h, pl-prologflag.h, pl-prologflag.c) ─────────────────────────────
# PORT: SWI-Prolog.h FF_READONLY
"Flag attribute: read-only (SWI-Prolog.h `FF_READONLY`)."
const FF_READONLY = UInt32(0x001000)
# PORT: SWI-Prolog.h FF_KEEP
"Flag attribute: keep the flag if it is already set (SWI-Prolog.h `FF_KEEP`)."
const FF_KEEP = UInt32(0x002000)
# PORT: SWI-Prolog.h FF_NOCREATE
"Flag attribute: fail if the flag does not exist (SWI-Prolog.h `FF_NOCREATE`)."
const FF_NOCREATE = UInt32(0x004000)
# PORT: SWI-Prolog.h FF_FORCE
"Flag attribute: force setting, overwriting READONLY (SWI-Prolog.h `FF_FORCE`)."
const FF_FORCE = UInt32(0x008000)
# PORT: SWI-Prolog.h FF_LOCAL
"Flag attribute: force creating only locally (SWI-Prolog.h `FF_LOCAL`)."
const FF_LOCAL = UInt32(0x010000)
# PORT: SWI-Prolog.h FF_GLOBAL
"Flag attribute: force setting globally (SWI-Prolog.h `FF_GLOBAL`)."
const FF_GLOBAL = UInt32(0x020000)
# PORT: pl-prologflag.h FF_ISLOCAL
"Flag attribute: the flag is local (internal) (pl-prologflag.h `FF_ISLOCAL`)."
const FF_ISLOCAL = UInt32(0x040000)
# PORT: pl-prologflag.h FF_ISCREATE
"Flag attribute: called from `create_prolog_flag/3` (pl-prologflag.h `FF_ISCREATE`)."
const FF_ISCREATE = UInt32(0x080000)
# PORT: pl-prologflag.h FF_PUSH_ABSENT
"Flag attribute: a pushed frame whose flag was absent (pl-prologflag.h `FF_PUSH_ABSENT`)."
const FF_PUSH_ABSENT = UInt32(0x100000)
# PORT: pl-prologflag.h FF_SHARED
"Flag attribute: never localised, one value for all threads (pl-prologflag.h `FF_SHARED`)."
const FF_SHARED = UInt32(0x200000)
# PORT: pl-prologflag.h FF_MASK
"All the `FF_*` attributes (pl-prologflag.h `FF_MASK`)."
const FF_MASK = UInt32(0x3ff000)
# PORT: pl-prologflag.c FF_WARN_NOT_ACCESSED
"Flag attribute: warn if the flag is never accessed (pl-prologflag.c `FF_WARN_NOT_ACCESSED`)."
const FF_WARN_NOT_ACCESSED = UInt32(0x0100)
# PORT: pl-prologflag.c FF_ACCESSED
"Flag attribute: the flag has been accessed (pl-prologflag.c `FF_ACCESSED`)."
const FF_ACCESSED = UInt32(0x0200)

# ── the bits of the mask (pl-incl.h `enum plflag`; the value is the bit number plus one) ─────────
# PORT: pl-incl.h PLFLAG_CHARESCAPE
"Mask bit: handle `\\` in quoted atoms (pl-incl.h `PLFLAG_CHARESCAPE`); the flag `character_escapes`."
const PLFLAG_CHARESCAPE = 1
# PORT: pl-incl.h PLFLAG_CHARESCAPE_UNICODE
"Mask bit: write an escape as `\\uXXXX` (pl-incl.h); the flag `character_escapes_unicode`."
const PLFLAG_CHARESCAPE_UNICODE = 2
# PORT: pl-incl.h PLFLAG_GC
"Mask bit: do garbage collection (pl-incl.h); the flag `gc`."
const PLFLAG_GC = 3
# PORT: pl-incl.h PLFLAG_TRACE_GC
"Mask bit: verbose garbage collection (pl-incl.h); the flag `trace_gc`."
const PLFLAG_TRACE_GC = 4
# PORT: pl-incl.h PLFLAG_GCTHREAD
"Mask bit: do atom and clause GC in a thread (pl-incl.h); the flag `gc_thread`."
const PLFLAG_GCTHREAD = 5
# PORT: pl-incl.h PLFLAG_TTY_CONTROL
"Mask bit: allow tty control (pl-incl.h); the flag `tty_control`."
const PLFLAG_TTY_CONTROL = 6
# PORT: pl-incl.h PLFLAG_DEBUG_ON_ERROR
"Mask bit: start the tracer on an error (pl-incl.h); the flag `debug_on_error`."
const PLFLAG_DEBUG_ON_ERROR = 7
# PORT: pl-incl.h PLFLAG_REPORT_ERROR
"Mask bit: print the error message (pl-incl.h); the flag `report_error`."
const PLFLAG_REPORT_ERROR = 8
# PORT: pl-incl.h PLFLAG_FILE_CASE
"Mask bit: file names are case sensitive (pl-incl.h); `file_name_case_handling`."
const PLFLAG_FILE_CASE = 9
# PORT: pl-incl.h PLFLAG_FILE_CASE_PRESERVING
"Mask bit: file names preserve case (pl-incl.h); `file_name_case_handling`."
const PLFLAG_FILE_CASE_PRESERVING = 10
# PORT: pl-incl.h PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR
"Mask bit: an ambiguous action on a stream pair is an error (pl-incl.h); `error_ambiguous_stream_pair`."
const PLFLAG_ERROR_AMBIGUOUS_STREAM_PAIR = 11
# PORT: pl-incl.h ALLOW_VARNAME_FUNCTOR
"Mask bit: read `Foo(x)` as `'Foo'(x)` (pl-incl.h `ALLOW_VARNAME_FUNCTOR`, the one bit without the `PLFLAG_` prefix); `allow_variable_name_as_functor`."
const ALLOW_VARNAME_FUNCTOR = 12
# PORT: pl-incl.h PLFLAG_ISO
"Mask bit: strict ISO compliance (pl-incl.h); the flag `iso`."
const PLFLAG_ISO = 13
# PORT: pl-incl.h PLFLAG_OPTIMISE
"Mask bit: optimised compilation (pl-incl.h); the flag `optimise`."
const PLFLAG_OPTIMISE = 14
# PORT: pl-incl.h PLFLAG_FILEVARS
"Mask bit: expand `\$var` and `~` in file names (pl-incl.h); `file_name_variables`."
const PLFLAG_FILEVARS = 15
# PORT: pl-incl.h PLFLAG_AUTOLOAD
"Mask bit: do autoloading (pl-incl.h); the flag `autoload` (an atom flag with no index: the bit is set by hand)."
const PLFLAG_AUTOLOAD = 16
# PORT: pl-incl.h PLFLAG_CHARCONVERSION
"Mask bit: do character conversion (pl-incl.h); the flag `char_conversion`."
const PLFLAG_CHARCONVERSION = 17
# PORT: pl-incl.h PLFLAG_LASTCALL
"Mask bit: last-call optimisation (pl-incl.h); the flag `last_call_optimisation`."
const PLFLAG_LASTCALL = 18
# PORT: pl-incl.h PLFLAG_VMI_BUILTIN
"Mask bit: use VMI for simple built-ins (pl-incl.h); the flag `vmi_builtin`."
const PLFLAG_VMI_BUILTIN = 19
# PORT: pl-incl.h PLFLAG_PORTABLE_VMI
"Mask bit: generate portable VMI code (pl-incl.h); the flag `portable_vmi`."
const PLFLAG_PORTABLE_VMI = 20
# PORT: pl-incl.h PLFLAG_SIGNALS
"Mask bit: handle signals (pl-incl.h); the flag `signals`."
const PLFLAG_SIGNALS = 21
# PORT: pl-incl.h PLFLAG_DEBUGINFO
"Mask bit: generate debug info (pl-incl.h); the flag `generate_debug_info`."
const PLFLAG_DEBUGINFO = 22
# PORT: pl-incl.h PLFLAG_FILEERRORS
"Mask bit: Edinburgh file errors (pl-incl.h); the flag `fileerrors`."
const PLFLAG_FILEERRORS = 23
# PORT: pl-incl.h PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT
"Mask bit: warn when overriding weak symbols (pl-incl.h); `warn_override_implicit_import`."
const PLFLAG_WARN_OVERRIDE_IMPLICIT_IMPORT = 24
# PORT: pl-incl.h PLFLAG_QUASI_QUOTES
"Mask bit: support quasi quotations (pl-incl.h); the flag `quasi_quotations`."
const PLFLAG_QUASI_QUOTES = 25
# PORT: pl-incl.h PLFLAG_DOT_IN_ATOM
"Mask bit: allow atoms like `a.b.c` (pl-incl.h); the flag `allow_dot_in_atom`."
const PLFLAG_DOT_IN_ATOM = 26
# PORT: pl-incl.h PLFLAG_PROTECT_STATIC_CODE
"Mask bit: deny clause/2 on static code (pl-incl.h); the flag `protect_static_code`."
const PLFLAG_PROTECT_STATIC_CODE = 27
# PORT: pl-incl.h PLFLAG_MITIGATE_SPECTRE
"Mask bit: mitigate spectre attacks (pl-incl.h); the flag `mitigate_spectre`."
const PLFLAG_MITIGATE_SPECTRE = 28
# PORT: pl-incl.h PLFLAG_TABLE_INCREMENTAL
"Mask bit: incremental tabling by default (pl-incl.h); the flag `table_incremental`."
const PLFLAG_TABLE_INCREMENTAL = 29
# PORT: pl-incl.h PLFLAG_TABLE_SHARED
"Mask bit: shared tabling by default (pl-incl.h); the flag `table_shared`."
const PLFLAG_TABLE_SHARED = 30
# PORT: pl-incl.h PLFLAG_RATIONAL
"Mask bit: natural rational numbers (pl-incl.h); the flag `prefer_rationals`."
const PLFLAG_RATIONAL = 31
# PORT: pl-incl.h PLFLAG_DEBUG_ON_INTERRUPT
"Mask bit: debug on Control-C (pl-incl.h); the flag `debug_on_interrupt`."
const PLFLAG_DEBUG_ON_INTERRUPT = 32
# PORT: pl-incl.h PLFLAG_OPTIMISE_UNIFY
"Mask bit: move unifications in clauses (pl-incl.h); the flag `optimise_unify`."
const PLFLAG_OPTIMISE_UNIFY = 33
# PORT: pl-incl.h PLFLAG_SHIFT_CHECK
"Mask bit: check suspicious shifts (pl-incl.h); the flag `shift_check`."
const PLFLAG_SHIFT_CHECK = 34
# PORT: pl-incl.h PLFLAG_AGC_CLOSE_STREAMS
"Mask bit: atom GC may close open streams (pl-incl.h); the flag `agc_close_streams`."
const PLFLAG_AGC_CLOSE_STREAMS = 35
# PORT: pl-incl.h PLFLAG_EPILOG
"Mask bit: swipl-win (pl-incl.h); the flag `epilog`."
const PLFLAG_EPILOG = 36
# PORT: pl-incl.h PLFLAG_VALIDATE_API
# (enum plflag, swipl-devel V10.1.20 src/pl-incl.h:2936)
"Mask bit: validate the arguments of the PL_*() functions (pl-incl.h); the flag `validate_api`."
const PLFLAG_VALIDATE_API = 37
# PORT: pl-incl.h PLFLAG_GC_GENERATIONAL
# SYNC: 10.1.21 25ebf765d
# (enum plflag, swipl-devel V10.1.21 src/pl-incl.h:3025)
"Mask bit: use minor collections (pl-incl.h); the flag `gc_generational`."
const PLFLAG_GC_GENERATIONAL = 38

# PORT: pl-incl.h prologFlagMask
# DIVERGES: the mask is one 64-bit word (bit `flag-1`), where upstream's is two `unsigned int`s and the macro
# gives the bit within word `(flag-1)/32` (pl-incl.h:2939).
"The mask word with the bit of `flag` set (pl-incl.h `prologFlagMask`; the kernel's mask is one 64-bit word)."
prologFlagMask(flag::Integer)::UInt64 = UInt64(1) << (flag - 1)

# ── the flag table (pl-prologflag.h, pl-prologflag.c) ────────────────────────────────────────────
# PORT: pl-prologflag.h oneof as oneof_t
# DIVERGES: the values are atom symbols; `count` is `length(values)`. Each value holds a reference, taken by `create_oneof`
# and given back by `free_oneof`.
"The values a flag of the form `oneof(List)` may take (pl-prologflag.h `struct oneof`), shared by reference count."
mutable struct oneof_t{T}
    values::Vector{T}
    references::Int
end

# PORT: pl-prologflag.h flag_value
# SYNC 11.0.4: d05ef95f5
# DIVERGES: upstream's union is one field per member (see `prolog_flag`), and only those a setter reads: the atom and the integer.
"The new value of a flag, converted to its type, which a setter may modify (pl-prologflag.h `union flag_value`)."
mutable struct flag_value{T}
    a::T                                            # value as atom
    i::Int64                                        # value as integer
end

# PORT: pl-prologflag.c flag_special
# SYNC 11.0.4: d05ef95f5
# DIVERGES: `get` and `set` are the numbers of the functions in `flag_getters` and `flag_setters` (src/os/pl-prologflag.jl), 0 for NULL,
# where upstream holds function pointers (as `type_tests`, src/pl-comp.jl); `name` is the name's text.
"The getter and setter of a flag that is more than the value in its record (pl-prologflag.c `struct flag_special`)."
struct flag_special
    name::String                                    # name of the flag
    type::UInt32                                    # FT_* type `set` expects
    get::Int                                        # compute the value
    set::Int                                        # validate and act on a new value
    flags::UInt32                                   # FS_*
end

# PORT: pl-prologflag.h prolog_flag
# SYNC 11.0.4: d05ef95f5 (`special`)
# DIVERGES: one field per member of upstream's value union (as `number`: a Julia `Union` field would
# box), so a member not in use keeps a value nobody reads; `t` is a record (`PL_record`), `nothing`
# for no record. `a` holds an atom's symbol, `true`/`false` for a Boolean.
"A Prolog flag (pl-prologflag.h `struct _prolog_flag`): its type and attributes, the bit of the mask it owns, its value."
mutable struct prolog_flag{T}
    flags::UInt32                                   # Type | Flags
    index::UInt32                                   # index in LD->prolog_flag.mask (a PLFLAG_*), 0: none
    a::T                                            # value as atom
    i::Int64                                        # value as integer
    f::Float64                                      # value as float
    t::Union{Nothing, record{T}}                    # value as term
    oneof::Union{Nothing, oneof_t{T}}               # the values an atom flag may take
    special::Union{Nothing, flag_special}           # getter/setter
    pushed::Union{Nothing, prolog_flag{T}}          # push_prolog_flag/2 stack
end
prolog_flag{T}(flags::UInt32, a::T) where {T} =
    prolog_flag{T}(flags, UInt32(0), a, Int64(0), 0.0, nothing, nothing, nothing, nothing)

# ORIGINAL (design D2): upstream's `GD->prolog_flag.table` is a hash table of atom -> `prolog_flag*` that
# a `TableEnum` walks; the kernel's is `table`, from the key's ATOM WORD to the flag, and beside it the
# flags in creation order. As upstream's `HTableWP` all three are read without a lock and without an
# allocation while a thread adds a flag (S13PKLOCK2: `name_table`, `module_blocks`); a name is stored
# before its flag, and the flag before the table finds it. An enumeration holds the slot number, so a flag created during one — it
# lands at the end — is met later and no rehash can disturb the walk (a bare `Dict`'s iteration state
# does not survive an insert). A flag that is deleted (a popped `FF_PUSH_ABSENT` frame, F2) leaves a
# `nothing` in its slot, which an enumeration skips; the slot is not reused, so no state ever sees
# another flag at a number it holds. The key is an atom WORD, whose `==` is identity (CLAUDE.md: an
# index key follows `==`). `mask` is the mask of the initial thread (`LD->prolog_flag.mask` of the
# local data `initPrologFlags` ran in), which every new local data copies. Enumeration order differs from
# upstream's (hash-table order, pl-table.c): the one divergence class of audit D-0149 item 1.
# `shared_mutex` is upstream's `GD->prolog_flag.shared_mutex` (a `simpleMutex`, which pl-thread.jl folds into a `ReentrantLock`);
# it is what `lock_shared_value`/`unlock_shared_value` (src/os/pl-prologflag.jl) take. It is only held while a value is copied or stored.
# `generation` (SYNC 11.0.4: d05ef95f5) is the database's, `GD->prolog_flag.generation`; that of a thread's own table is not used.
"The Prolog flags of a database (`GD->prolog_flag`): the flags in creation order, the flag of each key, the initial mask, the lock of the shared values."
mutable struct prolog_flag_table{T}
    const entries::module_blocks{Union{Nothing, prolog_flag{T}}}
    const names::module_blocks{T}                   # the key of each slot (kept when the slot is deleted)
    const table::name_table{UInt64, prolog_flag{T}} # GD->prolog_flag.table: atom word -> live flag
    mask::UInt64                                    # the mask a new local data starts with
    shared_mutex::ReentrantLock                     # GD->prolog_flag.shared_mutex: guards the value of a FF_SHARED flag
    const generation::Threads.Atomic{UInt32}        # GD->prolog_flag.generation: invalidate lookupFlag() caches
    const retired::module_blocks{prolog_flag{T}}    # GD->prolog_flag.retired: replaced global flags (SYNC 11.0.4: 8f911f8a6)
end
prolog_flag_table{T}() where {T} =
    prolog_flag_table{T}(
        module_blocks{Union{Nothing, prolog_flag{T}}}(),
        module_blocks{T}(),
        name_table{UInt64, prolog_flag{T}}(),
        UInt64(0),
        ReentrantLock(),
        Threads.Atomic{UInt32}(0),
        module_blocks{prolog_flag{T}}()
    )

# PORT: pl-global.h FLAG_CACHE_SIZE
# SYNC 11.0.4: d05ef95f5
"The entries of an engine's cache of `lookupFlag`, a power of two (pl-global.h)."
const FLAG_CACHE_SIZE = 16

# ORIGINAL: upstream's anonymous `struct { name[]; flag[]; generation; } cache` of `LD->prolog_flag` (pl-global.h, SYNC 11.0.4: d05ef95f5).
"An engine's cache of `lookupFlag` (`LD->prolog_flag.cache`): only its own thread reads and writes it."
mutable struct flag_cache{T}
    const name::Vector{UInt64}                      # the atom word of each entry, 0: none
    const flag::Vector{Union{Nothing, prolog_flag{T}}}  # its flag, `nothing`: there is no flag of that name
    generation::UInt32                              # the generation the entries are of
end
flag_cache{T}() where {T} = flag_cache{T}(
    zeros(UInt64, FLAG_CACHE_SIZE),
    Vector{Union{Nothing, prolog_flag{T}}}(nothing, FLAG_CACHE_SIZE),
    UInt32(0)
)

# PORT: pl-prologflag.c prolog_flag_enum
# DIVERGES: a record of the local data's pool (`ld.prolog_flag_enums`, a `foreign_state_pool`), its index
# the `REDO_PTR` context; `table_enum` is `next`, the slot where the walk resumes, and `scope` a Boolean
# (`is_local`: the scope is `local`); `module` is an index into the database's module table.
"The state of `current_prolog_flag/2` between answers (pl-prologflag.c `prolog_flag_enum`)."
mutable struct prolog_flag_enum
    next::Int                                       # table_enum: the next slot to look at
    is_local::Bool                                  # scope == ATOM_local
    explicit_scope::Bool                            # the caller named the scope
    module_::Int                                    # the module of the key (an index)
end
prolog_flag_enum() = prolog_flag_enum(1, false, false, 0)

# ── the flag table (pl-flag.c: get_flag/2, set_flag/2) ───────────────────────────────────────────
# PORT: pl-flag.c FLG_ATOM
# (enum flag_type, swipl-devel 18168e62 src/pl-flag.c:41)
"A `flag`'s value is an atom (pl-flag.c `FLG_ATOM`)."
const FLG_ATOM = 0
# PORT: pl-flag.c FLG_INTEGER
"A `flag`'s value is an integer (pl-flag.c `FLG_INTEGER`)."
const FLG_INTEGER = 1
# PORT: pl-flag.c FLG_FLOAT
"A `flag`'s value is a float (pl-flag.c `FLG_FLOAT`)."
const FLG_FLOAT = 2

# PORT: pl-flag.c flag
# DIVERGES: one field per member of upstream's value union (as `prolog_flag`: a Julia `Union` field would box), so a
# member not in use keeps a value nobody reads; `a` holds an atom's symbol (upstream's `atom_t`), which a new flag
# fills with `none`. An atom key and an atom value hold a reference (`lookupFlagEntry`, `set_flag/2`, `freeFlagValue`).
# `type` is a `FLG_*`, upstream's `int`.
"A `flag/3` flag (pl-flag.c `struct flag`): its key word, its type and its value."
mutable struct flag{T}
    key::word                                       # key to the flag
    type::Int                                       # type (atom, int, float): FLG_*
    a::T                                            # value as atom
    i::Int64                                        # value as integer
    f::Float64                                      # value as float
end

# PORT: pl-gvar.c TableEnum as gvar_enum
# (nb_current/2's `e`)
# DIVERGES: a record of the local data's pool (`ld.gvar_enums`, a `foreign_state_pool`), its index the `REDO_PTR`
# context; `keys` are the names the table held when the enumeration began (upstream's `TableEnum` walks the live
# hash table, which a name added meanwhile may or may not enter), `next` the one to look at.
"The state of `nb_current/2` between answers: the names to visit and the next one."
mutable struct gvar_enum
    keys::Vector{UInt64}                            # the atom words of the table at the first call
    next::Int                                       # the next name to look at
end
gvar_enum() = gvar_enum(UInt64[], 1)

"The supertype of `message_queue{T}` (src/pl-thread.jl), here so that the local data can hold the enumeration states (`qprop_enum`)."
abstract type AbstractMessageQueue end

# PORT: pl-thread.c qprop_enum
# SYNC: 10.1.21
# DIVERGES: a record of the local data's pool (`ld.queue_enums`, a `foreign_state_pool`), its index the `REDO_PTR` context. The table
# enumerator `e` is `enum_queues` and `x`, the number in `gd.thread.queue_refs` of the last queue looked at; `p` is the place in `qprop_list`.
"The state of `message_queue_property/2` between answers (pl-thread.c): the pinned queue, its referenced handle and the property."
mutable struct qprop_enum
    enum_queues::Bool                               # e: enumerate the queue table
    x::Int                                          # e: the number of the last queue looked at
    q::Union{Nothing, AbstractMessageQueue}         # current queue
    id::UInt64                                      # referenced handle of q (0: none)
    p::Int                                          # index in properties
    enum_properties::Bool                           # Enumerate the properties
end
qprop_enum() = qprop_enum(false, 0, nothing, UInt64(0), 1, false)

# ── pl-coverage.h / pl-coverage.c: the coverage data (lane F) ────────────────────────────────────────────────────────────
# DIVERGES (representation, for the whole block): upstream's table (`TablePP`) maps a `Code` pointer (a call site) or a
# `Clause` pointer (a clause) to a malloc'ed `cov_obj`. Here the key is the clause SERIAL (`gd.clause_serials[clause]`,
# the number `lookup_clref` gives a clause on its first reference, src/pl-dbref.jl) in the high 32 bits and the pc OFFSET
# into the clause's code in the low 32 bits (`COV_KEY_CLAUSE` (0xFFFFFFFF) for a clause site), and the value is the 1-based
# index of the `cov_obj` in `coverage.objs`, which owns the objects. A call site whose offset does not fit the low half
# (only `'$cov_add'` can name one) has a synthetic key with the top bit set, numbered in `coverage.far_keys` (no key is
# ever decoded: the object holds the clause and the offset). One further difference: upstream's table is one address space,
# so the offset that reaches the clause record itself (-8 at the pin's 64-bit layout) is the same entry as the clause
# site; here they are two entries. A table's enumeration order is its bucket order as
# upstream's, over keys of another kind (upstream's are addresses: the order is not a kernel-independent fact either way).

# PORT: pl-coverage.c cov_obj_type as COV_ANY
"`cov_obj_type` COV_ANY: any site (a `\$cov_data` pattern that does not say)."
const COV_ANY = 0
# PORT: pl-coverage.c cov_obj_type as COV_CLAUSE
"`cov_obj_type` COV_CLAUSE: a clause's enter and exit."
const COV_CLAUSE = 1
# PORT: pl-coverage.c cov_obj_type as COV_PC
"`cov_obj_type` COV_PC: a call site (a pc in a clause)."
const COV_PC = 2
# PORT: pl-coverage.h COV_TRACK_THREADS
"Coverage flag: activate in child threads (pl-coverage.h)."
const COV_TRACK_THREADS = 1
# ORIGINAL: the low 32 bits of a clause site's table key (a pc offset never has them all set).
"The low 32 bits of the table key of a clause site (see the block's DIVERGES)."
const COV_KEY_CLAUSE = 4294967295

# PORT: pl-coverage.c cov_obj
# DIVERGES: see the block; `cref` is the clause blob's term (`lookup_clref`'s result), `serial` the clause's number (the
# key's high half), `pc` the OFFSET into the clause's code (upstream's `Code` pointer; -1 for a clause site).
"One site's counters (pl-coverage.c `cov_obj`)."
mutable struct cov_obj{T}
    type::Int                       # COV_CLAUSE or COV_PC
    cref::T                         # the clause blob
    serial::Int                     # the clause's number
    pc::Int                         # offset into the clause's code; -1 for a clause site
    @atomic enter::Int              # the site was entered
    @atomic exits::Int              # the site was exited
end

# PORT: pl-coverage.h coverage
# DIVERGES: see the block (`table` holds indexes into `objs`); `references` and `flags` as upstream. Child threads share the data
# (`COV_TRACK_THREADS`): `lock` guards `objs` and `far_keys`, which upstream does not have; it is a leaf lock.
"The coverage data of a thread (pl-coverage.h `struct coverage`): sites to counters."
mutable struct coverage{T}
    table::CovTable                 # call-sites --> data
    far_keys::Dict{Tuple{Int, Int}, UInt64}   # (serial, offset) -> key, for offsets the low half cannot hold
    objs::Vector{cov_obj{T}}        # the objects the table's values index
    @atomic references::Int         # # threads using this
    flags::Int                      # COV_*
    const lock::ReentrantLock       # the writers' of `objs` and `far_keys`
end

# PORT: pl-coverage.c cov_data_state
# DIVERGES: a record of `ld.coverage.states`, its index the `REDO_PTR` context. `cref` (a blob atom upstream) is the
# clause's serial (0: none); `e` is the table's enumerator (`nothing`: freed); `cov` is the coverage data it walks, shared
# (`share_coverage_data`) until `free_state`: a `$cov_reset` between two answers does not release the records and their clause
# blobs under the enumeration; `saved` has no field (the pool).
"The state of `'\$cov_data'/3` between answers (pl-coverage.c `struct cov_data_state`)."
mutable struct cov_data_state{T}
    type::Int                       # COV_ANY, COV_CLAUSE or COV_PC
    e::Union{Nothing, TableEnum{Nothing, typeof(free_cov_symbol)}}   # the enumerator over the table
    serial::Int                     # the clause the answers are restricted to (0: any)
    cov::Union{Nothing, coverage{T}}   # the coverage data enumerated (`nothing`: freed)
end
cov_data_state{T}() where {T} = cov_data_state{T}(COV_ANY, nothing, 0, nothing)

# PORT: pl-global.h coverage as ld_coverage
"The coverage fields of a thread's local data (pl-global.h `LD->coverage`), and the pool of `'\$cov_data'/3`'s states."
mutable struct ld_coverage{T}
    data::Union{Nothing, coverage{T}}               # Data for the coverage collection
    active::Int                                     # This thread is recording
    states::foreign_state_pool{cov_data_state{T}}   # ('$cov_data'/3's REDO_PTR states)
end
ld_coverage{T}() where {T} =
    ld_coverage{T}(nothing, 0, foreign_state_pool{cov_data_state{T}}())

# ── pl-prof.h and pl-prof.c's structs (lane F, PROF1) ──────────────────────────────────────────────────
# DIVERGES (representation, for the whole block): a `call_node *` is an `Int` index into `ld.profile.node_table` (0: NULL), the
# `PL_POINTER` a node is handed to Prolog as (`'$profile_node'(Ptr)`); a freed node leaves `nothing` in its slot, so a stale pointer
# is a `type_error(profile_node, _)` where upstream reads freed memory. The counters (`uint64_t`) are `Int`: a nanosecond count
# of a profiled run does not reach 2^63. A `PL_prof_type_t *` is an index into the database's type table `gd.profile.types` (0: NULL),
# and a node's handle (`void *`) is a `Definition` for the default type (`PROF_TYPE_DEFAULT`) and a C pointer for a foreign one.
const PROF_INACTIVE = 0         # prof_status: Profiler is inactive
const PROF_CPU = 1              # Profile CPU time
const PROF_WALL = 2             # Profile wall time
const PROF_WALL_EXACT = 3       # Measure wall time at the ports
const PROF_CPU_EXACT = 4        # Idem, scaled to thread CPU time
const PROFC_FALSE = 0           # prof_control
const PROFC_TRUE = 1
const PROFC_CLASSIC = 2
const PROFNODE_MAGIC = Int(0x7ae38f24)
const PROFTYPE_MAGIC = Int(0x639a2fb1)
const MAX_PROF_TYPES = 10
const PROF_TYPE_DEFAULT = 1                     # the index of `prof_default_type` in `types`
const DEFAULT_SAMPLE_PERIOD = 5000              # usecs: 200 samples/sec

PROF_IS_CPU(m::Int)::Bool = m == PROF_CPU || m == PROF_CPU_EXACT
PROF_IS_EXACT(m::Int)::Bool = m == PROF_WALL_EXACT || m == PROF_CPU_EXACT

# PORT: pl-prof.c prof_mem
# DIVERGES: a value, not changed in place: `add_prof_mem` and `sub_prof_mem` (src/pl-prof.jl) give the new one. SYNC: 11.1.0 e1347f87a
"The global stack accounting of a node (pl-prof.c `struct prof_mem`; see `prof_mem_charge`)."
struct prof_mem
    allocated::Int                              # bytes allocated
    discarded::Int                              # bytes discarded by backtracking
end
prof_mem() = prof_mem(0, 0)

# PORT: pl-prof.c call_node
"A node of the dynamic call tree (pl-prof.c `struct call_node`); the links are indexes into `ld.profile.node_table`."
mutable struct call_node{T}
    magic::Int                                  # PROFNODE_MAGIC
    parent::Int
    handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}       # handle to procedure-id
    type::Int
    calls::Int                                  # Calls from the parent
    fails::Int                                  # fails back to choicepoint
    exits::Int                                  # exits to the parent
    recur::Int                                  # recursive calls
    ticks::Int                                  # time-statistics (nsec)
    sibling_ticks::Int                          # ticks in a siblings
    raw::Int                                    # PROF_*_EXACT: prof_clock() units
    mem::prof_mem                               # global stack used by the node
    sibling_mem::prof_mem                       # global stack used by siblings
    win_next::Int                               # PROF_CPU_EXACT: window chain
    in_window::Bool                             # in LD->profile.clock.win_nodes
    next::Int                                   # next in siblings chain
    siblings::Int                               # my offspring
end
call_node{T}(handle::Union{Nothing, Definition{T}, Ptr{Cvoid}}, type::Int) where {T} =
    call_node{T}(
        PROFNODE_MAGIC, 0, handle, type, 0, 0, 0, 0, 0, 0, 0, prof_mem(), prof_mem(), 0,
        false, 0, 0
    )

# PORT: pl-prof.c prof_occurrence
"A node of a handle in the index of the call tree (pl-prof.c `struct prof_occurrence`)."
struct prof_occurrence{T}
    node::call_node{T}
    seen::Int                                   # # ancestors with the same handle
end

# PORT: pl-prof.c prof_handle_nodes
# DIVERGES: `count` and `allocated` are the vector's own.
"The nodes of one handle, in depth-first order (pl-prof.c `struct prof_handle_nodes`)."
mutable struct prof_handle_nodes{T}
    const next::Union{Nothing, prof_handle_nodes{T}}        # all of the index
    depth::Int                                  # building: # open nodes
    const occurrences::Vector{prof_occurrence{T}}
end

# PORT: pl-prof.c prof_index
# DIVERGES: the table compares handles by identity (`IdDict`), as the C one compares pointers.
"The index of the call tree by handle (pl-prof.c `struct prof_index`; see `get_prof_index`)."
mutable struct prof_index{T}
    nodes::Int                                  # LD->profile.nodes when built
    const table::IdDict{Union{Nothing, Definition{T}, Ptr{Cvoid}}, prof_handle_nodes{T}}   # handle -> prof_handle_nodes
    all::Union{Nothing, prof_handle_nodes{T}}   # all prof_handle_nodes
end
prof_index{T}() where {T} = prof_index{T}(
    0, IdDict{Union{Nothing, Definition{T}, Ptr{Cvoid}}, prof_handle_nodes{T}}(),
    nothing
)

# PORT: SWI-Prolog.h PL_prof_type_t
# DIVERGES (representation): the four functions are C function pointers (`Ptr{Cvoid}`, `C_NULL` for none), as `OnHalt` (src/pl-global.jl).
# `builtin` marks the default type, whose functions are the Julia ones of src/pl-prof.jl; the reserved `dummy` words are left out.
"A profile type: how the handles of its nodes are written, read, activated and released (SWI-Prolog.h)."
mutable struct PL_prof_type_t
    const unify::Ptr{Cvoid}                     # bool (*)(term_t t, void *handle): implementation --> Prolog
    const get::Ptr{Cvoid}                       # bool (*)(term_t t, void **handle): Prolog --> implementation
    const activate::Ptr{Cvoid}                  # void (*)(bool active): (de)activate
    const release::Ptr{Cvoid}                   # void (*)(void *handle): release handle
    const builtin::Bool                         # prof_default_type
    magic::Int                                  # PROFTYPE_MAGIC once registered
end
PL_prof_type_t(
    unify::Ptr{Cvoid}, get::Ptr{Cvoid}, activate::Ptr{Cvoid}, release::Ptr{Cvoid}
) = PL_prof_type_t(unify, get, activate, release, false, 0)

# PORT: pl-prof.c types as new_prof_types
# DIVERGES: the static array is a field of the database (`gd.profile.types`); this makes its first value. A type `PL_prof_call` is given
# without a registration has a place after the `MAX_PROF_TYPES` slots, which the loops over the registered types do not visit.
"The table of profile types: `MAX_PROF_TYPES` slots, the default type in the first (pl-prof.c)."
function new_prof_types()::Vector{Union{Nothing, PL_prof_type_t}}
    types = Vector{Union{Nothing, PL_prof_type_t}}(nothing, MAX_PROF_TYPES)
    types[PROF_TYPE_DEFAULT] = PL_prof_type_t(      # prof_default_type
        C_NULL, C_NULL, C_NULL, C_NULL, true, PROFTYPE_MAGIC
    )
    return types
end

# PORT: pl-global.h clock as ld_profile_clock
"The `PROF_*_EXACT` clock of a thread's profile (pl-global.h `LD->profile.clock`)."
mutable struct ld_profile_clock
    last::Int                                   # prof_clock() at last switch
    start::Int                                  # prof_clock() at start
    start_ns::Int                               # monotonic nsec at start
    raw::Int                                    # unconverted ticks total
    accounting::Int                             # unconverted accounting ticks
    win_start::Int                              # prof_clock() at window start
    win_length::Int                             # window length in prof_clock() units
    long_interval::Int                          # close window after this interval
    win_cpu::Int                                # thread CPU nsec at window start
    win_accounting::Int                         # accounting in this window
    win_nodes::Int                              # nodes charged in this window
end
ld_profile_clock() = ld_profile_clock(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

# PORT: pl-global.h mem as ld_profile_mem
"The global stack accounting of a thread's profile (pl-global.h `LD->profile.mem`; SYNC: 11.1.0 e1347f87a)."
mutable struct ld_profile_mem
    last::Int                                   # prof_mem_clock() at last switch
    allocated::Int                              # total allocated (bytes)
    discarded::Int                              # total discarded by backtracking
    gc_reclaimed::Int                           # total reclaimed by GC
    gc_start::Int                               # GC gained at activation
    gc_count::Int                               # # GCs while profiling
    gc_count_start::Int                         # # GCs at activation
end
ld_profile_mem() = ld_profile_mem(0, 0, 0, 0, 0, 0, 0)

# ORIGINAL: the function and file statics of pl-prof.c's clocks and timer (`tsc_ok` :106, `ok` and `msg` of `precise_thread_cpu_clock` :298,
# `cost` of `prof_clock_cost_ns` :357, `per_ns` of `prof_clock_per_ns` :385, `itimer` :752, `cycles_ok` :258), kept per engine: the kernel has no module-level
# state, so every engine measures its clocks once. `timerid` and `sem` belong to the timer's delivery (src/pl-prof.jl `startProfiler`).
"The statics of pl-prof.c (the measured properties of the clocks, and the interval timer), one record per engine."
mutable struct prof_statics
    tsc_ok::Int                                 # has the CPU an invariant TSC? -1: unknown
    cpu_ok::Int                                 # is the thread CPU clock precise? -1: unknown (`ok`)
    cpu_msg::String                             # what the probe of that clock found (`msg`)
    cost::Float64                               # nsec of one prof_clock(); negative: unknown
    per_ns::Float64                             # prof_clock() units per nsec; 0.0: unknown
    itimer::Int                                 # ITIMER_* that is armed; -1: none
    timerid::Ptr{Cvoid}                         # the `timer_t` of the armed timer
    sem::Ptr{Cvoid}                             # the `sem_t` its expiries are posted to; NULL: not made yet
    cycles_ok::Int                              # Windows: is QueryThreadCycleTime() good? -1: unknown
    cycles_per_ns::Float64                      # Windows: its unit
    cycles_rate::Float64                        # Windows: measured, for diagnostics
end
prof_statics() = prof_statics(-1, -1, "", -1.0, 0.0, -1, C_NULL, C_NULL, -1, 0.0, 0.0)

# PORT: pl-global.h profile as ld_profile
"The profiler fields of a thread's local data (pl-global.h `LD->profile`; the field order is upstream's)."
mutable struct ld_profile{T}
    accounting::Bool                            # we are accounting
    sum_ok::Bool                                # siblings are counted
    active::Int                                 # profiler is on (prof_status)
    mode::Int                                   # mode that collected the data (prof_status)
    gc_disabled::Bool                           # we disabled procedure GC (SYNC 11.0.4: 79a3eb92a)
    ports_control::Int                          # which port counts are generated? (prof_control)
    sample_period::Int                          # profile sample period (usecs.)
    current::Int                                # `current' node
    roots::Int                                  # list of root-nodes
    samples::Int                                # profile samples
    ticks::Int                                  # profile ticks total (nsec)
    accounting_ticks::Int                       # Ticks in profCall() and friends
    nodes::Int                                  # #Recorded nodes
    index::Union{Nothing, prof_index{T}}        # handle -> nodes, for summing
    time_at_last_tick::Int                      # nsec since time_at_start
    time_at_start::Float64                      # Time at last start
    time::Float64                               # recorded CPU time
    clock::ld_profile_clock                     # PROF_*_EXACT clock
    mem::ld_profile_mem                         # global stack accounting
    node_table::Vector{Union{Nothing, call_node{T}}}   # the nodes a pointer indexes (ORIGINAL: `malloc`'d memory upstream)
    const statics::prof_statics                 # (ORIGINAL: pl-prof.c's static variables)
end
ld_profile{T}() where {T} = ld_profile{T}(
    false, false, PROF_INACTIVE, PROF_INACTIVE, false, PROFC_FALSE, 0, 0, 0, 0, 0, 0, 0,
    nothing, 0, 0.0, 0.0,
    ld_profile_clock(), ld_profile_mem(), Union{Nothing, call_node{T}}[], prof_statics()
)

# ── pl-allocpool.h and the table state of pl-tabling.h (TAB1 TB0) ───────────────────────────────────
# DIVERGES (representation, for the whole block; docs/architecture.md TB0): a `trie_node *` is an `Int` node id and a
# `trie *` an `Int` index into the database's trie table (0: NULL), shared with TR1's trie (audit D-0453 Q3: an arena
# and integer ids, upstream's names and order kept); the special pointers `WL_GROUND`, `WL_DYNAMIC`, `DV_DELETED` and
# `DL_UNDEFINED` of pl-tabling.c are not pointers here (pl-tabling.jl); a `buffer` is a typed `Vector`; a bit-field is
# a `Bool`; a `size_t` is an `Int` (`(size_t)-1`, no limit, is -1) as `table_props`. NOT PORTED here, each to its owner:
# the IDG structs `idg_node`, `idg_mdep`, `idg_mono` (they hold pl-idgset.h's `idg_set`: TB6, below) and
# `trie_array`/`node_array` with `TRIE_ARRAY_PREALLOCATED` (TB1, with `start_nodes`). The `tbl_trail` structs of the
# transactions are above, before `tr_stack` (TB9).

# PORT: pl-global.h TABLE_COMPILE_THRESHOLD
"The default of the flag `table_compile_threshold` (pl-global.h `TABLE_COMPILE_THRESHOLD`)."
const TABLE_COMPILE_THRESHOLD = 32

function alloc_pool(
    name::String, limit::Int, lock::Union{Nothing, ReentrantLock}=nothing
)
    return alloc_pool(0, limit, name, false, lock, 0)
end

# PORT: pl-tabling.h cluster_type as CLUSTER_ANSWERS
# DIVERGES: Int constants, not an `@enum` (the repo's precedent, `RECORDA`: an enum needs a `_enum_hash` manifest entry).
"`cluster.type`: the cluster holds answers (pl-tabling.h `CLUSTER_ANSWERS`)."
const CLUSTER_ANSWERS = 0
# PORT: pl-tabling.h cluster_type as CLUSTER_SUSPENSIONS
"`cluster.type`: the cluster holds suspensions (pl-tabling.h `CLUSTER_SUSPENSIONS`)."
const CLUSTER_SUSPENSIONS = 1

# PORT: pl-tabling.h DELAY_MAGIC
"The magic of a delay structure (pl-tabling.h `DELAY_MAGIC`)."
const DELAY_MAGIC = 0x67e9124d
# PORT: pl-tabling.h WORKLIST_MAGIC
"`worklist.magic` (pl-tabling.h `WORKLIST_MAGIC`)."
const WORKLIST_MAGIC = 0x67e9124e
# PORT: pl-tabling.h COMPONENT_MAGIC
"`tbl_component.magic` (pl-tabling.h `COMPONENT_MAGIC`)."
const COMPONENT_MAGIC = 0x67e9124f
# PORT: pl-tabling.h TF_MONOTONIC_LAZY
"`LD->tabling.flags`: monotonic tabling is lazy, set by `table_monotonic = lazy` (pl-tabling.h `TF_MONOTONIC_LAZY`)."
const TF_MONOTONIC_LAZY = UInt32(0x0001)

# PORT: pl-tabling.h scc_status as SCC_ACTIVE
# DIVERGES: Int constants, not an `@enum` (as `CLUSTER_ANSWERS`).
"`tbl_component.status`: the SCC is being evaluated (pl-tabling.h `SCC_ACTIVE`)."
const SCC_ACTIVE = 0
# PORT: pl-tabling.h scc_status as SCC_MERGED
"`tbl_component.status`: the SCC was merged into its parent (pl-tabling.h `SCC_MERGED`)."
const SCC_MERGED = 1
# PORT: pl-tabling.h scc_status as SCC_COMPLETED
"`tbl_component.status`: the SCC is complete (pl-tabling.h `SCC_COMPLETED`)."
const SCC_COMPLETED = 2
# PORT: pl-tabling.h scc_neg_status as SCC_NEG_NONE
"`tbl_component.neg_status`: no negative nodes (pl-tabling.h `SCC_NEG_NONE`)."
const SCC_NEG_NONE = 0
# PORT: pl-tabling.h scc_neg_status as SCC_NEG_DELAY
"`tbl_component.neg_status`: negative nodes, to be delayed (pl-tabling.h `SCC_NEG_DELAY`)."
const SCC_NEG_DELAY = 1
# PORT: pl-tabling.h scc_neg_status as SCC_NEG_SIMPLIFY
"`tbl_component.neg_status`: negative nodes, to be simplified (pl-tabling.h `SCC_NEG_SIMPLIFY`)."
const SCC_NEG_SIMPLIFY = 2

# PORT: pl-tabling.c sindex_key
"A key of a suspension at a path of its skeleton (pl-tabling.c `struct sindex_key`)."
struct sindex_key
    path::UInt32
    key::UInt32
end

# PORT: pl-tabling.c suspension
# DIVERGES: `record_t` is the kernel's `record{T}`; `keys` is a vector (upstream: a malloc'ed array, NULL for none,
# ended by a key with path 0). The TNOT flag (upstream: bit 0 of the `term` pointer, pl-tabling.c `TNOT`) is `is_tnot`
# (TAB1 TB2).
"A suspended consumer (pl-tabling.c `struct suspension`): its dependency/5 term, its call-subsumption filter and its index keys."
struct suspension{T}
    term::fastheap_term{T}                              # dependency/5 term with TNOT flag
    instance::Union{Nothing, fastheap_term{T}}          # Filter for call subsumption
    keys::Vector{sindex_key}                            # Index to find filter candidates
    is_tnot::Bool                                       # the TNOT flag of `term`
end

# PORT: pl-tabling.c sindex_path
# DIVERGES: `heads` (a `Table`, key -> member + 1) is a `Dict`.
"One path of a suspension cluster's index (pl-tabling.c `struct sindex_path`)."
mutable struct sindex_path
    path::UInt32
    heads::Dict{UInt32, Int}                            # key -> last member with that key, plus 1
    all::Int                                            # last member under the path, or -1
end

# PORT: pl-tabling.c sindex_cursor
# DIVERGES: `link` is the vector `sindex_table.prev` or `.prev_all` it points into (empty: NULL).
"A chain of an answer's candidates and the next member on it (pl-tabling.c `struct sindex_cursor`)."
mutable struct sindex_cursor
    at::Int                                             # next member on the chain, or -1
    link::Vector{Int}                                   # member -> previous member on the chain
end

# PORT: pl-tabling.c sindex_table
# DIVERGES: `allocated` is `length(prev)`, so the field is not kept; `paths[]` is a vector.
"The index of a suspension cluster on a few key paths (pl-tabling.c `struct sindex_table`)."
mutable struct sindex_table
    prev::Vector{Int}                                   # member -> previous with its key, or unkeyed
    prev_all::Vector{Int}                               # member -> previous member under its path
    unkeyed::Int                                        # last member no path keys, or -1
    built::Int                                          # members when the paths were chosen
    cursors::Vector{sindex_cursor}                      # npaths+1, after paths
    npaths::Int
    paths::Vector{sindex_path}                          # in the order chosen
end

# PORT: pl-tabling.c sindex_assessment
# DIVERGES (TAB1 TB2): `counts` (a `Table`, key -> members) is a `Dict`.
"How a path would split the members no chosen path keys yet (pl-tabling.c `struct sindex_assessment`)."
mutable struct sindex_assessment
    path::UInt32
    keyed::Int                                          # members left with a key at the path
    squares::UInt64                                     # sum of their buckets' squared sizes
    counts::Dict{UInt32, Int}                           # key -> members left with that key
end

# PORT: pl-tabling.c answer
"An answer, a point into the answer trie (pl-tabling.c `struct answer`): the trie node's id."
struct answer
    node::Int                                           # Point into answer trie
end

# PORT: pl-tabling.h cluster
# DIVERGES: `members` (a `buffer` of `trie_node *` or of `suspension`, by `type`) is two vectors, one of them empty.
"An answer or suspension cluster of a worklist (pl-tabling.h `struct cluster`)."
mutable struct cluster{T}
    type::Int                                           # CLUSTER_*
    next::Union{Nothing, cluster{T}}
    prev::Union{Nothing, cluster{T}}
    answers::Vector{Int}                                # members of a CLUSTER_ANSWERS: trie_node ids
    suspensions::Vector{suspension{T}}                  # members of a CLUSTER_SUSPENSIONS
    sindex::Union{Nothing, sindex_table}                # Suspensions by key paths, or NULL
    sindex_tried::Int                                   # Size at which no key split them
    paired::Bool                                        # Suspensions met an answer cluster
end
cluster{T}(type::Int) where {T} =
    cluster{T}(type, nothing, nothing, Int[], suspension{T}[], nothing, 0, false)

# PORT: pl-tabling.h delay
"One condition of a delay list (pl-tabling.h `struct delay`): the answer trie's index and the node in it (0 for a negative one)."
struct delay
    variant::Int                                        # Answer trie
    answer::Int                                         # Answer in there (0 for negative)
end

# PORT: pl-tabling.h delay_set
"One conjunction of a delay info (pl-tabling.h `struct delay_set`)."
mutable struct delay_set
    offset::Int                                         # offset in delays
    size::Int                                           # size of the conjunction
    active::UInt32                                      # active members of conjunction
end

# PORT: pl-tabling.h delay_info
"The conditions under which an answer holds (pl-tabling.h `struct delay_info`)."
mutable struct delay_info
    variant::Int                                        # Variant trie node
    has_share_records::UInt32                           # We have variable sharing records
    delay_sets::Vector{delay_set}                       # The disjunctive conditions
    delays::Vector{delay}                               # Store for the delays
end
delay_info() = delay_info(0, UInt32(0), delay_set[], delay[])

# PORT: pl-tabling.h delay_usage
"The conditional answers one variant is a condition of (pl-tabling.h `struct delay_usage`)."
mutable struct delay_usage
    answers::Vector{Int}                                # trie_node ids of conditional answers
end

# ORIGINAL: upstream's `PL_local_data_t *owner` of a worklist and a component is only compared with `LD`. Here it is the engine's table of handles
# (`tbl_handles`, src/pl-global.jl), one per engine: the numbers in `ptr` are its slots, and a shared table does not keep the engine alive.
"The supertype of `tbl_handles`, the owner of the handles of worklists and components."
abstract type AbstractTblHandles end

# PORT: pl-tabling.h worklist
# DIVERGES: `C` is the type of `component` (`tbl_component{T}`, alias `tbl_worklist{T}` below) only to break the cycle
# worklist -> tbl_component -> worklist_set -> worklist; `delays`, `pos_undefined` are typed vectors (`pos_undefined`
# holds trie node ids); `predicate` is `Union{Nothing, definition{T}}`, `table` an index into the trie table.
"The worklist of a table under evaluation (pl-tabling.h `struct worklist`): its answer and suspension clusters."
mutable struct worklist{T, C}
    head::Union{Nothing, cluster{T}}                    # answer and dependency clusters
    tail::Union{Nothing, cluster{T}}
    riac::Union{Nothing, cluster{T}}                    # rightmost inner answer cluster
    free_clusters::Union{Nothing, cluster{T}}           # clusters to reuse
    magic::Int                                          # WORKLIST_MAGIC
    ground::Bool                                        # Ground call (early completion)
    executing::Bool                                     # $tbl_wkl_work/3 in progress
    in_global_wl::Bool                                  # already in global worklist
    negative::Bool                                      # this is a suspended negation
    neg_delayed::Bool                                   # Negative node was delayed
    has_answers::Bool                                   # At least one unconditional answer
    answer_completed::Bool                              # Is answer completed
    depend_abolish::Bool                                # Scheduled for depending abolish
    needs_answer_gc::Bool                               # Contains garbage answers
    undefined::Int                                      # #undefined answers
    component::Union{Nothing, C}                        # component I belong to
    table::Int                                          # My answer table (a trie index)
    predicate::Union{Nothing, definition{T}}            # Predicate we are associated with
    delays::Vector{delay}                               # Delayed answers
    pos_undefined::Vector{Int}                          # Positive undefined (trie node ids)
    # DIVERGES (TAB1 TB2): `ptr` is the handle Prolog sees (upstream `handle`, a word), 0: none yet;
    # see `tbl_pointer!` in src/pl-tabling.jl.
    ptr::Int                                            # the handle of this worklist (`LD->tabling.handles`)
    owner::Union{Nothing, AbstractTblHandles}           # Thread completing my table (its `tabling.handles`)
end
worklist{T, C}() where {T, C} = worklist{T, C}(
    nothing, nothing, nothing, nothing, WORKLIST_MAGIC, false, false, false, false,
    false, false,
    false, false, false, 0, nothing, 0, nothing, delay[], Int[], 0, nothing
)

# PORT: pl-tabling.h worklist_set
"A set of worklists (pl-tabling.h `struct worklist_set`); `W` is `worklist{T, tbl_component{T}}`."
mutable struct worklist_set{W}
    members::Vector{W}
end
worklist_set{W}() where {W} = worklist_set{W}(W[])

# PORT: pl-tabling.h component_set
"A set of components (pl-tabling.h `struct component_set`); `C` is `tbl_component{T}`."
mutable struct component_set{C}
    members::Vector{C}
end
component_set{C}() where {C} = component_set{C}(C[])

# PORT: pl-tabling.h tbl_component
# DIVERGES: `drop` (an anonymous struct) is flattened to `drop_symbol`, `drop_size`, `drop_gen_calls`, `drop_recompute`;
# `leader` is a trie index; `children` and `merged` are `component_set`s.
"A strongly connected component of the tabling evaluation (pl-tabling.h `struct tbl_component`)."
mutable struct tbl_component{T}
    magic::Int                                          # COMPONENT_MAGIC
    status::Int                                         # SCC_*
    neg_status::Int                                     # SCC_NEG_*
    simplifications::Int                                # # simplifications
    parent::Union{Nothing, tbl_component{T}}
    children::Union{Nothing, component_set{tbl_component{T}}}    # Child components
    merged::Union{Nothing, component_set{tbl_component{T}}}      # Child components
    worklist::Union{Nothing, worklist_set{worklist{T, tbl_component{T}}}}           # Worklist of current query
    created_worklists::Union{Nothing, worklist_set{worklist{T, tbl_component{T}}}}  # Worklists created
    delay_worklists::Union{Nothing, worklist_set{worklist{T, tbl_component{T}}}}    # Worklists in need for delays
    leader::Int                                         # Leading variant (a trie index)
    inferences::Int64                                   # At creation; cost when complete
    drop_symbol::Union{Nothing, T}                      # drop.symbol: Registered leader if droppable
    drop_size::Int                                      # drop.size: Memory of the table
    drop_gen_calls::UInt64                              # drop.gen_calls: gen_call at completion
    drop_recompute::Int64                               # drop.recompute: Cost to recompute if dropped
    # DIVERGES (TAB1 TB2): `ptr` is the handle Prolog sees (upstream `handle`, a word), 0: none yet.
    ptr::Int                                            # the handle of this component (`LD->tabling.handles`)
    owner::Union{Nothing, AbstractTblHandles}           # Thread that created me (its `tabling.handles`)
end
# ORIGINAL: upstream's `tbl_alloc` hands out zeroed memory (`PL_malloc` + the caller's init); a new component is `COMPONENT_MAGIC`
# with every other field NULL or 0.
tbl_component{T}() where {T} = tbl_component{T}(
    COMPONENT_MAGIC, SCC_ACTIVE, SCC_NEG_NONE, 0, nothing, nothing, nothing, nothing,
    nothing, nothing, 0, 0,
    nothing, 0, UInt64(0), 0, 0, nothing
)
# ORIGINAL: the worklist type of a term type `T`, the alias that closes the cycle `worklist` -> `tbl_component` -> `worklist_set`.
"A worklist of a term type `T` (pl-tabling.h `struct worklist`, its `component` a `tbl_component{T}`)."
const tbl_worklist{T} = worklist{T, tbl_component{T}}

# ── pl-idgset.h and the IDG structs of pl-tabling.h (TAB1 TB6) ─────────────────────────────────────
# DIVERGES (representation, for the whole block; docs/architecture.md TB6): a pointer to an IDG node is the Julia object
# (identity `===`); an `idg_set` (upstream: one word, 0, `pointer|IDG_SET_SINGLE` or an `idg_set_block *`) is a record of two
# fields, `single` and `block`, both `nothing` for the empty set; the `IDG_SET_DEAD` bit of an entry is the parallel
# `entry_dead` vector; the open addressing index after the entries is the vector `index`; an `idg_set_block **lingering`
# is the node that owns the list (`nothing`: NULL); `sizeof` of upstream's structs are the constants below, the bytes
# the table pool is charged with. The types are generic in the pointer type `P` (an `idg_node{T}`) to close the cycle
# `idg_node` -> `idg_set` -> `idg_node`, as `worklist{T, C}` does for the worklists. The registry has no mutex:
# see the header of src/pl-idgset.jl.

# PORT: pl-idgset.h IDG_SET_LINEAR_MAX
"A set block with more entries than this has an open addressing index (pl-idgset.h)."
const IDG_SET_LINEAR_MAX = 8
# PORT: pl-idgset.h IDG_REG_BASE_BITS
"The first registry block holds `1 << IDG_REG_BASE_BITS` slots (pl-idgset.h)."
const IDG_REG_BASE_BITS = 6
# PORT: pl-idgset.h IDG_REG_BLOCKS
"The number of registry blocks (pl-idgset.h)."
const IDG_REG_BLOCKS = 32
# PORT: pl-tabling.h IDG_NODE_MAGIC
"`idg_node.magic` (pl-tabling.h)."
const IDG_NODE_MAGIC = Int32(0x347e54d2)
# PORT: pl-tabling.h IDG_MDEP_MAGIC
"`idg_mdep.magic` (pl-tabling.h)."
const IDG_MDEP_MAGIC = Int32(0x745af3b0)
# PORT: pl-tabling.h IDG_MDEP_DEAD
# SYNC 11.0.4: dd910ca8a
"`idg_mdep.magic` of a freed dependency; see `free_mdep` (pl-tabling.h)."
const IDG_MDEP_DEAD = Int32(0x745af3b1)

# ORIGINAL (pl-idgset.h, pl-tabling.h, sizeof at the pin on a 64-bit build): the bytes upstream charges to the table pool.
# `idg_set_block` 24 (four `unsigned` and `older`; the entries and the index follow), `idg_node` 80 (with `stats`:
# pl-trie.h:43 defines O_TRIE_STATS), `idg_mono` 24 (three pointers).
"`sizeof(idg_set_block)` at the pin (pl-idgset.h): 24, the entries not included."
const SIZEOF_IDG_SET_BLOCK = 24
"`sizeof(idg_node)` at the pin (pl-tabling.h): 80."
const SIZEOF_IDG_NODE = 80
"`sizeof(idg_mono)` at the pin (pl-tabling.h): 24."
const SIZEOF_IDG_MONO = 24
"`sizeof(struct table)` at the pin (os/pl-table.h): 32 (two `int`s and three pointers)."
const SIZEOF_TABLE = 32
# SYNC: 11.1.0 (40 before it: `copied` is new)
"`sizeof(struct kvs)` at af9e2e7e (os/pl-table.h): 48."
const SIZEOF_KVS = 48
"`sizeof(struct symbol)` at the pin (os/pl-table.h): 16 (a key and a value)."
const SIZEOF_SYMBOL = 16

# PORT: pl-idgset.h idg_set_block
# DIVERGES: see the block note; `entries` has `capacity` slots (#undef past `count`), `entry_dead[i]` is entry i's
# `IDG_SET_DEAD`, `index` has `1 << index_bits` slots (empty: no index); the counts are `Int` (upstream `unsigned`).
"A block of the pointers of an IDG edge set (pl-idgset.h `struct idg_set_block`)."
mutable struct idg_set_block{P}
    count::Int                                          # entries in use (live and dead)
    capacity::Int                                       # allocated entries
    dead::Int                                           # entries with IDG_SET_DEAD
    index_bits::Int                                     # 0: no index
    older::Union{Nothing, idg_set_block{P}}             # next on the lingering list
    entries::Vector{P}                                  # the entries
    entry_dead::Vector{Bool}                            # IDG_SET_DEAD of each entry
    index::Vector{UInt32}                               # followed by the index
end

# PORT: pl-idgset.h idg_set
# DIVERGES: a record, not a tagged word: see the block note. Empty: both `nothing`; one pointer: `single`; else `block`.
"The edges of an IDG node in one direction (pl-idgset.h `idg_set`)."
mutable struct idg_set{P}
    single::Union{Nothing, P}                           # pointer|IDG_SET_SINGLE
    block::Union{Nothing, idg_set_block{P}}             # idg_set_block*
end
idg_set{P}() where {P} = idg_set{P}(nothing, nothing)

# PORT: pl-idgset.h idg_set_enum
"An enumeration of an IDG edge set (pl-idgset.h `struct idg_set_enum`)."
mutable struct idg_set_enum{P}
    set::idg_set{P}                                     # the set we enumerate
    pos::Int                                            # next position
end

# PORT: pl-idgset.h idg_registry
# DIVERGES: see the block note; a slot holds the node, `nothing` (a zeroed slot) or, free, the `Int` that upstream stores as
# `(next free+1)<<1|1` (`IS_FREE_SLOT`: the slot is an `Int`); `blocks` has `IDG_REG_BLOCKS` entries, `nothing`: not
# allocated; no `mutex` (the shared-table mutex stands for it, src/pl-idgset.jl).
"The IDG nodes of a thread (pl-idgset.h `struct idg_registry`)."
mutable struct idg_registry{P}
    references::Int                                     # the thread and the nodes
    count::Int                                          # slots in use (high water)
    free::Int                                           # first free slot+1 (0: none)
    pool::Union{Nothing, alloc_pool}                    # table pool the slots come from
    blocks::Vector{Union{Nothing, Vector{Union{Nothing, Int, P}}}}  # node or (next free+1)<<1|1
end

# PORT: pl-tabling.h idg_mdep
# DIVERGES: the union `next` is `Union{N, idg_mdep{T, N}}` (upstream tells them apart by `magic`); `queue` (a `Buffer` of
# unprocessed answers) holds answer node ids; `index_node` is a node id of the child's `mono_index` trie (0: NULL); the
# monotonic dependencies are TB7's (B6): TB6 declares the struct the IDG node holds.
"A monotonic dependency of an IDG edge, a link of a chain that ends in the child node (pl-tabling.h `struct idg_mdep`)."
mutable struct idg_mdep{T, N}
    magic::Int32                                        # IDG_MDEP_MAGIC
    lazy::Bool                                          # Dependency is lazy
    hash::UInt32                                        # Murmur hash of dependency
    dependency::Union{Nothing, fastheap_term{T}}        # dependency structure
    next::Union{N, idg_mdep{T, N}}                      # Final child node or other dependency
    queue::Vector{Int}                                  # Unprocessed answers
    index_node::Int                                     # Leaf in the child's mono_index
    same_key::Union{Nothing, idg_mdep{T, N}}            # Next dependency on index_node
end

# PORT: pl-tabling.h idg_mono
# DIVERGES: a `TablePP` keyed on a node is a `name_table` (a node is hashed and compared by identity, as the pointer key): the parents of a
# shared table add and remove their dependency while others read, without a lock as upstream (S13PKLOCK3). `nothing`: NULL; `index` is a trie
# index (0: NULL) and `index_deps` is keyed on its leaf node ids.
"The monotonic dependencies of an IDG node (pl-tabling.h `struct idg_mono`)."
mutable struct idg_mono{T, N}
    deps::Union{Nothing, name_table{N, idg_mdep{T, N}}} # parent -> idg_mdep chain
    index::Int                                          # Monotonic dependencies by skeleton
    index_deps::Union{Nothing, Dict{Int, idg_mdep{T, N}}}  # index leaf -> its dependencies
end

# PORT: pl-tabling.h idg_node
# DIVERGES: `atrie` is the answer trie's index in `gd.tries` (a `trie *` is an `Int`, the TB0 block note); `affected` and
# `dependent` hold the parent and child nodes (see the block note); `lingering` is the list of replaced blocks of both
# sets; `registry_index` is 0-based as upstream's slot; the bit-fields are `Bool`s; `stats` is two fields (O_TRIE_STATS).
# `falsecount` is `@atomic`: the C raises and lowers it with `ATOMIC_INC` and `ATOMIC_DEC` where a change is propagated, as two threads may
# change the count of one shared node; its other reads and writes are plain in the C and `:monotonic` here.
"A node of the incremental dependency graph (pl-tabling.h `struct idg_node`)."
mutable struct idg_node{T}
    magic::Int32                                        # IDG_NODE_MAGIC
    concurrent::Bool                                    # Other threads modify the sets
    atrie::Int                                          # answer trie
    affected::idg_set{idg_node{T}}                      # parent IDG nodes
    dependent::idg_set{idg_node{T}}                     # child IDG nodes
    @atomic lingering::Union{Nothing, idg_set_block{idg_node{T}}}  # replaced blocks of both sets
    mono::Union{Nothing, idg_mono{T, idg_node{T}}}      # monotonic dependencies or NULL
    registry::Union{Nothing, idg_registry{idg_node{T}}} # registry we are in
    registry_index::Int                                 # our slot in it
    answer_count::Int                                   # #answers in previous complete state
    @atomic falsecount::UInt32                          # Invalidate count (`unsigned`: a count below zero wraps)
    stats_invalidated::Int                              # stats.invalidated: # times it was invalidated
    stats_reevaluated::Int                              # stats.reevaluated: # times it was re-evaluated
    new_answer::Bool                                    # Update generated a new answer
    reevaluating::Bool                                  # currently re-evaluating
    aborted::Bool                                       # re-evaluation was aborted
    monotonic::Bool                                     # Associated predicate is monotonic
    lazy::Bool                                          # Lazy monotonic node
    lazy_queued::Bool                                   # There are answers queued
    force_reeval::Bool                                  # Forced reevaluation for monotonic
    mono_reevaluating::Bool                             # Monotonic reevaluation in progress
    tt_notrail::Bool                                    # Do not trail new monotonic answers
    tt_new_dep::Bool                                    # New dependency on transition mod
    mono_dep_seen::Bool                                 # Has had a monotonic dependency
end
# ORIGINAL: the zeroed node of `idg_new` (`memset(n, 0, sizeof(*n))`, then `magic` and `atrie`).
idg_node{T}(atrie::Int) where {T} = idg_node{T}(
    IDG_NODE_MAGIC, false, atrie, idg_set{idg_node{T}}(), idg_set{idg_node{T}}(),
    nothing, nothing, nothing,
    0, 0, 0, 0, 0, false, false, false, false, false, false, false, false, false, false,
    false
)

# ORIGINAL (S13EJ): the type of `gd.tries`, a growable vector that is read without a lock while another thread adds to it.
# DIVERGES: upstream has no such table: its tries are heap pointers, which never move. An entry is written once and never replaced; `push!`
# holds `lock`, fills a longer `storage` first when the old one is full, writes the entry, then stores `storage` and `count` (release);
# a reader loads `count`, then `storage` (acquire), so the storage it gets holds every entry it counted. The parameter is the entry type
# (`trie{T}` has a field of this type). A copy of a database gets a table and a lock of its own (as `trie_stripes`).
# Since S13BLOBREL5 the entry of a destroyed trie is emptied (`trie_forget!`, under `lock`: a longer `storage` may be under way), its number
# is not given out again. `t[i]` of an emptied entry raises a TypeError: the C would read a freed trie there. It is not a `module_blocks`:
# its adds and reads are safe already, and `t[i]` stays an `R` for the readers that own the trie. `trie_entry` is for a number that may be old.
"The tries of a database by number: `push!` takes the lock, a read takes none."
mutable struct trie_table{R} <: AbstractVector{R}
    @atomic storage::Memory{Union{Nothing, R}}          # the entries (`nothing`: destroyed); places above `count` are not assigned
    @atomic count::Int                                  # the entries published
    const lock::ReentrantLock                           # the writers'
end
trie_table{R}() where {R} =
    trie_table{R}(Memory{Union{Nothing, R}}(undef, 0), 0, ReentrantLock())
Base.size(t::trie_table) = ((@atomic :acquire t.count),)
Base.IndexStyle(::Type{<:trie_table}) = IndexLinear()
function Base.getindex(t::trie_table{R}, i::Int)::R where {R}
    1 <= i <= (@atomic :acquire t.count) || throw(BoundsError(t, i))

    return (@atomic :acquire t.storage)[i]::R
end

"The entry `i` of `t`, or `nothing` when there is none or its trie was destroyed."
function trie_entry(t::trie_table{R}, i::Int)::Union{Nothing, R} where {R}
    1 <= i <= (@atomic :acquire t.count) || return nothing
    return (@atomic :acquire t.storage)[i]
end

"Empty the entry `i` of `t` if it holds `x`."
function trie_forget!(t::trie_table{R}, i::Int, x::R)::Nothing where {R}
    lock(t.lock)
    try
        trie_entry(t, i) === x && ((@atomic :acquire t.storage)[i] = nothing)
    finally
        unlock(t.lock)
    end
    return nothing
end
function Base.push!(t::trie_table{R}, x::R)::trie_table{R} where {R}
    lock(t.lock)
    try
        n = @atomic :acquire t.count
        s = @atomic :acquire t.storage
        if n == length(s)
            s2 = Memory{Union{Nothing, R}}(undef, max(8, 2 * n))
            copyto!(s2, 1, s, 1, n)
            s2[n + 1] = x
            @atomic :release t.storage = s2
        else
            s[n + 1] = x
        end
        @atomic :release t.count = n + 1
    finally
        unlock(t.lock)
    end

    return t
end

function Base.deepcopy_internal(t::trie_table{R}, stay::IdDict) where {R}
    haskey(stay, t) && return stay[t]::trie_table{R}
    y = trie_table{R}()
    stay[t] = y                                         # first: a trie of the table names the table (`registry`)
    n = length(t)
    s = Memory{Union{Nothing, R}}(undef, n)             # the numbers stay: an emptied entry is copied as one
    for i in 1:n
        x = trie_entry(t, i)
        s[i] = x === nothing ? nothing : Base.deepcopy_internal(x, stay)::R
    end
    @atomic :release y.storage = s
    @atomic :release y.count = n

    return y
end

# MOVED after `tbl_worklist` (TAB1 TR1 rebased on TB0): `trie{T}.worklist` is a `tbl_worklist{T}`, a field type must be defined before it.
# PORT: pl-trie.h trie
# DIVERGES (audit D-0453 Q3, Q5): `nodes` is the arena of the trie's nodes, id 1 the root (upstream embeds `root`); `blocks`
# the arena of children blocks (an id >= 1); `free_ids` and `free_blocks` the slots of freed nodes and blocks; `alloc_pool` is the last field (TRIECH: a table's tries have one and the allocation sites of src/pl-trie.jl charge it with the sizes of `SIZEOF_TRIE` etc.; `trie_new/1` passes NULL, pl-trie.c:2496), then `tid`, `stats.wait`, `stats.deadlock` as `tid`, `stats_wait`, `stats_deadlock` (TABWAIT1; only the wait-for graph writes the two counters, `take_trie` is TH1's); `mem.lingering` is `lingering` (block ids, TRIE_CONCURRENT tries), `mem.chunks` is `chunks`; `serial` is the trie's number in
# `gd.tries` (the blob's payload). `data.worklist` and `data.predicate` are TB0's types (the struct sits after `tbl_worklist` for that), `data.IDG` is TB6's `idg_node{T}` (`nothing`: NULL); `data.variant` is a node id.
# `magic`, `references`, `node_count`, `value_count`, `flags` are `Int`/`UInt32`. `records`/`free_records` (part B): a node value that is
# neither an atom nor a tagged integer is a `record` (upstream: a pointer, `isRecord(w)` = low two bits 0); here the word is `index << 2`, the index into `records`.
# `clause_cref` (TR4, after `clause`) is the reference `assertDefinition!` gave the compiled clause: upstream's `clause_clref(dbref)` returns
# that reference, the kernel's returns the clause, so `compile_trie` keeps it for S_TRIE_GEN's TRUST_CLAUSE (audit D-0487 item 2).
"A trie of terms `T` (pl-trie.h `struct trie`)."
mutable struct trie{T}
    symbol::word                                        # the associated symbol (0: none yet)
    magic::Int32                                        # TRIE_MAGIC
    @atomic references::Int                             # access count
    node_count::Int                                     # # nodes
    value_count::Int                                    # # nodes with a value
    flags::UInt32                                       # misc flags
    nodes::trie_arena{trie_node}                        # root (id 1) and the other nodes
    blocks::trie_arena{Union{Nothing, trie_children_block}} # the children blocks
    free_ids::Vector{Int}                               # node ids to reuse
    free_blocks::Vector{Int}                            # block ids to reuse
    indirects::Union{Nothing, indirect_table{T}}        # indirect values
    clause::word                                        # compiled representation: its clause blob's atom word, `fail`, or 0
    clause_cref::Union{Nothing, ClauseRef{T}}           # (TR4: the reference assertDefinition! gave the compiled clause; nothing: none)
    chunks::Union{Nothing, trie_node_chunk}             # node chunks
    lingering::Vector{Int}                              # ids of replaced children blocks of a TRIE_CONCURRENT trie, freed by free_lingering_blocks
    lookups::Int                                        # stats.lookups
    gen_call::Int                                       # stats.gen_call
    worklist::Union{Nothing, Int, tbl_worklist{T}}      # data.worklist (TB0's worklist; nothing: NULL; an Int: the sentinel WL_GROUND / WL_DYNAMIC, TB1)
    variant::Int                                        # data.variant: a node id of the variant trie (TB0)
    IDG::Union{Nothing, idg_node{T}}                    # data.IDG (TB6; nothing: NULL)
    predicate::Union{Nothing, definition{T}}            # data.predicate
    serial::Int                                         # the trie's number in `gd.tries` (0: not registered)
    records::trie_arena{Union{Nothing, record{T}}}      # the recorded values of the nodes (a value word `index << 2`), `nothing`: a free slot
    free_records::Vector{Int}                           # slots of `records` to reuse
    registry::trie_table{trie{T}}                       # the database's trie table `gd.tries`, shared by reference (TB1: a TriePtr value names a trie by number)
    alloc_pool::Union{Nothing, alloc_pool}              # node allocation pool (TRIECH: pl-trie.h `alloc_pool`; nothing: NULL, `trie_new/1`'s tries)
    bytes::Int                                          # Allocated from alloc_pool (SYNC 11.0.4: 40ffd489f)
    tid::Int                                            # tid of the thread that owns (is completing) a shared table (0: none; TABWAIT1)
    stats_wait::Int                                     # stats.wait: times waited for (O_PLMT; TABWAIT1)
    stats_deadlock::Int                                 # stats.deadlock: times involved in a deadlock (O_PLMT; TABWAIT1)
end

# ── trie_gen/2,3: the enumeration state (pl-trie.c :3260-3360), since TR2 ─────────────────────────────────────────────────────────

# PORT: pl-trie.c child_iter
# (moved here from pl-trie.jl by TR2: the enumeration's `trie_branch` holds one, and the local data holds the states.)
"An iterator over the children of a node (pl-trie.c `child_iter`): `pos` is the number of entries it has passed."
mutable struct child_iter
    parent::Int
    pos::Int
end

# PORT: pl-trie.c qframe
# DIVERGES: the pointers are locations: a global position (0 is upstream's NULL); `parent` is the index+1 of the frame below, as upstream.
"A query frame with arguments left: where the walk resumes when the compound it entered ends (pl-trie.c `qframe`)."
struct qframe
    term::Int                                           # next argument (a global position)
    size::Int                                           # arguments left
    last::Int                                           # last nonvar argument, or 0
    rest::Bool                                          # a nonvar left here or below
    parent::Int                                         # frame below, as index+1; 0: none
end

# PORT: pl-trie.c qcursor
# DIVERGES: `term` and `last` are global positions, 0 for NULL; the cursor is a mutable record (upstream copies the struct by value:
# `copy_cursor!`).
"The pruning cursor through the query of `trie_gen` (pl-trie.c `qcursor`): `term` is 0 when `size` is 0, and before the root key, when `size` is 1."
mutable struct qcursor
    term::Int                                           # next argument of the query
    size::Int                                           # arguments left in this frame
    last::Int                                           # last nonvar argument, or 0
    frame::Int                                          # frame to pop to, as index+1
    need::Int                                           # stored subterms left to skip
    open::Int                                           # compounds opened while skipping
    prune::Bool                                         # false: no longer pruning
end
qcursor() = qcursor(0, 0, 0, 0, 0, 0, false)

# PORT: pl-trie.c ch_mode as CH_ONE
"How a choice of `trie_gen` advances (pl-trie.c `ch_mode`): `CH_ONE` single child, `CH_ENUM` enumerate the children of `iter.parent`, `CH_VARS` the equal key then the variables."
const CH_ONE = 0
const CH_ENUM = 1
const CH_VARS = 2

# PORT: pl-trie.h size_abstract
# DIVERGES: `size` is an `Int`; `typemax(Int)` stands for upstream's `(size_t)-1` (no limit).
"The abstraction `trie_lookup_abstract` applies: below depth `from_depth` each term is limited to `size` compounds (pl-trie.h)."
struct size_abstract
    from_depth::Int                                             # start below depth
    size::Int                                                   # limit each term to size
end

# PORT: pl-trie.c trie_choice
# DIVERGES: `child` is a node id; `branch` is the 1-based index of its `trie_branch` (0: none; upstream's is 0-based and unused for CH_ONE).
"A node on the path `trie_gen` is on: the child taken, and how to find the next one (pl-trie.c `trie_choice`)."
mutable struct trie_choice
    key::word
    child::Int
    mode::Int                                           # CH_*
    branch::Int
end
trie_choice() = trie_choice(word(0), 0, CH_ONE, 0)

# PORT: pl-trie.c trie_branch
"What a choice that can advance keeps, on a second stack (pl-trie.c `trie_branch`)."
mutable struct trie_branch
    iter::child_iter                                    # parent and position
    var_mask::UInt32                                    # variables left to try
    attvar_mask::UInt32                                 # attributed ones, tried next
    var_index::Int
    epoch::Int                                          # epoch `cursor` belongs to
    var_tag::word                                       # TAGEX_VAR or TAGEX_TRIE_ATTVAR
    novar::word
    frames::Int                                         # frames in use when it was made
    cursor::qcursor                                     # the cursor before this node
end
trie_branch() = trie_branch(
    child_iter(0, 0), UInt32(0), UInt32(0), 0, 0, word(0), word(0), 0, qcursor()
)

# PORT: pl-trie.c trie_gen_state
# DIVERGES: a record of the local data's pool `ld.trie_gens` (a `foreign_state_pool`), its index the `REDO_PTR` context (upstream
# keeps a C-stack copy until the first retry, then `allocForeignState`); the three buffers are Vectors reused between enumerations,
# `choices` and `branches` hold records made once, in use up to `nch` and `nbr`, so a step allocates nothing; `tr === nothing` marks a
# free record (upstream: `allocated`); no `gbase_seen` (the kernel's stacks do not move positions, see `check_epoch!`); `before` and
# `cur` are the two scratch cursors of `next_choice0!` (upstream's stack locals).
"The state of one `trie_gen/2,3` enumeration (pl-trie.c `trie_gen_state`)."
mutable struct trie_gen_state{T}
    tr::Union{Nothing, trie{T}}                         # trie we operate on
    vflags::UInt32                                      # TN_PRIMARY or TN_SECONDARY
    epoch::Int                                          # kept cursors of this epoch are valid
    gc_seen::Int                                        # GC count the epoch started at
    key::Int                                            # term reference of the query
    resume::Bool                                        # the top choice advanced, not yet descended
    choices::Vector{trie_choice}                        # the path: choices[1:nch]
    nch::Int
    branches::Vector{trie_branch}                       # branches of advancing choices: branches[1:nbr]
    nbr::Int
    frames::Vector{qframe}                              # query frames the cursors share
    before::qcursor
    cur::qcursor
end
trie_gen_state{T}() where {T} = trie_gen_state{T}(
    nothing, UInt32(0), 1, 0, 0, false, trie_choice[], 0, trie_branch[], 0, qframe[],
    qcursor(), qcursor()
)

# PORT: pl-tabling.c wkl_step_state
# (pl-tabling.c:144-159 at the pin)
# DIVERGES (TAB1 TB2): `answer` is the node id of the current answer in the answer trie of `list` (upstream: a pointer to the
# `answer` in the cluster; 0 is upstream's NULL node, the negative dummy); `suspensions.base`, `.top`, `.here` are member numbers
# of `scp` from 0, `base` always 0 so it is not kept (`top`, `here`); `keys` has SINDEX_MAX+1 entries, entry 1 unused, so the
# key of argument `i` is at `i + 1` (upstream's `skeys--` before `suspension_matches_index`); `keys_inited` a `Bool`. A record of
# `ld.tabling.wkl_states` (upstream: `allocForeignState`).
"The state of `'\$tbl_wkl_work'/6` between its answers (pl-tabling.c `wkl_step_state`)."
mutable struct wkl_step_state{T}
    list::Union{Nothing, tbl_worklist{T}}               # worklist we enumerate
    acp::Union{Nothing, cluster{T}}                     # Current answer cluster
    scp::Union{Nothing, cluster{T}}                     # Current suspension cluster
    answer::Int                                         # Current answer (a node id; 0: NULL)
    acp_index::Int                                      # Index in answer cluster
    top::Int                                            # suspensions.top: last member of scp
    here::Int                                           # suspensions.here: current member of scp
    keys_inited::Bool                                   # #Initialized keys
    keys::Vector{sindex_key}                            # suspension matching
    sindex::Union{Nothing, sindex_table}                # Index of scp or NULL
    candidates::Int                                     # CAND_*
end
# ORIGINAL: a fresh state record (upstream's `allocForeignState` memory, every field set by the first call).
wkl_step_state{T}() where {T} =
    wkl_step_state{T}(
        nothing, nothing, nothing, 0, 0, -1, -1, false, sindex_key[], nothing, 0
    )

# PORT: pl-tabling.c idg_propagate_state
# DIVERGES (TAB1 TB6): the `segstack` with its local `buf[100]` is a `Vector` used as a stack (`pushSegStack` is `push!`,
# `popSegStack` is `pop!`); `incomplete` is `nothing` for NULL. It sits after `trie{T}`, the type of `incomplete`.
"The state of a falsecount propagation over the IDG (pl-tabling.c `idg_propagate_state`)."
mutable struct idg_propagate_state{T}
    modified::Int                                       # (unused upstream too)
    incomplete::Union{Nothing, trie{T}}                 # hit an incomplete trie
    child::idg_node{T}                                  # node whose affected we walk
    en::idg_set_enum{idg_node{T}}
    stack::Vector{idg_node{T}}                          # segstack stack (+ buf)
end

# PORT: pl-tabling.c idg_edge_state
# DIVERGES (TAB1 TB6): a record of `ld.tabling.idg_edge_states` (upstream: on the C stack, copied to `allocForeignState`
# memory by `save_idg_edge_state`), its index the REDO_PTR context; `atrie`, `set`, `dir` (an atom, upstream `atom_t` 0) and
# `dependencies` are `nothing` for NULL, `deptrie` too; the ints are `Bool`s.
# SYNC: 10.1.21 cc3f74fa5: `deptrie` is the trie. Its symbol may be a local atom, for which this state is no root.
"The state of an enumeration of IDG edges, `'\$idg_edge'/3` and `'\$idg_false_edge'/3` (pl-tabling.c `idg_edge_state`)."
mutable struct idg_edge_state{T}
    atrie::Union{Nothing, trie{T}}
    set::Union{Nothing, idg_set{idg_node{T}}}
    en::Union{Nothing, idg_set_enum{idg_node{T}}}
    dir::Union{Nothing, T}
    fixed_dir::Bool
    allocated::Bool
    monotonic::Bool
    lazy::Bool
    force_reeval::Bool
    dyn_or_complete::Bool
    deptrie::Union{Nothing, trie{T}}
    dependencies::Union{Nothing, idg_mdep{T, idg_node{T}}}
end
# ORIGINAL: the zeroed state (`memset(state, 0, sizeof(*state))`), also the record `foreign_state_pool` makes.
idg_edge_state{T}() where {T} = idg_edge_state{T}(
    nothing, nothing, nothing, nothing, false, false, false, false, false, false,
    nothing, nothing
)

# PORT: pl-tabling.c pair_map
# DIVERGES (TAB1 TB6): the `pair_count` entries are parallel vectors in the order the pairs are first met, found through
# `index`, keyed on the `objectid`s of the two definitions (identity, as upstream's `uintptr_t` pair; `b` `nothing` is
# 0); upstream's open addressing table (`pair_hash`, `pair_map_find`, the 70% growth) lists them in slot order, an
# order of addresses. `pair_map_init` (src/pl-tabling.jl) makes the empty map, `pair_map_free` empties it, `pair_map_find` is the `Dict` lookup.
"A map from a pair of definitions to two counters, aggregating the IDG per predicate (pl-tabling.c `pair_map`)."
mutable struct pair_map{T}
    a::Vector{definition{T}}                            # pair_count.a
    b::Vector{Union{Nothing, definition{T}}}            # pair_count.b
    count::Vector{Int}                                  # pair_count.count
    invalid::Vector{Int}                                # pair_count.invalid
    index::Dict{Tuple{UInt, UInt}, Int}                 # (a, b) -> entry
end
pair_map{T}() where {T} = pair_map{T}(
    definition{T}[], Union{Nothing, definition{T}}[], Int[], Int[],
    Dict{Tuple{UInt, UInt}, Int}()
)

# PORT: pl-tabling.h tbl_status
# DIVERGES: `hsc` and `iac` are `Bool`s; the chain `prev` of saved states is `Union{Nothing, tbl_status{T}}`.
"The tabling status saved across a `break/0` or an event hook (pl-tabling.h `struct tbl_status`)."
mutable struct tbl_status{T}
    scc::Union{Nothing, tbl_component{T}}               # The SCC we are working on
    prev::Union{Nothing, tbl_status{T}}                 # Older saved status
    hsc::Bool                                           # We have an active SCC
    iac::Bool                                           # We are in answer completion
    iap::Int32                                          # We are in assert propagation
    fresh::Union{Nothing, tbl_component{T}}             # Fresh, leader not running (SYNC 11.0.4: 5c75c0cd1)
end
tbl_status{T}() where {T} = tbl_status{T}(
    nothing, nothing, false, false, Int32(0), nothing
)

# ── the stack collector's statistics (G1-GC, piece G1-1; pl-incl.h:1592-1630, :2546, :2354-2411, :2756-2772) ──
# PORT: pl-incl.h SMALLSTACK
"The `small` of a stack's collection policy: below this many bytes above the last collection no request is made (pl-incl.h `SMALLSTACK`, `32 * 1024`)."
const SMALLSTACK = 32 * 1024

# PORT: pl-incl.h GC_FAST_POLICY
"The only stack policy (pl-incl.h `GC_FAST_POLICY`: \"not really used yet\")."
const GC_FAST_POLICY = 1

# PORT: pl-incl.h GC_STAT_WINDOW_SIZE
"How many collections the statistics keep (`gc_stats.last`) and how many aggregates (`gc_stats.aggr`) (pl-incl.h)."
const GC_STAT_WINDOW_SIZE = 3

# PORT: pl-incl.h SIG_PROLOG_OFFSET
"The number of the first Prolog (virtual) signal (pl-incl.h)."
const SIG_PROLOG_OFFSET = 32

# PORT: pl-incl.h SIG_GC
# DIVERGES: the number names a bit of `ld_gc.sig_pending`
# (`raiseSignal`, `pendingGcSignal`, src/pl-gc.jl), served by `handleSignals` (src/pl-setup.jl; G1-C). `VSIG_GC` is 1 (the enum order is ATOM_GC, GC, THREAD_SIGNAL, CLAUSE_GC, then the unwind and halt signals, TUNE_GC).
"The virtual signal asking the run loop to collect (`SIG_PROLOG_OFFSET + VSIG_GC`, pl-incl.h)."
const SIG_GC = SIG_PROLOG_OFFSET + 1

# PORT: pl-incl.h SIG_TUNE_GC
"The virtual signal asking for the `prolog:tune_gc/3` hook (`SIG_PROLOG_OFFSET + VSIG_TUNE_GC`, pl-incl.h)."
const SIG_TUNE_GC = SIG_PROLOG_OFFSET + 6

# PORT: pl-incl.h SIG_TRACE_GC
"The virtual signal asking for the queued `trace_gc` messages to be printed (`SIG_PROLOG_OFFSET + VSIG_TRACE_GC`, pl-incl.h)."
const SIG_TRACE_GC = SIG_PROLOG_OFFSET + 7

# PORT: pl-incl.h gc_stat
# DIVERGES: `local` is a Julia keyword: the field is `local_used`; `size_t` is `Int`, `gc_reason_t` (`uint64_t`) is `UInt64`.
"The numbers of one collection (pl-incl.h `struct gc_stat`): the stacks' used bytes before and after, the CPU times, the reason bits."
mutable struct gc_stat
    global_before::Int                                          # global stack before
    global_after::Int                                           # global stack after
    trail_before::Int                                           # trail stack before
    trail_after::Int                                            # trail stack after
    local_used::Int                                             # local stack (`local`)
    gc_time::Float64                                            # time spent on last GC
    prolog_time::Float64                                        # real work CPU before this GC
    reason::UInt64                                              # gc_reason_t
end
gc_stat() = gc_stat(0, 0, 0, 0, 0, 0.0, 0.0, UInt64(0))

# PORT: pl-incl.h gc_stats as gc_totals
# DIVERGES: the anonymous `totals` struct is its own type (`gc_totals`); the arrays are vectors of GC_STAT_WINDOW_SIZE `gc_stat`s; the two ring
# indexes stay 0-based as upstream (`last[last_index + 1]`).
"The running totals of the stack collector (pl-incl.h `gc_stats.totals`)."
mutable struct gc_totals
    collections::Int64                                          # # garbage collections
    minor_collections::Int64                                    # of which generational
    global_gained::Int64                                        # global stack bytes gained
    trail_gained::Int64                                         # trail stack bytes gained
    time::Float64                                               # time spent in GC
end
gc_totals() = gc_totals(0, 0, 0, 0, 0.0)

# PORT: pl-incl.h gc_stats
"The statistics of the stack collector of one thread (pl-incl.h `struct gc_stats`): the last three collections, the aggregates over them, the CPU clock, the pending request."
mutable struct gc_stats
    last::Vector{gc_stat}                                       # window of the last collections
    aggr::Vector{gc_stat}                                       # aggregates over `last`
    last_index::Int                                             # next entry of `last` (0-based)
    aggr_index::Int                                             # next entry of `aggr` (0-based)
    thread_cpu::Float64                                         # thread CPU time at the last gc_stat_start/end
    request::UInt64                                             # gc_reason_t: why a collection was requested
    totals::gc_totals
end
gc_stats() = gc_stats(
    [gc_stat() for _ in 1:GC_STAT_WINDOW_SIZE],
    [gc_stat() for _ in 1:GC_STAT_WINDOW_SIZE], 0, 0, 0.0, UInt64(0), gc_totals()
)

# PORT: pl-incl.h GC_TRACE_QUEUE_SIZE
"How many `trace_gc` events one thread queues before it drops them (pl-incl.h)."
const GC_TRACE_QUEUE_SIZE = 8

# PORT: pl-incl.h gc_trace_type
"What a queued `trace_gc` event reports: a collection, a minor one, a stack shift (pl-incl.h `gc_trace_type`)."
@enum gc_trace_type GC_TRACE_GC GC_TRACE_MINOR_GC GC_TRACE_SHIFT

# PORT: pl-incl.h gc_trace_event
"One queued `trace_gc` event (pl-incl.h): its type, the sizes `print_gc_trace` prints, the CPU time used."
struct gc_trace_event
    type::gc_trace_type
    v::NTuple{6, Int}                                           # see print_gc_trace()
    time::Float64                                               # CPU time used
end

# PORT: pl-incl.h gc_trace_queue
# DIVERGES: the queued events are a vector whose length is upstream's `count` (at most `GC_TRACE_QUEUE_SIZE`).
"The `trace_gc` events that wait for the signal `SIG_TRACE_GC` (pl-incl.h)."
mutable struct gc_trace_queue
    events::Vector{gc_trace_event}
    dropped::Int64                                              # # events that did not fit
end
gc_trace_queue() = gc_trace_queue(gc_trace_event[], 0)

# PORT: pl-incl.h pl_gc_status_t
"The collector's blocking state (pl-incl.h `pl_gc_status_t`): `blocked` counts `blockGC` calls, `active` is set while it runs."
mutable struct pl_gc_status_t
    blocked::Int                                                # GC is blocked
    active::Bool                                                # GC is active
end
pl_gc_status_t() = pl_gc_status_t(0, false)

# PORT: pl-incl.h pl_shift_status_t
"The stack shifter's state (pl-incl.h `pl_shift_status_t`): the time spent shifting, the inference count it last ran at, whether it is blocked, how many shifts of each stack."
mutable struct pl_shift_status_t
    time::Float64                                               # time spent in stack shifts
    inferences::Int64                                           # inferences when last shifted (uint64_t)
    blocked::Int                                                # shifting is blocked
    local_shifts::Int                                           # # local stack shifts
    global_shifts::Int                                          # # global stack shifts
    trail_shifts::Int                                           # # trail stack shifts
end
pl_shift_status_t() = pl_shift_status_t(0.0, 0, 0, 0, 0, 0)

# PORT: pl-incl.h Stack as gc_stack_policy
# DIVERGES: the part of `struct stack` that the shifter and the collector are tuned by; the kernel's stacks are not structs (`base`, `top`, `max`, `spare` and
# `def_spare` are fields of the local data), so `ld_gc` holds one of these for each of the four stacks. `min_free` is in positions. The initial values are
# `init_stack`'s (pl-setup.c:1580-1594) and `gcPolicy`'s (:1690-1704).
"The parameters of one stack (`struct stack`'s `gced_size`, `small`, `factor`, `gc`, `policy`, `min_free`, pl-incl.h)."
mutable struct gc_stack_policy
    gced_size::Int                                              # size after last GC
    small::Int                                                  # Stack is small
    factor::Int                                                 # How eager we are
    gc::Bool                                                    # Can be GCed?
    policy::Int                                                 # GC_*_POLICY
    min_free::Int                                               # Free left when trimming
end
gc_stack_policy(gc::Bool, min_free::Int=STACK_MIN_FREE) =
    gc_stack_policy(
        0, gc ? SMALLSTACK : 0, gc ? 3 : 0, gc, gc ? GC_FAST_POLICY : 0, min_free
    )

# PORT: pl-thread.h L_MISC
# (L_MISC .. L_GENERATION: the mutex ids)
# (swipl-devel pl-thread.h:242-271 at the pin; the order is the order of `_PL_mutexes[]`, pl-thread.c:302-337)
# DIVERGES (TH1-B, representation only): the ids start at 0 as the C enumeration; Int constants. The Windows-only
# L_DDE (30) and L_CSTACK (31) are left out. Index 7 is L_MUTEX, and L_UMUTEX is 23.
const L_MISC = 0
const L_ALLOC = 1
const L_REHASH_ATOMS = 2
const L_FLAG = 3
const L_FUNCTOR = 4
const L_RECORD = 5
const L_THREAD = 6
const L_MUTEX = 7
const L_PREDICATE = 8
const L_MODULE = 9
const L_SRCFILE = 10
const L_TABLE = 11
const L_BREAK = 12
const L_FILE = 13
const L_SEETELL = 14
const L_PLFLAG = 15
const L_OP = 16
const L_INIT = 17
const L_TERM = 18
const L_FOREIGN = 19
const L_OS = 20
const L_LOCALE = 21
const L_SORTR = 22
const L_UMUTEX = 23
const L_INIT_ATOMS = 24
const L_CGCGEN = 25
const L_EVHOOK = 26
const L_OSDIR = 27
const L_ALERT = 28
const L_GENERATION = 29

# PORT: pl-thread.c procps_entry
"One cached /proc entry of the thread CPU times (pl-thread.c): the thread id (0: free), the descriptor, where the numbers start, the uses."
mutable struct procps_entry
    tid::Int                                            # tid: process id
    fd::Int                                             # fd: file descriptor
    offset::Int                                         # offset: start of numbers
    usecoount::Int                                      # usecoount
end
procps_entry() = procps_entry(0, 0, 0, 0)

# PORT: pl-thread.c CACHED_PROCPS_ENTRIES
"The number of cached /proc entries (pl-thread.c: 5)."
const CACHED_PROCPS_ENTRIES = 5

# PORT: pl-global.h TRIE_STRIPES
"The number of write-lock stripes of the concurrent tries and the IDG sets (pl-global.h:50 at the pin: 256)."
const TRIE_STRIPES = 256

# PORT: pl-global.h stripes as trie_stripes
# (pl-global.h:203 at the pin: `simpleMutex stripes[TRIE_STRIPES]`, initialised by `initTries` pl-trie.c:5228-5229; IDG1)
# DIVERGES (representation only): (1) the stripes are a struct of their own, a field of `PL_global_data` (`tries` is taken by the
# vector of the tries a blob names). (2) a stripe is a `ReentrantLock` (upstream: a `simpleMutex`, which does not re-enter): the
# one writer of a stripe never takes a second one (pl-idgset.c:73-75), so a re-entry cannot arise from the ported callers, and the
# error of a relock would only differ for a caller that is itself wrong. (3) `Base.deepcopy_internal` gives a copy of the database
# its own 256 unlocked stripes: a lock object is never shared between two databases (as `counting_mutex`).
"The write locks the concurrent tries and the IDG sets share (pl-global.h `tries.stripes`): `TRIE_STRIPES` mutexes."
mutable struct trie_stripes
    const locks::Vector{ReentrantLock}                  # stripes[TRIE_STRIPES]
end
trie_stripes() = trie_stripes([ReentrantLock() for _ in 1:TRIE_STRIPES])

function Base.deepcopy_internal(ts::trie_stripes, stay::IdDict)
    haskey(stay, ts) && return stay[ts]::trie_stripes
    y = trie_stripes()
    stay[ts] = y
    return y
end

# PORT: pl-thread.h thread_status as PL_THREAD_UNUSED
# (pl-thread.h:87-99 at the pin: the `PL_THREAD_*` values of `PL_thread_info_t.status`; THR-T2)
const PL_THREAD_UNUSED = 0              # no thread on this slot
const PL_THREAD_RESERVED = 1            # allocated but not yet created
const PL_THREAD_JOINED = 2              # just joined
const PL_THREAD_RUNNING = 3             # a normally running one
const PL_THREAD_EXITED = 4              # died with thread_exit/1
const PL_THREAD_SUCCEEDED = 5           # finished with Yes
const PL_THREAD_FAILED = 6              # finished with No
const PL_THREAD_EXCEPTION = 7           # finished with exception
const PL_THREAD_NOMEM = 8               # couldn't start due no-memory
const PL_THREAD_CREATED = 9             # just created

# PORT: pl-thread.h THREAD_STATUS_INVALID
# (pl-thread.h:85 at the pin: `((int)(s) < (int)PL_THREAD_RUNNING)`; THR-T2)
"Whether the thread status `s` is below `PL_THREAD_RUNNING`: no thread, or one not yet running (pl-thread.h)."
THREAD_STATUS_INVALID(s::Integer)::Bool = s < PL_THREAD_RUNNING

# PORT: pl-thread.h PL_thread_info_t as PL_thread_final_statistics
# (pl-thread.h:134-137 at the pin: the anonymous `statistics` struct of the record; THR-A15)
"The final CPU time and inference count a thread keeps in its record when it ends (pl-thread.h `statistics`)."
mutable struct PL_thread_final_statistics
    cputime::Float64                                    # cputime: final CPU time
    inferences::UInt64                                  # inferences: final inferences
end

"The supertype of `thread_handle{T}` (src/pl-thread.jl), here so that the thread table can hold the handles (THR-A23)."
abstract type AbstractThreadHandle end

"What the stack signal asks a thread to print (S13FOLD2, src/os/pl-cstack.jl): `PL_backtrace`'s depth and flags, and a file to add the text to."
struct backtrace_request
    depth::Int
    flags::Int
    out::String                                         # "": stderr alone
end

# PORT: pl-thread.h PL_thread_info_t as PL_thread_info
# (pl-thread.h:105-154 at the pin; THR-T2)
# DIVERGES (representation): the members of the thread's identity and its slot: `pl_tid`, `open_count`, `detached`, `debug`,
# `has_tid`, `is_engine`, `stack_limit`, `status`, `thread_data`, `class`. (1) `class` is a Symbol (upstream: an
# atom). (2) `thread_data` is the thread's local data (`AbstractLocalData`, defined before this file) or `nothing`: the record of the
# main thread is made with the database, before an engine exists, and `_set_main_engine!` (src/pl-thread.jl) enters the engine; a
# copy of the database holds none (`Base.deepcopy_internal`, src/gd_template.jl). (3) No fields here: `c_stack*`,
# `table_space` and `next_free` (the free list of local data is `thread_state.ld_free_list`, THR-A17).
# Since THR-A17: the members of the lock-free `access` block that the `*_in_use` functions of pl-thread.c read: `access_kvs`,
# `access_atom_table`, `access_atom_bucket`, `access_predicate`, `access_functor_table` (`access.ldata` is `thread_data`, THR-A15).
# DIVERGES (representation only): a `KVS` and a `Definition` are held as themselves; an atom table, an atom bucket and a functor
# table are held as the identity word of the object (`_access_word`, 0: NULL), since their types are defined after this file. Since S13T3B
# the walks of a clause list set `access_predicate` (`acquire_def`, src/pl-proc.jl; S13HOLD) and the readers of the atom hash table `access_atom_table` and `access_atom_bucket` (src/pl-atom.jl `acquire_atom_table`), atomic
# fields: the collector of another thread reads them. `acquire_kvs` is one read (src/os/pl-table.jl, THREADS), so `access_kvs` stays NULL.
# Since THR-A18: `c_stack_low` (pl-thread.h `c_stack_low`: `require_c_stack` sets it after its resource error, `clear_low_c_stack`
# clears it), false at the `memset` zero.
# Since THR-A15: `in_exit_hooks`, `joined_by_creator`, `joining_by`, `symbol` and `statistics` (a `PL_thread_final_statistics`: the
# anonymous struct of `cputime` and `inferences`), at their `memset` zero, and `task`. DIVERGES: (a) `symbol` is the atom word of the
# thread handle (0: none), kept for the code that reads it (`release_thread_handle` clears it); the handle is `thread_handle` of src/pl-thread.jl.
# (b) `task` is ORIGINAL: the Julia `Task` that runs the thread, `nothing` until `thread_create/3` starts one. Upstream joins the
# OS thread by `pthread_join(info->tid)`; here `wait(task)` answers (the DIVERGES of the join primitive: slices of 250 ms with the
# signals handled between them). A 12-argument constructor keeps the call sites of THR-A2 to THR-A4: it fills these six.
# Since THR-A4: `tid`. DIVERGES (representation only): the one OS thread id `system_thread_id` answers. Upstream keeps `pthread_t tid`
# and, where `PID_IDENTIFIES_THREAD` (Linux, pl-thread.h:63-65), `pid_t pid` = `gettid()`, and answers `pid`: `tid` here is that `pid`
# (an `Int`), set by `set_system_thread_id` with the C library's `gettid`; the `pthread_t` is not kept, nothing reads it. 0 until set.
# Since S13GCT7: `cancel` (`rc_cancel (*cancel)(int id)`). DIVERGES: called as `cancel(gd, id)`, it answers a `PL_THREAD_CANCEL_*` integer.
"The record of one thread (pl-thread.h `PL_thread_info_t`): its Prolog id, its status and the facts `thread_property/2` reports."
mutable struct PL_thread_info{T}
    pl_tid::Int                                         # pl_tid: Prolog thread id
    open_count::Int                                     # open_count: for PL_thread_detach_engine()
    detached::Bool                                      # detached: detached thread
    debug::Bool                                         # debug: thread can be debugged
    has_tid::Bool                                       # has_tid: true: tid = valid
    is_engine::Bool                                     # is_engine: true: created as engine
    stack_limit::Int                                    # stack_limit: stack sizes (0: the default)
    status::Int                                         # status: PL_THREAD_*
    tid::Int                                            # pid: the OS thread id, valid when has_tid (0: not set; THR-A4, see DIVERGES)
    made_tid::Int                                       # ORIGINAL: what thread_property/2 reports instead of `tid` (0: `tid`; S13UDP1104)
    thread_data::Union{Nothing, AbstractLocalData}      # thread_data: the thread-local data (nothing: see DIVERGES (2))
    class::Union{Nothing, T}                            # class: class of the thread, any atom (nothing: none; `user`, `system`, `console`)
    return_value::Union{Nothing, record{T}}             # return_value: term of thread_exit/1 or the exception (THR-A3; `unify_thread_status`)
    in_exit_hooks::Bool                                 # in_exit_hooks: true: running exit hooks (THR-A15)
    joined_by_creator::Bool                             # joined_by_creator (THR-A15)
    joining_by::Int                                     # joining_by: TID of the joining thread (0: none; THR-A15)
    symbol::UInt64                                      # symbol: the thread_handle symbol (0: none; THR-A15, see DIVERGES)
    discarded::Union{Nothing, AbstractThreadHandle}     # discarded: the handle queued for `discard_thread` (SYNC: 10.1.21)
    @atomic inheriting::Int                             # inheriting: threads that copy from us, thread_create/3's inherit_from (SYNC: 10.1.21)
    statistics::PL_thread_final_statistics              # statistics: the final CPU time and inferences (THR-A15)
    task::Union{Nothing, Task}                          # ORIGINAL: the Julia task that runs the thread (THR-A15, see DIVERGES)
    access_kvs::Union{Nothing, KVS}                     # access.kvs: the hash-table KVS the thread reads (THR-A17, see DIVERGES)
    @atomic access_atom_table::UInt64                   # access.atom_table: the atom table in use (identity word; 0: none; THR-A17)
    @atomic access_atom_bucket::UInt64                  # access.atom_bucket: the atom bucket in use (identity word; 0: none; THR-A17)
    @atomic access_predicate::Union{Nothing, Definition{T}}     # access.predicate: the predicate in use (THR-A17)
    access_functor_table::UInt64                        # access.functor_table: the functor table in use (identity word; THR-A17)
    c_stack_low::Bool                                   # c_stack_low: the C stack ran low, a resource error was raised (THR-A18)
    # Since THR-T8 (R5): the start of the thread. `goal` and `module_` are the goal and its context module index (0: the context module) that
    # `thread_create/3` records; the Julia task that runs the thread is `task` (THR-A15), its OS thread id is `tid` (THR-A4).
    goal::Union{Nothing, record{T}}                     # goal: the goal to run
    module_::Int                                        # module: the context module of the goal (0: the context module)
    cancel::Union{Nothing, Function}                    # cancel: the cancel function `exitPrologThreads!` calls (nothing: none; S13GCT7)
    cputime_base::Float64                               # ORIGINAL: the clock of the OS thread `cputime_tid` when the thread started (S13THRC: `_keep_cputime_base!`)
    cputime_tid::Int                                    # ORIGINAL: the OS thread `cputime_base` was read for (0: none; S13THRC)
    mach_port::UInt32                                   # macOS: `pthread_mach_thread_np(info->tid)` (0: none, S13PLAT3)
    @atomic backtrace_wanted::Union{Nothing, backtrace_request} # ORIGINAL: the stack signal's request, until the thread serves it (S13FOLD2)
end

# ORIGINAL: the twelve members of the record that exist since THR-A4, in order (`made_tid`, S13UDP1104, follows `tid`); the six of THR-A15, the five of THR-A17
# the one of THR-A18, the two of THR-T8 (`goal`, `module_`) `cancel` (S13GCT7), the two of S13THRC, `mach_port` and `backtrace` take their `memset` zero (`alloc_thread`): no exit hooks, not joined, no joiner, no symbol, zero statistics,
# no task, an empty access block, the C stack not low, no cancel function. The call sites of
# `initPrologThreads!` and `alloc_thread` keep their argument lists.
function PL_thread_info{T}(
    pl_tid, open_count, detached, debug, has_tid, is_engine, stack_limit, status,
    tid, thread_data, class, return_value
) where {T}
    stats = PL_thread_final_statistics(0.0, UInt64(0))
    return PL_thread_info{T}(
        pl_tid, open_count, detached, debug, has_tid, is_engine, stack_limit, status,
        tid, 0, thread_data, class, return_value, false, false, 0, UInt64(0), nothing,
        0, stats,
        nothing, nothing, UInt64(0), UInt64(0), nothing, UInt64(0), false, nothing, 0,
        nothing, 0.0, 0, UInt32(0), nothing
    )
end

"The supertype of `zipper{LD}` (src/pl-zip.jl), here so that the database can hold the zippers a `<zipper>` blob names (ZIP1)."
abstract type AbstractZipper end

"The `free_symbol` hook of the queue table: the queue its value numbers in `refs` is handed to `free_queue_symbol` (src/pl-thread.jl)."
struct QueueFreeHook{T}
    refs::module_blocks{Union{Nothing, AbstractMessageQueue}}
end

"The type of `queueTable` (pl-thread.c): queue key --> queue number, with the `free_queue_symbol` hook (of the database's term type `T`, so the hook's call on a queue is no runtime dispatch)."
const QueueTable{T} = Table{Nothing, QueueFreeHook{T}}

"The supertype of `pl_mutex{T}` (src/pl-mutex.jl), here so that the database's structs can hold user mutexes."
abstract type AbstractUserMutex end

"The `free_symbol` hook of the mutex table: the mutex its value numbers in `refs` is handed to `unalloc_mutex_symbol` (src/pl-mutex.jl)."
struct MutexFreeHook{T}
    refs::module_blocks{Union{Nothing, AbstractUserMutex}}
end

"The type of `GD->thread.mutexTable` (pl-global.h): mutex key --> mutex number, with the `unalloc_mutex_symbol` hook."
const MutexTable{T} = Table{Nothing, MutexFreeHook{T}}

# PORT: pl-global.h thread as thread_state
# (pl-global.h `GD->thread`: `threads`, `thread_max`, `highest_allocated`, `highest_id`, `peak_id`; and `threadTable`, pl-thread.c; THR-T2)
# DIVERGES: (1) `infos` is a growable `Vector` indexed by `pl_tid` (slot 1 is the main thread, slot 0 of upstream is not kept):
# `resizeThreadMax`'s doubling array and its lingering old copy are not needed. (2) (representation only) `free` (`GD->thread.free`, the
# records `free_thread_info` released, chained by `next_free`) is a `Vector` of their ids with the newest last, read and written under
# L_THREAD (upstream: compare-and-swap); the slot of a free id is `nothing` and `alloc_thread` puts a new record in it where upstream
# clears the old one, so whoever still holds the old record sees it UNUSED. (3) `thread_table` is
# `threadTable`: the alias atom's `sym_key` --> the atom word of the handle's symbol; a lookup holds no lock,
# as upstream's (S13PKLOCK2).
# Since THR-T4 (R9): `queue_table` (`queueTable`, pl-thread.c:528: name --> queue, a `Table` with the `free_symbol` hook `free_queue_symbol`),
# `queueTable_mutex` (pl-thread.c:505) and `queue_refs` (ORIGINAL). DIVERGES: a table holds words, upstream's `TableWP` a `message_queue*`
# as the value; the value here is the queue's number in `queue_refs` (the `mqref` payload of a queue blob is the same number), so the hook
# is the callable `QueueFreeHook` over `queue_refs`, which calls `free_queue_symbol` (src/pl-thread.jl) on the queue the number names.
# `message_queue{T}` is defined in src/pl-thread.jl, after this file: `AbstractMessageQueue` is its supertype, the element type of `queue_refs`
# and of `PL_local_data.thread_messages`.
# Since THR-A5: `debug_classes` (`GD->thread.debug_classes`, pl-thread.c:1053). DIVERGES (representation only): a `name_table` (a starting
# thread reads it without a lock, S13PKLOCK2) from the class atom's `sym_key` to a `Bool` where upstream's `HTable` maps the class atom to `ATOM_true` or `ATOM_false`; a class that is not in it reads false (`lookupHTable` gives 0).
# Since THR-A17: `ld_free_list` (pl-thread.c `static ld_free_list`, the local data of ended threads that a thread may still access,
# chained by `ld->next_free`). DIVERGES (representation only): a `Vector` with the newest first, as the chain is; it is a field here
# because the kernel holds no module-level mutable state (tools/lint_globals.jl).
# Since THR-A18: the collector thread's state: `gc_id` (the static `GC_id`), `gc_starting` (`GC_starting`), `gc_initialized`
# (`GD->thread.gc.initialized`), `gc_requests` (`GD->thread.gc.requests`, the `GCREQUEST_*` bits), `gc_mutex` and `gc_cond`
# (`GD->thread.gc.mutex`, `.cond`). DIVERGES (representation only): the members of upstream's anonymous `gc` struct are fields here
# (no new struct); the request word is an `Int`; `gc_cond` is a `Threads.Condition` over `gc_mutex`; the compare-and-swap on
# `GC_starting` is made under `gc_mutex`.
# Since S13GCT4: `index_mutex` and `index_cond` (`GD->thread.index.mutex`, `.cond`, pl-global.h: the wait for a clause index another thread
# fills, pl-index.c). DIVERGES (representation only): fields here as `gc_mutex` and `gc_cond`, the condition over the mutex.
# Since THR-A20: `mutexes` (`GD->thread.mutexes`, the chain of the counted mutexes `initSimpleMutex` links, newest first; `link_mutexes` starts it with the L_* table). DIVERGES
# (representation only): a `Vector` where upstream chains `counting_mutex.next`/`prev` (as `ld_free_list` above); the L_* table itself is
# `PL_global_data.mutexes`.
# Since THR-A23: `handles` (the `thread_handle` records, by number: the 8 payload bytes of a thread blob; upstream: the pointer),
# `gced_threads` (the static `gced_threads`, the handles chained by `next_free` for `thread_gc_loop`), `thread_gc_running` (the static
# `thread_gc_running`) and `gced_lock`. DIVERGES (representation only): the compare-and-swap on `gced_threads` is made under `gced_lock`;
# a freed handle's slot in `handles` is `nothing` (upstream: `PL_free`).
# Since THR-A24: `thread_max` (`GD->thread.thread_max`, 4 at `initPrologThreads!`, doubled by `resizeThreadMax!` when `alloc_thread` fills the last
# slot) and `engines_finished` (`GD->statistics.engines_finished`, counted by `done_interactor!` and `destroy_interactor!`; `engines_created`
# is counted by `$engine_create/3` since S02-ENG, and `statistics/2` reads both for `engines` and `engines_created`). DIVERGES
# (representation only): `infos` is a growing `Vector` (see (1)), so `thread_max` only counts the capacity upstream's array would have.
# Since THR-T12 (R4): `mutex_table` (`GD->thread.mutexTable`, pl-global.h:458: name --> mutex, a `Table` with the `free_symbol` hook
# `unalloc_mutex_symbol`, made by `initMutexes`) and `mutex_refs` (ORIGINAL, as `queue_refs`: the mutexes by number, the value of the table
# and the payload of an anonymous mutex's blob). `AbstractUserMutex` is the supertype of `pl_mutex{T}` (src/pl-mutex.jl), `MutexFreeHook` the
# hook of the table (its method is in src/pl-mutex.jl).
# Since S13GCLIFT3: `host_engines` (ORIGINAL), the engines made by `PL_local_data{T}(gd)`. Upstream has one local data per thread, which its record
# names; two of these share the record of the main thread, so the atom GC and the clause GC find them here. The list is weak: it keeps no engine alive.
# It is guarded by `gced_lock`, under which no other lock is taken (the collector reads the list while it holds L_REHASH_ATOMS, which the holder of
# L_THREAD may be waiting for).
"The thread table of a database: the thread records by id, the id counters and the alias table (pl-global.h `GD->thread`); since THR-T4 the queue table."
mutable struct thread_state{T}
    const infos::module_blocks{Union{Nothing, PL_thread_info{T}}}   # thread.threads: by pl_tid (index 1 is thread 1)
    highest_allocated::Int                              # thread.highest_allocated: the last id handed out
    highest_id::Int                                     # thread.highest_id: the highest id in use
    peak_id::Int                                        # thread.peak_id: the highest id ever in use
    const thread_table::name_table{UInt64, UInt64}      # threadTable: name --> reference symbol
    queue_table::Union{Nothing, QueueTable{T}}          # queueTable: queue key --> number in queue_refs (made at the first queue; THR-T4)
    const queueTable_mutex::ReentrantLock               # queueTable_mutex: GC synchronisation (THR-T4)
    const handle_mutex::ReentrantLock                   # handle_mutex: thread_handle.info and PL_thread_info.discarded; the innermost lock (SYNC: 10.1.21)
    const local_defs_mutex::ReentrantLock               # local_defs_mutex: see sync_local_definitions() (SYNC: 10.1.21; upstream: a static of pl-thread.c)
    const queue_refs::module_blocks{Union{Nothing, AbstractMessageQueue}}   # ORIGINAL: the queues by number (a table value, the payload of a queue blob; THR-T4)
    const debug_classes::name_table{UInt64, Bool}       # debug_classes: the `sym_key` of a thread class --> whether its threads are debugged (THR-A5; see DIVERGES)
    const ld_free_list::Vector{AbstractLocalData}       # ld_free_list: local data awaiting its free, newest first (THR-A17; see DIVERGES)
    gc_id::Int                                          # GC_id: the thread id of the collector thread (0: none; THR-A18)
    gc_starting::Bool                                   # GC_starting: a start of the collector thread is under way (THR-A18)
    gc_initialized::Bool                                # thread.gc.initialized: the request mutex and condition were made (THR-A18)
    gc_requests::Int                                    # thread.gc.requests: the pending `GCREQUEST_*` bits (THR-A18)
    const gc_mutex::ReentrantLock                       # thread.gc.mutex (THR-A18)
    const gc_cond::Threads.Condition                    # thread.gc.cond, over `gc_mutex` (THR-A18)
    const index_mutex::ReentrantLock                    # thread.index.mutex (S13GCT4)
    const index_cond::Threads.Condition                 # thread.index.cond, over `index_mutex` (S13GCT4)
    const mutexes::Vector{counting_mutex}               # thread.mutexes: the chain of the counted mutexes `initSimpleMutex` made, newest first (THR-A20)
    const handles::module_blocks{Union{Nothing, AbstractThreadHandle}}   # ORIGINAL: the thread handles by number, the payload of a thread blob (THR-A23)
    gced_threads::Union{Nothing, AbstractThreadHandle}  # gced_threads: the handles awaiting `thread_gc_loop`, chained by `next_free` (THR-A23)
    thread_gc_running::Bool                             # thread_gc_running: the loop runs (THR-A23)
    const gced_lock::ReentrantLock                      # ORIGINAL: the lock of `gced_threads` (upstream: compare-and-swap; THR-A23)
    thread_max::Int                                     # thread.thread_max: the capacity of upstream's thread array, doubled by `resizeThreadMax!` (THR-A24)
    @atomic engines_finished::Int                       # statistics.engines_finished: engines that have ended (THR-A24)
    @atomic engines_created::Int                        # statistics.engines_created: engines `$engine_create/3` made (S02-ENG)
    main_messages::Union{Nothing, AbstractMessageQueue}   # ORIGINAL: the main thread's own queue (`PL_local_data.thread.messages` of thread 1; made by `initPrologThreads!`; THR-T8)
    mutex_table::Union{Nothing, MutexTable{T}}             # mutexTable: mutex key --> number in mutex_refs (made by `initMutexes`; THR-T12)
    const mutex_refs::module_blocks{Union{Nothing, AbstractUserMutex}}   # ORIGINAL: the user mutexes by number (a table value, the payload of a mutex blob; THR-T12)
    const host_engines::Vector{WeakRef}                 # ORIGINAL: the engines `PL_local_data{T}(gd)` made, held weakly (S13GCLIFT3)
    const free::Vector{Int}                             # thread.free: the ids of the free slots, the next one to reuse last (S13DIVTHR; see DIVERGES (2))
end
function thread_state{T}() where {T}
    gc_lock = ReentrantLock()
    index_lock = ReentrantLock()
    return thread_state{T}(
        push!(module_blocks{Union{Nothing, PL_thread_info{T}}}(), nothing), 0, 0, 0,
        name_table{UInt64, UInt64}(), nothing,
        ReentrantLock(), ReentrantLock(), ReentrantLock(),
        module_blocks{Union{Nothing, AbstractMessageQueue}}(),
        name_table{UInt64, Bool}(),
        AbstractLocalData[], 0, false, false, 0, gc_lock, Threads.Condition(gc_lock),
        index_lock, Threads.Condition(index_lock),
        counting_mutex[], module_blocks{Union{Nothing, AbstractThreadHandle}}(), nothing,
        false,
        ReentrantLock(),
        4, 0, 0, nothing,
        nothing, module_blocks{Union{Nothing, AbstractUserMutex}}(), WeakRef[], Int[]
    )
end
