# ORIGINAL: the rule on comments that give "there is one thread" as a reason (S13RULE1E); no swipl-devel counterpart.
# test/thread_reasons.jl — `thread_reasons`, `thread_reasons_beyond` and the list `THREAD_REASONS` (used by test_type_discipline.jl).
#
# A comment such as "no lock: one engine" was true when it was written and stopped being true when the kernel got threads; about ten
# gaps stood behind one. So each comment or docstring of src/ and packages/ that holds one of the phrases of `THREAD_REASON` stands
# on the list with its verdict. A new comment fails until its code was read beside the C; a row whose comment is gone fails too.

"The phrases that give one thread or one engine as a reason, over a file's text as `_reason_text` joins it."
const THREAD_REASON = r"\b(?:(?:one|single|only|no other|no second)[ -](?:engine|thread|task)(?:s|ed)?|(?:without|no) (?:engines|threads|tasks)|nothing to lock|none here|no concurren\w+|cooperative)\b"i

"""
    _reason_text(lines) -> (text, starts)

The lines without their indent and comment sign, joined by one space, so a phrase that two lines share is found; `starts` holds
the byte at which each line begins.
"""
function _reason_text(lines::Vector{String})::Tuple{String, Vector{Int}}
    io = IOBuffer()
    starts = Int[]
    for l in lines
        push!(starts, position(io) + 1)
        print(io, replace(rstrip(replace(l, r"^\s*#*\s*" => "")), r"\s+" => " "), ' ')
    end
    return String(take!(io)), starts
end

"The Julia files below `root/d` for each `d` of `dirs`, as paths from `root` with `/`."
function _reason_files(root::AbstractString, dirs)::Vector{String}
    out = String[]
    for top in dirs, (d, _, fs) in walkdir(joinpath(root, top)), f in fs
        endswith(f, ".jl") &&
            push!(out, replace(relpath(joinpath(d, f), root), '\\' => '/'))
    end
    return sort!(out)
end

"`file:line: phrase` of each phrase of `phrase` in the Julia files below `dirs`."
function thread_reasons(
    root::AbstractString, dirs=("src", "packages"); phrase::Regex=THREAD_REASON
)::Vector{String}
    return thread_reasons_beyond(root, NTuple{4, String}[], dirs; phrase)
end

"""
    thread_reasons_beyond(root, listed, dirs; phrase=THREAD_REASON) -> Vector{String}

What the list does not say: `file:line: phrase` for a phrase that lies in no listed excerpt of its file, and a line for each row whose
excerpt does not occur once in its file or holds no phrase.
"""
function thread_reasons_beyond(
    root::AbstractString, listed::Vector{NTuple{4, String}}, dirs=("src", "packages");
    phrase::Regex=THREAD_REASON
)::Vector{String}
    out = String[]
    files = _reason_files(root, dirs)
    for f in files
        text, starts = _reason_text(readlines(joinpath(root, f)))
        spans = UnitRange{Int}[]
        for (file, excerpt, _, _) in listed
            file == f || continue
            found = findall(excerpt, text)
            if length(found) != 1
                push!(out, "$f: listed, but found $(length(found)) times: $excerpt")
            elseif !occursin(phrase, excerpt)
                push!(out, "$f: listed, but it holds no phrase of the rule: $excerpt")
            else
                push!(spans, only(found))
            end
        end
        for m in eachmatch(phrase, text)
            last_byte = m.offset + ncodeunits(m.match) - 1
            any(s -> first(s) <= m.offset && last_byte <= last(s), spans) && continue
            push!(out, "$f:$(searchsortedlast(starts, m.offset)): $(m.match)")
        end
    end
    for (file, excerpt, _, _) in listed
        file in files || push!(out, "$file: listed, but there is no such file: $excerpt")
    end
    return out
end

"The verdicts a row may have, with what each says."
const THREAD_REASON_VERDICTS = Dict(
    "own" => "the data belongs to one thread in the C too (`LD`, a record, a local)",
    "holds" => "the reason is true with threads; the row says why",
    "platform" => "the reason is about a build or an operating system",
    "other" => "the phrase describes something else than a missing lock"
)

