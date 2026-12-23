# S13P handoff (wip/s13p from 36d6cf015; edit-only, nothing run: no daemon, no run_tests)

CI source: gate/s13k Evidence run 50750446392 (jobs "alt · files 2/2" 156605918525, "alt_interned · files 2/2" 156605918858,
"reference · files 2/2" 156605918539).

## 1. test_read_positions_swipl.jl:500 (alt, alt_interned) — FIXED, test was wrong. Commit 304cb70b5
Cause: the row `@test ans[2] == _rps("a")` is the ONE `==` on two terms in the file. `==` and `hash` THROW on AltTerm by design
(test/core_lang/alt_term.jl:32-34), so on alt and alt_interned the log shows "Error During Test" at :500 (expression
`ans[2] == _rps("a")`), not "Test Failed"; the reference type (Term) compares structurally and passes. The kernel is not involved:
`@test rc === :solved` (the line before) passed on all three types, so reading `a` with unicode_atoms(nfc) works, and the S13O
normalize-hook field (GD->atoms.normalize_hook) is not the cause.
Fix: compare through `_rp_enc` as every other row of the file does.
Confirm: test/core_text/test_read_positions_swipl.jl on reference, alt, alt_interned.

## 2. test_zero_exports.jl:431 (reference only) — DIAGNOSIS ONLY
Log (job 156605918539): `botop: a warm call allocates  a = 11034  pin = 11031`; findall is at its pin (8887), so +3 only for bagof/3.
The pin comment (test_zero_exports.jl:409-415) attributes bagof's -3 against main to C_FASTCOND's three condition-slot writes
being tagged words. Read here, no finding: src/os/pl-prologflag.jl truePrologFlag is one mask test (ld.prolog_flag_mask, a UInt64
field; prologFlagMask is a shift), no allocation by reading. bagof/3 is Prolog (home/boot/bags.pl): `Vars == v -> findall, List \== []`
(B_EQ_VC under C_FASTCOND, B_NEQ_VC), then findall/keysort/pick, and botop's own `K == c` is a B_EQ_VC: so the instructions of
40d2ac736 (B_EQ_VV/B_EQ_VC/B_NEQ_VV/B_NEQ_VC, C_FASTCOND `!truePrologFlag(...) && @goto C_IFTHENELSE`, new labels debug_eq_vv/
debug_neq_vv, pl-wam.jl) run in the bagof path and not in findall's. The new code in them is guarded by the flag test, so a
box can only come from a local that turned type-unstable (ARGP/NFR/DEF assigned in new branches, `beqc_c`/`bneqc_c` now also
passed to `_argp_store!`) — a guess, unmeasured. The other candidate is 305c26bae (B_UNIFY_* slow_unify). Not decidable by reading.
Needed: Profile.Allocs on `botop` on a daemon (innermost src frame, as evidence/MOD4/alloc_prof*.txt in lk-channel), compared with
MOD4's top-N; or `@code_warntype`/JET on PL_next_solution_guarded for Core.Box. The dispatcher runs it.
Confirm after a fix: test/core_lang/test_zero_exports.jl (reference type).

## 3. test_firstboot_swipl.jl:154 — FIXED in the test (known difference pinned). Commit 6633b8226
Pin: library/prolog_config.pl:55-80 (`prolog_dump_runtime_variables`, called by `$config`, boot/toplevel.pl:1150) prints 12 keys
through `print_flag`; PLSOPATH comes from the flag `shared_object_search_path` (pl-prologflag.c:2600, inside
`#ifdef O_DYNAMIC_EXTENSIONS`, value SO_PATH = "LD_LIBRARY_PATH", pl-prologflag.c:2507-2508). swipl 10.1.20 here prints all 12
(`swipl --dump-runtime-variables`). The kernel defines no flag of that family on purpose (src/os/pl-prologflag.jl:25-45;
PINNED_ONLY_SWIPL["shared_object_search_path"] in test_prolog_flag_swipl.jl:239, audit D-0151 item 6), and `print_flag` prints
nothing when no clause answers the flag (prolog_config.pl:74-80), so the kernel prints the other 11 in swipl's order.
Fix: `_FB_KERNEL_CONFIG_KEYS` = swipl's list less PLSOPATH, the row compares against it, a comment names the difference.
(Alternative, not taken: define the flag, one setPrologFlag line at the pl-prologflag.jl:2290 site, and drop its
PINNED_ONLY_SWIPL entry; that reopens the O_DYNAMIC_EXTENSIONS family decision, so it is the dispatcher's call.)
Confirm: test/core_lang/test_firstboot_swipl.jl on all three types (:159 stays red until ZIP1).

## 3b. test_firstboot_swipl.jl:159 (`-c`, no files) — NOT TOUCHED, the ZIP writer step's
Test expects: `_fb_run(["-c"])` gives status 0, stdout "", no `Warning:` line on user_error.
Pin: `-c` runs `'$compile'` (boot/toplevel.pl:1139-1146) -> `'$compile_'` -> library(qsave) `qsave_toplevel` (qsave.pl:1404-1411):
qsave_options on os_argv gives no files, `set_on_error` sets on_error=status, `user:consult([])`, then
`qsave_program(Out, user:Options)` with Out = `$cmd_option_val(compileout)` = a.out. Measured on swipl 10.1.20 in an empty
directory: exit 0, empty stdout, stderr only the two "% Disabled autoloading" lines, and it WRITES ./a.out (245880 bytes, a
state zip). So the kernel row needs the zip writer (pl-zip.c:620 zipOpen2_64, the NotPortedError ZIP1 the log shows) and the
test's working directory receives an a.out: the row should run in a mktempdir (`cd`) or remove ./a.out afterwards — the ZIP step
should decide that.

## 4. file2_class_a — not attempted (needs the dispatcher's warm probe).
