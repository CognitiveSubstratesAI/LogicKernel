# UPSTREAM: swipl-devel src/SWI-Prolog.h @ b610936f1d70
# CLASS: code
# COPYRIGHT: Copyright (c)  2008-2026, University of Amsterdam
# COPYRIGHT: VU University Amsterdam
# COPYRIGHT: SWI-Prolog Solutions b.v.
# PIN1 ledger (V10.1.20): re-cite only, no code change (cbf4e189..18168e62 compared, D-0447 Q1) — SWI-Prolog.h: PLVERSION ported; PL_get_arg_values, PL_get_list_slice are in src/pl-fli.jl.
# What the kernel takes from SWI-Prolog's public C interface header (SWI-Prolog.h): the flags a
# query is opened with and the codes `PL_next_solution` returns (decision 1); since V5a2 the types
# and the registration record of the foreign interface (decision 5). Not ported: the flags
# of the parts decision 1 leaves out. The yield codes: `PL_S_YIELD_DEBUG` since SMALLGAP5, `PL_S_YIELD` since S13DIVWAM
# (`PL_Q_TRACE_WITH_YIELD` since S13YLD). `PL_Q_EXCEPT_THREAD_EXIT` is declared since THREAD-EXIT;
# `start_thread` opens its goal with it (src/pl-thread.jl). Since HALT1: `PL_Q_EXCEPT_HALT` and the halt flags
# `PL_CLEANUP_*`, `PL_HALT_WITH_EXCEPTION`. `PL_Q_ALLOW_YIELD` is declared since CONT1; `\$engine_create/3` opens
# the engine's query with it (`I_YIELD`, src/pl-wam.jl).
# `PL_get_arg_values()` and `PL_get_list_slice()`, declared since V10.1.20, are in src/pl-fli.jl.

# PORT: SWI-Prolog.h PL_Q_DEBUG
"Query flag: `true`, for backward compatibility; opened as `PL_Q_NORMAL` (SWI-Prolog.h)."
const PL_Q_DEBUG = UInt32(0x0001)
# PORT: SWI-Prolog.h PL_Q_NORMAL
"Query flag: debug and print exceptions, return a bool (SWI-Prolog.h)."
const PL_Q_NORMAL = UInt32(0x0002)
# PORT: SWI-Prolog.h PL_Q_NODEBUG
"Query flag: run in nodebug mode (SWI-Prolog.h)."
const PL_Q_NODEBUG = UInt32(0x0004)
# PORT: SWI-Prolog.h PL_Q_CATCH_EXCEPTION
"Query flag: the caller handles an exception (SWI-Prolog.h)."
const PL_Q_CATCH_EXCEPTION = UInt32(0x0008)
# PORT: SWI-Prolog.h PL_Q_PASS_EXCEPTION
"Query flag: pass an exception to the parent environment (SWI-Prolog.h)."
const PL_Q_PASS_EXCEPTION = UInt32(0x0010)
# PORT: SWI-Prolog.h PL_Q_EXT_STATUS
"Query flag: return the extended status, `PL_S_*` (SWI-Prolog.h)."
const PL_Q_EXT_STATUS = UInt32(0x0040)
# PORT: SWI-Prolog.h PL_Q_EXCEPT_HALT
"Query flag: the query handles `unwind(halt(Status))` (SWI-Prolog.h; HALT1)."
const PL_Q_EXCEPT_HALT = UInt32(0x0080)
# PORT: SWI-Prolog.h PL_MAX_QUERY_DATA
"Number of user-data slots of a query, offsets `0 … PL_MAX_QUERY_DATA-1` (SWI-Prolog.h `PL_set_query_data`)."
const PL_MAX_QUERY_DATA = 2
# PORT: SWI-Prolog.h PL_Q_ALLOW_YIELD
"Query flag: support `I_YIELD` (SWI-Prolog.h); set by the engines."
const PL_Q_ALLOW_YIELD = UInt32(0x0020)
# PORT: SWI-Prolog.h PL_Q_TRACE_WITH_YIELD
"Query flag: yield for the debugger's actions (SWI-Prolog.h); acts together with `PL_Q_ALLOW_YIELD` (`tracePort`)."
const PL_Q_TRACE_WITH_YIELD = UInt32(0x0100)
# PORT: SWI-Prolog.h PL_Q_DETERMINISTIC
"Query flag, the engine's own: the call was deterministic (SWI-Prolog.h)."
const PL_Q_DETERMINISTIC = UInt32(0x1000)
# PORT: SWI-Prolog.h PL_Q_EXCEPT_THREAD_EXIT
"Query flag: the query handles `unwind(thread_exit(Term))` (SWI-Prolog.h, under `PL_KERNEL`)."
const PL_Q_EXCEPT_THREAD_EXIT = UInt32(0x2000)

# PORT: SWI-Prolog.h PL_CLEANUP_STATUS_MASK
"The bits of a halt status that hold the exit status (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_STATUS_MASK = 0x0ffff
# PORT: SWI-Prolog.h PL_CLEANUP_NO_RECLAIM_MEMORY
"Halt flag: do not reclaim memory (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_NO_RECLAIM_MEMORY = 0x10000
# PORT: SWI-Prolog.h PL_CLEANUP_NO_CANCEL
"Halt flag: the halt cannot be cancelled by an `at_halt/1` hook (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_NO_CANCEL = 0x20000
# PORT: SWI-Prolog.h PL_HALT_WITH_EXCEPTION
"Halt flag: halt by raising `unwind(halt(Status))` where the query can handle it (SWI-Prolog.h; HALT1)."
const PL_HALT_WITH_EXCEPTION = 0x40000
# PORT: SWI-Prolog.h PL_CLEANUP_CANCELED
"`PL_cleanup` result: an `at_halt/1` hook cancelled the halt (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_CANCELED = 0
# PORT: SWI-Prolog.h PL_CLEANUP_SUCCESS
"`PL_cleanup` result: the cleanup is done (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_SUCCESS = 1
# PORT: SWI-Prolog.h PL_CLEANUP_FAILED
"`PL_cleanup` result: the memory was asked for and not freed, a thread did not stop (SWI-Prolog.h)."
const PL_CLEANUP_FAILED = -1
# PORT: SWI-Prolog.h PL_CLEANUP_RECURSIVE
"`PL_cleanup` result: a cleanup is already running (SWI-Prolog.h; HALT1)."
const PL_CLEANUP_RECURSIVE = -2

