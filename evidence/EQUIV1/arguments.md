# EQUIV1: the arguments for the mutants declared EQUIVALENT (audit D-1573 item 3)

Worktree ~/code/lk-lane-kill2, branch wip/kill-s04e, base 5c510e521. Edit-only step: nothing was run (no Julia, no swipl), every claim
below is from reading src/, the mutant lists under tools/mutants/ and the C at swipl-devel 18168e629eab (pin). Where a row is proposed its
expected value is derived from the C control flow and is marked UNRUN.

## Verdicts

| Mutant | Verdict |
|---|---|
| T8-M6 | NOT equivalent: a direct call of `set_thread_completion` on a detached record kills it (row written in cfb584b89, KILL2, not run) |
| QLF2A-H5 | NOT equivalent: the answer differs for a stream with `SIO_FEOF2ERR` (row written in ffbf0a208, KILL2, not run) |
| QLFB9-L10 | no argument found; killing row written in 8ca2edd7c (KILL2, not run) |
| QLFB9-L11 | no argument found; killing row written in 8ca2edd7c (KILL2, not run) |
| QLFB9-Q6 | no argument found; killing row written in 8ca2edd7c (KILL2, not run) |
| QLFB9-Q7 | no argument found; killing row written in 8ca2edd7c (KILL2, not run) |
| QLFB9-C6 | EQUIVALENT (argument below, two stated conditions) |
| T10-M2 | EQUIVALENT in every sequential run; with parallel Julia threads it differs by a race (no deterministic test; see the block) |

EQUIV1 wrote no tests (edit-only step with no run); each proposal below names the file, the call and the expected value. KILL2 added the rows
for the six mutants that are not equivalent (commits in the table; evidence/KILL2/handoff.md); none has been run.

---

## THR-T8: T8-M6

- Source: src/pl-thread.jl:5594 (`set_thread_completion`, branch `if info.detached`, lines 5594-5597).
- Mutant (tools/mutants/THR-T8.py):
  - old: `        if info.detached\n            info.return_value = nothing\n            info.status = PL_THREAD_EXCEPTION\n`
  - new: `        if false\n            info.return_value = nothing\n            info.status = PL_THREAD_EXCEPTION\n`
- Upstream (pl-thread.c:2147-2174): `if ( info->detached ) { info->return_value = 0; } else if ( classify_exception(ex) == EXCEPT_THREAD_EXIT && ... ) { record; status = EXITED; goto out } else { return_value = PL_record(ex) }` then `info->status = PL_THREAD_EXCEPTION`.

Argument. At the Prolog level no goal can tell the two apart: a detached thread cannot be joined (`thread_join` raises the permission error at
src/pl-thread.jl:6530-6536), and right after `set_thread_completion` the task runs `freePrologThread!`, whose last line is `info.detached &&
free_thread_info(gd, info)` (src/pl-thread.jl:6292); `free_thread_info` sets `status = UNUSED` and `return_value = nothing` (lines 207-218). So
the recorded value and the status of a detached thread are only readable in the window between the unlock at the end of
`set_thread_completion` and the second `PL_LOCK(gd, L_THREAD)` in `freePrologThread!`, by another thread polling `thread_property(Id, status(S))`,
and that is a race, not a test. That is NOT a no-difference argument for the function: with the mutant a detached thread whose goal threw `E`
leaves `set_thread_completion` with `return_value = PL_record(ld, E)` (not `nothing`), and one that ended by `thread_exit(T)` leaves it with
`status == PL_THREAD_EXITED` (upstream: EXCEPTION), both until the record is freed. The existing rows cannot see it: r03 (test/core_lang/test_thr_t8_class_a_swipl.jl:200-230)
creates only non-detached threads, r04 creates a detached thread that succeeds, and the direct call at line 226 uses `ex = 0` on a non-detached record.

No argument for EQUIVALENT that I stand behind; the honest statement is "equivalent at the Prolog level, differs in the record's fields". It is
killable deterministically, so it should be killed, not declared.

