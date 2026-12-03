# PORT-BATCH-B handoff (worktree ~/code/lk-batchB, branch wip/batch-b)

STATE AFTER PORT-BATCH-B-2 (2026-12-02): target 1 (quasi-quotations) is CODE-COMPLETE and COMMITTED, UNRUN:
975729d7 (structs/state), 8447e3e5 (read_qq_start/resume, is_quasi_quotation_syntax, get_quasi_quotation in the later
upstream form, parse_quasi_quotations, read_term hook, is_singleton scan, quasi_quotations option, '$qq_open'/2,
manifest rows), b6e50a74 (three read tests that pinned the refusal). pubscan 50620581..b6e50a74: 0/0/0.
This port REVERSES R1 (user, 2026-10-07); LANDING NEEDS SHIVAJI'S WORD. The later-upstream form of get_quasi_quotation is named
only "the later upstream form": pubscan counts the brief's SHA as a private id.
Julia steps owed: see ~/backups/lk-reports/port_batch_b.md (opening). Targets 2 (blob) and 3 (NUL in atoms) are
PARKED as design decisions for Shivaji (options in that report); do not start them.
The "To do for target 1" list below is DONE; kept as the recipe record.

State: NOTHING COMMITTED (the cap hook stopped the agent at 152k before the first commit). Two files hold
UNCOMMITTED edits in the worktree (git diff shows them): src/pl-global.jl and src/pl-read.jl. Nothing was run
(edit-only step). Next agent: `git diff` first, finish target 1 below, commit it, then targets 2 and 3.

## Target 1: quasi-quotations (core_text/test_qq.pl, library/test_strings.pl, core_text/test_strings.pl)

What blocks: src/pl-read.jl `start_pframe` (PF_QQ branch) throws NotPortedError ("quasi-quotations are refused,
R1's decision"); `read_term_from_stream` throws on the `quasi_quotations(QQ)` option; the tokeniser (TK_QQ_OPEN,
TK_QQ_BAR) and `raw_read_quasi_quotation` ALREADY exist and are faithful. NOTE: the dispatcher's brief says port;
the code comments say R1's decision (user, 2026-10-07) refused it: the brief is the newer instruction.

Done (uncommitted):
 - src/pl-global.jl: new structs `qq_range{T}` (text bytes + `source_location`) and `ld_qq{T}` (Dict handle->range,
   serial), field `qq::ld_qq{T}` appended to PL_local_data, constructor arg `ld_qq{T}()` appended. Reason: upstream's
   `'$quasi_quotation'(ReadData,Start,Len)` carries a C pointer; the kernel's "pointers" are integer handles (see
   pl-tabling.jl `tbl_pointer!`); read_data is defined after the LD so the LD holds a copy of the text.
 - src/pl-read.jl: read_data fields `quasi_quotations, qq, qq_tail::term_t` and `qq_handles::Vector{Int}` added
   after `blobs` (init_read_data passes `0, 0, 0, Int[]`); pframe fields `qq_av, qq_pv, qq_result` appended (the
   `pframe{T}(` call in complex_term got `0, 0, 0`); comments of both structs updated.