# PORT: SWI-Prolog.h PL_S_NOT_INNER
"`PL_next_solution`, cut or close of a query that is not the innermost (SWI-Prolog.h)."
const PL_S_NOT_INNER = -2
# PORT: SWI-Prolog.h PL_S_EXCEPTION
"The query raised an exception (SWI-Prolog.h)."
const PL_S_EXCEPTION = -1
# PORT: SWI-Prolog.h PL_S_FALSE
"The query failed (SWI-Prolog.h)."
const PL_S_FALSE = 0
# PORT: SWI-Prolog.h PL_S_TRUE
"The query succeeded, leaving a choice point (SWI-Prolog.h)."
const PL_S_TRUE = 1
# PORT: SWI-Prolog.h PL_S_LAST
"The query succeeded without a choice point (SWI-Prolog.h)."
const PL_S_LAST = 2
# PORT: SWI-Prolog.h PL_S_YIELD_DEBUG
"`PL_next_solution` returned to yield on behalf of the debugger (SWI-Prolog.h; `debug_yield`, src/pl-wam.jl)."
const PL_S_YIELD_DEBUG = 254
# PORT: SWI-Prolog.h PL_S_YIELD
"`PL_next_solution` returned because a foreign predicate yielded (SWI-Prolog.h: \"Foreign yield\"; `PL_yield_address`)."
const PL_S_YIELD = 255

# ── the foreign interface (decision 5; V5a2) ─────────────────────────────────────────────────────
# PORT: SWI-Prolog.h term_t
"A term reference (SWI-Prolog.h `term_t`): a position on the local stack (src/pl-incl.jl)."
const term_t = Int
# PORT: SWI-Prolog.h PL_fid_t as fid_t
"A foreign frame handle (SWI-Prolog.h `PL_fid_t`, `fid_t`): the frame's position."
const fid_t = Int
# PORT: SWI-Prolog.h foreign_t
"What a foreign predicate returns (SWI-Prolog.h `foreign_t`, a `uintptr_t`)."
const foreign_t = UInt
# PORT: SWI-Prolog.h TRUE as FTRUE
# DIVERGES: named `FTRUE`/`FFALSE` — `true` and `false` are Julia's `Bool`s; upstream's are the
# `int` values 1 and 0, which a foreign predicate returns.
"A foreign predicate succeeded: `foreign_t` 1 (SWI-Prolog.h `TRUE`)."
const FTRUE = foreign_t(1)
# PORT: SWI-Prolog.h FALSE as FFALSE
"A foreign predicate failed (or raised, when an exception is pending): `foreign_t` 0 (SWI-Prolog.h `FALSE`)."
const FFALSE = foreign_t(0)