Proposed row (test/core_lang/test_thr_t8_class_a_swipl.jl, in r03 after the line-226 block; UNRUN):
```julia
    # a DETACHED record: the exception is not recorded, the status is EXCEPTION even for a thread_exit ball (pl-thread.c:2147-2174)
    for ball in (_rs("oops"), _rf("unwind", _rf("thread_exit", _rf("done", _rg(1)))))
        info = LK.alloc_thread(gd)
        info.detached = true
        ex = LK.PL_new_term_refs(ld, 1)
        _put!(ld, ex, ball)
        LK.set_thread_completion(gd, ld, info, false, ex)
        @test info.status == LK.PL_THREAD_EXCEPTION
        @test info.return_value === nothing
        @test !LK.holdsLock(gd, LK.L_THREAD)
    end
```
Both iterations kill the mutant: with `if false` the first gets `return_value !== nothing` and the second `status == PL_THREAD_EXITED`. The
expected values are the C's (no swipl query is possible: the fields are not readable from Prolog).

---

## QLF2A: QLF2A-H5

- Source: src/pl-qlf.jl:1177 (`hashStreamContent`, lines 1172-1186).
- Mutant (tools/mutants/QLF2A.py):
  - old: `        n = Sfread(buf, 1, 4096, s)\n`
  - new: `        n = Sfread(buf, 1, 4095, s)\n`
- Recorded reason: "the FNV-1a state does not depend on the chunking".

Argument. The HASH does not depend on the chunking: the loop folds every byte read in order, and `Sfread` (src/os/pl-stream.jl:1438-1470)
returns fewer than `elms` only at end of file or on an error. The ANSWER is not only the hash: the last line is `Sferror(s) != 0 ? 0 : hash`,
and the number of reads that touch the end of file depends on the chunk size. `S__fillbuf` (src/os/pl-stream.jl:508-520) on a stream that already has `SIO_FEOF` sets `SIO_FERR` when the stream carries
`SIO_FEOF2ERR` (`set_stream(S, eof_action(error))`, src/os/pl-file.jl:1084), and the C does the same (`S__fillbuf`: `if (s->flags & (SIO_FEOF|SIO_FERR)) { if (s->flags & SIO_FEOF2ERR) ...`). With n bytes in the stream (n = 4096k + r):
- original (4096): r > 0 gives a short read that sets `SIO_FEOF`, then one more read past the end sets `SIO_FERR`: answer 0. r == 0 gives k full reads, then ONE read that reaches the end: no error, answer = hash.
- mutant (4095): the same with n mod 4095.
They differ whenever exactly one of n mod 4096 and n mod 4095 is 0 (n > 0): n = 4095 (original 0, mutant the hash), n = 4096 (original the hash, mutant 0).

The only product caller is `fileContentHash` (src/pl-qlf.jl:613), which opens a fresh stream with `Sopen_file(name, "rbr")`: no `SIO_FEOF2ERR`, so the
product behaviour is equivalent. At the function level (the level the existing row tests: test/core_lang/test_qlf2_classa.jl:271-291, which already sets `SIO_FERR` by hand) it is not.

Verdict: not equivalent as the list states; killable. Proposed rows (test/core_lang/test_qlf2_classa.jl, hashStreamContent testset; UNRUN):
```julia
    # a stream that is an error when read past its end (eof_action(error)): the number of reads that touch the end decides (pl-stream.c S__fillbuf)
    b4095 = fill(UInt8('x'), 4095)
    b4096 = fill(UInt8('x'), 4096)
    s = _qa_in(b4095); s.flags |= LK.SIO_FEOF2ERR
    @test LK.hashStreamContent(s) == 0                           # short read reaches the end, the next read is past it
    s = _qa_in(b4096); s.flags |= LK.SIO_FEOF2ERR
    @test LK.hashStreamContent(s) == hash(b4096)                 # exact read, one read reaches the end: no error
    @test hash(b4096) != 0
```
(`hash` is the testset's local `hash(bytes)` helper; the value for 4096 is the hash of the same bytes from a stream without the flag, so no
constant is needed.) Both rows kill the mutant by the trace above. Hand-written from the C control flow: no Prolog goal reaches this state.

---

## QLFB9: QLFB9-L10

- Source: src/pl-qlf.jl:3463 (`qlfLoad`, inside `if file !== nothing`).
- Mutant (tools/mutants/QLFB9.py):
  - old: `absloadname === nothing && return false`
  - new: `absloadname === nothing && return true`
- Recorded reason: "AbsoluteFile of the name of an existing file answers a String; no test names a file whose absolute name cannot be made".