# One row: the file, an excerpt that occurs once in its joined text and holds the phrase, the verdict, and why it holds with threads.
const THREAD_REASONS = NTuple{4, String}[
    (
        "src/gd_template.jl",
        "`GCmain` runs one task on one database",
        "holds",
        "the collector is one thread per database in the C as well (GCthread); the copy starts without one"
    ),
    (
        "src/pl-arith.jl",
        "the stack is `evalExpression`'s own, no other thread's",
        "own",
        "the stack is a local of the call, as the C's (`segstack`)"
    ),
    (
        "src/pl-atom.jl",
        "atom slots that are owned by one thread",
        "own",
        "a chunk has an owner field that is taken by compare-and-swap; another thread's chunk is only read by the collector"
    ),
    (
        "src/pl-atom.jl",
        "No program and no other thread can tell",
        "holds",
        "the reader tests the type of a slot, which is invalid in both forms; the name is not read before that test"
    ),
    (
        "src/pl-atom.jl",
        "two engines of the host run with one thread record",
        "holds",
        "this is the case the test guards: the sweep then keeps every atom that has a bucket in use"
    ),
    (
        "src/pl-gccompact.jl",
        "the C has none here, and the local stack's vector",
        "other",
        "a count of references the C does not make; the stacks are those of the thread that collects"
    ),
    (
        "src/pl-gccompact.jl",
        "The walk is over one thread's global stack",
        "own",
        "a stack is moved by its own thread in its own collection, as in pl-gc.c"
    ),
    (
        "src/pl-gctrail.jl",
        "No second thread's trail is read",
        "own",
        "the words are those of the collecting thread's trail"
    ),
    (
        "src/pl-global.jl",
        "that belong to one thread (pl-global.h `LD->statistics`",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-global.jl",
        "collector's state of one thread",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-global.jl",
        "tabling restraints of one thread",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-global.jl",
        "tabling objects one thread keeps",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-global.jl",
        "without threads never enters the wait",
        "holds",
        "about a program that made no thread; with threads the exit waits for their tasks (`_await_thread_tasks`)"
    ),
    (
        "src/pl-global.jl",
        "tabling state of one thread",
        "own",
        "a field of the local data upstream; what the shared tables need is in the database (`gd.tabling_*`)"
    ),
    (
        "src/pl-incl.jl",
        "A record of one thread (a frame",
        "own",
        "a frame, a compilation and a reload are touched by the thread that made them; shared records use the atomic `set`"
    ),
    (
        "src/pl-incl.jl",
        "its number, which no other thread gets",
        "holds",
        "the number is taken under the registry's lock"
    ),
    (
        "src/pl-incl.jl",
        "is updating in one thread",
        "own",
        "the chain is held by the thread's own `thread_wait_for`"
    ),
    (
        "src/pl-incl.jl",
        "The data one thread keeps for",
        "own",
        "a member of the thread's local data; the wait areas it is linked in have their lock"
    ),
    (
        "src/pl-incl.jl",
        "transaction state of one thread",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-incl.jl",
        "stack collector of one thread",
        "own",
        "a field of the local data upstream"
    ),
    (
        "src/pl-incl.jl",
        "events one thread queues",
        "own",
        "the queue is a field of the local data"
    ),
    (
        "src/pl-incl.jl",
        "The record of one thread (pl-thread.h",
        "other",
        "names the type; its shared members are written under L_THREAD"
    ),
    (
        "src/pl-index.jl",
        "there is no second-thread or GC case here",
        "holds",
        "the text is a value of the call; only the C's static buffer could be shared"
    ),
    (
        "src/pl-main.jl",
        "one thread of its own for Julia's event loop",
        "other",
        "the title of the setting that gives the loop a thread; no lock is spoken of"
    ),
    (
        "src/pl-main.jl",
        "depend on no other thread. Here a `Timer`",
        "other",
        "what upstream's timed waits need, against Julia's timers"
    ),
    (
        "src/pl-main.jl",
        "finds the loop elsewhere and makes no second thread",
        "other",
        "a second call of start_io_thread, which asks first who runs the loop"
    ),
    (
        "src/pl-modul.jl",
        "no other thread has it yet",
        "holds",
        "setupProlog makes the table before the database is given to anyone; no thread can be made before it"
    ),
    (
        "src/pl-mutex.jl",
        "may lock in one task and unlock in another",
        "other",
        "says why the lock is a `sys_mutex`, which has no owner"
    ),
    (
        "src/pl-mutex.jl",
        "of a lock one task may take",
        "other",
        "says why the lock is a `sys_mutex`, which has no owner"
    ),
    (
        "src/pl-mutex.jl",
        "wake one thread waiting for it",
        "other",
        "what the call does"
    ),
    (
        "src/pl-mutex.jl",
        "when no other thread holds it; whether it did",
        "other",
        "what the call does"
    ),
    (
        "src/pl-mutex.jl",
        "lock the mutex when no other thread holds it",
        "other",
        "what the call does"
    ),
    (
        "src/pl-nt-win.jl",
        "a Windows build has (pl-ext.c): none here",
        "platform",
        "the list of a build that is not for Windows is empty"
    ),
    (
        "src/pl-pro.jl",
        "# no threads or main thread",
        "other",
        "upstream's comment on a thread number: below 0 or 1"
    ),
    (
        "src/pl-proc.jl",
        "for a record one thread has (`local_add_access_gen`)",
        "own",
        "the record is the calling thread's own, as in the C's `local_add_access_gen`"
    ),
    (
        "src/pl-proc.jl",
        "access)`; no other thread may use `ddi`",
        "own",
        "says what a caller must hold: the record is not in the shared table"
    ),
    (
        "src/pl-proc.jl",
        "no other thread has seen it, and it has no clauses",
        "holds",
        "`addHTable` answered another procedure, so this one was never in a table"
    ),
    (
        "src/pl-proc.jl",
        "# no other thread can be running odef",
        "holds",
        "upstream's test: created minus finished is 1, under L_THREAD, which making a thread takes"
    ),
    (
        "src/pl-proc.jl",
        "(none here: the walk reads only what Julia keeps, see `acquire_def`)",
        "holds",
        "the C marks the predicate so that the clause collector frees nothing under a walk; here the garbage collector keeps what is reached"
    ),
    (
        "src/pl-proc.jl",
        "engines the host made may share one thread record",
        "holds",
        "says when the marks of the walks are not complete; the function then frees nothing and the clauses linger on"
    ),
    (
        "src/pl-setup.jl",
        "While only engines on other Julia threads are busy",
        "platform",
        "libuv gives a signal to Julia thread 1 only; the text states what follows"
    ),
    (
        "src/pl-tabling.jl",
        "so no other thread sees the table without them",
        "holds",
        "the flags are set under the shared-table mutex and before the number is published behind a barrier"
    ),
    (
        "src/pl-tabling.jl",
        "one thread gets the chain",
        "holds",
        "the entry is taken out under the table's lock"
    ),
    (
        "src/pl-tabling.jl",
        "the single thread is the calling one",
        "holds",
        "the graph is that of the caller's component, `LD->tabling`, as in the C"
    ),
    (
        "src/pl-tabling.jl",
        "only the part that is state of one thread",
        "own",
        "`LD->tabling`; the shared part is made with the database"
    ),
    (
        "src/pl-thread.jl",
        "before which no other thread can read it",
        "holds",
        "the record is entered before the first other thread is made, under L_THREAD"
    ),
    (
        "src/pl-thread.jl",
        "the main thread's slot name one engine",
        "other",
        "says that two places hold the same engine"
    ),
    (
        "src/pl-thread.jl",
        "succeeds when one thread is alive",
        "other",
        "what the call does; it counts under L_THREAD"
    ),
    (
        "src/pl-thread.jl",
        "(one thread is left) then fails when no other thread runs",
        "other",
        "upstream's assertion, quoted"
    ),
    (
        "src/pl-thread.jl",
        "Wake one thread waiting on `cv`",
        "other",
        "what the call does"
    ),
    (
        "src/pl-thread.jl",
        "outside a threaded region only thread 1 runs that loop",
        "platform",
        "Julia's event loop; the timed wait is written for it"
    ),
    (
        "src/pl-thread.jl",
        "`pthread_cond_timedwait` waits for no other thread",
        "other",
        "what the C function does"
    ),
    (
        "src/pl-thread.jl",
        "and `class` of one thread or of every thread",
        "other",
        "what the call does"
    ),
    (
        "src/pl-thread.jl",
        "Two engines in one task",
        "other",
        "names a case the function counts"
    ),
    (
        "src/pl-thread.jl",
        "run at this moment with one thread record",
        "other",
        "what the function answers"
    ),
    (
        "src/pl-thread.jl",
        "tasks are cooperative",
        "platform",
        "about a Julia process started with one thread; with more the collector runs as in the C"
    ),
    (
        "src/pl-thread.jl",
        "a term recorded in one engine is read in another",
        "holds",
        "a record holds its own values; it is read by an engine that did not write it"
    ),
    (
        "src/pl-thread.jl",
        "from running on a single thread",
        "platform",
        "about a Julia process started with one thread; the reason for `yield()`"
    ),
    (
        "src/pl-thread.jl",
        "no other task runs while this one does",
        "platform",
        "about a Julia process with one thread: a task runs until it yields, and the exit does not"
    ),
    (
        "src/pl-thread.jl",
        "so the creator's record names no other thread",
        "holds",
        "a slot that is used again gets a new record, so the reference cannot change its meaning"
    ),
    (
        "src/pl-trie.jl",
        "after making sure no other thread installs a symbol for it",
        "holds",
        "the symbol goes from 0 to `ATOM_nil` by compare-and-swap, as in pl-trie.c"
    ),
    (
        "src/pl-trie.jl",
        "No second thread or GC state is read",
        "holds",
        "the answer is a function of the argument"
    ),
    (
        "src/pl-wam.jl",
        "One engine is NOT thread-safe: one task at a time",
        "holds",
        "the rule for a caller; an engine of the C belongs to one thread as well"
    ),
    (
        "src/pl-wam.jl",
        "a Julia safepoint (only with more than one thread)",
        "platform",
        "about a Julia process started with one thread; the alarm scheduler's thread counts as a second one"
    ),
    (
        "src/pl-wam.jl",
        "a position in ONE engine's local stack",
        "own",
        "the local stack is the engine's"
    ),
    (
        "src/pl-wam.jl",
        "as upstream has none here",
        "other",
        "about a space check, not a lock"
    ),
    (
        "src/pl-zip.jl",
        "an entry stream opened in one thread may be closed",
        "other",
        "says why the zipper's lock is a `sys_mutex`"
    ),
    (
        "src/os/pl-buffer.jl",
        "a `fli_buffers` belongs to one thread",
        "own",
        "`LD->fli` upstream"
    ),
    (
        "src/os/pl-buffer.jl",
        "text goes to the single thread-local buffer",
        "own",
        "`LD->fli` upstream"
    ),
    (
        "src/os/pl-cstack.jl",
        "keeps the text of one thread's `Sdprintf` whole",
        "other",
        "what upstream's one stream lock does among several threads' writes; the kernel takes L_MISC for it"
    ),
    (
        "src/os/pl-prologflag.jl",
        "one thread takes an uncontended lock",
        "holds",
        "the lock is taken whatever the number of threads"
    ),
    (
        "src/os/pl-prologflag.jl",
        "also while one thread exists",
        "holds",
        "the copy is made in every case, as in the C"
    ),
    (
        "src/os/pl-stream.jl",
        "when no other task waits",
        "other",
        "what Julia's reader does with a descriptor"
    ),
    (
        "src/os/pl-table.jl",
        "that no other thread frees it",
        "holds",
        "the C's end; a map is memory of the garbage collector and a reader's reference keeps it"
    ),
    (
        "packages/bdb/bdb4pl.jl",
        "is used by one thread (bdb4pl.c",
        "holds",
        "the function tests it: another thread gets a permission error"
    ),
    (
        "packages/nlp/snowball.jl",
        "The stemmers of one thread",
        "own",
        "the cache is in the task's own storage (a pthread key in the C)"
    ),
    (
        "packages/semweb/error.jl",
        "in the next entry no other thread has locked",
        "holds",
        "the entry is taken by compare-and-swap on its `locked`"
    ),
    (
        "packages/semweb/rdf_db_types.jl",
        "The open queries of one thread",
        "own",
        "`thread_info` of query.h"
    ),
    (
        "packages/semweb/rdf_db_types.jl",
        "The data of one thread (query.h)",
        "own",
        "`thread_info` of query.h"
    ),
    (
        "packages/semweb/rdf_db_types.jl",
        "its index, which no other thread gets",
        "holds",
        "the index is taken under the pool's lock"
    ),
    (
        "packages/semweb/turtle_types.jl",
        "cache an atom of one engine",
        "own",
        "the entry belongs to the parser state; an atom's word depends on the engine that made it"
    ),
    (
        "packages/ssl/crypto4pl.jl",
        "its number, which no other thread gets",
        "holds",
        "the number is taken under `crypto_handles_lock`"
    ),
    (
        "packages/windows/plregtry_install.jl",
        "that no other system has: none here",
        "platform",
        "the list of a build that is not for Windows is empty"
    ),
    (
        "packages/xpce/src/itf/interface.jl",
        "to run inline (single threaded host, or an explicit collect from a callback)",
        "other",
        "upstream's own words (interface.c:285): the list of delayed references is lock-free here too, so any thread may add to it"
    ),
    (
        "packages/xpce/src/ker/passing.jl",
        "there is no other thread that could hold it",
        "holds",
        "upstream's own words (passing.c, pceMTOwnsLock) on a build where `XPCE_mt` is false; with threads the owner is compared"
    ),
    (
        "packages/xpce/src/sdl/vid_avf.jl",
        "synchronously from a single thread, we cannot wait for that",
        "own",
        "upstream's own words (vid_avf.m:602): the caller fills both queues, so it cannot wait for the other one; a writer is its caller's"
    ),
    (
        "packages/xpce/src/sdl/vid_mf.jl",
        "The GUI thread usually is a single-threaded apartment already",
        "platform",
        "a word of COM in upstream's own comment (vid_mf.c:42): each thread that calls initialises COM, as ensure_com() does"
    ),
    (
        "packages/xpce/test/test_passing.jl",
        "the lock without threads",
        "other",
        "the name of a test of the state before pceMTinit(); the set after it is the lock with threads"
    )
]