# PORT: SWI-Prolog.h PL_FA_NOTRACE
"Registration flag: the foreign predicate cannot be traced (SWI-Prolog.h)."
const PL_FA_NOTRACE = 0x01
# PORT: SWI-Prolog.h PL_FA_TRANSPARENT
"Registration flag: module transparent, deprecated (SWI-Prolog.h)."
const PL_FA_TRANSPARENT = 0x02
# PORT: SWI-Prolog.h PL_ATOM
"Text type: an atom (SWI-Prolog.h)."
const PL_ATOM = 2
# PORT: SWI-Prolog.h PL_INTEGER
"Term type: an integer (SWI-Prolog.h `PL_INTEGER`; the `type` of `_PL_get_xpce_reference`'s result)."
const PL_INTEGER = 3
# PORT: SWI-Prolog.h PL_VARIABLE
"Term type: a variable, unbound or attributed (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_VARIABLE = 1
# PORT: SWI-Prolog.h PL_RATIONAL
"Term type: a non-integer rational number (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_RATIONAL = 4
# PORT: SWI-Prolog.h PL_FLOAT
"Term type: a floating point number (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_FLOAT = 5
# PORT: SWI-Prolog.h PL_TERM
"Term type: a compound term (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_TERM = 7
# PORT: SWI-Prolog.h PL_NIL
"Term type: the constant `[]` (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_NIL = 8
# PORT: SWI-Prolog.h PL_BLOB
"Term type: a blob that is not a text atom (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_BLOB = 9
# PORT: SWI-Prolog.h PL_LIST_PAIR
"Term type: a list cell `[_|_]` (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_LIST_PAIR = 10
# PORT: SWI-Prolog.h PL_INT64
"Term type: an integer that fits `int64_t` (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_INT64 = 27
# PORT: SWI-Prolog.h PL_DICT
"Term type: a dict (SWI-Prolog.h; `PL_get_term_value`'s result)."
const PL_DICT = 44
# PORT: SWI-Prolog.h PL_LIST
"`PL_skip_list`'s result: a proper list (SWI-Prolog.h)."
const PL_LIST = 12
# PORT: SWI-Prolog.h PL_PARTIAL_LIST
"`PL_skip_list`'s result: a partial list (SWI-Prolog.h)."
const PL_PARTIAL_LIST = 41
# PORT: SWI-Prolog.h PL_CYCLIC_TERM
"`PL_skip_list`'s result: a cyclic list (SWI-Prolog.h)."
const PL_CYCLIC_TERM = 42
# PORT: SWI-Prolog.h PL_NOT_A_LIST
"`PL_skip_list`'s result: not a list (SWI-Prolog.h)."
const PL_NOT_A_LIST = 43
# PORT: SWI-Prolog.h PL_STRING
"Text type: a string (SWI-Prolog.h)."
const PL_STRING = 6
# PORT: SWI-Prolog.h PL_CODE_LIST
"Text type: a list of character codes (SWI-Prolog.h)."
const PL_CODE_LIST = 15
# PORT: SWI-Prolog.h PL_CHAR_LIST
"Text type: a list of one-character atoms (SWI-Prolog.h)."
const PL_CHAR_LIST = 16
# PORT: SWI-Prolog.h REP_ISO_LATIN_1
"Text conversion: the text is ISO Latin-1 (SWI-Prolog.h)."
const REP_ISO_LATIN_1 = 0x00000000
# PORT: SWI-Prolog.h REP_UTF8
"Text conversion: the text is UTF-8 (SWI-Prolog.h)."
const REP_UTF8 = 0x00100000
# PORT: SWI-Prolog.h REP_MB
"Text conversion: the text is in the locale's multibyte encoding (SWI-Prolog.h)."
const REP_MB = 0x00200000
# PORT: SWI-Prolog.h PL_DIFF_LIST
"Text type flag: the list is a difference list, its tail left in the next term reference (SWI-Prolog.h)."
const PL_DIFF_LIST = 0x01000000
# PORT: SWI-Prolog.h PL_FUNCTOR
"Term type: a functor, its arguments follow (SWI-Prolog.h)."
const PL_FUNCTOR = 11
# PORT: SWI-Prolog.h PL_CHARS
"Term type: atom text (SWI-Prolog.h)."
const PL_CHARS = 13
# PORT: SWI-Prolog.h PL_POINTER
"Term type: a pointer (SWI-Prolog.h)."
const PL_POINTER = 14
# PORT: SWI-Prolog.h PL_BOOL
"Term type: a Boolean (SWI-Prolog.h)."
const PL_BOOL = 17
# PORT: SWI-Prolog.h PL_FUNCTOR_CHARS
"Term type: a functor by name and arity (SWI-Prolog.h)."
const PL_FUNCTOR_CHARS = 18
# PORT: SWI-Prolog.h PL_SHORT
"Term type: a short (SWI-Prolog.h)."
const PL_SHORT = 20
# PORT: SWI-Prolog.h PL_INT
"Term type: an int (SWI-Prolog.h)."
const PL_INT = 21
# PORT: SWI-Prolog.h PL_LONG
"Term type: a long (SWI-Prolog.h)."
const PL_LONG = 22
# PORT: SWI-Prolog.h PL_DOUBLE
"Term type: a double (SWI-Prolog.h)."
const PL_DOUBLE = 23
# PORT: SWI-Prolog.h PL_NCHARS
"Term type: atom text with its length (SWI-Prolog.h)."
const PL_NCHARS = 24
# PORT: SWI-Prolog.h PL_UTF8_CHARS
"Term type: atom text in UTF-8 (SWI-Prolog.h)."
const PL_UTF8_CHARS = 25
# PORT: SWI-Prolog.h PL_UTF8_STRING
"Term type: string text in UTF-8 (SWI-Prolog.h)."
const PL_UTF8_STRING = 26
# PORT: SWI-Prolog.h PL_NUTF8_CHARS
"Term type: atom text in UTF-8 with its length (SWI-Prolog.h)."
const PL_NUTF8_CHARS = 28
# PORT: SWI-Prolog.h PL_NUTF8_CODES
"Term type: code list text in UTF-8 with its length (SWI-Prolog.h)."
const PL_NUTF8_CODES = 29
# PORT: SWI-Prolog.h PL_NUTF8_STRING
"Term type: string text in UTF-8 with its length (SWI-Prolog.h)."
const PL_NUTF8_STRING = 30
# PORT: SWI-Prolog.h PL_NWCHARS
"Term type: atom text of wide characters with its length (SWI-Prolog.h)."
const PL_NWCHARS = 31
# PORT: SWI-Prolog.h PL_NWCODES
"Term type: code list of wide characters with its length (SWI-Prolog.h)."
const PL_NWCODES = 32
# PORT: SWI-Prolog.h PL_NWSTRING
"Term type: string of wide characters with its length (SWI-Prolog.h)."
const PL_NWSTRING = 33
# PORT: SWI-Prolog.h PL_MBCHARS
"Term type: atom text in the locale's multibyte encoding (SWI-Prolog.h)."
const PL_MBCHARS = 34
# PORT: SWI-Prolog.h PL_MBCODES
"Term type: code list in the multibyte encoding (SWI-Prolog.h)."
const PL_MBCODES = 35
# PORT: SWI-Prolog.h PL_MBSTRING
"Term type: string in the multibyte encoding (SWI-Prolog.h)."
const PL_MBSTRING = 36
# PORT: SWI-Prolog.h PL_INTPTR
"Term type: an intptr_t (SWI-Prolog.h)."
const PL_INTPTR = 37
# PORT: SWI-Prolog.h PL_SWORD
"Term type: a signed word (internal) (SWI-Prolog.h)."
const PL_SWORD = 45
# PORT: SWI-Prolog.h _PL_PREDICATE_INDICATOR
"Term type: a predicate as `Name/Arity` (a Procedure follows) (SWI-Prolog.h)."
const _PL_PREDICATE_INDICATOR = 19
# PORT: SWI-Prolog.h CVT_ATOM
"Text conversion: an atom (SWI-Prolog.h)."
const CVT_ATOM = 0x00000001
# PORT: SWI-Prolog.h CVT_STRING
"Text conversion: a string (SWI-Prolog.h)."
const CVT_STRING = 0x00000002
# PORT: SWI-Prolog.h CVT_LIST
"Text conversion: a code or character list (SWI-Prolog.h)."
const CVT_LIST = 0x00000004
# PORT: SWI-Prolog.h CVT_INTEGER
"Text conversion: an integer (SWI-Prolog.h)."
const CVT_INTEGER = 0x00000008
# PORT: SWI-Prolog.h CVT_RATIONAL
"Text conversion: a rational number (SWI-Prolog.h)."
const CVT_RATIONAL = 0x00000010
# PORT: SWI-Prolog.h CVT_FLOAT
"Text conversion: a float (SWI-Prolog.h)."
const CVT_FLOAT = 0x00000020
# PORT: SWI-Prolog.h CVT_VARIABLE
"Text conversion: a variable's name (SWI-Prolog.h)."
const CVT_VARIABLE = 0x00000040
# PORT: SWI-Prolog.h CVT_NUMBER
"Text conversion: a number (SWI-Prolog.h)."
const CVT_NUMBER = CVT_RATIONAL | CVT_FLOAT
# PORT: SWI-Prolog.h CVT_ATOMIC
"Text conversion: an atomic term (SWI-Prolog.h)."
const CVT_ATOMIC = CVT_NUMBER | CVT_ATOM | CVT_STRING
# PORT: SWI-Prolog.h CVT_WRITE
"Text conversion: any term, as `write/1` writes it (SWI-Prolog.h)."
const CVT_WRITE = 0x00000080
# PORT: SWI-Prolog.h CVT_WRITE_CANONICAL
"Text conversion: any term, as `write_canonical/1` writes it (SWI-Prolog.h)."
const CVT_WRITE_CANONICAL = 0x00000100
# PORT: SWI-Prolog.h CVT_WRITEQ
"Text conversion: any term, as `writeq/1` writes it (SWI-Prolog.h)."
const CVT_WRITEQ = 0x00000200
# PORT: SWI-Prolog.h CVT_ALL
"Text conversion: an atomic term or a list (SWI-Prolog.h)."
const CVT_ALL = CVT_ATOMIC | CVT_LIST
# PORT: SWI-Prolog.h CVT_XINTEGER
"Text conversion: an integer, in hexadecimal (SWI-Prolog.h)."
const CVT_XINTEGER = 0x00000400 | CVT_INTEGER
# PORT: SWI-Prolog.h CVT_MASK
"Text conversion: the bits of the flags that say which terms are text (SWI-Prolog.h)."
const CVT_MASK = 0x00000fff
# PORT: SWI-Prolog.h CVT_EXCEPTION
"Text conversion: raise an error where the conversion fails (SWI-Prolog.h)."
const CVT_EXCEPTION = 0x00001000
# PORT: SWI-Prolog.h CVT_VARNOFAIL
"Text conversion: report an unbound argument instead of failing (SWI-Prolog.h)."
const CVT_VARNOFAIL = 0x00002000
# PORT: SWI-Prolog.h PL_WRT_QUOTED
"Write flag: quote atoms and strings (SWI-Prolog.h)."
const PL_WRT_QUOTED = Int(0x01)
# PORT: SWI-Prolog.h PL_WRT_IGNOREOPS
"Write flag: ignore list/operators (SWI-Prolog.h)."
const PL_WRT_IGNOREOPS = Int(0x02)
# PORT: SWI-Prolog.h PL_WRT_NUMBERVARS
"Write flag: print \$VAR(N) as a variable (SWI-Prolog.h)."
const PL_WRT_NUMBERVARS = Int(0x04)
# PORT: SWI-Prolog.h PL_WRT_PORTRAY
"Write flag: call portray (SWI-Prolog.h)."
const PL_WRT_PORTRAY = Int(0x08)
# PORT: SWI-Prolog.h PL_WRT_CHARESCAPES
"Write flag: Output ISO escape sequences (SWI-Prolog.h)."
const PL_WRT_CHARESCAPES = Int(0x10)
# PORT: SWI-Prolog.h PL_WRT_BACKQUOTED_STRING
"Write flag: Write strings as `...` (SWI-Prolog.h)."
const PL_WRT_BACKQUOTED_STRING = Int(0x20)
# PORT: SWI-Prolog.h PL_WRT_ATTVAR_IGNORE
"Write flag: Default: just write the var (SWI-Prolog.h)."
const PL_WRT_ATTVAR_IGNORE = Int(0x040)
# PORT: SWI-Prolog.h PL_WRT_ATTVAR_DOTS
"Write flag: Write as Var{...} (SWI-Prolog.h)."
const PL_WRT_ATTVAR_DOTS = Int(0x080)
# PORT: SWI-Prolog.h PL_WRT_ATTVAR_WRITE
"Write flag: Write as Var{Attributes} (SWI-Prolog.h)."
const PL_WRT_ATTVAR_WRITE = Int(0x100)
# PORT: SWI-Prolog.h PL_WRT_ATTVAR_PORTRAY
"Write flag: Use Module:portray_attrs/2 (SWI-Prolog.h)."
const PL_WRT_ATTVAR_PORTRAY = Int(0x200)
# PORT: SWI-Prolog.h PL_WRT_BLOB_PORTRAY
"Write flag: Use portray for non-text blobs (SWI-Prolog.h)."
const PL_WRT_BLOB_PORTRAY = Int(0x400)
# PORT: SWI-Prolog.h PL_WRT_NO_CYCLES
"Write flag: Never emit @(Template,Subst) (SWI-Prolog.h)."
const PL_WRT_NO_CYCLES = Int(0x800)
# PORT: SWI-Prolog.h PL_WRT_NEWLINE
"Write flag: Add a newline (SWI-Prolog.h)."
const PL_WRT_NEWLINE = Int(0x2000)
# PORT: SWI-Prolog.h PL_WRT_VARNAMES
"Write flag: Internal: variable_names(List) (SWI-Prolog.h)."
const PL_WRT_VARNAMES = Int(0x4000)
# PORT: SWI-Prolog.h PL_WRT_BACKQUOTE_IS_SYMBOL
"Write flag: ` is a symbol char (SWI-Prolog.h)."
const PL_WRT_BACKQUOTE_IS_SYMBOL = Int(0x8000)
# PORT: SWI-Prolog.h PL_WRT_DOTLISTS
"Write flag: Write lists as .(A,B) (SWI-Prolog.h)."
const PL_WRT_DOTLISTS = Int(0x10000)
# PORT: SWI-Prolog.h PL_WRT_BRACETERMS
"Write flag: Write {A} as {}(A) (SWI-Prolog.h)."
const PL_WRT_BRACETERMS = Int(0x20000)
# PORT: SWI-Prolog.h PL_WRT_NODICT
"Write flag: Do not write dicts pretty (SWI-Prolog.h)."
const PL_WRT_NODICT = Int(0x40000)
# PORT: SWI-Prolog.h PL_WRT_NODOTINATOM
"Write flag: never write a.b unquoted (SWI-Prolog.h)."
const PL_WRT_NODOTINATOM = Int(0x80000)
# PORT: SWI-Prolog.h PL_WRT_NO_LISTS
"Write flag: Do not write lists as [...] (SWI-Prolog.h)."
const PL_WRT_NO_LISTS = Int(0x100000)
# PORT: SWI-Prolog.h PL_WRT_RAT_NATURAL
"Write flag: Write rationals as 1/3 (SWI-Prolog.h)."
const PL_WRT_RAT_NATURAL = Int(0x200000)
# PORT: SWI-Prolog.h PL_WRT_CHARESCAPES_UNICODE
"Write flag: Use \\uXXXX escapes (SWI-Prolog.h)."
const PL_WRT_CHARESCAPES_UNICODE = Int(0x400000)
# PORT: SWI-Prolog.h PL_WRT_QUOTE_NON_ASCII
"Write flag: quote atoms containing non-ASCII (SWI-Prolog.h)."
const PL_WRT_QUOTE_NON_ASCII = Int(0x800000)
# PORT: SWI-Prolog.h PL_WRT_PARTIAL
"Write flag: Partial output (SWI-Prolog.h)."
const PL_WRT_PARTIAL = Int(0x1000000)
# PORT: SWI-Prolog.h PL_WRT_NO_CHARESCAPES
"Write flag: Do not Output ISO escapes (SWI-Prolog.h)."
const PL_WRT_NO_CHARESCAPES = Int(0x2000000)
# PORT: SWI-Prolog.h PL_WRT_INFIX_COMMA
"Write flag: Write (a,b), with PL_WRT_IGNOREOPS (SWI-Prolog.h)."
const PL_WRT_INFIX_COMMA = Int(0x4000000)
# PORT: SWI-Prolog.h PL_WRT_PATTERN_SYNTAX_SOLO
"Write flag: quote single-character solo atoms outside Pattern_Syntax (SWI-Prolog.h)."
const PL_WRT_PATTERN_SYNTAX_SOLO = Int(0x8000000)
# PORT: SWI-Prolog.h PL_WRT_PORTABLE
"Write flags: ignore operators, but write `(a,b)` with the comma (SWI-Prolog.h)."
const PL_WRT_PORTABLE = PL_WRT_IGNOREOPS | PL_WRT_INFIX_COMMA
# PORT: SWI-Prolog.h PL_CTYPE_ALNUM
"Character class: alpha or numeric (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_ALNUM = Int(0x0001)
# PORT: SWI-Prolog.h PL_CTYPE_ALPHA
"Character class: Unicode Alphabetic (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_ALPHA = Int(0x0002)
# PORT: SWI-Prolog.h PL_CTYPE_BLANK
"Character class: space, but within a line (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_BLANK = Int(0x0004)
# PORT: SWI-Prolog.h PL_CTYPE_CNTRL
"Character class: control or format character (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_CNTRL = Int(0x0008)
# PORT: SWI-Prolog.h PL_CTYPE_DIGIT
"Character class: ASCII 0-9, as POSIX demands (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_DIGIT = Int(0x0010)
# PORT: SWI-Prolog.h PL_CTYPE_EOL
"Character class: Unicode line terminator (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_EOL = Int(0x0020)
# PORT: SWI-Prolog.h PL_CTYPE_GRAPH
"Character class: printable, not white space (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_GRAPH = Int(0x0040)
# PORT: SWI-Prolog.h PL_CTYPE_LOWER
"Character class: Unicode Lowercase (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_LOWER = Int(0x0080)
# PORT: SWI-Prolog.h PL_CTYPE_PRINT
"Character class: graph or white space (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_PRINT = Int(0x0100)
# PORT: SWI-Prolog.h PL_CTYPE_PUNCT
"Character class: printable, not alnum or space (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_PUNCT = Int(0x0200)
# PORT: SWI-Prolog.h PL_CTYPE_SPACE
"Character class: Unicode White_Space (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_SPACE = 0x0400
# PORT: SWI-Prolog.h PL_CTYPE_STERM
"Character class: Unicode Sentence_Terminal (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_STERM = Int(0x0800)
# PORT: SWI-Prolog.h PL_CTYPE_UPPER
"Character class: Unicode Uppercase (SWI-Prolog.h `PL_ctype_flags`)."
const PL_CTYPE_UPPER = Int(0x1000)
# PORT: SWI-Prolog.h PL_FA_NONDETERMINISTIC
"Registration flag: non-deterministic (SWI-Prolog.h)."
const PL_FA_NONDETERMINISTIC = 0x04
# PORT: SWI-Prolog.h PL_FA_VARARGS
"Registration flag: called with `t0, ac, ctx` (SWI-Prolog.h)."
const PL_FA_VARARGS = 0x08
# PORT: SWI-Prolog.h PL_FA_CREF
"Registration flag, internal: has a clause reference (SWI-Prolog.h)."
const PL_FA_CREF = 0x10
# PORT: SWI-Prolog.h PL_FA_ISO
"Registration flag, internal: an ISO core predicate (SWI-Prolog.h)."
const PL_FA_ISO = 0x20
# PORT: SWI-Prolog.h PL_FA_META
"Registration flag: an additional meta-argument spec (SWI-Prolog.h)."
const PL_FA_META = 0x40
# PORT: SWI-Prolog.h PL_FA_SIG_ATOMIC
"Registration flag, internal: do not dispatch signals (SWI-Prolog.h)."
const PL_FA_SIG_ATOMIC = 0x80