That is a statement about the tests, not an argument about the code. `AbsoluteFile` (src/os/pl-os.jl:757-775) answers `nothing`, with an
error raised, for a name that does not fit PATH_MAX (4096, src/os/pl-files.jl:21), for an unexpandable `$var` under `file_name_variables`, and when
the working directory cannot be read. `qlfLoad` reaches it for any stream with a file name (`setFileNameStream`, used by test_qlfb9_load.jl:166-190).
With the mutant such a load answers TRUE (and `$qlf_load/2` then answers the module name) before the header is read, with the exception pending;
upstream returns false (pl-qlf.c:3951-3953).

No argument found; needs a killing test. Proposed row (test/core_lang/test_qlfb9_load.jl, after the `qlfLoad: a stream with a file name` testset; UNRUN):
```julia
@testset "qlfLoad: a file name that cannot be made absolute (longer than PATH_MAX) is false with the error raised (pl-qlf.c:3951-3953)" begin
    mktempdir() do d
        path = joinpath(d, "m9l.qlf")
        wdb = _RDB()
        _q9_save_module(wdb, path)
        rdb = _q9_db()
        rdb.ld.modules_source = rdb.user.index
        st = _q9_reader(path)
        @test LK.setFileNameStream(rdb.gd, st.wicFd, _q9_atom(repeat("a", 5000)))
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb.ld, st, ref) == false
        @test LK.PL_exception(rdb.ld, 0) != 0
        LK.PL_clear_exception(rdb.ld)
        @test ref[] === nothing                                  # nothing was read
    end
end
```
(`AbsoluteFile` takes the relative-name branch: `ncodeunits(cwd) + 5000 + 1 >= PATH_MAX` raises `representation_error(max_path_length)` and
answers `nothing`.) The mutant answers true, so the first `@test` fails.

---

## QLFB9: QLFB9-L11

- Source: src/pl-qlf.jl:3471 (`qlfLoad`, the call `qlfLoadIncludes(ld, state, false)`).
- Mutant:
  - old: `qlfLoadIncludes(ld, state, false)\n    rval`
  - new: `qlfLoadIncludes(ld, state, true)\n    rval`
- Recorded reason: "the QLFB8 writers write no `L` entry, so `skip` has nothing to skip".

Again a statement about the tests. With `skip = true` `loadInclude` (src/pl-qlf.jl:2320-2352) still reads the entry but does not assert
`system:'$included'(Path, Line, File, Time)`. A state file made by swipl (a file with `:- include/1`) carries `L` entries, so the loaded database
differs: the `$included/4` fact is missing. The kernel's own writer does not emit `L` from a predicate, but its pieces exist (`qlfSaveFileName`
src/pl-qlf.jl:3880, `qlfSaveFileHash` 3099, `qlfPutInt32` 800, `qlfPutDouble` 810) and the stream of an open state is `st.wicFd`, so an entry
can be written between `qlfOpen` and `qlfStartModule` in the order `loadInclude` reads it for `saved_version >= 70`:
`'L'`, file name, hash, owner, `pn`, line (int32), time (double). Nothing in the three targets reads `$included` (a line search of the three files for `included` was only made with a comment filter and is to be repeated by the next step).

