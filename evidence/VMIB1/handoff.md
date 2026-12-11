# VMIB1 handoff (piece B of evidence/VMIPLAN1/plan.md; base 109abf039 = piece A, wip/compplan1)

Edit-only, no Julia process, no push. One UPSTREAM commit 868682535 `UPSTREAM: pl-vmi.c debug_pred1 I_VAR I_NONVAR I_INTEGER
I_RATIONAL I_FLOAT I_NUMBER I_ATOMIC I_ATOM I_STRING I_COMPOUND I_CALLABLE (swipl-devel 18168e629eab)`, then this DOC commit.

## Dedup
CODEMAP: no row names `debug_pred1` or `vmi_builtin`. `git grep -c debug_pred1` over HEAD, wip/typetest, wip/dbg1, wip/dbg1-break and the
60 most recent wip/* refs (`dedup_gitgrep.txt`): every ref holds the same 2 comment lines as HEAD (the TYPE_TEST and I_VAR remarks
naming the branch as open); no ref codes it.

## Coded (src/pl-wam.jl; upstream lines at 18168e629eab, pl-vmi.c)
1. `@TYPE_TEST(functor, test)`: the `O_DEBUGGER` form (3256-3265): `tt_p = varFrameP(..)`, `PC += 1`, then with the flag false
   `dp1_f = functor; dp1_p = tt_p; @goto debug_pred1`, else the inline test as before (`@inline` kept). The nine labels pass
   `:integer` .. `:callable` (FUNCTOR_<name>1, arity 1).
2. `I_VAR` (3194-3208), `I_NONVAR` (3229-3243): the same flag line with `:var` / `:nonvar`.
3. New helper label `debug_pred1` (3210-3224), after I_VAR: `pushFrame!(ld, ld.lTop)`, `setNextFrameFlags`,
   `lookupProcedure(mk_sym(T, dp1_f), 1, MODULE_system(gd)).definition` per call, `ARGP = argFrameP(NFR, 0)`, `_slot_copy!` of the
   operand's slot, `@goto normal_call`. `# DIVERGES`: no ENSURE_GLOBAL_SPACE/globaliseVar (decision 2, as B_EQ_VV's branch).
4. test/static_analysis_manifest.jl: `@TYPE_TEST`'s key is now `Tuple{LineNumberNode, Module, Any, Any}`. No new function.
5. tools/mutants/LandA2.py: its I_ATOM mutant's `old`/`new` re-fitted to `@TYPE_TEST(:atom, ..)` (same mutation).
6. docs/port_inventory.md row 274: 271 | 166 -> 272 | 167 (one new PORT marker with a DIVERGES line). docs/g1gc_safe_points.md:
   the debug_pred1 row's reason text (verdict NO-COUNTERPART unchanged).

## Test and mutants
- test/core_lang/test_vmiplan1_swipl.jl: +59 cases (140 in all, 141 pinned lines), swipl 10.1.20 run twice byte-identical
  (`swipl_pins.out`, generated with the test's own program and driver text, Julia raw-string escapes applied): inf_vb05-vb15 (+1
  each), inf_vf05/06/07/14 (failing test, +1), inf_vt01-04 (type test as `->` condition: 1 when it holds, 2 when it fails),
  g_t*/o_t* (each type test over `vi_vals/1`), g_x*/o_x* (tcond, vcond, first variable, attributed variable), g_d*/o_d* (5 depth
  pairs). The piece-B `@test_skip` is now a testset over the pinned shape; piece C's skip stays.
- The driver's string clause now writes `s"..."` by `write/1` (the old `format("s\"~w\"")` becomes `"s"~w""` in a Julia raw
  string, a syntax error in the live swipl check; piece A had no string answers).
- tools/mutants/VMIPLAN1.py m13-m25 (13 new, 25 in all): `mutchk.py` bad 0, union == TARGETS. m19 (setNextFrameFlags omitted) may
  survive as m10 may: then record it equivalent with the code reason or add a row. HANG WATCH: m13/m18/m22 call foreign
  predicates only.
- Nothing was run on the kernel: the pins are swipl's; the gate decides.

## Gate order (Julia lane, after the commit)
fmt; `tools/warm.sh check` (with the Pkg.test-way run); `julia tools/port_check.jl --write-inventory` (its diff must be empty against
item 6); test/core_lang/test_vmiplan1_swipl.jl on all three term types; test_arg_body_swipl.jl, test_debug_flag_swipl.jl and
test_slot_indirects.jl (type tests through the macro); test/test_type_discipline.jl; `tools/pkgtest_way.sh
test/core_lang/test_vmiplan1_swipl.jl`; alloc bench with the dispatcher's go (a flag test now sits at the top of all eleven type-test
labels, the hottest of the set: I_VAR, I_NONVAR).

## Risks
- Hot-label branch in I_VAR/I_NONVAR/TYPE_TEST: one `truePrologFlag` read per type test; the alloc bench decides.
- `dp1_f` is a `Symbol` local of the run loop: one type in every assignment; JET/type discipline should see it as `Symbol`.
- `t_fv` (var/1 on a first variable) and `t_attv` (an attributed variable) depend on how the kernel's compiler emits a type test on
  a first variable; a mismatch there is traced to pl-comp.c, not re-pinned.
- Cost rows stay 3.0 (a guess) though the file now has 140 cases.