# ── S13RULE1F: "a later step writes it" ──────────────────────────────────────────────────────────────────────────────────────────
# A comment that left code for a later step was true when it was written; at S13RULE1F the later step had been there for months at most
# places, and code stood behind six of them. Such a comment stands on the list below with its verdict, or it is not written.

"The phrases that say something waits for a later step: a step's name is capitals with a digit (`AV2`, `TB6`)."
const WAITING_STEP = r"\b(?:(?:[Aa]|[Aa]nother|[Tt]he) later (?:step|piece)s?|[Ll]ater (?:steps|pieces)|(?:waits?|left) for (?:step )?[A-Z][A-Z0-9]*\d\w*|comes? with (?:step )?[A-Z][A-Z0-9]*\d\w*|until [A-Z][A-Z0-9]*\d\w*|(?:[Nn]ot|NOT) (?:yet )?(?:ported|PORTED|declared|registered|written|wired|implemented) yet|(?:[Nn]ot|NOT) yet (?:ported|declared|registered|written|wired|implemented)|NOT STARTED)\b"

"The verdicts a row of `WAITING_REASONS` may have, with what each says."
const WAITING_VERDICTS = Dict(
    "open" => "a true gap; the row says what is there and what is missing",
    "other" => "the phrase describes something else than code that waits"
)

# One row: as in `THREAD_REASONS`.
const WAITING_REASONS = NTuple{4, String}[
    (
        "src/pl-proc.jl",
        "erased, not yet registered as dirty",
        "other",
        "a clause between `erased` and the registration of its predicate, as in the C"
    ),
    (
        "src/pl-tabling.jl",
        "(a trie not yet registered has no entry)",
        "other",
        "a state of a trie at run time"
    ),
    (
        "src/term_interface.jl",
        "it is an `H_ATOM` until L2 compiles it",
        "open",
        "a host value SWI has no type for; no literal of its own in a clause head"
    ),
    (
        "src/os/pl-fmt.jl",
        "(the LibBF branch is left to a later step)",
        "open",
        "the C compiles that branch only without GMP; the kernel's flags say GMP"
    ),
    (
        "packages/xpce/src/ker/debug.jl",
        "The text of signal 11 (debug.c:56) is not written yet",
        "open",
        "the case is there by its number; its text waits for a line of our text rules, which are changed by review only"
    )
]