No argument found; needs a killing test. Proposed row (test/core_lang/test_qlfb9_load.jl; UNRUN; the helper names `_q9_save_module`
parts are reused, the include entry is the new piece):
```julia
@testset "qlfLoad asserts the `system:'$included'/4` fact of an `L` entry (pl-qlf.c:2155-2203, 3967)" begin
    mktempdir() do d
        inc = joinpath(d, "inc9.pl"); write(inc, "x.\n")
        path = joinpath(d, "l9.qlf")
        wdb = _RDB(); ld = wdb.ld; gd = wdb.gd
        m = LK.lookupModule(gd, _q9_atom("ql9"))          # a module with no file: the part is `M`-`-` (see QLFB9-Q7)
        ld.modules_source = m.index
        t = LK.PL_new_term_ref(ld); LK.PL_put_atom(ld, t, _q9_atom(path))
        st = LK.qlfOpen(ld, t)
        fd = st.wicFd
        LK.Sputc(Int('L'), fd)
        LK.qlfSaveFileName(st, _q9_atom(inc))              # fn
        LK.qlfSaveFileHash(st, _q9_atom(inc))              # its hash
        LK.qlfSaveFileName(st, _q9_atom("/q9/owner.pl"))   # owner
        LK.qlfSaveFileName(st, _q9_atom("/q9/pn.pl"))      # pn
        LK.qlfPutInt32(Int32(11), fd)
        LK.qlfPutDouble(2.5, fd)
        @test LK.qlfStartModule(ld, st, m)
        @test LK.qlfEndPart(st)
        @test LK.qlfClose(ld, st)
        rdb = _q9_db(); rdb.ld.modules_source = rdb.user.index
        s = _q9_reader(path)
        ref = Ref{Union{Nothing, LK.module_t{_R}}}(nothing)
        @test LK.qlfLoad(rdb.ld, s, ref)
        ans = _rcall(_RDB(rdb.gd, rdb.ld, LK.lookupModule(rdb.gd, _q9_atom("system"))),
                     _rf("\$included", _rv(1), _rv(2), _rv(3), _rv(4)))
        @test length(ans) == 1                                     # skipped (the mutant): 0 answers
    end
end
```
The names `_q9_atom`, `_RDB`, `_rcall`, `_rf`, `_rv` are the file's own (used at test_qlfb9_load.jl:79-146, 289-370); the exact
signature of `qlfSaveFileName` / `qlfSaveFileHash` (state, name) is as read at src/pl-qlf.jl:3880 and 3099 but was not run. The writer must
pass a path that exists for the hash. The value to check is the one fact with `pn`, 11, `fn`, 2.5: compare the answer to the four atoms by
the file's own `lk_eq`/`_ans` idiom. The mutant keeps the entry's bytes read but asserts nothing, so `length(ans) == 1` fails.

---

## QLFB9: QLFB9-Q6

- Source: src/pl-qlf.jl:673 (`pl_qlf_load2_va`, the `finally`; set before at 667 as `ld.modules_source = m`).
- Mutant:
  - old: `        ld.modules_source = oldsrc\n`
  - new: `` (the line is removed)
- Recorded reason: "`m` from PL_strip_module(A1, oldsrc) is oldsrc for an unqualified stream (every row's), and a part restores its own module at its `X`".

Argument check. The first half is a statement about the rows, not the code. For a MODULE-QUALIFIED stream argument `other:S`, `PL_strip_module`
(src/pl-qlf.jl:662) gives `m = other`, and line 667 sets `ld.modules_source = m`. The second half is where it breaks: `loadPart` saves
`om = ld.modules_source` at its entry (src/pl-qlf.jl:3204, which by then is `m`) and restores `om` at `X` (3263). So after a successful load the
value is `m`, not `oldsrc`: the line removed by the mutant is the only thing that returns it to `oldsrc` (upstream pl-qlf.c:4297, `LD->modules.source = oldsrc`). On a failing load
(header refused, `qlfLoadError`) `loadPart` does not restore at all. So for `'$qlf_load'(other:S, M)` the mutant leaves the source module of the
calling thread equal to `other` (it is read by the compiler, `$set_source_module`, `prolog_load_context(module, M)`).

No argument found; needs a killing test. Proposed row (test/core_lang/test_qlfb9_load.jl, in the `$qlf_load/2` testset after the module-part case; UNRUN):
```julia
        # a module-qualified stream argument `other9:S`: the source module is the caller's again afterwards (pl-qlf.c:4284-4297)
        rdbq = _q9_db()
        ldq = rdbq.ld
        ldq.modules_source = rdbq.user.index
        other = LK.lookupModule(rdbq.gd, _q9_atom("other9"))
        sq, _ = LK.Sopen_file(path, "rb")
        aq = LK.PL_new_term_refs(ldq, 3)                       # aq: the stream, aq+1: the module name, aq+2: other9:S
        @test LK.unify_stream_ref(ldq, aq, sq)
        LK.PL_put_atom(ldq, aq + 1, other.atom)
        @test LK.PL_cons_functor(ldq, aq + 2, LK.FUNCTOR_colon2, aq + 1, aq)   # name to confirm: the file's `_q9_put` builds terms too
        a2 = LK.PL_new_term_refs(ldq, 2)
        LK.PL_put_term(ldq, a2, aq + 2); LK.PL_put_variable(ldq, a2 + 1)
        @test LK.pl_qlf_load2_va(ldq, a2, 2, ctx) == LK.FTRUE
        @test ldq.modules_source == rdbq.user.index           # the mutant leaves `other.index`
        LK.Sclose(sq)
```
(The term construction line is marked: any way of building `other9:Stream` in the file's helpers will do; `_q9_put` of `_rf(":", ...)` needs
the stream as a term, so `PL_cons_functor` over the two references is the plain route.) The expected value is the C's, line 4297; swipl
10.1.20 was not asked (edit-only step).