TO DO for target 1 (all in src/pl-read.jl unless noted; C = 18168e62 src/pl-read.c, a copy is in
/tmp/claude-1000/-home-shivaji1012-code-CognitiveSubstratesAI/01169772-872f-4b6a-84bf-4103eae2a206/scratchpad/pl-read.c,
else `git -C ~/dev-zone/swipl-devel show 18168e62:src/pl-read.c`):
 1. `read_qq_start(f, token, req, rd)` (C 6271-6322): `result = alloc_term(rd)`; `rd.varnames==0 && (rd.varnames=PL_new_term_ref(ld))`;
    if `rd.qq==0`: `rd.qq = rd.quasi_quotations != 0 ? rd.quasi_quotations : PL_new_term_ref(ld)`, `rd.qq_tail = PL_copy_term_ref(ld, rd.qq)`;
    `av = PL_new_term_refs(ld,4)`; with `f.pin != 0`: `pv = PL_new_term_refs(ld,3)` and
    `_unify_position!(ld, f.pin, :quasi_quotation_position, (token.start, _POS_VARIABLE), (pv, pv+1, pv+2))`, else pv=0;
    set `f.qq_result=result, f.qq_av=av, f.qq_pv=pv`; `req.stop="|"; req.maxpri=OP_MAXPRIORITY+1; req.positions = pv!=0 ? pv+1 : 0; return CTR_SUB`.
 2. `read_qq_resume(f, rd)` (C 6324-6373): `tk=get_token(false,rd)`; keep `tend=tk.end_`; `tk.type != TK_QQ_BAR` -> `Int(syntaxError("double_bar_expected", rd))`;
    `argv=term_av(-1,rd)`; `ld.slots[av+1] = _ts_link_word!(argv, rd)` (this is PL_put_term(av+0, argv[0])); `truncate_term_stack(argv, rd)`;
    `is_quasi_quotation_syntax(av, rd) || return 0`; `get_quasi_quotation(av+1, rd) || return 0`;
    with pv: `qqend = rd.start_of_term.position.charno + ptr_to_pos(rd.here, rd)`; `PL_unify(ld, pv, av)`; `set_range_position(ld, f.pin, -1, qqend)`;
    `_unify_position!(ld, pv+2, :-, (tend, qqend-2), ())`; `PL_put_term(ld, av+2, rd.varnames)`; the result: make a fresh global
    cell `c=allocGlobalCells!(ld,1)`, `ld.gstack[c]=word(0)`, `w=makeRefG(c)`, `ld.slots[av+3+1]=w`, `_setHandle_w!(f.qq_result, w, rd)`
    (kernel form of PL_unify(av+3, result)); `PL_cons_functor_v(ld, av, lookupFunctorDef(ld.functors, _atom_word!(ld, mk_sym(T,:quasi_quotation)), 4), av)`;
    `t=PL_new_term_ref(ld)`; `PL_unify_list(ld, rd.qq_tail, t, rd.qq_tail) && PL_unify(ld, t, av) || return 0`; return 1.
 3. `is_quasi_quotation_syntax(type::term_t, rd)` (C 2522-2559): `ok,m = PL_strip_module(gd, ld, type, rd.module_, plain)`;
    `PL_get_name_arity(ld, plain)` -> (name, _): if `rd.quasi_quotations != 0` true; else `proc = resolveProcedure(gd, name, 4, gd.modules[m])`
    and `(proc.definition.flags & P_QUASI_QUOTATION_SYNTAX) != 0` true; else the syntax error with id term
    `unknown_quasi_quotation_syntax(Type, ModuleName)` (`errorWarning("", ex, rd)`, ex built with `mk_expr`, Type exported by
    `export_cells(ld, cell_export{T}(), -(type+1))`, module name `gd.modules[m].atom`); not callable: `invalid_quasi_quotation_syntax(Type)`.
 4. `get_quasi_quotation(t, rd)` (C 3253-3292), WITH the later upstream fix (the later upstream form, after the pin and named in the private register: the
    search starts at `start+1`, so `{|a||}` is the syntax error end_of_file_in_quasi_quotation, which test_qq.pl `bars_are_not_closing`
    expects; name it only as 'the later upstream form' in a comment (pubscan counts the SHA as a private id)): `b=rd._rb.base; start=rd.here; ein=min(rd.end_, length(b))`; loop `in_=start+1..ein`:
    `b[in_]==UInt8('}') && b[in_-1]==UInt8('|')` -> `rd.here=in_+1; in_-=1`; text bytes `b[start:in_-1]`;
    with `rd.quasi_quotations != 0`: unify `t` with the code list of the UTF-8 text (loop `PL_unify_list(ld,l,h,l) && PL_unify_int64(ld,h,Int(ch))`, then `PL_unify_nil`);
    else make a handle (`ld.qq.serial += 1`, `ld.qq.ranges[h] = qq_range{T}(copy bytes, ptr_to_location(start, rd))`, `push!(rd.qq_handles, h)`) and
    `_unify_position!(ld, t, Symbol("\$quasi_quotation"), (h, start - rd.base, len), ())`; none found: `errorWarning("end_of_file_in_quasi_quotation", nothing, rd)`.
 5. `parse_quasi_quotations(rd)` (C 2487-2518): if `rd.qq_tail != 0`: `PL_unify_nil(ld, rd.qq_tail) || return false`; if `rd.quasi_quotations==0`: `av=PL_new_term_refs(ld,2)`,
    `PL_put_term(ld,av,rd.qq)`, `PL_put_atom(ld,av+1,gd.modules[rd.module_].atom)`, `PL_cons_functor_v(ld,av,<functor '$parse_quasi_quotations'/2>,av)`,
    `ex=Ref(0)`, `rc=callProlog(gd, ld, MODULE_system(gd).index, av, PL_Q_CATCH_EXCEPTION, ex)`; `rc && return true`; if `ex[]!=0`: `PL_put_term(ld, rd.exception, ex[]); rd.has_exception=true`; return false;
    else true. `elseif rd.quasi_quotations != 0` (option, no quotes): `PL_unify_nil(ld, rd.quasi_quotations)`; else true.
    Call it in `read_term` right after the `rd.varnames != 0` bind_variable_names block (before bind_variables) and drop each `rd.qq_handles` entry from `ld.qq.ranges` at `@label out`.
 6. `start_pframe`: PF_QQ -> `read_qq_start`; `resume_pframe`: PF_QQ -> `read_qq_resume(f, rd)`. Update the start_pframe DIVERGES comment (a blob is still refused).
 7. `is_singleton(var, type, rd)` (C 2289-2316): when `var.times == 1` and the type test holds and `rd.qq != 0`: walk the list
    (`tail=PL_copy_term_ref(ld,rd.qq)`, `head,result=PL_new_term_ref`; `while PL_get_list(ld,tail,head,tail)`: `_PL_get_arg(ld,4,head,result) && PL_var_occurs_in(ld,var.variable,result)` -> `var.times += 1; break`). Signature becomes `read_data{T}`; fix the manifest row (test/static_analysis_manifest.jl:2621 already uses `read_data{T}`).
 8. `read_term_from_stream`: replace the `qq != 0 && throw(NotPortedError...)` with `rd.quasi_quotations = qq`; update its DIVERGES comment, read_term's DIVERGES comment, the comment at raw_read2 (pl-read.jl ~785) and at `PL_predicates_from_read` (the `$qq_open/2` note).
 9. `'$qq_open'/2` (C 2436-2484) as `pl_qq_open2_va` + `PL_extension("\$qq_open", 2, pl_qq_open2_va, PL_FA_VARARGS)` in `PL_predicates_from_read`: `PL_is_functor(ld, A1, mk_sym(T,Symbol("\$quasi_quotation")), 3)` else `PL_type_error(ld,"read_context",A1)` (pl-error.jl:930);
    args by `_PL_get_arg`, `PL_get_pointer_ex` (arg 1: the handle), `PL_get_size_ex` (args 2, 3); `r = get(ld.qq.ranges, h, nothing)`; `nothing` -> existence_error(read_context, A1) (see `PL_existence_error3` pl-error.jl:134);
    stream: `bufp=Ref{Union{Nothing,Vector{UInt8}}}(copy(r.text)); s=Sopenmem(bufp, Ref(length(r.text)), "rF")` (as pl-string.jl:1140), `s.encoding=ENC_UTF8`,
    `r.start.file !== nothing && setFileNameStream(gd, s, r.start.file)`, if `r.start.position.lineno > 0`: `s.position = s.posbuf` and copy the IOPOS fields into `s.posbuf`; `PL_unify_stream(ld, A2, s)` (os/pl-file.jl:520).
 10. Manifest rows (test/static_analysis_manifest.jl, near the RDDICT rows ~2951): `read_qq_start`, `read_qq_resume`, `is_quasi_quotation_syntax`, `get_quasi_quotation`, `parse_quasi_quotations`, `pl_qq_open2_va`, `ld_qq{T}` constructor (near line 4632), `qq_range`.
 Commit subject: `UPSTREAM: pl-read.c quasi-quotations: read_qq_*, get_quasi_quotation, parse_quasi_quotations, $qq_open (swipl-devel 18168e62)`.

