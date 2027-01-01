"""Mutants of S13UPFIX (upstream's fixes after V11.1.2 adopted on the 11.1.0 line)."""

GC = "test/core_lang/test_gc_driver.jl"
AT = "test/core_lang/test_atomgap1_swipl.jl"
UF = "test/core_lang/test_s13upfix.jl"
TARGETS = [GC, AT, UF]

MUTANTS = [
    dict(id="S13UPFIX-M1 gcEnsureSpace reserves no MINFOREIGNSIZE (KILL: the exact-fit rows use no spare)",
         file="src/pl-gcdriver.jl", targets=[GC],
         old="    lneeded = MINFOREIGNSIZE                        #",
         new="    lneeded = 0                                     #"),
    dict(id="S13UPFIX-M2 a full reference count is not fixed (KILL: unregister_atom drops a count at its maximum)",
         file="src/pl-atom.jl", targets=[AT],
         old="    return ATOM_REF_COUNT(ref) == ATOM_REF_COUNT_MASK || ATOM_REF_COUNT(ref) == 0\n",
         new="    return ATOM_REF_COUNT(ref) == 0\n"),
    dict(id="S13UPFIX-M3 registerAtomIfLive counts past the maximum (KILL: the state bits change)",
         file="src/pl-atom.jl", targets=[AT],
         old="            if ATOM_IS_LOCAL(ref) || ATOM_REF_COUNT(ref + UInt32(1)) == 0\n",
         new="            if ATOM_IS_LOCAL(ref)\n"),
    dict(id="S13UPFIX-M4 setarg's binding of a younger variable is not trailed (KILL: setarg_older_var)",
         file="src/pl-prims.jl", targets=[UF],
         old="            _bind_const!(ld, v, makeRefG(vp))               # Trail(val, makeRefG(vp))\n",
         new="            _loc_store!(ld, v, makeRefG(vp))\n"),
    dict(id="S13UPFIX-M5 createSupervisor has no foreign arm (KILL: foreign_det, foreign_meta)",
         file="src/pl-supervisor.jl", targets=[UF],
         old="    codes === nothing && (codes = foreignSupervisor(def))   # SYNC: 11.1.3 e339520ec\n",
         new=""),
    dict(id="S13UPFIX-M6 the retry of read_clause keeps the handles of the failed read (KILL: clause_after_error)",
         file="src/pl-read.jl", targets=[UF],
         old="        tpos = comments = opt_comments = varprefix = 0\n",
         new=""),
    dict(id="S13UPFIX-M7 a single answer for a call with attributed variables is unified in the leader (KILL: leader_error, leader_det)",
         file="src/pl-tabling.jl", targets=[UF],
         old="answer != 0 && !skeleton_has_attvar(ld, skel)    #",
         new="answer != 0    #"),
]