---

## QLFB9: QLFB9-Q7

- Source: src/pl-qlf.jl:668 (`pl_qlf_load2_va`).
- Mutant:
  - old: `mref = Ref{Union{Nothing, module_t{T}}}(gd.modules[m])`
  - new: `mref = Ref{Union{Nothing, module_t{T}}}(nothing)`
- Recorded reason: "loadPart sets the reference (module part) or nothing (source part); a failing load answers false before it is read".

Argument check. `loadPart` does NOT always set the reference for a module part. Reading src/pl-qlf.jl:3210-3236: the reference is set only in the
`'F'` branch (3235) and for a source part (`'F'` at 3239); in the `'-'` branch (a module with no source file, 3214-3215) it is left alone, exactly as the C
leaves `*module` alone (pl-qlf.c:2049-2053 against 2082). So for a part `M<name>-` the answer of `$qlf_load/2` is the INITIAL value of the in/out
parameter: upstream `m`, the module the stream argument was resolved in (4289-4303: `PL_unify_atom(module, m->name)`); the port `gd.modules[m]`. With the mutant the initial
value is `nothing` and the answer is the integer 0. The QLFB8 writer does write this form: `qlfStartModule` emits `'-'` when `m.file == 0`
(src/pl-qlf.jl:4650-4654). Nothing loads it: `_q9_save_module` (test_qlfb9_load.jl:79-86) always gives its module a file, and its comment at
line 81 says that for no file "`loadPart` leaves `*module` NULL", which is not what the C does (the value stays what it was).

No argument found; needs a killing test. Proposed row (test/core_lang/test_qlfb9_load.jl, `$qlf_load/2` testset; UNRUN):
```julia
        # a module saved with NO source file (`M`, name, `-`): loadPart leaves the in/out module alone, so the answer is the module the stream was resolved in (pl-qlf.c:2049-2053, 4289-4303)
        fpath = joinpath(d, "qn9.qlf")
        wdbn = _RDB(); ldn = wdbn.ld
        mn = LK.lookupModule(wdbn.gd, _q9_atom("qn9"))          # m.file == 0
        ldn.modules_source = mn.index
        tn = LK.PL_new_term_ref(ldn); LK.PL_put_atom(ldn, tn, _q9_atom(fpath))
        stn = LK.qlfOpen(ldn, tn)
        @test LK.qlfStartModule(ldn, stn, mn)
        @test LK.qlfEndPart(stn)
        @test LK.qlfClose(ldn, stn)
        rdbn = _q9_db(); ldr = rdbn.ld
        ldr.modules_source = rdbn.user.index
        sn, _ = LK.Sopen_file(fpath, "rb")
        an = LK.PL_new_term_refs(ldr, 2)
        @test LK.unify_stream_ref(ldr, an, sn)
        LK.PL_put_variable(ldr, an + 1)
        @test LK.pl_qlf_load2_va(ldr, an, 2, ctx) == LK.FTRUE
        mnm = LK.PL_get_atom(ldr, an + 1)
        @test mnm !== nothing && _q9_text(mnm) == "user"        # the mutant answers the integer 0: PL_get_atom is nothing
        LK.Sclose(sn)
```
Expected `user` is derived from the C (the source module of the call); the loaded module `qn9` is not the answer: that is upstream's own quirk and
should stay pinned. UNRUN: whether an empty part (no clause, no export) loads cleanly through `loadModuleProperties` is read, not run.

---

## QLFB9: QLFB9-C6

- Source: src/pl-qlf.jl:1407 (`addClauseWic`, the method with a state, lines 1402-1418).
- Mutant:
  - old: `    clause = assert_term!(gd, ld, term, 0, CL_END, file, loc, 0)\n    if clause !== nothing\n        openPredicateWic`
  - new: `    clause = assert_term!(gd, ld, term, 0, CL_START, file, loc, 0)\n    if clause !== nothing\n        openPredicateWic`
  (the text is unique: the method at line 199, with `state::Nothing`, has no `openPredicateWic` after the `if`.)

