% ORIGINAL: no swipl-devel counterpart. Loaded before test_agc_margin.pl (test/core_lang/test_s13up_core.jl) and test_local_blobs.pl (test_s13up_gc3.jl): the margin swipl starts with
% (pl-atom.c do_init_atoms: GD->atoms.margin = 10000). The kernel starts with 0 (src/pl-atom.jl do_init_atoms!, a named difference), and
% with 0 neither the table's budget nor a type's gc_margin asks for a collection.

:- set_prolog_flag(agc_margin, 10000).
