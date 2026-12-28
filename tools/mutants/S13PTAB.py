"""Mutants of S13PTAB (the procedure table of a module): the add that forgets the first procedure, the read under the lock, the retries.

No row for a KVS that does not grow (the search for a free slot would not end), for the order of the stores in `_procedure_fill!` (no single
run can tell it apart), nor for `# slots` against `# entries` in the growth test.
"""

T = "test/core_lang/test_s13ptab_swipl.jl"
TARGETS = [T]
I = "src/pl-incl.jl"
P = "src/pl-proc.jl"
M = "src/pl-modul.jl"

MUTANTS = [
    dict(id="S13PTAB-A1 addHTable replaces the value that is there (KILL s13ptab addHTable)", file=I, targets=TARGETS,
         old="        old === nothing || return old\n        _procedure_put!(t, name, value)\n",
         new="        _procedure_put!(t, name, value)\n"),
    dict(id="S13PTAB-R1 a read takes the lock (KILL s13ptab a read takes no lock)", file=I, targets=TARGETS,
         old="    kvs = @atomic :acquire t.kvs                        # no lock: the slots of one KVS throughout\n",
         new="    kvs = lock(() -> (@atomic :acquire t.kvs), t.lock)\n"),
    dict(id="S13PTAB-D1 delete! keeps the count (KILL s13ptab a deleted entry)", file=I, targets=TARGETS,
         old="        @atomic :release t.count = (@atomic :acquire t.count) - 1\n",
         new="            nothing\n"),
    dict(id="S13PTAB-D2 an entry added again is not counted (KILL s13ptab a deleted entry)", file=I, targets=TARGETS,
         old="        deleted && (@atomic :release t.count = n + 1)\n",
         new="        nothing\n"),
    dict(id="S13PTAB-G1 the table grows by another factor (KILL s13ptab the table answers as a Dict)", file=I, targets=TARGETS,
         old="        _procedure_grow!(t, (n + 1) * (n + 1 > 64000 ? 2 : 4))\n",
         new="        _procedure_grow!(t, (n + 1) * 2)\n"),
    dict(id="S13PTAB-E1 the keys promise their number (KILL s13ptab an enumeration)", file=I, targets=TARGETS,
         old='Base.IteratorSize(\n    ::Type{<:Base.KeySet{<:Union{UInt64, Tuple{UInt64, Int}}, <:name_table}}\n) = Base.SizeUnknown()\n',
         new="\n"),
    dict(id="S13PTAB-C1 a copy shares the procedures (KILL s13ptab a copy)", file=I, targets=TARGETS,
         old="        y[name] = Base.deepcopy_internal(value, stay)::P\n",
         new="        y[name] = value\n"),
    dict(id="S13PTAB-L1 lookupProcedure answers its own procedure (KILL s13ptab lookupProcedure)", file=P, targets=TARGETS,
         old="        oproc = addHTable(m.procedures, (key, arity), proc)\n        oproc === proc && return proc\n",
         new="        addHTable(m.procedures, (key, arity), proc)\n        return proc\n"),
    dict(id="S13PTAB-I1 importDefinitionModule does not try again (KILL s13ptab importDefinitionModule)", file=P, targets=TARGETS,
         old="                unshareDefinition(def)                 # another thread added one first\n                continue\n",
         new="                unshareDefinition(def)\n                break\n"),
    dict(id="S13PTAB-I2 importDefinitionModule keeps the lost share (KILL s13ptab importDefinitionModule)", file=P, targets=TARGETS,
         old="                unshareDefinition(def)                 # another thread added one first\n",
         new="            nothing\n"),
    dict(id="S13PTAB-M1 import does not try again (KILL s13ptab import/1)", file=M, targets=TARGETS,
         old="        unshareDefinition(proc.definition)\n        @goto retry\n",
         new="        unshareDefinition(proc.definition)\n"),
    dict(id="S13PTAB-M2 import keeps the lost share (KILL s13ptab import/1)", file=M, targets=TARGETS,
         old="        unshareDefinition(proc.definition)\n        @goto retry\n",
         new="        @goto retry\n"),
]