# PORT: SWI-Prolog.h PL_extension
# DIVERGES: `function` is a Julia keyword, so the field is `function_`; it holds the Julia function
# itself (a singleton type), where upstream holds a `pl_function_t` pointer — a table of them is a
# TUPLE, concretely typed, so reading an entry dispatches statically (decision 5). `arity` is an
# `Int` and `flags` a `UInt8`, where upstream has `short`s (every `PL_FA_*` flag fits).
"One predicate of a registration table (SWI-Prolog.h `PL_extension`)."
struct PL_extension{F}
    predicate_name::String          # Name of the predicate
    arity::Int                      # Arity of the predicate
    function_::F                    # Implementing functions
    flags::UInt8                    # Or of PL_FA_...
end

# ── option processing (SWI-Prolog.h `_PL_opt_type`, `PL_option_t`), since R1e's write_term ────────

# PORT: SWI-Prolog.h OPT_BOOL
"Option type: a Boolean, `true`/`false` (`on`/`off`, `1`/`0`) (SWI-Prolog.h)."
const OPT_BOOL = 0
# PORT: SWI-Prolog.h OPT_INT
"Option type: a C `int` (SWI-Prolog.h)."
const OPT_INT = 1
# PORT: SWI-Prolog.h OPT_INT64
"Option type: a 64-bit integer (SWI-Prolog.h)."
const OPT_INT64 = 2
# PORT: SWI-Prolog.h OPT_UINT64
"Option type: an unsigned 64-bit integer (SWI-Prolog.h)."
const OPT_UINT64 = 3
# PORT: SWI-Prolog.h OPT_SIZE
"Option type: a `size_t` (SWI-Prolog.h)."
const OPT_SIZE = 4
# PORT: SWI-Prolog.h OPT_DOUBLE
"Option type: a float (SWI-Prolog.h)."
const OPT_DOUBLE = 5
# PORT: SWI-Prolog.h OPT_STRING
"Option type: a text, as UTF-8 (SWI-Prolog.h)."
const OPT_STRING = 6
# PORT: SWI-Prolog.h OPT_ATOM
"Option type: an atom (SWI-Prolog.h)."
const OPT_ATOM = 7
# PORT: SWI-Prolog.h OPT_TERM
"Option type: any term, as a term reference (SWI-Prolog.h)."
const OPT_TERM = 8
# PORT: SWI-Prolog.h OPT_LOCALE
"Option type: a locale (SWI-Prolog.h)."
const OPT_LOCALE = 9
# PORT: SWI-Prolog.h OPT_STDBOOL
"Option type: a C11 `bool` (SWI-Prolog.h)."
const OPT_STDBOOL = 10