Unknown / Julia steps owed: whether library(quasi_quotations) (`system:'$parse_quasi_quotations'/2`, `with_quasi_quotation_input/3`) loads in the kernel (`use_module(library(quasi_quotations))` in test_qq.pl; the kernel's loader reach is unchecked); whether `term_string/3` (the test's call, with the `module(M)` and `quasi_quotations(QQ)` options) exists (the kernel registers term_string/2 in C; /3 is Prolog upstream); the `callProlog` assertion `ld.lTop == refFliP(...)` inside read_term's foreign frame; fmt, `warm.sh check`, test file on three term types (a new test needs `{|prolog||a(b).|}`-style rows: `test_qq` upstream ported file), mutants.

## Target 2: blob read `<type>(...)` (core_text/test_blob.pl) - NOT STARTED
Blocks: `start_pframe` PF_BLOB throws NotPortedError "the blob step"; the tokeniser makes TK_BLOB only with `blob(dead|resolve)`. Needs a blob object model (upstream `read_blob_start/read_blob_end`: `newDeadBlob`, `lookupLiveBlob`, PL_blob_t read hooks); not read yet beyond the stub: probably a design decision (the kernel has no blob objects). Next agent: read test_blob.pl (swipl 43/43) first, then pl-read.c read_blob_* and decide; if it needs a blob table, STOP and report.

## Target 3: atom with the character 0 (core_text/test_syntax.pl) - NOT STARTED
Blocks: src/pl-read.jl:2131 (NotPortedError "an atom containing the character 0 (a Symbol cannot hold it)") and src/pl-inline.jl:300 (`atom_symbol`-style interface symbol). Constraint known: atoms are Julia `Symbol`s; a Symbol cannot hold NUL, so the atom TABLE would need another keyed representation for such atoms: expected to be a redesign, STOP and report options unless reading pl-atom.jl shows a cheap escape.

## Other state
 - Worktree created: ~/code/lk-batchB on wip/batch-b (50620581). No pubscan run, no push. No daemon used.
 - ~/backups/lk-reports/port_batch_b.md NOT written (the hook allows only evidence/ writes after the cap): this file is its content.
