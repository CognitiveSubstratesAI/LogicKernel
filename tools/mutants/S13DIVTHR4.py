# ORIGINAL: S13DIVTHR4's mutant list: no swipl-devel counterpart.
# tools/mutants/S13DIVTHR4.py: the last departures of src/pl-thread.jl, then src/pl-mutex.jl and src/pl-atom.jl against the C, function by
# function: the repairs it made. Format: tools/mutate_drive.py's: `id`, `file`, `old` (must occur EXACTLY once), `new`, `targets`.
# NOT RUN (edit-only).
GCT6 = "test/core_lang/test_s13gct6_swipl.jl"
T14 = "test/core_lang/test_thr_t14_class_a_swipl.jl"
DEAD = "test/core_text/test_blob_dead_swipl.jl"
ATOM3 = "test/core_lang/test_atom3_swipl.jl"
TARGETS = [GCT6, T14, DEAD, ATOM3]
T = "src/pl-thread.jl"
A = "src/pl-atom.jl"

MUTANTS = [
    dict(id="S13DIVTHR4-1 the references of an engine have no limit (KILL GCT6)", file=T, targets=[GCT6],
         old="    if top >= (1 << MAX_BLOCKS) - (ld.exception_processing ? 0 : 1000)\n", new="    if false\n"),
    dict(id="S13DIVTHR4-2 the limit is not raised for an exception (KILL GCT6)", file=T, targets=[GCT6],
         old="(ld.exception_processing ? 0 : 1000)", new="1000"),
    dict(id="S13DIVTHR4-3 clause/2 goes on with a refused reference (KILL GCT6)", file="src/pl-comp.jl", targets=[GCT6],
         old="        dref.predicate === nothing && return FFALSE         # if ( !(dref=pushPredicateAccessObj(def)) ) return false\n", new=""),
    dict(id="S13DIVTHR4-4 retractall/1 goes on with a refused reference (KILL GCT6)", file="src/pl-proc.jl", targets=[GCT6],
         old="    dref.predicate === nothing && return false              # if", new="    # if"),
    dict(id="S13DIVTHR4-5 a localised definition starts with no modification generation (KILL T14)", file=T, targets=[T14],
         old="    local_def.last_modified = def.last_modified\n", new=""),
    dict(id="S13DIVTHR4-6 a registration changes the list a reader walks (KILL ATOM3)", file=A, targets=[ATOM3],
         old="    atoms.types = push!(copy(atoms.types), r) ", new="    push!(atoms.types, r) "),
    dict(id="S13DIVTHR4-7 the table's L_MISC is not the database's (KILL DEAD)", file=T, targets=[DEAD],
         old="    mutexes[L_MISC + 1] = atoms.misc_lock\n", new=""),
    dict(id="S13DIVTHR4-8 dead blobs have no order of their own (KILL DEAD bd90, bd91)", file=A, targets=[DEAD],
         old="    UInt32(0), \"unavailable\", nothing, compare_unavailable, nothing,", new="    UInt32(0), \"unavailable\", nothing, nothing, nothing,"),
]