# PORT: SWI-Prolog.h OPT_TYPE_MASK
"The type bits of an option's `type` (SWI-Prolog.h)."
const OPT_TYPE_MASK = Int(0xff)
# PORT: SWI-Prolog.h OPT_INF
"Option type bit: `inf` allowed (SWI-Prolog.h)."
const OPT_INF = Int(0x100)

# PORT: SWI-Prolog.h OPT_UNKNOWN_DEFAULT
"Unknown options: as the `unknown_option` flag says (SWI-Prolog.h)."
const OPT_UNKNOWN_DEFAULT = Int(0x0)
# PORT: SWI-Prolog.h OPT_UNKNOWN_ERROR
"Unknown options raise a domain error (SWI-Prolog.h)."
const OPT_UNKNOWN_ERROR = Int(0x1)
# PORT: SWI-Prolog.h OPT_UNKNOWN_IGNORE
"Unknown options are ignored (SWI-Prolog.h)."
const OPT_UNKNOWN_IGNORE = Int(0x2)
# PORT: SWI-Prolog.h OPT_UNKNOWN_WARNING
"Unknown options print a warning (SWI-Prolog.h)."
const OPT_UNKNOWN_WARNING = Int(0x3)
# PORT: SWI-Prolog.h OPT_UNKNOWN_MASK
"The unknown-option bits of `PL_scan_options`' flags (SWI-Prolog.h)."
const OPT_UNKNOWN_MASK = Int(0x3)