Argument (re-verified, not copied). `assert_term!` (src/pl-comp.jl:4408-4546) uses its parameter `where_` exactly once, at the line
`cref = assertProcedure!(gd, ld, proc, clause, where_)` (about line 4541, found with a search of that function body: no other line names `where_`). That line is
after the block `if loc !== nothing ... return clause end` (the consult path), which returns before it. `addClauseWic` builds
`loc = sourceloc{T}(file, lineno)` on the line above the call (1405) and passes it, so `loc` is never `nothing` and the call always leaves through the
consult path; the clause goes to the end through `assertProcedureSource`, whatever `where_` is. The C is the same: `assert_term`
(pl-comp.c:4882) uses `where` at 4927 and 5067; 5067 is after the `if ( loc )` block that returns, and 4927 is inside `#ifdef O_PROLOG_HOOK`, which
no header defines at the pin (`git grep O_PROLOG_HOOK 18168e629eab -- src`: the uses at pl-comp.c:4922, pl-ext.c:158, pl-incl.h:2199, pl-modul.c:1132, pl-modul.h:82, all
`#ifdef`; src/pl-modul.jl:1127-1129 records the same, and the kernel has no `Module.hook`). So no observable behaviour differs: the clause list, the saved bytes
and the answer are identical.

Conditions on which the argument rests (both checked today): (1) `addClauseWic` keeps passing a non-`nothing` `loc`; (2) `O_PROLOG_HOOK`
stays undefined and the kernel keeps no module hook. If a later step ports the hook, `where_` reaches the hook as `asserta/1` against
`assert/1` and this mutant needs a row. The id's remark "KILL the round trip: the answers' order" is wrong for the same reason: the order of a
consulted clause is the file's, set by `assertProcedureSource`.

---

## THR-T10: T10-M2

- Source: src/pl-thread.jl:6768 (`pl_thread_signal2_va`, lines 6740-6781).
- Mutant (tools/mutants/THR-T10.py):
  - old: `        sg = nothing\n        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)`
  - new: `        raiseGcSignal!(tld, SIG_THREAD_SIGNAL)`
- KILL1's reasoning (evidence/KILL1/handoff.md): `PL_erase(r::record)::Nothing = nothing` (src/pl-fli.jl:2602), so the `PL_erase(sg.goal)` the mutant leaves
  reachable (6775-6777) does nothing. Re-verified: `PL_erase` has that one method (a search of src/ for its definitions finds only that line), and
  `sg` is not read after line 6777.

What that reasoning leaves out: the mutant does evaluate `sg.goal::record{T}` before the no-op call, and by then `sg` is already linked into the
TARGET thread's queue (about 6761-6767). Upstream's `sg = NULL` before `raiseSignal` (pl-thread.c:3690-3694) is there for that reason: the node belongs to the target.
`executeThreadSignals` (src/pl-thread.jl:7012-7056) takes no `L_THREAD`; it reads `sg.goal`, sets `sg.goal = nothing` (7034) and runs it. A Prolog
thread is a `Threads.@spawn` task (src/pl-thread.jl:6480) and the local runs use `--threads=4` (tools/warm.sh:377), so the target can run
that code in parallel with the signaler's last lines. If it has taken the node first, the mutant's `sg.goal::record{T}` is a `TypeError` (the field is
`Union{Nothing, record{T}}`, src/pl-global.jl:728) raised while `L_THREAD` is held, and the unlock at 6779 is not reached: every later taker of `L_THREAD` waits for ever.

So:
- sequentially (one Julia thread, or any run where the target does not execute between the link at 6767 and the check at 6776, in particular the
  signal sent to the calling thread that every row of test_thr_t10_class_a_swipl.jl uses, where the target is the signaler itself and
  `raiseGcSignal!` (src/pl-gc.jl:1305-1309) only sets two bit fields and runs nothing): `sg.goal` is the record `PL_record` made (6738; `compileTermToHeap` is typed `record{T}`),
  the typeassert holds and `PL_erase` returns `nothing`: no observable difference. EQUIVALENT.
- with a target on another Julia thread: a race with a window of a few instructions; not equivalent.

Verdict: EQUIVALENT in every run a test can fix; NOT provably equivalent. I know of no deterministic kill: the window is not reachable by a call,
and a stress test (a worker thread polling `executeThreadSignals` while the main thread sends signals in a tight loop) is a probabilistic kill
that can fail to kill and can lock the battery's job. Recommendation: rule it EQUIVALENT WITH THE RACE NAMED (the audit's call), not a plain equivalent,
and do not spend a stress test on it. The mutant's own text is the strongest argument: it re-reads a node it no longer owns.
