# ORIGINAL: S13JPL3's mutant list — no swipl-devel counterpart.
# tools/mutants/S13JPL3.py — the mutation battery of S13JPL3 (packages/jpl: jpl.c, piece 3). Format:
# tools/mutate_drive.py's. NOT RUN when written (edit-only): no mutant has a verdict yet.
T = ["test/foreign/test_jpl_refs.jl"]
TARGETS = T
R = "packages/jpl/jpl_refs.jl"

MUTANTS = [
    dict(id="JPL3-1 the threshold is the length", file=R, targets=T,
         old="trunc(Int, length * JNI_HR_LOAD_FACTOR)", new="length"),
    dict(id="JPL3-2 the rehashed table is not one larger", file=R, targets=T,
         old="2 * t0.length + 1", new="2 * t0.length"),
    dict(id="JPL3-3 an old object is interned again", file=R, targets=T,
         old="            if same != 0 ", new="            if false "),
    dict(id="JPL3-4 the sign bit is not masked", file=R, targets=T,
         old="Int(hash & 0x7fffffff) % table.length", new="mod(Int(hash), table.length)"),
    dict(id="JPL3-5 deleting a later entry drops the chain before it", file=R, targets=T,
         old="                if prev === nothing ", new="                if true "),
    dict(id="JPL3-6 a Java exception is ignored", file=R, targets=T,
         old="return e == C_NULL ? hash : nothing", new="return hash"),
    dict(id="JPL3-7 a surrogate pair is two characters", file=R, targets=T,
         old="if IS_UTF16_LEAD(c) && jcpi < len", new="if false && jcpi < len"),
    dict(id="JPL3-8 any blob is a jref", file=R, targets=T,
         old="data !== nothing && type === jref_blob", new="data !== nothing"),
    dict(id="JPL3-9 the deletions are reported as found", file=R, targets=T,
         old="PL_unify_int64(ld, PL__t0 + 2, jpl.hr_old_count)",
         new="PL_unify_int64(ld, PL__t0 + 2, jpl.hr_del_count)"),
    dict(id="JPL3-10 a slot's pair has no reference", file=R, targets=T,
         old="PL_LONG, reinterpret(jpl_pointer, slot.obj))", new="PL_LONG, 0)"),
]