# PORT: SWI-Prolog.h PL_option_t
# DIVERGES: the name is the atom's text (a `Symbol`), compared by its key in the term type a scan
# runs on, where upstream holds an `atom_t`; no `string` (the API stub's form, which fills `name`).
"An option's specification: its name and its `OPT_*` type (SWI-Prolog.h `PL_option_t`)."
struct PL_option_t
    name::Symbol                    # Name of the option
    type::Int                       # Type of the option
end

# PORT: SWI-Prolog.h PL_REC_VERSION
"The version of the external form of a record, `PL_record_external()` and fastrw (SWI-Prolog.h)."
const PL_REC_VERSION = 3

# PORT: SWI-Prolog.h PL_BLOB_UNIQUE
"Blob content is unique (SWI-Prolog.h)."
const PL_BLOB_UNIQUE = UInt32(0x01)
# PORT: SWI-Prolog.h PL_BLOB_TEXT
"Blob contains text (SWI-Prolog.h)."
const PL_BLOB_TEXT = UInt32(0x02)
# PORT: SWI-Prolog.h PL_BLOB_NOCOPY
"Do not copy the data (SWI-Prolog.h)."
const PL_BLOB_NOCOPY = UInt32(0x04)
# PORT: SWI-Prolog.h PL_BLOB_WCHAR
"Wide character string (SWI-Prolog.h)."
const PL_BLOB_WCHAR = UInt32(0x08)

# PORT: SWI-Prolog.h PL_BLOB_LOCAL
# SYNC: 10.1.21
"The blob starts owned by the creating thread (SWI-Prolog.h)."
const PL_BLOB_LOCAL = UInt32(0x100)

# PORT: SWI-Prolog.h PL_blob_t
# DIVERGES: the type's identity (its flags and its name) and six of its hooks, an immutable value: what
# `PL_register_blob_type` writes into upstream's struct (`registered`, `rank`, `padding`,
# `atom_name`, `next`) is kept per database (`blob_registration`, src/pl-atom.jl), as the kernel
# keeps no mutable state at module level. The hooks are Julia functions, `nothing` where upstream's slot is NULL,
# in the order of upstream's struct: `release(ld, aref)::Bool`, `compare(ld, a, b)::Int`, `write(ld, out, aref, flags)::Bool`,
# `acquire(data, aref)`, `save(ld, aref, fd)::Bool` and `load(ld, fd)::atom`. All but `acquire` take the local data first
# (upstream's `GET_LD` finds it in the thread). `acquire` takes what upstream's hook reads with `PL_blob_data`: the payload here
# is a number in a table the atom table does not hold, so `lookupBlob`'s caller passes the object (`data`; `nothing`: the hook
# gets the atom's bytes). A caller of a hook
# is the code that runs where upstream's does: `compare` by `compareAtoms` (on cells, src/pl-prims.jl), `acquire` by
# `lookupBlob` for a new atom, `write` by `writeAtom` and `scanLiveBlobs` (src/pl-write.jl), through
# `Base.invokelatest` (a call of a function held in a field is a runtime dispatch, which the JET gate refuses); `release` by the atom garbage collector
# (`_agc_may_free`) and `PL_free_blob` (src/pl-fli.jl), through `Base.invokelatest`; `save` and `load` by the qlf writer
# (`putAtom`) and reader (`getBlob`, src/pl-qlf.jl), through `Base.invokelatest`. Without code: `magic` (a Julia type is its check) and the slot `write_ex` (its first reader is `writeUCSAtom`).
"A blob type (SWI-Prolog.h `PL_blob_t`): its flags (`PL_BLOB_*`), its name and the hooks `release`, `compare`, `write`, `acquire`, `save` and `load`."
struct PL_blob_t
    flags::UInt32                   # PL_BLOB_*
    name::String                    # name of the type
    release::Union{Nothing, Function}   # release(ld, aref)::Bool: the atom is reclaimed
    compare::Union{Nothing, Function}   # compare(ld, a, b)::Int: standard order of two blobs of the type
    write::Union{Nothing, Function}     # write(ld, out, aref, flags)::Bool: write the blob to `out`
    acquire::Union{Nothing, Function}   # acquire(data, aref): a new blob atom was made
    save::Union{Nothing, Function}      # save(ld, aref, fd)::Bool: save the blob to the qlf stream `fd`
    load::Union{Nothing, Function}      # load(ld, fd)::atom: load a blob from the qlf stream `fd`
end

"A blob type of `flags` and `name` with no hooks (the C initialiser's `NULL` slots)."
PL_blob_t(flags::UInt32, name::String) =
    PL_blob_t(flags, name, nothing, nothing, nothing, nothing, nothing, nothing)

# PORT: SWI-Prolog.h PL_FLI_VERSION
"The version of the `PL_*()` functions (SWI-Prolog.h)."
const PL_FLI_VERSION = 2
# PORT: SWI-Prolog.h PL_QLF_LOADVERSION
"The oldest QLF format version that loads (SWI-Prolog.h)."
const PL_QLF_LOADVERSION = 68
# PORT: SWI-Prolog.h PL_QLF_VERSION
# SYNC: 11.1.0 b9caf216b (a clause with shared slots has its `shared_base` after the flags; the files of 72 still load)
"The QLF format version that is saved (SWI-Prolog.h)."
const PL_QLF_VERSION = 73

# PORT: SWI-Prolog.h PL_VERSION_SYSTEM
"`PL_version_info` selector: the Prolog version (SWI-Prolog.h)."
const PL_VERSION_SYSTEM = 1
# PORT: SWI-Prolog.h PL_VERSION_FLI
"`PL_version_info` selector: the `PL_*` compatibility version (SWI-Prolog.h)."
const PL_VERSION_FLI = 2
# PORT: SWI-Prolog.h PL_VERSION_REC
"`PL_version_info` selector: the `PL_record_external()` compatibility version (SWI-Prolog.h)."
const PL_VERSION_REC = 3
# PORT: SWI-Prolog.h PL_VERSION_QLF
"`PL_version_info` selector: the saved QLF format version (SWI-Prolog.h)."
const PL_VERSION_QLF = 4
# PORT: SWI-Prolog.h PL_VERSION_QLF_LOAD
"`PL_version_info` selector: the minimum loadable QLF format version (SWI-Prolog.h)."
const PL_VERSION_QLF_LOAD = 5
# PORT: SWI-Prolog.h PL_VERSION_VM
"`PL_version_info` selector: the VM signature (SWI-Prolog.h)."
const PL_VERSION_VM = 6
# PORT: SWI-Prolog.h PL_VERSION_BUILT_IN
"`PL_version_info` selector: the built-in predicate signature (SWI-Prolog.h)."
const PL_VERSION_BUILT_IN = 7

# PORT: SWI-Prolog.h PL_FILE_ABSOLUTE
"`PL_get_file_name` flag: return the absolute path (SWI-Prolog.h)."
const PL_FILE_ABSOLUTE = 0x01
# PORT: SWI-Prolog.h PL_FILE_OSPATH
"`PL_get_file_name` flag: return the path in OS notation (SWI-Prolog.h)."
const PL_FILE_OSPATH = 0x02
# PORT: SWI-Prolog.h PL_FILE_SEARCH
"`PL_get_file_name` flag: use file_search_path (SWI-Prolog.h)."
const PL_FILE_SEARCH = 0x04
# PORT: SWI-Prolog.h PL_FILE_EXIST
"`PL_get_file_name` flag: demand the file to exist (SWI-Prolog.h)."
const PL_FILE_EXIST = 0x08
# PORT: SWI-Prolog.h PL_FILE_READ
"`PL_get_file_name` flag: demand read access (SWI-Prolog.h)."
const PL_FILE_READ = 0x10
# PORT: SWI-Prolog.h PL_FILE_WRITE
"`PL_get_file_name` flag: demand write access (SWI-Prolog.h)."
const PL_FILE_WRITE = 0x20
# PORT: SWI-Prolog.h PL_FILE_EXECUTE
"`PL_get_file_name` flag: demand execute access (SWI-Prolog.h)."
const PL_FILE_EXECUTE = 0x40
# PORT: SWI-Prolog.h PL_FILE_NOERRORS
"`PL_get_file_name` flag: do not raise exceptions (SWI-Prolog.h)."
const PL_FILE_NOERRORS = 0x80

# PORT: SWI-Prolog.h PL_NOTTY
"`PL_ttymode` result: `-tty` is in effect, or the stream is not `user_input` (SWI-Prolog.h)."
const PL_NOTTY = 0
# PORT: SWI-Prolog.h PL_RAWTTY
"`PL_ttymode` result: `user_input` is in raw mode, `get_single_char/1` (SWI-Prolog.h)."
const PL_RAWTTY = 1
# PORT: SWI-Prolog.h PL_COOKEDTTY
"`PL_ttymode` result: `user_input` is in the normal mode (SWI-Prolog.h)."
const PL_COOKEDTTY = 2

# PORT: SWI-Prolog.h PL_DISPATCH_NOWAIT
"`PL_dispatch` mode: dispatch only once (SWI-Prolog.h)."
const PL_DISPATCH_NOWAIT = 0
# PORT: SWI-Prolog.h PL_DISPATCH_WAIT
"`PL_dispatch` mode: dispatch till input is available (SWI-Prolog.h)."
const PL_DISPATCH_WAIT = 1
# PORT: SWI-Prolog.h PL_DISPATCH_INSTALLED
"`PL_dispatch` mode: is a dispatch function installed (SWI-Prolog.h)?"
const PL_DISPATCH_INSTALLED = 2
# PORT: SWI-Prolog.h PL_ASSERTZ
"`PL_assert()` flag: add the clause at the end (SWI-Prolog.h:483 at 18168e629eab)."
const PL_ASSERTZ = 0x0000
# PORT: SWI-Prolog.h PL_ASSERTA
"`PL_assert()` flag: add the clause at the start (SWI-Prolog.h:484 at 18168e629eab)."
const PL_ASSERTA = 0x0001
# PORT: SWI-Prolog.h PL_CREATE_THREAD_LOCAL
"`PL_assert()` flag: create the predicate thread-local (SWI-Prolog.h:498 at 18168e629eab)."
const PL_CREATE_THREAD_LOCAL = 0x0010
# PORT: SWI-Prolog.h PL_CREATE_INCREMENTAL
"`PL_assert()` flag: create the predicate incremental, for incremental tabling (SWI-Prolog.h:499 at 18168e629eab)."
const PL_CREATE_INCREMENTAL = 0x0020

# Since THR-T3 (the current engine and attach): the thread attributes and the engine codes of the header (SWI-Prolog.h:1402-1462 at 18168e629eab).
# PORT: SWI-Prolog.h PL_THREAD_NO_DEBUG
"`PL_thread_attr_t.flags`: start the thread in nodebug mode (SWI-Prolog.h)."
const PL_THREAD_NO_DEBUG = 0x01
# PORT: SWI-Prolog.h PL_THREAD_NOT_DETACHED
"`PL_thread_attr_t.flags`: allow Prolog to join the thread (SWI-Prolog.h)."
const PL_THREAD_NOT_DETACHED = 0x02
# PORT: SWI-Prolog.h PL_THREAD_CUR_STREAMS
"`PL_thread_attr_t.flags`: copy the current input and output streams (SWI-Prolog.h)."
const PL_THREAD_CUR_STREAMS = 0x04

# PORT: SWI-Prolog.h PL_thread_attr_t as PL_thread_attr
# DIVERGES: a mutable record with keyword defaults (upstream: a C struct a caller zeroes). `alias` and `thread_class` are Julia strings
# (`char *`). `cancel` is a Julia function called as `cancel(gd, id)` that answers a `PL_THREAD_CANCEL_*` integer (upstream: `rc_cancel (*cancel)(int id)`,
# the database implicit). The member `reserved` is left out.
"The attributes a thread is attached or created with (SWI-Prolog.h `PL_thread_attr_t`)."
Base.@kwdef mutable struct PL_thread_attr
    stack_limit::Int = 0                                # stack_limit: total stack limit in bytes (0: the default)
    table_space::Int = 0                                # table_space: total tabling space limit in bytes
    alias::Union{Nothing, String} = nothing             # alias: alias name
    flags::Int = 0                                      # flags: PL_THREAD_* flags
    cancel::Union{Nothing, Function} = nothing          # cancel: cancel function
    max_queue_size::Int = 0                             # max_queue_size: max size of the associated queue
    thread_class::Union{Nothing, String} = nothing      # thread_class: thread class
end

# PORT: SWI-Prolog.h PL_engine_t as PL_engine_special
# DIVERGES: an engine is a local data (`PL_local_data{T}`, upstream's `PL_local_data *`); upstream's three special pointers
# `PL_ENGINE_MAIN` (0x1), `PL_ENGINE_CURRENT` (0x2) and `PL_ENGINE_NONE` (0x3) are values of this type.
"The special engine arguments of `PL_set_engine` (SWI-Prolog.h `PL_ENGINE_MAIN`, `PL_ENGINE_CURRENT`, `PL_ENGINE_NONE`)."
struct PL_engine_special
    code::Int
end
# PORT: SWI-Prolog.h PL_ENGINE_MAIN
"The main engine, as the argument of `PL_set_engine` (SWI-Prolog.h)."
const PL_ENGINE_MAIN = PL_engine_special(1)
# PORT: SWI-Prolog.h PL_ENGINE_CURRENT
"The current engine: `PL_set_engine` changes nothing (SWI-Prolog.h)."
const PL_ENGINE_CURRENT = PL_engine_special(2)
# PORT: SWI-Prolog.h PL_ENGINE_NONE
"No engine, as `_PL_switch_engine` reports an engine-less thread (SWI-Prolog.h)."
const PL_ENGINE_NONE = PL_engine_special(3)
# PORT: SWI-Prolog.h PL_ENGINE_SET
"`PL_set_engine` result: the engine was set (SWI-Prolog.h)."
const PL_ENGINE_SET = 0
# PORT: SWI-Prolog.h PL_ENGINE_INVAL
"`PL_set_engine` result: the engine does not exist (SWI-Prolog.h)."
const PL_ENGINE_INVAL = 2
# PORT: SWI-Prolog.h PL_ENGINE_INUSE
"`PL_set_engine` result: the engine is in use (SWI-Prolog.h)."
const PL_ENGINE_INUSE = 3
# FLI-API16 (pl-fli.c PL_action, PL_query, PL_version_info): the action, query and version selectors (SWI-Prolog.h:1333-1393, 18168e629eab)
# PORT: SWI-Prolog.h PL_ACTION_TRACE
"`PL_action`: switch to trace mode (SWI-Prolog.h)."
const PL_ACTION_TRACE = 1
# PORT: SWI-Prolog.h PL_ACTION_DEBUG
"`PL_action`: switch to debug mode (SWI-Prolog.h)."
const PL_ACTION_DEBUG = 2
# PORT: SWI-Prolog.h PL_ACTION_BACKTRACE
"`PL_action`: show a backtrace (stack dump) (SWI-Prolog.h)."
const PL_ACTION_BACKTRACE = 3
# PORT: SWI-Prolog.h PL_ACTION_BREAK
"`PL_action`: create a break environment (SWI-Prolog.h)."
const PL_ACTION_BREAK = 4
# PORT: SWI-Prolog.h PL_ACTION_HALT
"`PL_action`: halt Prolog execution (SWI-Prolog.h)."
const PL_ACTION_HALT = 5
# PORT: SWI-Prolog.h PL_ACTION_ABORT
"`PL_action`: raise `unwind(abort)` (SWI-Prolog.h:1338)."
const PL_ACTION_ABORT = 6
# PORT: SWI-Prolog.h PL_ACTION_WRITE
"`PL_action`: write via the Prolog i/o buffer (SWI-Prolog.h)."
const PL_ACTION_WRITE = 8
# PORT: SWI-Prolog.h PL_ACTION_FLUSH
"`PL_action`: flush the Prolog i/o buffer (SWI-Prolog.h)."
const PL_ACTION_FLUSH = 9
# PORT: SWI-Prolog.h PL_ACTION_GUIAPP
"`PL_action`: Win32: set when this is a gui (SWI-Prolog.h)."
const PL_ACTION_GUIAPP = 10
# PORT: SWI-Prolog.h PL_ACTION_ATTACH_CONSOLE
"`PL_action`: MT: attach a console (SWI-Prolog.h)."
const PL_ACTION_ATTACH_CONSOLE = 11
# PORT: SWI-Prolog.h PL_GMP_SET_ALLOC_FUNCTIONS
"`PL_action`: GMP: leave the allocation functions as they are (SWI-Prolog.h)."
const PL_GMP_SET_ALLOC_FUNCTIONS = 12
# PORT: SWI-Prolog.h PL_ACTION_TRADITIONAL
"`PL_action`: set --traditional (SWI-Prolog.h)."
const PL_ACTION_TRADITIONAL = 13
# PORT: SWI-Prolog.h PL_QUERY_ARGC
"`PL_query`: main()'s argc (SWI-Prolog.h)."
const PL_QUERY_ARGC = 1
# PORT: SWI-Prolog.h PL_QUERY_ARGV
"`PL_query`: main()'s argv (SWI-Prolog.h)."
const PL_QUERY_ARGV = 2
# PORT: SWI-Prolog.h PL_QUERY_GETC
"`PL_query`: read a character from the terminal (SWI-Prolog.h)."
const PL_QUERY_GETC = 5
# PORT: SWI-Prolog.h PL_QUERY_MAX_INTEGER
"`PL_query`: the largest integer (SWI-Prolog.h)."
const PL_QUERY_MAX_INTEGER = 6
# PORT: SWI-Prolog.h PL_QUERY_MIN_INTEGER
"`PL_query`: the smallest integer (SWI-Prolog.h)."
const PL_QUERY_MIN_INTEGER = 7
# PORT: SWI-Prolog.h PL_QUERY_MAX_TAGGED_INT
"`PL_query`: the largest tagged integer (SWI-Prolog.h)."
const PL_QUERY_MAX_TAGGED_INT = 8
# PORT: SWI-Prolog.h PL_QUERY_MIN_TAGGED_INT
"`PL_query`: the smallest tagged integer (SWI-Prolog.h)."
const PL_QUERY_MIN_TAGGED_INT = 9
# PORT: SWI-Prolog.h PL_QUERY_VERSION
"`PL_query`: the version, 207006 = 2.7.6 (SWI-Prolog.h)."
const PL_QUERY_VERSION = 10
# PORT: SWI-Prolog.h PL_QUERY_MAX_THREADS
"`PL_query`: the maximum thread count (SWI-Prolog.h)."
const PL_QUERY_MAX_THREADS = 11
# PORT: SWI-Prolog.h PL_QUERY_ENCODING
"`PL_query`: the I/O encoding (SWI-Prolog.h)."
const PL_QUERY_ENCODING = 12
# PORT: SWI-Prolog.h PL_QUERY_USER_CPU
"`PL_query`: the user CPU time in milliseconds (SWI-Prolog.h)."
const PL_QUERY_USER_CPU = 13
# PORT: SWI-Prolog.h PL_QUERY_HALTING
"`PL_query`: true if the system is in PL_cleanup() (SWI-Prolog.h)."
const PL_QUERY_HALTING = 14
