# ORIGINAL: the dispatch manifest JET checks; no swipl-devel counterpart.
# test/static_analysis_manifest.jl — the concrete call signatures the JET/AllocCheck gate analyses.
#
# 🔴 EVERY method LogicKernel defines (its own functions AND its methods on Base functions) must be
# reached by an entry here, or `test_static_analysis.jl` FAILS and names the method. So a new
# function cannot land without being checked for runtime dispatch — that is the point.
#
# DISPATCH_MANIFEST: (function, Tuple{argument types...}, must_not_allocate::Bool)
#   CONCRETE argument types only — the gate analyses exactly these specialisations.
#   Written as tuples; held as a `Vector{ManifestEntry}` (see `ManifestEntry`, at the end).
# DISPATCH_EXEMPT:   (function, Tuple{...}) => "reason"   — a method that legitimately cannot be
#   called with the reference types. An empty reason, or an entry naming no method of LogicKernel,
#   fails the gate.
#
# Three instantiations of the default term type, chosen to cover the three payload shapes:
#   one concrete type · a union of 3 (+ Nothing = 4, the compiler's union-splitting limit) · a container.
const _M1 = Term{Float64}
const _M2 = DefaultTerm
const _M3 = Term{Vector{Float64}}

const LK = LogicKernel

_manifest_per_type(T) = (
    # the term interface — field reads, must not allocate
    (kind, Tuple{T}, true), (term_type, Tuple{T}, true),
    # …and its Prolog layer (Q1)
    (mk_sym, Tuple{Type{T}, Symbol}, false),
    (mk_reserved_symbol, Tuple{Type{T}, Symbol}, false),
    (mk_blob, Tuple{Type{T}, UInt64, Symbol, Int}, false),            # BLOB (D-0153)
    (is_blob, Tuple{T}, true), (blob_type, Tuple{T}, true),
    (blob_handle, Tuple{T}, true), (blob_rank, Tuple{T}, true),
    (mk_text_blob, Tuple{Type{T}, UInt64, Symbol}, false),
    (is_text_blob, Tuple{T}, true),    # S13BUFRING
    (text_blob_handle, Tuple{T}, true), (LK.has_blob_handle, Tuple{T}, true),                 # S13DIVFLI3
    (LK._held_atom_word, Tuple{T}, true),                                                      # S13DIVFLI3
    (mk_nil, Tuple{Type{T}}, false),
    (is_reserved_symbol, Tuple{T}, true), (is_nil, Tuple{T}, true),
    (sym_text, Tuple{T}, false), (LK.charCode, Tuple{T}, false),     # R1a: an atom's text
    (sym_first_byte, Tuple{T}, true),          # its first byte in place (D-0140: the fast path's name test)
    (is_pair, Tuple{T}, true),
    (LK.isReservedSymbol, Tuple{T}, true), (LK._value_index_key, Tuple{T}, true),  # a value's key (L1d step 4)
    (number_kind, Tuple{T}, true), (integer_is_int64, Tuple{T}, true),
    (int64_value, Tuple{T}, false), (bigint_value, Tuple{T}, false),
    (rational_value, Tuple{T}, false), (float_value, Tuple{T}, false),
    (string_value, Tuple{T}, false),
    (LK.is_portable_smallint, Tuple{LK.PL_local_data{T}, Int64}, true),
    (nchildren, Tuple{T}, true), (child, Tuple{T, Int}, true),
    (sym_key, Tuple{T}, true), (sym_hash, Tuple{T}, true), (var_key, Tuple{T}, true),
    (gnd_key, Tuple{T}, true),
    (is_ground, Tuple{T}, true),
    (is_ground_walk, Tuple{T}, false),
    (gnd_equal, Tuple{T, T}, false), (atomic_compare, Tuple{T, T}, false),
    (mk_var, Tuple{Type{T}, UInt64}, false), (var_term, Tuple{Type{T}, UInt64}, false),
    (LK._no_children, Tuple{Type{T}}, true),
    (mk_expr, Tuple{Type{T}, Vector{T}}, false),
    (sym_term, Tuple{Type{T}, Symbol}, false), (sym_name, Tuple{T}, true),
    (gnd_value, Tuple{T}, false),
    # the standard order — the ported chain, every link
    (compareStandard, Tuple{T, T}, false), (compareStandard, Tuple{T, T, Bool}, false),
    (LK.compare_std, Tuple{T, T, Int}, false),
    (LK.compare_fast, Tuple{T, T, Int}, false),
    (LK.do_compare, Tuple{T, T, Int}, false),
    (LK.compare_primitives, Tuple{T, T, Int}, false),
    (LK.compare_functors, Tuple{T, T, Int}, false), (LK._atomic_rank, Tuple{T}, false),
    # =@= (src/pl-variant.jl)
    (LK.push_start_args, Tuple{T, T}, false),
    (LK.push_args!, Tuple{LK.argPairs{T}, T, T, Int, Int}, false),
    (LK.variant_next_arg!, Tuple{LK.argPairs{T}}, false),
    (LK._variant_functor, Tuple{T, T}, true),
    (LK.variant, Tuple{LK.argPairs{T}}, false),
    (LK.is_variant_ptr, Tuple{T, T}, false),
    # copy_term/2 (src/pl-copyterm.jl)
    (LK.copy_term_refs, Tuple{LK.PL_local_data{T}, Int, Int, LK.cp_options}, false),
    (LK.copy_term_refs, Tuple{LK.PL_local_data{T}, Int, Int, Int, LK.cp_options}, false),   # PRIMS-B2: the `vars` form
    (LK.copy_term_4, Tuple{LK.PL_local_data{T}, Int, Int, Int, Int, Int}, false),            # PRIMS-B2: copy_term/4, copy_term_nat/4
    (LK._functor_minus2, Tuple{LK.PL_local_data{T}}, false),
    (LK.size_abstract_term, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),               # PRIMS-B2: size_abstract_term/3
    (LK.allocGlobalNoShift, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_same_term, Tuple{LK.PL_local_data{T}, Int, Int}, false),       # L1f f1c
    (LK.makeMoreStackSpace, Tuple{LK.PL_local_data{T}, LK.boolex_t, Int}, false),
    # L1f f1b — the global and trail spares (D-0042), copy_exception's emergency space
    (LK.enableSpareStack_global!, Tuple{LK.PL_local_data{T}, Bool}, true),
    (LK.enableSpareStack_trail!, Tuple{LK.PL_local_data{T}, Bool}, true),
    (LK.trim_stack_global!, Tuple{LK.PL_local_data{T}}, true),
    (LK.trim_stack_trail!, Tuple{LK.PL_local_data{T}}, true),
    (LK.has_emergency_space_global, Tuple{LK.PL_local_data{T}, Int}, true),
    # the pre-order term walk (src/pl-termwalk.jl)
    (LK.ac_initTermAgenda, Tuple{T}, false),
    (LK.ac_nextTermAgenda, Tuple{LK.ac_term_agenda{T}}, false),
    (LK.ac_pushTermAgenda, Tuple{LK.ac_term_agenda{T}, T}, false),
    # term_hash, variant_sha1, variant_hash (src/pl-termhash.jl)
    # term_hash's primitive: streams the text, floats, tagged integers and strings with no allocation (M1 and M3: 0
    # sites measured). The row is `false` ONLY for DefaultTerm (audit D-1240 (4)), by a measured residue of 16 sites:
    # a big integer or rational is hashed from its GMP words (bigint_value/set_si/BigInt(v), _limbs, _mpz_words,
    # _mpq_words, _words_bytes, vcat, Memory growth, the BigInt finalizer) and the String payload read through the
    # term interface. No fixed-limb buffer (a hash that differed beyond N limbs is not swipl's term_hash).
    # RE-OPEN IF a faithful allocation-free path exists. The guard `primitiveHashValue's DefaultTerm residue` in
    # static_analysis_body.jl (part leaf_alloc) pins this `false` and goes red when the count reaches 0.
    (LK.primitiveHashValue, Tuple{T, UInt32}, T !== _M2),
    (LK.th_start_term, Tuple{T, Int}, false),
    (LK.th_next_arg!, Tuple{Base.RefValue{Int}, Vector{LK.th_data{T}}}, true),
    (LK.termHashValue, Tuple{T}, false), (LK.pl_term_hash, Tuple{T}, false),
    (LK.termHashValue4, Tuple{T, Int}, false),   # term_hash/4 (src/pl-prims.jl)
    (LK.variant_sha1_walk!, Tuple{LK.ac_term_agenda{T}, LK.sha1_state}, false),
    (LK.variant_hash_walk, Tuple{T, LK.hash_algo}, false),
    (LK.variant_hash, Tuple{T, LK.hash_algo}, false),
    (LK.pl_variant_sha1, Tuple{T}, false), (LK.pl_variant_hash, Tuple{T}, false),
    # the `prefix=` keyword methods of the digest walk (the canonical form of a cyclic term hashes with prefix `C`)
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:prefix,), Tuple{String}},
            typeof(LK.variant_hash_walk),
            T,
            LK.hash_algo
        },
        false
    ),
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:prefix,), Tuple{String}},
            typeof(LK.variant_hash),
            T,
            LK.hash_algo
        },
        false
    ),
    (
        Core.kwcall,
        Tuple{NamedTuple{(:prefix,), Tuple{String}}, typeof(LK.pl_variant_sha1), T},
        false
    ),
    (
        Core.kwcall,
        Tuple{NamedTuple{(:prefix,), Tuple{String}}, typeof(LK.pl_variant_hash), T},
        false
    ),
    (LK.th_cell_start, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.termHashValue_cells, Tuple{LK.PL_local_data{T}, Int}, false),   # term_hash/2 of a cyclic term
    (LK.termHashValue4_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),   # term_hash/4 of a cyclic term (src/pl-prims.jl)
    (LK._variant_arg, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    # bindings (src/pl-inline.jl) and unification (src/pl-prims.jl)
    (LK.PL_local_data{T}, Tuple{LK.PL_global_data{T}}, false),
    (LK.Mark, Tuple{LK.PL_local_data{T}}, true),
    (LK.Undo!, Tuple{LK.PL_local_data{T}, LK.mark}, false),   # TX1e: push_undo pushes to a Vector (the undo schedule)
    (LK.freezeGlobal!, Tuple{LK.PL_local_data{T}}, false),   # e5
    (LK._release_frozen!, Tuple{LK.PL_local_data{T}, LK.mark, Bool}, false),
    (LK._global_pos, Tuple{LK.PL_local_data{T}, LK.word}, true),          # ENG2a: a read
    (LK._gvar_reach, Tuple{LK.PL_local_data{T}}, true),                   # ENG2a: a scan of a Dict's values
    # the attributed variables' chain (AV1): a walk and a store, no growth
    (LK.register_attvar, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.reclaim_attvars, Tuple{LK.PL_local_data{T}, Int}, true),
    # the trail's entries (L1b stage D)
    (LK._untrail!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    # S13LV1: the signed locations and the slot arms
    (LK._untrail_value!, Tuple{LK.PL_local_data{T}, UInt64, UInt64}, false),
    (LK._loc_word, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._loc_store!, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),      # S13LV3
    (LK._bind_slot!, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),      # the push may grow the trail
    (LK.globaliseVar!, Tuple{LK.PL_local_data{T}, Int}, false),            # the cell may grow the global stack
    (LK._trail_truncate!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._trail_push!, Tuple{LK.PL_local_data{T}, UInt64}, false),         # G1 (D-0966): the push may grow the vector
    (LK._growTrail!, Tuple{LK.PL_local_data{T}}, true),                   # G1 (D-0966): the modelled size and the counter, no allocation
    # the value table (L1b stage C2): a push may grow its vectors; the reads and the truncation do not
    (LK._vword!, Tuple{LK.PL_local_data{T}, T}, false),
    (LK._truncate_vtable!, Tuple{LK.PL_local_data{T}}, true),
    (LK._is_box, Tuple{LK.PL_local_data{T}, Int}, true),
    # the atom words (L1b stage C3): the write fills the caches; the read allocates nothing (a miss
    # only builds its error, inside the throw)
    (LK._atom_word!, Tuple{LK.PL_local_data{T}, T}, false),
    (LK._atom_value, Tuple{LK.PL_local_data{T}, UInt64}, true),
    (LK._atom_value_error, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK._word_of!, Tuple{LK.PL_local_data{T}, T}, false),
    # f3-2 (audit D-0111, f3's Q3): a writer's variable — a fresh cell per variable per write (the
    # stack may grow; the write-local map is a Dict)
    (LK._var_word!, Tuple{LK.PL_local_data{T}, T}, false),
    (LK._write_var_word!, Tuple{LK.PL_local_data{T}, LK.PutVarMap, UInt64}, false),
    # tagged small integers (L1d step 4): the word of an integer, a value's word, a value word's term
    (LK._tagged_int_word, Tuple{Type{T}, T}, true),
    (LK._int_word_keys, Tuple{Type{T}}, true),             # two value terms, never on the heap
    (LK._gnd_word!, Tuple{LK.PL_local_data{T}, T}, false),  # a value-table entry may grow the table
    (LK._value_term, Tuple{LK.PL_local_data{T}, UInt64}, false),   # a tagged integer's term is MADE (L1d-4)
    # f3-1 (audit D-0110): a slot's grounded side value read as a value word (its side word) — the read
    # allocates nothing; the word a cell stores for it is a new value-table entry
    (LK._indirect_value, Tuple{LK.PL_local_data{T}, UInt64}, true),
    # R2 LB4 b2: the integer an untagged value word holds on a term type that tags none (reads `int64_value`)
    (LK._untagged_int, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK._value_word!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK._side_value_word!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    # compounds on the global stack (L1c): the layout grows the stack; the two cold adapters allocate
    (LK.query_answers, Tuple{LK.PL_local_data{T}, T}, false),
    # (its `limit=` keyword method: the Julia-facing form, covered as itself)
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:limit,), Tuple{Int}}, typeof(LK.query_answers),
            LK.PL_local_data{T}, T
        },
        false
    ),
    (LK._alloc_compound!, Tuple{LK.PL_local_data{T}, UInt64, Int}, false),
    (LK._compound_word!, Tuple{LK.PL_local_data{T}, T}, false),
    (LK._import_offset, Tuple{T}, true),
    (LK._import_layout!, Tuple{LK.PL_local_data{T}, T, Vector{Tuple{T, Int}}}, false),
    # the atoms' symbols, the DATABASE's (L1b stage C6b): the read allocates nothing; a record may
    # allocate its block; the compiler's word for a literal looks its text up
    (LK._atom_word!, Tuple{LK.atoms_t, LK.atom_symbols{T}, T}, false),
    (LK._registered_atom_word!, Tuple{LK.atoms_t, LK.atom_symbols{T}, T}, false),    # S13AGCR1
    (LK._uncounted_atom_word!, Tuple{LK.atoms_t, LK.atom_symbols{T}, T}, false),
    (
        LK._uncounted_atom_word!,
        Tuple{LK.atoms_t, LK.atom_symbols{T}, T, LK.PL_local_data{T}},
        false
    ),    # S13GCQ
    (LK._blob_term!, Tuple{LK.atoms_t, LK.atom_symbols{T}, Type{T}, UInt64}, false),
    (LK.atom_symbols{T}, Tuple{}, false),
    (Base.deepcopy_internal, Tuple{LK.atom_symbols{T}, IdDict{Any, Any}}, false),   # S13T3C; allow-any: deepcopy's own stack-dict type
    (LK.atomSymbol, Tuple{LK.atom_symbols{T}, Int}, true),
    (LK.setAtomSymbol!, Tuple{LK.atom_symbols{T}, Int, T}, false),
    (LK.clearAtomSymbol!, Tuple{LK.atom_symbols{T}, Int}, false),                    # S13AGM3
    (LK.clear_atom_holders!, Tuple{LK.atoms_t, LK.atom_symbols{T}, Vector{LK.atom}}, false),    # S13AGM3
    (LK._forget_atom_words!, Tuple{LK.PL_local_data{T}}, false),                     # S13AGM3
    (LK.pushVolatileAtom, Tuple{LK.PL_local_data{T}, UInt64}, false),                # S13AGM4
    # the slot words (L1b stage C5/C6a): reads, stores and moves allocate nothing; a fresh cell may
    # grow the global stack
    (LK._slot_store!, Tuple{LK.PL_local_data{T}, Int, T}, false),   # L1c: the cold import
    (LK._slot_store_var!, Tuple{LK.PL_local_data{T}, Int, T}, false),   # f3-2: a fresh cell
    (LK._slot_older_than_fli, Tuple{LK.PL_local_data{T}, Int}, true),   # L1e e1
    (LK._slot_copy!, Tuple{LK.PL_local_data{T}, Int, Int}, true),
    (LK._slot_link!, Tuple{LK.PL_local_data{T}, Int, Int}, false),  # L1c: the cold import
    (LK._slot_new_var!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.allocGlobalCells!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.setSlotValue!, Tuple{LK.PL_local_data{T}, Int, T}, false),
    (LK.putSlotValue!, Tuple{LK.PL_local_data{T}, Int, T}, false),
    (LK.putSlotValue!, Tuple{LK.PL_local_data{T}, Int, T, LK.PutVarMap}, false),
    # L1f f3b-1: the put laid on the cells (its variables first): the stack, the map and the agendas grow
    (LK._put_compound!, Tuple{LK.PL_local_data{T}, T, LK.PutVarMap}, false),
    (
        LK._put_layout!,
        Tuple{LK.PL_local_data{T}, T, Vector{Tuple{T, Int, Int}}, IdDict{T, UInt64}},
        false
    ),
    (LK._put_vars!, Tuple{LK.PL_local_data{T}, T, LK.PutVarMap}, false),
    (LK._growGlobalStack!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.unify_simple_ptrs, Tuple{LK.PL_local_data{T}, T, T}, false),
    # unification on the cells (L1c sub-commit 4): the deref and the walk allocate nothing; the
    # boundary (a term) and the agenda's growth do
    (LK._deref_loc, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK._slot_is_var, Tuple{LK.PL_local_data{T}, Int}, false),     # I_CATCH/I_CALLCLEANUP's isVar (L1c-6, AV1b)
    (LK._slot_can_bind, Tuple{LK.PL_local_data{T}, Int}, false),   # I_VAR/I_NONVAR's canBind (AV1b)
    (
        LK.unify_simple_cells,
        Tuple{LK.PL_local_data{T}, UInt8, UInt64, Int, UInt8, UInt64, Int},
        false
    ),
    (LK._link_cells!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._exit_cycles!, Tuple{LK.PL_local_data{T}}, true),
    (LK._cycle_root, Tuple{LK.PL_local_data{T}, Int}, true),
    (
        LK._push_compound_pair!,
        Tuple{LK.PL_local_data{T}, LK.cell_agendaLR, Int, Int},
        false
    ),
    (LK.do_unify_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.raw_unify_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.unify_ptrs_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.unify_ptrs_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),       # its flags: makes room, unifies again
    (LK.hasGlobalSpace, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.overflowCode, Tuple{LK.PL_local_data{T}, Int}, true),
    # the standard order on cells (L1d step 1): the boundary (a term) may allocate
    (LK._loc_atomic, Tuple{LK.PL_local_data{T}, UInt8, UInt64}, false),
    (
        LK.compare_primitives_cells,
        Tuple{LK.PL_local_data{T}, UInt8, UInt64, Int, UInt8, UInt64, Int, Int},
        false
    ),
    (LK.compareUCSAtom, Tuple{LK.PL_local_data{T}, UInt64, UInt64}, false),
    (LK.compareReservedSymbol, Tuple{LK.PL_local_data{T}, UInt64, UInt64}, false),
    (
        LK.write_reserved_symbol_ref,
        Tuple{LK.PL_local_data{T}, LK.IOSTREAM, UInt64, Int},
        false
    ),
    (LK.acquire_clause_blob, Tuple{LK.Clause{T}, UInt64}, false),
    (LK.acquire_record, Tuple{LK.recordRef{T, LK.recordList{T}}, UInt64}, false),
    (LK.acquire_closure, Tuple{LK.closure{T}, UInt64}, false),
    (LK.acquire_stream_ref, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.acquire_locale_ref, Tuple{LK.PL_locale_rec{T}, UInt64}, false),
    (LK.write_locale_ref, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, UInt64, Int}, false),
    (LK.save_locale_ref, Tuple{LK.PL_local_data{T}, UInt64, LK.IOSTREAM}, false),
    (LK.load_locale_ref, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK._blob_compare, Tuple{Function, LK.PL_local_data{T}, UInt64, UInt64}, false),
    (LK.compare_functors_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.do_compare_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (
        LK.do_compare_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, Int, Union{Nothing, Vector{Int}}},
        false
    ),
    (LK.compare_fast_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (
        LK.compare_fast_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, Int, Union{Nothing, Vector{Int}}},
        false
    ),
    (LK.compare_descend_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.compare_std_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (
        LK.compare_std_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, Int, Union{Nothing, Vector{Int}}},
        false
    ),
    (LK.compareStandard_cells, Tuple{LK.PL_local_data{T}, Int, Int, Bool}, false),
    # CHEAPROWS4: the `incomparable` flag's `error` value (raises: allocates)
    (
        LK.compareStandardOrder_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, Vector{Int}},
        false
    ),
    (LK.raiseIncomparable_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._identical_atomic, Tuple{LK.PL_local_data{T}, Int, T}, false),
    # the occurs check on cells (L1d step 2): the visited stack may grow; the boundary allocates
    (LK.var_occurs_in_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    # is_acyclic on cells (L1d step 3): the chains' stack may grow; the boundary allocates
    (LK.ph_acyclic_mark_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.ph_acyclic_unmark_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.is_acyclic_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    # factorize on cells (group F, D-0123: the cyclic write): the agendas and the stacks may grow
    (LK._fz_deref, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK._fz_word, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.scan_shared, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.unscan_shared, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.reverse_factor_pointers, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.restore_shared_functors, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.link_shared, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_factorize_term, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.PL_var_occurs_in, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.TrailAssignment!, Tuple{LK.PL_local_data{T}, Int}, false),
    # the walks on cells (L1d step 5): the visited stack, the side vector and the term references may
    # grow; the boundary allocates
    (LK.ph_visited_cells, Tuple{LK.PL_local_data{T}, Int, Bool}, true),
    (LK.ph_ground_cells, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.ground_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.visitedWord_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    # PRO2 — pl-prims.c PL_is_acyclic, PL_is_ground, ph_visited, visited, initvisited, empty_visited, initCyclic
    (LK.PL_is_acyclic, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_is_ground, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.ph_visited, Tuple{LK.PL_local_data{T}, Int, Bool}, true),
    (LK.visited, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.initvisited, Tuple{LK.PL_local_data{T}}, true),
    (LK.empty_visited, Tuple{LK.PL_local_data{T}}, true),
    (LK.initCyclic, Tuple{LK.PL_local_data{T}}, true),
    (LK._grow_tv_seen!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.unvisit_cells, Tuple{LK.PL_local_data{T}}, true),
    (LK.unvisit_marked_cells, Tuple{LK.PL_local_data{T}}, true),
    (LK.popVisited_cells, Tuple{LK.PL_local_data{T}}, true),
    (LK._new_term_ref_word!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (
        LK.term_variables_loop_cells,
        Tuple{LK.PL_local_data{T}, LK.cell_agenda, Int, Int},
        false
    ),   # AV6: flags
    (LK.term_variables_to_termv_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK._tv_eintr, Tuple{LK.PL_local_data{T}, Int}, false),    # S13DIVPRIMS
    # P1: the term inspection predicates (src/pl-prims.jl)
    (LK.get_arg_integer_ex, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.subsumes_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.term_size_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._indirect_cells, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.is_most_general_term_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._tv_marked, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._tv_mark!, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (
        LK.term_variables_loop_first_cells,
        Tuple{LK.PL_local_data{T}, LK.cell_agenda, Int, Int, Set{Int}},
        false
    ),
    (
        LK.term_variables_to_termv_first_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, Int},
        false
    ),
    (LK.free_variables_loop_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    # copy_term on cells (L1d step 6): the side vector, the stacks and the copy's cells grow
    (LK._cp_vm, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK._cp_vm!, Tuple{LK.PL_local_data{T}, Int, UInt8}, false),
    (LK._cp_word, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.can_share_cells, Tuple{LK.PL_local_data{T}, Int, Int}, true),
    (LK.update_ground_cells, Tuple{LK.PL_local_data{T}, Int, Int}, true),
    (LK.mark_vars, Tuple{LK.PL_local_data{T}, Int, Bool}, false),             # PRIMS-B2: copy_term/4
    (LK.mark_for_copy_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.unshare_attvar_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.mark_for_duplicate_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.cp_unmark_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.exitCyclicCopy_cells, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.TrailCyclic, Tuple{LK.PL_local_data{T}, Int}, false),                 # LEFTROWS9: pl-copyterm.c
    (LK.initCyclicCopy, Tuple{LK.PL_local_data{T}}, true),
    (LK.copy_term_cells, Tuple{LK.PL_local_data{T}, Int, Int, Int, Int}, false),
    (LK.do_copy_term_cells, Tuple{LK.PL_local_data{T}, Int, Int, LK.cp_options}, false),
    # =@= on cells (L1d step 8a): the side vector, the node buffer and the agenda grow
    (LK._vt_id, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK._vt_id!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.vt_node_id, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK.var_id, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),               # pl-variant.c var_id (own definition)
    (LK.vt_root, Tuple{LK.PL_local_data{T}, Int}, true),
    (
        LK._vt_same_atomic,
        Tuple{LK.PL_local_data{T}, UInt8, UInt64, Int, UInt8, UInt64, Int},
        false
    ),
    (LK.isomorphic_cells, Tuple{LK.PL_local_data{T}, LK.vt_pairs, Int, Int}, false),
    (LK.variant_cells, Tuple{LK.PL_local_data{T}, LK.vt_pairs}, false),
    (LK.is_variant_ptr_cells, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.univ, Tuple{LK.PL_local_data{T}, UInt64}, false),       # SURGE-S8
    (LK.reset_terms, Tuple{LK.PL_local_data{T}, LK.vt_node}, false),
    (
        LK.unify_with_occurs_check_cells,
        Tuple{LK.PL_local_data{T}, Int, Int, LK.occurs_check_t},
        false
    ),
    # the local stack (V3): growing allocates; the record discipline, choice points and foreign
    # frames do not
    (LK.growStacks, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    # G1-D: the stack shifter's sizes (pl-gc.c nextStackSize … grow_stacks); the arithmetic allocates nothing, the
    # shift itself grows the local stack's record pools
    (LK.nextStackSize, Tuple{LK.PL_local_data{T}, Symbol, Int}, true),
    (LK.new_stack_size, Tuple{LK.PL_local_data{T}, Symbol, Int}, true),
    (LK.needStack, Tuple{LK.PL_local_data{T}, Symbol}, true),
    (LK._sizeStackP, Tuple{LK.PL_local_data{T}, Symbol}, true),
    (LK._usedStackP, Tuple{LK.PL_local_data{T}, Symbol}, true),
    (LK._stack_reserve, Tuple{LK.PL_local_data{T}, Symbol}, true),
    (LK._globalMax, Tuple{LK.PL_local_data{T}}, true),
    (LK._trailMax, Tuple{LK.PL_local_data{T}}, true),
    (LK.grow_stacks!, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK._grow_pool!, Tuple{LK.PL_local_data{T}, Vector{LK.localFrame{T}}, Int}, false),
    (LK._grow_pool!, Tuple{LK.PL_local_data{T}, Vector{LK.choice{T}}, Int}, false),
    (LK._grow_pool!, Tuple{LK.PL_local_data{T}, Vector{LK.fliFrame}, Int}, false),
    (LK.growLocalSpace, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.ensureLocalSpace, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.ensureGlobalSpace, Tuple{LK.PL_local_data{T}, Int}, false),  # L1f f2: the global limit
    (LK._stacks_in_use, Tuple{LK.PL_local_data{T}, Int}, true),  # L1f f2: one limit, three stacks
    (LK.raiseStackOverflow, Tuple{LK.PL_local_data{T}, LK.boolex_t}, false),
    # V5d: the overflow raised, the spare enabled and reserved again; the ball copied, its cycles kept
    (LK.outOfStack!, Tuple{LK.PL_local_data{T}, LK.stack_overflow_action}, false),
    (LK.outOfStack!, Tuple{LK.PL_local_data{T}, LK.stack_overflow_action, Symbol}, false),
    (LK.push_overflow_context, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._push_context_pair!, Tuple{LK.PL_local_data{T}, Int, UInt64, Symbol}, false),
    (LK.env_frames, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.choice_points, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.is_variant_frame, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (
        LK.non_terminating_recursion,
        Tuple{LK.PL_local_data{T}, Int, Vector{LK.cycle_entry}},
        false
    ),
    (
        LK.find_non_terminating_recursion,
        Tuple{LK.PL_local_data{T}, Int, Vector{LK.cycle_entry}},
        false
    ),
    (LK.top_of_stack, Tuple{LK.PL_local_data{T}, Int, Vector{LK.cycle_entry}, Int}, false),
    (LK.size_frame_term, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._push_deref_cell!, Tuple{LK.PL_local_data{T}, Int, UInt8, UInt64}, false),
    (LK.push_goal, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.push_cycle, Tuple{LK.PL_local_data{T}, Vector{LK.cycle_entry}, Int}, false),
    (
        LK.push_stack,
        Tuple{LK.PL_local_data{T}, Vector{LK.cycle_entry}, Int, Symbol, Int},
        false
    ),
    (LK.enableSpareStack!, Tuple{LK.PL_local_data{T}, Bool}, true),
    (LK.enableSpareStacks!, Tuple{LK.PL_local_data{T}}, true),
    (LK.idleLocalSweep, Tuple{LK.PL_local_data{T}}, true),   # LB15: pl-atom.c idleLocalSweep, a no-op (no local atoms)
    (LK.has_emergency_space_local, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.trim_stack!, Tuple{LK.PL_local_data{T}}, true),
    # (L1f f1b, D-0049: `resize` → growStacks(GROW_TRIM, ...), which can GROW the local stack — its record pools — as
    # upstream's growStacks allocates; on exception recovery only)
    (LK.trimStacks!, Tuple{LK.PL_local_data{T}, Bool}, false),
    # TRIMST: trim_stacks/0 (pl-setup.c): a call of trimStacks!(ld, true), so as that
    (LK.pl_trim_stacks0_va, Tuple{LK.PL_local_data{T}, Int, Int, LK.control_t{T}}, false),
    # R2 F1b: set_stack_limit (pl-setup.c) behind the stack_limit flag and `$set_prolog_stack`(_, limit, _, _); raises permission_error
    (LK.set_stack_limit!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._stacks_size, Tuple{LK.PL_local_data{T}}, false),   # G1-E: its sizeStack sum
    (LK.init_stack!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.allocStacks!, Tuple{LK.PL_local_data{T}}, false),
    (LK._resize_local!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.copy_exception!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._Serror_warning, Tuple{LK.PL_local_data{T}, String}, false),
    (LK.PL_blob_data, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.hasLocalSpace, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.DiscardMark, Tuple{LK.PL_local_data{T}, LK.mark}, true),
    (LK.pushFrame!, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.pushChoice!, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.pushFliFrame!, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.fliFrameOfFid, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.dropRecords!, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.lowerLTop!, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.newChoice, Tuple{LK.PL_local_data{T}, LK.choice_type, Int}, true),
    (LK.setJumpChoice!, Tuple{LK.PL_local_data{T}, Int, Int}, true),
    (LK.copyFrameArguments, Tuple{LK.PL_local_data{T}, Int, Int, Int}, true),
    (LK._assert_frame_above_choice, Tuple{LK.PL_local_data{T}, Int, Symbol}, true),  # L1e e1 assertion
    (LK.open_foreign_frame, Tuple{LK.PL_local_data{T}}, true),
    (LK.PL_close_foreign_frame, Tuple{LK.PL_local_data{T}, Int}, false),    # S13FATAL2: builds the report of an illegal frame
    (LK.PL_open_foreign_frame, Tuple{LK.PL_local_data{T}}, false),
    # DIVERGES (TX1e, measured: ci/tx1m4 run 43574381649, shard 8): `Undo!` runs `push_undo`, which adds to the undo schedule, a growable
    # buffer: pl-undo.c's `push_undo` mallocs it and `addBuffer` grows it (`growBuffer`), so the C allocates there too, and no form of an
    # unbounded growing buffer is allocation-free in Julia. AllocCheck: `allocates: PL_rewind_foreign_frame...: Allocation of Memory{UInt64}
    # in ./boot.jl:588 <- ./array.jl:1345 (push!) <- src/pl-undo.jl:149 (push_undo) <- src/pl-inline.jl:1168 (Undo!) <- src/pl-wam.jl:586`; the
    # same for `PL_discard_foreign_frame` at src/pl-wam.jl:736. Both were `true` while `Undo!` was; `Undo!` is `false` since TX1e.
    (LK.PL_rewind_foreign_frame, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_discard_foreign_frame, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_new_term_refs, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.new_term_ref, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_new_term_ref, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_reset_term_refs, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.PL_copy_term_ref, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_put_term, Tuple{LK.PL_local_data{T}, Int, Int}, false),   # L1c: the cold export (words: L1d/L1e)
    (LK.emptyStacks!, Tuple{LK.PL_local_data{T}}, false),
    (LK.levelFrame, Tuple{LK.localFrame{T}}, true),
    (LK.setLevelFrame, Tuple{LK.localFrame{T}, UInt32}, true),
    (LK.setNextFrameFlags, Tuple{LK.localFrame{T}, LK.localFrame{T}}, true),
    (LK.lcoSetNextFrameFlags2, Tuple{LK.localFrame{T}, LK.localFrame{T}}, true),
    (LK.lcoSetNextFrameFlags, Tuple{LK.localFrame{T}}, true),
    (LK.tcallSetNextFrameFlags, Tuple{LK.localFrame{T}}, true),
    (LK.setFramePredicate, Tuple{LK.localFrame{T}, LK.Definition{T}}, true),
    # Base methods on the default type
    (Base.:(==), Tuple{T, T}, false), (Base.hash, Tuple{T, UInt}, false),
    (Base.show, Tuple{IOBuffer, T}, false),
    # the compact printers of the database's records (R2 LB4 b2, ORIGINAL)
    (Base.show, Tuple{IOBuffer, LK.PL_global_data{T}}, false),
    (Base.show, Tuple{IOBuffer, LK.PL_local_data{T}}, false),
    (Base.show, Tuple{IOBuffer, LK.Definition{T}}, false),
    (Base.show, Tuple{IOBuffer, LK.Procedure{T}}, false),
    (Base.show, Tuple{IOBuffer, LK.SourceFile{T}}, false),
    (LK._show_atom_text, Tuple{IOBuffer, T}, false)
)

# A concrete stand-in for the sink `pl_retract!` and `pl_clause!` take: a singleton function type,
# as a real caller's is.
_manifest_sink(cl) = true
_manifest_slice(elem, n) = true                   # PL_get_list_slice's callback

# A concrete stand-in for the callback `PL_for_dict` takes (pl-dict.c: `int (*func)(term_t key, term_t value, void *closure)`):
# a singleton function type, as a real caller's is; the closure is an `Int`.
_manifest_dict_cb(ld, key, value, closure)::Int = 0

# A concrete stand-in for the `write` hook of a blob type that `dbgAtomName` calls (src/pl-atom.jl, ATOM3).
_manifest_blob_write(s, a, flags) = true

# The clause index, its head compiler and the clause database (src/pl-incl.jl, pl-funct.jl,
# pl-global.jl, pl-inline.jl, pl-vmi.jl, pl-comp.jl, pl-index.jl, pl-thread.jl, pl-gc.jl,
# pl-proc.jl), every method once, over term type T. The entry points are also checked for the other two payload
# types (`_index_entry_points`); JET follows their callees.
function _manifest_index(T)
    D, C, CL = LK.Definition{T}, LK.Clause{T}, LK.ClauseList{T}
    CR, CB, CI = LK.ClauseRef{T}, LK.ClauseBucket{T}, LK.ClauseIndex{T}
    CH, CTX = LK.ClauseChoice{T}, LK.index_context{T}
    GD, LD, DDI = LK.PL_global_data{T}, LK.PL_local_data{T}, LK.dirty_def_info{T}
    SNK = typeof(_manifest_sink)
    FST = LK.format_state                                      # O1A: pl-fmt.jl's state
    CIP = Vector{Union{Nothing, CI}}
    NT4, NT8, NTW = NTuple{4, UInt8}, NTuple{8, UInt8}, NTuple{4, UInt64}
    CInfo, HA, HH = LK.compileInfo{T}, LK.hash_assessment, LK.hash_hints
    PR, MOD, MT = LK.Procedure{T}, LK.module_t{T}, LK.module_table{T}
    PCd = LK.Code{T}
    AF = LK.argv_frame{LK.PL_local_data{T}}
    AC = LK.argv_cells{LK.PL_local_data{T}}                   # a compound's argument cells (L1c-5)
    ARGP, ASE = LK.argp_t{T}, LK.argstack_entry{T}
    VIEW = typeof(view(UInt8[], 1:0))
    return (
        # src/pl-comp.jl — the head compiler, its literal table and the code readers
        (LK.PC, Tuple{CInfo}, true), (LK.initMerge!, Tuple{CInfo}, true),
        (LK.mergeInstructions!, Tuple{CInfo, NTuple{6, LK.vmi_merge}, UInt64}, false),
        (LK.Output_0!, Tuple{CInfo, UInt64}, false),
        (LK.Output_a!, Tuple{CInfo, UInt64}, false),
        (LK.Output_1!, Tuple{CInfo, UInt64, UInt64}, false),
        (LK.Output_2!, Tuple{CInfo, UInt64, UInt64, UInt64}, false),
        (LK.Output_3!, Tuple{CInfo, UInt64, UInt64, UInt64, UInt64}, false),
        (LK.Output_an!, Tuple{CInfo, NTuple{1, UInt64}, Int}, false),
        (LK.Output_n!, Tuple{CInfo, UInt64, NTuple{1, UInt64}, Int}, false),
        (LK.addLiteral!, Tuple{CInfo, T}, false),
        (LK.addProcedure!, Tuple{CInfo, PR}, false),
        (LK._body_functor, Tuple{Type{T}, T}, true),
        (LK.lookupBodyProcedure, Tuple{GD, T, MOD}, false),
        (LK.lookupBodyProcedure, Tuple{GD, T, Int, MOD}, false),
        (LK.Code, Tuple{C, Int}, true),
        (LK.decode, Tuple{PCd}, true), (LK.stepPC, Tuple{PCd}, true),
        (LK.skipArgs, Tuple{GD, PCd, Int, Int}, false),
        (LK.argKey, Tuple{GD, PCd, Int}, false),
        (LK.prevPC, Tuple{GD, C, PCd}, false),                   # DBG1: prolog_frame_attribute/3 (`is_meta_call`)
        (LK.forAtomsInCodes, Tuple{SNK, GD, PCd, Int, LD}, false),    # S13GCQ
        (LK.forAtomsInCodes, Tuple{SNK, GD, PCd, Int}, false),   # COMPGAP1: `func` is a type parameter (the sink, as upstream's callback)
        (LK.forAtomsInClause, Tuple{SNK, GD, C}, false),
        (LK.clauseBodyContext, Tuple{GD, C}, false),             # COMP-P1: '$get_clause_attribute'(module)
        (LK.indexableCompound, Tuple{GD, PCd}, false),
        (LK.isIndexedVarTerm, Tuple{CInfo, T}, false),
        (LK._comp_arg, Tuple{T, Int, Int}, true),
        (LK._comp_shape, Tuple{T}, true), (LK._gnd_code, Tuple{T, Int}, true),
        (LK.isFirstVarP, Tuple{CInfo, T}, true),
        (LK.compileListFF!, Tuple{CInfo, T}, false),
        (LK.compileInfo{T}, Tuple{GD, Int, MOD, PR}, false),
        (LK.getVarDef, Tuple{Int}, false),
        (LK.pushBranchVar!, Tuple{CInfo, LK.VarDef}, false),
        (LK.compiler_warning, Tuple{CInfo, Symbol, Vector{T}}, false),
        (LK.push_compiler_warnings, Tuple{LD, CInfo}, false),
        # COMP3: the small functions of pl-comp.c (merge table, code table, vm_list, redefine_system_predicate)
        (LK.free_compiler_warnings!, Tuple{CInfo}, false),
        (LK.clearVarTable!, Tuple{CInfo}, false),
        # COMP1: freeVarDefs and make_atom_reachable (pl-comp.c)
        (LK.freeVarDefs, Tuple{CInfo}, false),
        (LK.make_atom_reachable, Tuple{LD, UInt64, LK.mkatom_reach_t}, false),
        (LK.make_atoms_reachable, Tuple{LD, Int, PCd, Int}, false),   # LEFT2: a closure over `ld` and the context, nothing measured
        (LK.checkCodeTable, Tuple{}, false), (LK.initWamTable, Tuple{}, false),
        (LK.cleanupWamTable, Tuple{}, false), (LK.separate_vmi, Tuple{Int}, true),
        (LK.new_merge_table, Tuple{}, false), (LK._merge_end, Tuple{}, false),
        (LK.mergeCount, Tuple{Vector{LK.vmi_merge}}, false),
        (LK.addMerge!, Tuple{LK.MergeTable, UInt64, LK.vmi_merge}, false),
        (LK.mergeSeq!, Tuple{LK.MergeTable, UInt64, UInt64, UInt64, Int, UInt64}, false),
        (LK.mergeSeq!, Tuple{LK.MergeTable, UInt64, UInt64, UInt64, Int}, false),   # the default `av`
        (LK.mergeStep!, Tuple{LK.MergeTable, UInt64, UInt64}, false),
        (LK.cleanupMerge!, Tuple{LK.MergeTable}, false),
        (LK.vm_list, Tuple{GD, IOBuffer, PCd, Union{Nothing, PCd}}, false),
        (LK.stepDynPC, Tuple{PCd, LK.code_info}, false),
        (LK.wouldBindToDefinition, Tuple{GD, LD, D, D}, false),
        (LK.PL_unify_predicate, Tuple{GD, LD, Int, PR, Int}, false),
        (LK.PL_assert, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.output_indirect!, Tuple{CInfo, UInt64, T}, false),
        # COMP3C: $xr_member/2 (pl-comp.c:7703) and not_breakable (:8621)
        (LK._xr_data_literal, Tuple{LD, PCd, UInt64, Int}, false),
        (LK.pl_xr_member2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.not_breakable, Tuple{GD, LD, T, C, Int}, false),
        # COMP4: the break table (setBreak, clearBreak, clearBreakPointsClause, replacedBreak*, cleanupBreakPoints, matching_unify_break,
        # free_break_symbol, $break_at/3, $current_break/2): `break_point` has no `Tuple` row of its own (a field type of `GD`)
        (LK._lookup_break, Tuple{GD, C, Int}, false),
        (LK._break_at, Tuple{GD, Int}, false),                                            # S13REGL
        (LK.matching_unify_break, Tuple{GD, C, Int, LK.code}, false),
        (LK.free_break_symbol, Tuple{LK.break_point{T}}, false),
        (LK.cleanupBreakPoints, Tuple{GD}, false),
        (LK.setBreak, Tuple{GD, LD, C, Int}, false),
        (LK.clearBreak, Tuple{GD, LD, C, Int}, false),
        (LK.clearBreakPointsClause, Tuple{GD, LD, C}, false),
        (LK.replacedBreakUnlocked, Tuple{GD, PCd}, false),
        (LK.replacedBreak, Tuple{GD, PCd}, false),
        (LK.fetchop, Tuple{GD, PCd}, false),
        (LK.fetchop_unlocked, Tuple{GD, PCd}, false),
        (LK.pl_break_at3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_current_break2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.fill_ca1_info, Tuple{Type{T}}, false),
        (LK.vm_compile_instruction, Tuple{GD, LD, Int, CInfo, Base.RefValue{Int}}, false),
        (LK.vm_compile, Tuple{GD, LD, Int, CInfo, Base.RefValue{Int}}, false),
        (LK.pl_vm_assert3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.pl_redefine_system_predicate1_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.get_variable_names, Tuple{CInfo}, false),
        (LK.in_branch, Tuple{Vector{LK.branch_var}, Int, Int, LK.VarDef}, true),
        (LK._is_attvar, Tuple{CInfo, T}, false),
        (LK.analyseVariables2!, Tuple{GD, CInfo, T, Int, Int, Bool}, false),
        (LK.analyse_variables!, Tuple{GD, CInfo, T, Nothing}, false),
        (LK.analyse_variables!, Tuple{GD, CInfo, T, T}, false),
        (LK.analyse_variables!, Tuple{GD, CInfo, Nothing, T}, false),    # a goal clause (V9e-2)
        (LK._compile_clause_head!, Tuple{GD, CInfo, T, Nothing}, false),
        (LK._compile_clause_head!, Tuple{GD, CInfo, T, T}, false),
        (LK._compile_clause_head!, Tuple{GD, CInfo, T, Nothing, UInt32}, false),   # SSU1: the necks
        (LK._compile_clause_head!, Tuple{GD, CInfo, T, T, UInt32}, false),
        (LK.compileArgument!, Tuple{CInfo, T, Int}, false),
        (LK.link_local_var!, Tuple{CInfo, T, Int}, false),
        (LK._local_cell!, Tuple{CInfo, Int, T}, false),
        (LK.reverse_code!, Tuple{Vector{UInt64}, Int, Int}, true),
        (LK.lco!, Tuple{CInfo, Int}, false),
        (LK.compileSubClause!, Tuple{GD, LD, CInfo, T, UInt64}, false),
        (LK.compileBody!, Tuple{GD, LD, CInfo, T, UInt64}, false),
        # MOD3a — M:Goal in a body: the colon context, the call selection, I_CONTEXT's decompilation
        (LK.getTargetModule!, Tuple{GD, LD, CInfo, T}, false),
        (LK._target_culprit, Tuple{LD, CInfo, T}, false),
        (LK.pushTargetModule!, Tuple{CInfo, LK.target_module}, false),
        (LK.mcall, Tuple{UInt64}, false),
        (LK._colon_functor_operand, Tuple{CInfo}, false),
        # MOD3b — Goal@Module in a body: the at context, the callatm/callatmv selection
        (LK.getTargetModule!, Tuple{GD, LD, CInfo, T, Bool}, false),
        (LK.callatm, Tuple{UInt64}, false),
        (LK.callatmv, Tuple{UInt64}, false),
        (LK._at_functor_operand, Tuple{CInfo}, false),
        (LK._decompile_context!, Tuple{LD, C, Int, Int}, false),
        # V9d — disjunctions: the variable tables compileBody! balances, and the decompiler
        (LK.c_var, Tuple{LK.c_var_state, Int, CInfo}, false),
        (LK.balanceVars, Tuple{BitVector, BitVector, CInfo}, false),
        (LK.orVars, Tuple{BitVector, BitVector}, false),
        (LK.setVars, Tuple{CInfo, T, BitVector}, false),
        (LK.copyVarTable, Tuple{BitVector, BitVector}, false),
        (LK._cb_next, Tuple{LK.cb_frame{T}, LK.cb_kind, Int}, false),
        (LK._cb_next, Tuple{LK.cb_frame{T}, LK.cb_kind}, false),
        (LK.allocChoiceVar!, Tuple{LD, CInfo}, false),
        (LK.try_fast_condition!, Tuple{CInfo, Int}, false),
        (LK.in_continuation, Tuple{LD, Int, Int, Int}, true),
        (LK.killFrame, Tuple{LK.localFrame{T}}, true),
        (LK.makeVarRef, Tuple{UInt64}, true), (LK.isVarRef, Tuple{UInt64}, true),
        (LK._dvar!, Tuple{LK.decompileInfo{T}, Int, UInt64}, false),
        (LK._dpush!, Tuple{LK.decompileInfo{T}, UInt64}, false),
        (LK.put_functor, Tuple{LK.PL_local_data{T}, UInt64}, false),
        (LK._dput_functor!, Tuple{LK.decompileInfo{T}, UInt64}, false),
        (LK.build_term!, Tuple{LK.decompileInfo{T}, T, Int, Int}, false),
        (LK.build_term!, Tuple{LK.decompileInfo{T}, T, Int}, false),
        (LK.decompileBodyNoShift!, Tuple{LK.decompileInfo{T}, UInt64, Int}, false),
        (LK._type_test_name, Tuple{UInt64}, false),
        (LK._arith_goal_name, Tuple{UInt64}, false),
        (LK.decompileBody!, Tuple{LD, LK.decompileInfo{T}, Int, UInt64, Int}, false),
        (LK.decompile!, Tuple{LD, C, Int, Int}, false),
        (LK.decompile!, Tuple{LD, C, Int, Int, Int}, false),   # D1: bindings
        (LK.decompile_head!, Tuple{LD, C, Int, Int, Union{Nothing, BitVector}, Int}, false),
        (LK.add_bvar_access!, Tuple{BitVector, Int, Int}, true),
        (LK._body_start, Tuple{GD, C}, false),
        (LK.mark_bvar_access, Tuple{GD, C}, false),
        (LK.moved_unification, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.moved_unifications!, Tuple{LD, Int, Int, BitVector, Int, Bool}, false),
        (LK.pl_clause!, Tuple{GD, LD, D, Int, Int, SNK}, false),
        # V6b — the type tests compiled inline (src/pl-comp.jl, pl-incl.jl, pl-fli.jl)
        (LK.always, Tuple{LD, CInfo, Bool, String, T}, false),
        (LK.alwaysFirstVar, Tuple{LD, CInfo, Bool, String, T, Int}, false),
        (LK.compileBodyVar1, Tuple{LD, CInfo, T}, false),
        (LK.compileBodyNonVar1, Tuple{LD, CInfo, T}, false),
        (LK._type_test, Tuple{Int, T}, true),
        # MARK2 — the nine tests of `type_tests` (src/pl-comp.jl)
        (LK.fisInteger, Tuple{T}, true),
        (LK.fisRational, Tuple{T}, true),
        (LK.fisFloat, Tuple{T}, true),
        (LK.fisNumber, Tuple{T}, true),
        (LK.fisAtomic, Tuple{T}, true),
        (LK.fisAtom, Tuple{T}, true),
        (LK.fisString, Tuple{T}, true),
        (LK.fisCompound, Tuple{T}, true),
        (LK.fisCallable, Tuple{T}, true),
        (LK.compileTypeTest, Tuple{LD, CInfo, T, Int}, false),
        (LK.compileBodyTypeTest, Tuple{LD, LK.SubClauseNames, UInt64, CInfo, T}, false),
        # V6b2 — the other goals compiled inline (src/pl-comp.jl, pl-incl.jl); since V9a the
        # unification family emits (`skippedVar!` too), the others refuse (V9); the tests allocate
        # nothing
        (LK._comp_void, Tuple{CInfo, T}, true), (LK._comp_ivar, Tuple{CInfo, T}, true),
        (LK.compileBodyUnify, Tuple{LD, CInfo, T}, false),
        (LK.compileBodyEQ, Tuple{LD, CInfo, T}, false),
        (LK.compileBodyNEQ, Tuple{LD, CInfo, T}, false),
        (LK.compileBodyArg3, Tuple{CInfo, T}, false),
        (LK.compileBodyCallContinuation, Tuple{CInfo, T}, false),
        (LK.compileBodyShift, Tuple{CInfo, T, Bool}, false),
        (LK.skippedVar!, Tuple{CInfo, T}, false),
        # V9b — the unifications moved into the head (src/pl-comp.jl)
        (LK.is_argument_var, Tuple{CInfo, T}, false),
        (LK.annotate_unify!, Tuple{CInfo, T, T}, false),
        (LK.annotate_unification!, Tuple{CInfo, T}, false),
        (LK.argUnifiedTo, Tuple{LK.VarDef}, true),
        (LK.argMoveUnify!, Tuple{CInfo, LK.VarDef}, false),
        (LK.isUnifiedArg, Tuple{CInfo, LK.VarDef}, true),
        (LK.is_portable_constant, Tuple{LD, T}, true),
        (LK.isAtom, Tuple{T}, true), (LK.isTaggedInt, Tuple{T}, true),
        # V6c2 — arithmetic in a body (src/pl-comp.jl, pl-funct.jl)
        (LK.compileSimpleAddition, Tuple{LD, LK.SubClauseNames, T, CInfo}, false),
        # AR1 d3 — arithmetic compiled inline under `optimise` (src/pl-comp.jl)
        (LK.compileArith!, Tuple{LD, LK.SubClauseNames, CInfo, T}, false),
        (LK.compileArithArgument!, Tuple{LD, LK.SubClauseNames, CInfo, T}, false),
        (LK.arithVarOffset, Tuple{LD, CInfo, T}, false),
        (LK._arith_type_error!, Tuple{LD, CInfo, String, Symbol, T}, false),
        (LK._arith_char, Tuple{LD, CInfo, T}, false),
        (LK._arith_char_constant, Tuple{LD, CInfo, T}, false),
        (LK.canBind, Tuple{T}, true), (LK.isTextAtom, Tuple{T}, true),
        (LK.isCallableAtom, Tuple{T}, true),
        (LK.isRational, Tuple{T}, true), (LK.isFloat, Tuple{T}, true),
        (LK.isString, Tuple{T}, true), (LK.isTerm, Tuple{T}, true),
        (LK.isInteger, Tuple{T}, true), (LK.isNumber, Tuple{T}, true),
        (LK.isAtomic, Tuple{T}, true), (LK.isCallable, Tuple{T}, true),
        (LK._is_rule_body, Tuple{GD, Nothing}, true),
        (LK._is_rule_body, Tuple{GD, T}, true),
        (LK.compileClause, Tuple{GD, LD, T, Nothing, PR, MOD}, false),
        (LK.compileClause, Tuple{GD, LD, T, T, PR, MOD}, false),
        (LK.compileClause, Tuple{GD, LD, T, Nothing, PR, MOD, Int}, false),
        (LK.compileClause, Tuple{GD, LD, T, T, PR, MOD, Int}, false),
        (LK.compileClause, Tuple{GD, LD, T, Nothing, PR, MOD, Int, UInt32}, false),   # SSU1: flags
        (LK.compileClause, Tuple{GD, LD, T, T, PR, MOD, Int, UInt32}, false),
        # L1f f3a — the clause off its cells (assert_term!'s path: the `ex=` keyword method)
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:ex,), Tuple{LK.cell_export{T}}}, typeof(LK.compileClause),
                GD, LD, T, T, PR, MOD, Int
            },
            false
        ),
        (                                                    # SSU1: assert_term!'s, with flags
            Core.kwcall,
            Tuple{
                NamedTuple{(:ex,), Tuple{LK.cell_export{T}}}, typeof(LK.compileClause),
                GD, LD, T, T, PR, MOD, Int, UInt32
            },
            false
        ),
        (LK.cell_export{T}, Tuple{}, false),
        (LK._export_var!, Tuple{LK.cell_export{T}, Int}, false),
        (LK._export_leaf!, Tuple{LD, LK.cell_export{T}, Tuple{UInt8, UInt64, Int}}, false),
        (LK.export_cells, Tuple{LD, LK.cell_export{T}, Int}, false),
        (LK.import_cells!, Tuple{LD, LK.cell_export{T}, T}, false),
        (LK.localGoal, Tuple{GD, LD, LK.compileInfo{T}, Int}, false),               # f3b-3
        (LK._local_subgoal, Tuple{LD, LK.compileInfo{T}, Int, Int}, false),         # f3b-3
        (LK._argvar_placeholder, Tuple{LD, UInt64}, false),                         # f3b-3
        (LK.compileGoalClause, Tuple{GD, LD, Int, MOD, Int}, false),                # f3b-3
        (LK._compileGoalClause!, Tuple{GD, LD, LK.compileInfo{T}, T, Int, Int}, false),  # f3b-3
        # src/pl-funct.jl — the control functors the global data holds
        (LK.registerControlFunctors, Tuple{Type{T}}, false),
        (LK._subclause_names, Tuple{Type{T}}, false),
        (LK._name_key, Tuple{Type{T}, String}, false),
        (LK._arith_functors, Tuple{Type{T}}, false),
        (LK._has_functor, Tuple{T, UInt64, Int}, true),
        (LK._is_control, Tuple{T, LK.ControlFunctors}, true),
        # src/pl-index.jl
        (LK.STATIC_RELOADING, Tuple{UInt64, D}, true),
        (LK.cref_matches, Tuple{CR, UInt64}, true),
        (LK.is_clean_predicate, Tuple{D}, true),
        (LK.visibleClause, Tuple{C, UInt64, UInt64}, true),
        (LK.visibleClauseCNT, Tuple{C, UInt64, UInt64}, true),
        (LK.visibleClause, Tuple{LD, C, UInt64}, true),
        (LK.visibleClauseCNT, Tuple{LD, C, UInt64}, true),
        # TX1c: the forms with the transaction state. The parameter is `Union{Nothing, ld_transaction{T}}`, which is no dispatch
        # tuple (GPUCompiler asserts `Base.isdispatchtuple(sig)`): the two types it names are listed one by one.
        (LK.visibleClause, Tuple{C, UInt64, UInt64, Nothing}, true),
        (LK.visibleClause, Tuple{C, UInt64, UInt64, LK.ld_transaction{T}}, true),
        (LK.visibleClauseCNT, Tuple{C, UInt64, UInt64, Nothing}, true),
        (LK.visibleClauseCNT, Tuple{C, UInt64, UInt64, LK.ld_transaction{T}}, true),
        (LK.ISDEADCI, Tuple{CI}, true), (LK.ISDEADCI, Tuple{Nothing}, true),
        (LK.next_clause_unindexed!, Tuple{CTX}, true),
        (LK.next_clause_primary_index!, Tuple{CTX}, true),
        (LK.nextClauseFromList!, Tuple{GD, CI, AF, CTX}, false),
        (LK.nextClauseFromList!, Tuple{GD, CI, AC, CTX}, false),
        (LK.nextClauseFromBucket!, Tuple{GD, CI, AF, CTX}, false),
        (LK.nextClauseFromBucket!, Tuple{GD, CI, AC, CTX}, false),
        (LK.setClauseChoice!, Tuple{CR, CTX}, true),
        (LK.setClauseChoice!, Tuple{Nothing, CTX}, true),
        # (L1c-5: on the words; the boundary — a slot's side value, a keyed variable — until L1f)
        (LK.indexKeyFromArgv, Tuple{CI, AF}, false),
        (LK.indexKeyFromArgv, Tuple{CI, AC}, false),
        (LK.is_satifies_index, Tuple{CI, AF}, false),
        (LK.is_satifies_index, Tuple{CI, AC}, false),
        (LK.iargsName, Tuple{NTuple{LK.MAX_MULTI_INDEX, LK.iarg_t}}, false),    # LEFTROWS3: builds a String
        (LK.existing_hash, Tuple{CIP, AF}, false),
        (LK.existing_hash, Tuple{CIP, AC}, false),
        (LK.createIndex!, Tuple{GD, AF, Int, CL, CI, CTX}, false),
        (LK.createIndex!, Tuple{GD, AF, Int, CL, Nothing, CTX}, false),
        (LK.createIndex!, Tuple{GD, AC, Int, CL, CI, CTX}, false),
        (LK.first_clause_guarded!, Tuple{GD, AF, Int, CL, CTX}, false),
        (LK.first_clause_guarded!, Tuple{GD, AC, Int, CL, CTX}, false),
        (LK.firstClause!, Tuple{LD, AF, UInt64, D, CH}, false),
        (LK.nextClause!, Tuple{LD, CH, AF, UInt64, D}, true),
        # the frame and cell argv forms read the WORDS since L1c-5 (the term form, `argv_term`, and its
        # reader `argv_at` were deleted with the term `indexOfWord`, 2026-10-23)
        (LK._argv_loc, Tuple{AF, Int}, true), (LK._argv_loc, Tuple{AC, Int}, true),
        (LK._index_key_loc, Tuple{LD, UInt8, UInt64, Int}, false),
        (LK.index_of_word, Tuple{LD, Int}, false),     # non-inlined `indexOfWord` (used in tabling upstream)
        (LK._argv_key, Tuple{AF, Int}, false),
        (LK._argv_key, Tuple{AC, Int}, false),
        (LK.getIndexOfTerm, Tuple{LD, Int}, false),        # THR-QTS (pl-index.c)
        (LK._argv_is_var, Tuple{AF, Int}, false),
        (LK._argv_is_var, Tuple{AC, Int}, false),
        (LK.canIndex, Tuple{AF, Int}, false), (LK.canIndex, Tuple{AC, Int}, false),   # SMALL6 (pl-index.c)
        (LK.index_of_word, Tuple{LD, UInt8, UInt64, Int}, false),
        (LK._descend_first_clause!, Tuple{GD, AF, Int, CL, CTX}, false),
        (LK._descend_first_clause!, Tuple{GD, AC, Int, CL, CTX}, false),
        (
            LK._index_context!,
            Tuple{LK.index_context{T}, UInt64, D, CH, UInt64, LK.ld_transaction{T}},
            true
        ),
        (LK.realize_clause_index!, Tuple{CI}, false),
        (LK.newClauseIndexTable, Tuple{HH, Bool, CTX}, false),
        (LK.newClauseListRef, Tuple{Type{T}, UInt64}, false),
        (LK.addToClauseList!, Tuple{GD, CR, C, UInt64, Int}, false),
        (LK.addClauseToListIndexes!, Tuple{GD, D, CL, C, Int}, false),
        (LK.insertIntoSparseList!, Tuple{CR, CR, CR, Int}, true),
        (LK.insertIntoSparseList!, Tuple{CR, CR, CR, CR}, true),
        (LK.addClauseBucket!, Tuple{GD, CB, C, UInt64, UInt64, Int, Bool}, false),
        (LK.clearTriedIndexes!, Tuple{D}, true), (LK.reconsiderIndexes!, Tuple{D}, true),
        (LK.has_pow2_clauses, Tuple{D}, true), (LK.reconsider_index!, Tuple{D}, true),
        (LK.indexKeyFromClause, Tuple{GD, CI, C}, false),
        (LK.addClauseToIndex!, Tuple{GD, CI, C, Int}, false),
        (LK.addClauseToIndexes!, Tuple{GD, D, C, Int}, false),
        (LK.wait_for_index!, Tuple{GD, CI, CL, CTX}, false),
        (LK.wait_for_index!, Tuple{GD, CI, CL, Nothing}, false),
        (LK.completed_index!, Tuple{GD, CI}, false),
        (LK.fill_clause_index!, Tuple{GD, CI, CL, CTX}, false),
        (LK.hashDefinition!, Tuple{GD, CL, HH, CTX}, false),
        (LK.copyIndex, Tuple{CIP, CI}, false),
        (LK.copyIndex, Tuple{CIP, Nothing}, false), (LK.cmp_indexes, Tuple{CI, CI}, true),
        (LK.cmp_indexes, Tuple{Nothing, CI}, true), (LK.sortIndexes!, Tuple{CIP}, false),
        (LK.sortIndexes!, Tuple{Nothing}, true), (LK.isSortedIndexes, Tuple{CIP}, true),
        (LK.isSortedIndexes, Tuple{Nothing}, true),
        (LK.setIndexes!, Tuple{D, CL, CIP}, true),
        (LK.setIndexes!, Tuple{D, CL, Nothing}, true),
        (LK.replaceIndex!, Tuple{D, CL, CIP, Int, CI}, false),
        (LK.replaceIndex!, Tuple{D, CL, CIP, Int, Nothing}, false),
        (LK.deleteIndexP!, Tuple{D, CL, CIP, Int}, false),
        (LK.deleteIndex!, Tuple{D, CL, CI}, false),
        (LK.next_clause_index, Tuple{CIP, Int}, true),
        (LK.insertIndex!, Tuple{D, CL, CI}, false),
        # INDEXGAP1 — the memory release, the index-array delete, and the debug checks of pl-index.c
        (LK.freeClauseListRef!, Tuple{CR}, false),
        (LK.vfree_clause_list_ref, Tuple{CR}, false),
        (LK.unallocClauseIndexTableEntries!, Tuple{CI}, false),
        (LK.unallocClauseIndexTable!, Tuple{CI}, false),
        (LK.unalloc_index_array, Tuple{CIP}, true), (LK.unalloc_ci, Tuple{CI}, false),
        (LK.deleteIndexes!, Tuple{Nothing, CL, Bool}, false),
        (LK.deleteIndexesDefinition!, Tuple{D}, false),
        (LK.checkClauseIndexSizes, Tuple{LD, D, Int}, false),
        (LK.checkClauseIndexes, Tuple{LD, D}, false),
        (LK.listIndexGenerations, Tuple{LD, D, UInt64}, false),
        (LK._index_clause_line, Tuple{LD, C, UInt64, String, String}, false),
        (LK.sizeofClauseIndexes, Tuple{D}, false),
        (LK.best_hash_assessment, Tuple{UInt8, UInt8, CL}, true),
        (LK.sort_assessments!, Tuple{CL, Vector{UInt8}, Int}, false),
        (LK.skipToTerm, Tuple{GD, C, NT8, Int}, false),
        (LK.assess_scan_clauses!, Tuple{GD, CL, Int, Vector{HA}, Int, CTX}, false),
        (LK.assess_candidate_indexes!, Tuple{GD, Int, CL, LK.assessment_set, CTX}, false),
        (LK.ensure_arg_info!, Tuple{CL, Int}, false),
        (LK.better_index, Tuple{CI, Float32, Float32}, true),
        (LK.better_index, Tuple{Nothing, Float32, Float32}, true),
        (LK.bestHash!, Tuple{GD, AF, Int, CL, Nothing, HH, CTX}, false),
        (LK.bestHash!, Tuple{GD, AF, Int, CL, CI, HH, CTX}, false),
        (LK.bestHash!, Tuple{GD, AC, Int, CL, Nothing, HH, CTX}, false),
        (
            LK.find_multi_argument_hash!,
            Tuple{GD, Int, CL, Vector{UInt8}, Int, Nothing, HH, CTX},
            false
        ),
        (LK.assess_all_arguments!, Tuple{GD, Int, CL, CTX}, false),
        (
            LK.create_good_indexes!,
            Tuple{CL, Vector{UInt8}, Int, Vector{HH}, Int, Int, LK.clause_index_conf},
            false
        ),
        (
            LK.create_deep_indexes!,
            Tuple{CL, VIEW, Int, Vector{HH}, Int, Int, LK.clause_index_conf},
            false
        ),
        (LK.candidate_indexes!, Tuple{GD, Int, CL, Vector{HH}, Int, CTX}, false),
        (LK.get_existing_index, Tuple{CIP, Int, HH}, false),
        (LK.get_existing_index, Tuple{Nothing, Int, HH}, true),
        (LK.sort_indexes!, Tuple{CIP, Int}, false),                 # LEFTROWS15
        (
            LK.set_candidate_indexes!,
            Tuple{GD, D, CL, Int, Bool, LK.clause_index_conf},
            false
        ),
        (LK.can_be_primary_index, Tuple{GD, CL, Int}, false),
        (LK.preferred_primary_index, Tuple{GD, D}, false),
        (LK.modify_primary_index_arg!, Tuple{GD, D, Int}, false),
        (LK.update_primary_index!, Tuple{GD, D, LK.clause_index_conf}, false),
        (LK.update_primary_index!, Tuple{GD, D, UInt64, LK.clause_index_conf}, false),
        (LK.collisionCount, Tuple{CI}, true),
        (LK.sizeofClauseIndex, Tuple{CI}, true),                        # SMALL6 (pl-index.c)
        (LK.unify_clause_index, Tuple{CI}, false),
        (LK.add_deep_indexes!, Tuple{Vector{LK.index_property}, CI}, false),
        (LK.unify_index_pattern, Tuple{D}, false),
        # removing clauses from indexes, clause GC of index buckets (src/pl-index.jl)
        (LK.shrunkpow2!, Tuple{D}, true),
        (LK.gcClauseList!, Tuple{CL, DDI, UInt64, Vector{UInt64}}, true),
        (
            LK.gcClauseBucket!,
            Tuple{GD, D, CB, UInt32, Bool, DDI, UInt64, Vector{UInt64}},
            false
        ),   # STRUCT-D: a list reference lingers (a cell)
        (
            LK.gcClauseBucket!,
            Tuple{Nothing, D, CB, UInt32, Bool, DDI, UInt64, Nothing},
            false
        ),
        (LK.lingerClauseListRef, Tuple{GD, D, LK.ClauseRef{T}}, false),
        (LK.lingerClauseListRef, Tuple{Nothing, D, LK.ClauseRef{T}}, false),
        (LK.cleanClauseIndex!, Tuple{GD, D, CL, CI, DDI, UInt64, Vector{UInt64}}, false),
        (LK.cleanClauseIndex!, Tuple{Nothing, D, CL, CI, DDI, UInt64, Nothing}, false),
        (LK.cleanClauseIndexes!, Tuple{GD, D, CL, DDI, UInt64, Vector{UInt64}}, false),
        (LK.cleanClauseIndexes!, Tuple{Nothing, D, CL, DDI, UInt64, Nothing}, false),
        (LK.deleteClauseList!, Tuple{CL, C}, true),                              # LEFTROWS9
        (LK.deleteClauseBucket!, Tuple{CB, C, UInt64, Bool}, true),
        (LK.delClauseFromIndex!, Tuple{GD, D, C}, false),
        (LK.deleteActiveClauseFromBucket!, Tuple{CB, UInt64}, true),
        (LK.deleteActiveClauseFromIndex!, Tuple{GD, CI, C}, false),
        (LK.deleteActiveClauseFromIndexes!, Tuple{GD, D, C}, false),
        # src/pl-incl.jl, src/pl-inline.jl
        (LK.GLOBALLY_VISIBLE_CLAUSE, Tuple{C, UInt64}, true),
        (LK.global_generation, Tuple{GD}, true),
        (LK.current_generation, Tuple{GD, D}, true),
        (LK.next_generation!, Tuple{GD, D}, false), (LK.max_generation, Tuple{D}, true),   # THR-LS1c: takes L_GENERATION (PL_LOCK: allocating)
        (LK.setGenerationFrame, Tuple{GD, D}, true),
        # TX1c: the forms with the transaction state (pl-inline.h)
        (LK.current_generation, Tuple{GD, LD, D}, true),
        (LK.next_generation!, Tuple{GD, LD, D}, false),                                    # THR-LS1c: as above
        (LK.max_generation, Tuple{LD, D}, true),
        (LK.setGenerationFrame, Tuple{GD, LD, D}, true),
        # src/pl-thread.jl, src/pl-gc.jl
        (LK.cgcActivatePredicate!, Tuple{GD, D, UInt64}, false),
        (LK.pushPredicateAccessObj!, Tuple{LD, GD, D}, false),
        (LK.popPredicateAccess!, Tuple{LD, D}, false),
        (LK.markAccessedPredicates!, Tuple{LD, GD}, false),
        (LK.is_pointer_like, Tuple{Int}, true), (LK.is_pointer_like, Tuple{Nothing}, true),
        (LK.is_pointer_like, Tuple{D}, true),
        (LK.markPredicatesInEnvironments!, Tuple{LD, GD, Vector{UInt64}}, false),
        # TH1-B — the lock table of the database (src/pl-thread.jl): PL_LOCK/PL_UNLOCK, holdsLock, enableThreads
        (LK.PL_LOCK, Tuple{GD, Int}, false), (LK.PL_UNLOCK, Tuple{GD, Int}, false),
        (LK.holdsLock, Tuple{GD, Int}, false), (LK.enableThreads, Tuple{LD, Bool}, false),
        (LK.PL_LOCK_unheld, Tuple{GD, Int}, false),
        (LK.PL_UNLOCK_taken, Tuple{GD, Int, Bool}, false),
        # THR-T1 — the critical count and the thread alert (src/pl-inline.jl, pl-setup.jl, pl-thread.jl)
        (LK.is_signalled_unblocked, Tuple{LD}, true), (LK.startCritical, Tuple{LD}, true),
        (LK.endCritical, Tuple{LD}, true), (LK.alertThread, Tuple{GD, LD}, false),
        # THR-T2 — the thread table: the main thread's record, id allocation, aliases, lookup (src/pl-thread.jl)
        (LK.initPrologThreads!, Tuple{GD}, false), (LK.alloc_thread, Tuple{GD}, false),
        (LK._set_main_engine!, Tuple{GD, LD}, false),
        (LK._register_class!, Tuple{GD, Symbol}, false),
        (LK._unregister_class!, Tuple{GD, Symbol}, false),
        (LK.free_thread_info, Tuple{GD, LK.PL_thread_info{T}}, false),
        (LK.aliasThread!, Tuple{LD, Int, T, T}, false),
        (LK.unalias_thread!, Tuple{GD, LK.PL_thread_info{T}}, false),
        (LK.get_thread, Tuple{LD, Int, Bool}, false), (LK.PL_thread_self, Tuple{LD}, false),
        (LK.PL_get_thread_id_ex, Tuple{LD, Int}, false),
        (LK.PL_unify_thread_id, Tuple{LD, Int, Int}, false),
        (LK.PL_get_thread_alias, Tuple{LD, Int}, false),
        (LK.unify_thread_id, Tuple{LD, Int, LK.PL_thread_info{T}}, false),
        (LK.THREAD_STATUS_INVALID, Tuple{Int}, true),
        # THR-T3 — the current engine: the task-local slot, PL_set_engine, attach and destroy (src/pl-thread.jl)
        (LK.GLOBAL_LD, Tuple{}, false), (LK.TLD_set_LD, Tuple{LD}, false),
        (LK.GET_LD, Tuple{GD}, false),
        (LK.PL_thread_self, Tuple{}, false), (LK.PL_current_engine, Tuple{}, false),
        (LK.set_system_thread_id, Tuple{LK.PL_thread_info{T}}, false),
        (LK.detach_engine!, Tuple{LD}, false),
        (LK.PL_set_engine, Tuple{LD, Nothing}, false), (LK.PL_set_engine, Tuple{LD}, false),
        (LK._set_engine, Tuple{Union{Nothing, LK.AbstractLocalData}}, false),
        (LK._PL_switch_engine, Tuple{LD, Nothing}, false),
        (LK._PL_switch_engine, Tuple{LD}, false),
        (LK._PL_reset_engine, Tuple{LD}, false),
        (LK.initialise_thread, Tuple{LK.PL_thread_info{T}}, false),
        (LK.copy_restraint!, Tuple{LK.tbl_restraint{T}, LK.tbl_restraint{T}}, false),   # S13RESATOM3
        (LK.copy_local_data!, Tuple{LD, LD, LK.PL_thread_attr}, false),
        (LK.copy_local_data!, Tuple{LD, LD, LK.PL_thread_attr, LD}, false),
        (LK.PL_thread_attach_engine, Tuple{LD, LK.PL_thread_attr}, false),
        (LK.PL_thread_attach_engine, Tuple{LD}, false),
        (LK.PL_thread_destroy_engine, Tuple{}, false),
        (LK.free_prolog_thread, Tuple{LD}, false),
        (LK.ThreadCPUTime, Tuple{GD, LK.PL_thread_info{T}, Int}, false),
        # THR-T4 — the queue table and the lookup of a queue (src/pl-thread.jl)
        (LK.queue_of_blob, Tuple{GD, T}, false),
        (LK.unify_queue, Tuple{LD, Int, LK.message_queue{T}}, false),
        (LK.unlocked_message_queue_create, Tuple{LD, Int, Int}, false),
        (LK._thread_message_queue, Tuple{LD, Int, Int}, false),
        (LK.get_message_queue_unlocked, Tuple{LD, Int}, false),
        (LK.get_message_queue, Tuple{LD, Int}, false),
        (LK.release_message_queue, Tuple{LK.message_queue{T}}, false),
        # THR-T5 — the deadline options (src/pl-thread.jl; OPT_DOUBLE in src/os/pl-option.jl)
        (LK.process_deadline_options, Tuple{LD, Int, Bool}, false),
        (LK.process_deadline_options, Tuple{LD, Int}, false),
        (
            LK.PL_scan_options,
            Tuple{LD, Int64, Int64, String, typeof(LK.timeout_options)},
            false
        ),
        # THR-T6 — the message wrappers and predicates (src/pl-thread.jl; OPT_SIZE in src/os/pl-option.jl)
        (
            LK.thread_send_message,
            Tuple{LD, Int, Int, Union{Nothing, Float64}, Union{Nothing, Float64}},
            false
        ),
        (
            LK.thread_get_message,
            Tuple{LD, Int, Int, Union{Nothing, Float64}, Union{Nothing, Float64}},
            false
        ),
        (LK.peek_message, Tuple{LD, LK.message_queue{T}, Int}, false),
        (LK._own_queue, Tuple{LD}, false),
        (LK.pl_thread_send_message2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_send_message3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_get_message1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_get_message2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_get_message3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_peek_message1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_peek_message2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_message_queue_create1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_message_queue_create2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_message_queue_destroy1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-T7 — is_message_queue/1, message_queue_property/2, message_queue_set/2 (src/pl-thread.jl)
        (LK.pl_is_message_queue1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_message_queue_property2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_message_queue_set2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.message_queue_alias_property, Tuple{LD, LK.message_queue{T}, Int}, false),
        (LK.message_queue_size_property, Tuple{LD, LK.message_queue{T}, Int}, false),
        (LK.message_queue_max_size_property, Tuple{LD, LK.message_queue{T}, Int}, false),
        (LK.message_queue_waiting_property, Tuple{LD, LK.message_queue{T}, Int}, false),
        (LK._queue_prop_call, Tuple{LD, Int, LK.message_queue{T}, Int}, false),
        (LK._queue_get_prop_def, Tuple{LD, Int}, false),
        (LK._next_queue, Tuple{LK.thread_state{T}, Int}, false),
        (LK.advance_qstate, Tuple{LK.thread_state{T}, Int, Int, Int, Int}, false),
        # THR-A3 — thread status and the property functions of thread_property/2 (src/pl-thread.jl)
        (LK.is_alive, Tuple{Int}, true), (LK.threadName, Tuple{LD, Int}, false),
        (LK.symbol_alias, Tuple{LK.PL_thread_info{T}}, false),
        (LK.unify_engine_status, Tuple{LD, Int, LK.PL_thread_info{T}}, false),
        (LK.unify_thread_status, Tuple{LD, Int, LK.PL_thread_info{T}, Int, Bool}, false),
        (LK.thread_id_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_alias_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_status_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_detached_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_debug_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_debug_mode_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_engine_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_thread_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.thread_class_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        # THR-A4 — system_thread_id, thread_property/2 and is_thread/1 (src/pl-thread.jl)
        (LK.system_thread_id, Tuple{LK.PL_thread_info{T}}, false),
        (LK.system_thread_id, Tuple{LD}, false),
        (LK.thread_tid_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.sizeof_thread, Tuple{LD, LK.PL_thread_info{T}}, false),
        (LK.thread_size_property, Tuple{LD, LK.PL_thread_info{T}, Int}, false),
        (LK.sizeof_local_definitions, Tuple{LD}, false),
        (LK._thread_prop_call, Tuple{LD, Int, LK.PL_thread_info{T}, Int}, false),
        (LK.advance_state, Tuple{LK.thread_state{T}, Int, Int, Int, Int}, false),
        (LK.pl_thread_property2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_is_thread1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-A5 — debug classes, set_thread/2 and thread_setconcurrency/2 (src/pl-thread.jl)
        (LK._thread_ld, Tuple{LD, LK.PL_thread_info{T}}, false),
        (LK.debug_thread_class, Tuple{LD, Symbol}, false),
        (LK.update_debug_mode_from_class, Tuple{LD, Nothing}, false),
        (LK.update_debug_mode_from_class, Tuple{LD, Base.RefValue{Bool}}, false),
        (
            LK.set_thread_class,
            Tuple{LD, LK.PL_thread_info{T}, Union{Nothing, Symbol}},
            false
        ),
        (LK.pl_debug_thread_class4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_debug_reset_from_class0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_set_thread2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_setconcurrency2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.set_os_thread_name_from_charp, Tuple{String}, false),     # THR-A7
        (LK.set_os_thread_name, Tuple{T}, false),
        (LK._on_process_thread, Tuple{}, false),        # S13RESATOM3
        # THR-A15 — the thread table scans, round_pages, the predicate references, the message-queue blob hooks
        (LK.ThError, Tuple{Int}, false), (LK.round_pages, Tuple{Int}, false),
        (LK.ldata_in_use, Tuple{GD, LD}, false),
        (
            LK.forThreadLocalDataUnsuspended,
            Tuple{LD, typeof(LK.debug_thread_class), Symbol},
            false
        ),
        (LK.init_predicate_references!, Tuple{LD}, false),
        (LK.free_predicate_references!, Tuple{LD}, false),
        (LK.def_ref, Tuple{LK.definition_refs{T}, Int}, false),
        (LK._mqref_serial, Tuple{GD, T}, false),
        (LK._record_size, Tuple{LK.record{T}}, false),
        (LK.sizeof_message_queue, Tuple{LK.message_queue{T}}, false),
        (LK.write_message_queue_ref, Tuple{LD, LK.IOSTREAM, T, Int}, false),
        (LK.release_message_queue_ref!, Tuple{LD, T}, false),
        (LK.release_message_queue_ref!, Tuple{LD, UInt64}, false),          # S13B1A
        (LK.save_message_queue, Tuple{LD, T, Nothing}, false),
        (LK.load_message_queue, Tuple{LD, Nothing}, false),
        (LK.write_message_queue_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_message_queue, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        # THR-A17 — the free list of local data, the `access` block's "in use" scans
        (LK._access_word, Tuple{LK.atom_table}, false),
        (LK.free_local_data, Tuple{LD}, false),
        (LK.clean_ld_free_list!, Tuple{GD}, false),
        (LK.maybe_free_local_data!, Tuple{GD, LD}, false),
        (LK.pl_kvs_in_use, Tuple{GD, LK.KVS}, false),
        (LK.pl_atom_table_in_use, Tuple{GD, LK.atom_table}, false),
        (LK.pl_atom_bucket_in_use, Tuple{GD, UInt64}, false),
        (LK.pl_atom_buckets_in_use, Tuple{GD}, false),
        (LK.predicates_in_use, Tuple{GD}, false),
        (LK.pl_functor_table_in_use, Tuple{LD, LK.functor_table}, false),
        # THR-A18 — the collector thread's request word and calls, cleanupThreads, PL_cleanup_fork, the C stack guard
        (LK.gc_sig_request, Tuple{Int}, false),
        (LK.signalGCThreadCond, Tuple{GD, Int, Int}, false),
        (LK.gc_running, Tuple{GD}, false),
        (LK.cancelGCThread, Tuple{GD, Int}, false),
        (LK.GCthread, Tuple{GD}, false),
        (LK.pl_gc_wait1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_gc_clear1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_gc_stop0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.cleanupThreads!, Tuple{GD}, false),
        (LK.PL_cleanup_fork, Tuple{}, false),
        (LK.stack_avail, Tuple{LD}, false),
        (LK.require_c_stack, Tuple{LD, Int}, false),
        (LK.clear_low_c_stack, Tuple{LD}, false),
        # THR-A19 — signals to the collector thread, the clause collector's thread statistics, the affinity list
        (LK.signalGCThread, Tuple{LD, Int}, false),
        (LK.isSignalledGCThread, Tuple{LD, Int}, false),
        (LK._acquire_ldata, Tuple{LD, LK.PL_thread_info{T}}, false),
        (LK.cgc_thread_stats, Tuple{LD, LK.cgc_stats}, false),
        (LK.get_cpuset, Tuple{LD, Int}, false),
        (LK.set_affinity, Tuple{LD, Int}, false),
        # THR-A20 — the counted-mutex chain, the recursive mutex, the message queues' atom marking
        (
            LK.markAtomsMessageQueue,
            Tuple{LK.message_queue{T}, typeof(LK._mark_record_nothing)},
            false
        ),
        (LK.markAtomsThreadMessageQueue, Tuple{LD, typeof(LK._mark_record_nothing)}, false),
        (LK.markAtomsMessageQueues, Tuple{GD, typeof(LK._mark_record_nothing)}, false),
        (LK._mark_record_nothing, Tuple{Any}, false),
        (LK.markAtomsMessageQueue, Tuple{LK.message_queue}, false),
        (LK.markAtomsThreadMessageQueue, Tuple{LD}, false),
        (LK.markAtomsMessageQueues, Tuple{GD}, false),
        (LK._no_destroy_interactor, Tuple{Any, Bool, Bool}, false),
        (LK._thread_handle_bytes, Tuple{Int}, false),
        (LK._thread_queue, Tuple{LD}, false),
        (LK.initSimpleMutex, Tuple{GD, LK.counting_mutex}, false),
        (LK.allocSimpleMutex, Tuple{GD, String}, false),
        (LK.deleteSimpleMutex, Tuple{GD, LK.counting_mutex}, false),
        (LK.freeSimpleMutex, Tuple{GD, LK.counting_mutex}, false),
        (LK.recursive_attr, Tuple{}, false),
        (LK.recursiveMutexInit, Tuple{LK.recursiveMutex}, false),
        (LK.recursiveMutexDelete, Tuple{LK.recursiveMutex}, false),
        (LK.recursiveMutexLock, Tuple{LK.recursiveMutex}, false),
        (LK.recursiveMutexTryLock, Tuple{LK.recursiveMutex}, false),
        (LK.recursiveMutexUnlock, Tuple{LK.recursiveMutex}, false),
        # THR-A22 — the owner/count recursive mutex (pl-thread.c), link_mutexes, msg_statistics
        (LK.recursiveMutexInit, Tuple{LK.recursiveMutexOwned}, false),
        (LK.recursiveMutexDelete, Tuple{LK.recursiveMutexOwned}, false),
        (LK.recursiveMutexLock, Tuple{LK.recursiveMutexOwned}, false),
        (LK.recursiveMutexTryLock, Tuple{LK.recursiveMutexOwned}, false),
        (LK.recursiveMutexUnlock, Tuple{LK.recursiveMutexOwned}, false),
        (
            LK.recursiveMutexUnlock,
            Tuple{LK.recursiveMutexOwned, typeof(LK._mark_record_nothing)},
            false
        ),
        (LK.link_mutexes, Tuple{GD}, false),
        (LK.msg_statistics, Tuple{LD, Int, Int, Int}, false),
        # THR-A23 — the thread handle blob and the collector of finished threads' handles (pl-thread.c)
        (LK.symbol_thread_handle, Tuple{GD, T}, false),
        (LK.create_thread_handle, Tuple{GD, LK.PL_thread_info{T}}, false),
        (LK._free_thread_handle!, Tuple{GD, LK.thread_handle{T}}, false),
        (LK.write_thread_handle, Tuple{GD, IOBuffer, T, Int}, false),
        (LK.gc_thread, Tuple{GD, LK.thread_handle{T}}, false),
        (LK.release_thread_handle, Tuple{GD, T}, false),
        (LK.release_thread_handle, Tuple{LD, LK.word}, false),              # S13THRBLOB
        (LK.save_thread, Tuple{GD, LD, T, Nothing}, false),
        (LK.load_thread, Tuple{LD, Nothing}, false),
        (LK.write_thread_handle, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_thread, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.discard_thread, Tuple{GD, LK.thread_handle{T}}, false),
        (
            LK.discard_thread,
            Tuple{GD, LK.thread_handle{T}, typeof(LK._no_destroy_interactor)},
            false
        ),
        (LK.thread_gc_loop, Tuple{GD}, false),
        (LK.thread_gc_loop, Tuple{GD, typeof(LK._no_destroy_interactor)}, false),
        (LK.start_thread_gc_thread, Tuple{GD}, false),
        # THR-A24 — interactors as engines, the thread array's capacity, the console (pl-thread.c)
        (LK.resizeThreadMax!, Tuple{GD}, false),
        (LK._handle_engine, Tuple{LK.thread_handle{T}}, false),
        (LK._symbol_of_tid, Tuple{GD, Int, T}, false),
        (LK.get_interactor, Tuple{GD, LD, Int, Bool}, false),
        (LK.pl_is_engine1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.thread_symbol, Tuple{LD}, false),
        (LK.activate_interactor, Tuple{LK.thread_handle{T}}, false),
        (LK.suspend_interactor, Tuple{LD, LK.thread_handle{T}}, false),
        (LK.suspend_interactor, Tuple{Nothing, LK.thread_handle{T}}, false),
        (LK.PL_create_engine, Tuple{LD}, false),
        (LK.PL_create_engine, Tuple{LD, LK.PL_thread_attr}, false),
        (LK.PL_destroy_engine, Tuple{LD}, false),
        (LK._unalias_handle!, Tuple{GD, LK.thread_handle{T}}, false),
        (LK.destroy_interactor!, Tuple{GD, LK.thread_handle{T}, Bool, Bool}, false),
        (LK.done_interactor!, Tuple{GD, LK.thread_handle{T}}, false),
        (LK.copy_debug_mode!, Tuple{LD, LD}, false),
        # S02-ENG — the engine predicates (pl-thread.c:4097-4502)
        (LK._lock_interactor!, Tuple{LD, LK.thread_handle{T}, String, Int}, false),
        (LK.pl_engine_create3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_engine_destroy1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.interactor_post_answer_nolock,
            Tuple{GD, LD, LK.thread_handle{T}, Int, Union{Nothing, Int}, Int},
            false
        ),
        (LK.interactor_post_answer, Tuple{GD, LD, Int, Union{Nothing, Int}, Int}, false),
        (LK.pl_engine_next2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_engine_post2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_engine_post3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_engine_fetch1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.attachConsole, Tuple{GD, LD}, false),
        # THR-A25 — mutex_statistics, thread_affinity, the PRED_IMPLs and named refusals left (pl-thread.c)
        (LK._thread_is_pointer_like, Tuple{Union{Nothing, LK.Definition{T}}}, false),
        (LK.mutex_statistics, Tuple{GD, IOBuffer}, false),
        (LK.pl_mutex_statistics0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_affinity3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.free_prolog_thread, Tuple{GD, LD}, false),
        (LK.reinit_threads_after_fork, Tuple{GD}, false),
        (LK.GCmain, Tuple{GD}, false),
        (LK.close_procps_entry, Tuple{LK.procps_entry}, false),
        (LK.reclaim_procps_entry, Tuple{GD}, false),
        (LK.open_procps_entry, Tuple{LK.procps_entry, Int}, false),
        (LK.get_procps_entry, Tuple{GD, Int}, false),
        (LK.SyncUserCPU, Tuple{GD, Int}, false),
        (LK.SyncSystemCPU, Tuple{GD, Int}, false),
        (LK.pl_sig_unblock0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.thread_wait_signal, Tuple{LD}, false),
        (LK.pl_thread_sigwait1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.destroy_thread_message_queue!, Tuple{LK.message_queue{T}}, false),
        (LK.free_qstate, Tuple{Int}, false),
        (LK.pl_thread_local_clause_count3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.pl_thread_local_predicate_size3_va,
            Tuple{LD, Int, Int, LK.control_t{T}},
            false
        ),
        # THR-A26 — thread_wait/2 and thread_update/2: the wait-area group (pl-thread.c)
        (LK.new_wait_area, Tuple{}, false),
        (LK.free_wait_area, Tuple{LK.thread_wait_area}, false),
        (LK.free_thread_wait, Tuple{LD}, false),
        (LK.ensure_wait_area_module, Tuple{GD, LK.module_t{T}}, false),
        (LK.ensure_waiting_for, Tuple{LD}, false),
        (LK.register_waiting, Tuple{GD, LK.module_t{T}, LD}, false),
        (LK.unregister_waiting, Tuple{GD, LK.module_t{T}, LD}, false),
        (LK.add_wch, Tuple{LD, LK.thread_wait_channel{T}}, false),
        (LK.add_wait_for_module, Tuple{LD, LK.module_t{T}}, false),
        (LK._wait_def_last_modified, Tuple{GD, LK.definition{T}}, false),
        (LK.thread_wait_preds, Tuple{GD, LD, LK.module_t{T}, Int}, false),
        (LK.unify_modified, Tuple{GD, LD, Int}, false),
        (LK.wait_filter_satisfied, Tuple{LD}, false),
        (LK.signal_waiting_thread, Tuple{GD, LD, LK.thread_wait_channel{T}}, false),
        (LK.updating, Tuple{LD, LK.module_t{T}}, false),
        (
            LK.signal_waiting_threads,
            Tuple{LD, LK.module_t{T}, LK.thread_wait_channel{T}},
            false
        ),
        (LK.wakeupThreadsModule, Tuple{LD, LK.module_t{T}, UInt32}, false),
        (LK.wakeupThreadsModule, Tuple{LD, LK.module_t{T}}, false),
        (LK.wakeupThreads, Tuple{GD, LD, LK.definition{T}, UInt32}, false),
        (LK.pl_thread_wait2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_update2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-REST1 — thread_statistics/3 (src/pl-thread.jl)
        (LK.pl_thread_statistics3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-T8 — thread_create/3, start_thread, freePrologThread, set_thread_completion (src/pl-thread.jl)
        (LK.set_thread_completion, Tuple{GD, LD, LK.PL_thread_info{T}, Bool, Int}, false),
        (LK.freePrologThread!, Tuple{GD, LD}, false),
        (LK.start_thread, Tuple{GD, LK.PL_thread_info{T}}, false),
        (LK.pl_thread_create3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-T9 — thread_join/2, thread_detach/1, unify_thread_status, exitPrologThreads (src/pl-thread.jl)
        (LK.pthread_join_interruptible, Tuple{LD, Task}, false),
        (LK.pl_thread_join2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_detach1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.exitPrologThreads!, Tuple{GD, LD}, false),
        (LK.halt_grace_time, Tuple{GD, LD}, false),
        # THR-T10 — thread_signal/2, sig_pending/1, sig_remove/2, $sig_unblock/0,
        # executeThreadSignals (src/pl-thread.jl)
        (LK.PL_thread_raise, Tuple{LD, Int, Int}, false),
        (LK.pl_thread_signal2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.updatePendingThreadSignals, Tuple{LD}, false),
        (LK.append_signal, Tuple{GD, LD, LK.thread_sig{T}, LK.siglist}, false),
        (LK.close_signals, Tuple{LD, LK.siglist}, false),
        (LK.pl_sig_pending1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_sig_remove2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.unblock_signals, Tuple{LD}, false),
        (LK.signal_is_blocked, Tuple{GD, LD, LK.thread_sig{T}}, false),
        (LK.cleanThreadSignals, Tuple{GD, LD}, false),
        (LK.executeThreadSignals, Tuple{LD, Int}, false),
        (LK.freeThreadSignals, Tuple{LD}, false),
        # THR-T11 — the safepoint cadence's cold arm (src/pl-wam.jl; the counter test sits in
        # the machine loop)
        (LK.inference_safepoint, Tuple{LD}, false),
        # THR-T12 — the user mutexes (src/pl-mutex.jl); with_mutex/2 (LK.pl_with_mutex) has its row in the BOOTPRED block
        (LK.sys_mutex_timedlock, Tuple{LK.sys_mutex, Float64}, false),
        (LK.sys_mutex_trylock, Tuple{LK.sys_mutex}, false),
        (LK.sys_mutex_unlock, Tuple{LK.sys_mutex}, false),
        (LK.unalloc_mutex, Tuple{GD, LK.pl_mutex{T}}, false),
        (LK.destroy_mutex, Tuple{GD, LK.pl_mutex{T}}, false),
        (LK.initMutexes, Tuple{GD}, false),
        # MUTEX1 — the blob type's hooks of the user mutexes (src/pl-mutex.jl)
        (LK.write_mutexref, Tuple{LD, LK.IOSTREAM, UInt64, Int}, false),
        (LK.release_mutexref, Tuple{LD, UInt64}, false),
        (LK._agc_may_free, Tuple{LD, LK.atoms_t, UInt64}, false),           # S13B1A
        (LK.save_mutexref, Tuple{LD, UInt64, LK.IOSTREAM}, false),
        (LK.load_mutexref, Tuple{LD, LK.IOSTREAM}, false),
        (LK._mutexref_serial, Tuple{GD, UInt64}, false),
        (LK.unify_mutex, Tuple{LD, Int, LK.pl_mutex{T}}, false),
        (LK.mutexCreate, Tuple{LD, Union{Nothing, T}}, false),
        (LK.unlocked_pl_mutex_create, Tuple{LD, Int}, false),
        (LK.mutex_create1, Tuple{LD, Int}, false),
        (LK.mutex_create2, Tuple{LD, Int, Int}, false),
        (LK.get_mutex, Tuple{LD, Int, Bool}, false),
        (LK.PL_mutex_lock, Tuple{LD, LK.pl_mutex{T}}, false),
        (LK.mutex_lock, Tuple{LD, Int}, false),
        (LK.PL_mutex_trylock, Tuple{LD, LK.pl_mutex{T}}, false),
        (LK.mutex_trylock, Tuple{LD, Int}, false),
        (LK.PL_mutex_unlock, Tuple{LD, LK.pl_mutex{T}}, false),
        (LK.mutex_unlock, Tuple{LD, Int}, false),
        (LK.mutex_unlock_all, Tuple{LD}, false),
        (LK.try_really_destroy_mutex, Tuple{LD, LK.pl_mutex{T}}, false),
        (LK.mutex_destroy, Tuple{LD, Int}, false),
        # THR-T13 — the `_va` wrappers of the mutex predicates (src/pl-mutex.jl), mutex_statistics/0 (src/pl-thread.jl)
        (LK.pl_mutex_create1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_create2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_destroy1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_lock1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_trylock1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_unlock1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_mutex_unlock_all0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.get_prop_def, Tuple{LD, Int, Symbol, NTuple{4, Symbol}}, false),
        (LK.get_prop_def, Tuple{LD, Int, Symbol, NTuple{2, Symbol}}, false),
        (LK.get_prop_def, Tuple{LD, Int, Symbol, NTuple{11, Symbol}}, false),
        (LK.unify_mutex_owner, Tuple{LD, Int, Int}, false),
        (LK.mutex_alias_property, Tuple{LD, LK.pl_mutex{T}, Int}, false),
        (LK.mutex_status_property, Tuple{LD, LK.pl_mutex{T}, Int}, false),
        (LK._mprop_call, Tuple{LD, Int, LK.pl_mutex{T}, Int}, false),
        (LK._next_mutex, Tuple{LK.thread_state{T}, Int}, false),
        (LK.advance_mstate, Tuple{LK.thread_state{T}, Int, Int, Int, Int}, false),
        (LK.free_mstate, Tuple{Int}, false),
        (LK.pl_mutex_property2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # THR-T14 — per-thread definitions (src/pl-thread.jl, src/pl-wam.jl, src/pl-proc.jl)
        (LK.new_ldef_vector, Tuple{Type{T}}, false),
        (LK.registerLocalDefinition, Tuple{LD, D}, false),
        (LK.unregisterLocalDefinition, Tuple{D, LD}, false),
        (LK.free_ldef_vector, Tuple{LK.local_definitions{D}}, false),
        (LK.destroyLocalDefinitions, Tuple{GD, LD, D}, false),
        (LK.localiseDefinition, Tuple{GD, LD, D}, false),
        (LK.cleanupLocalDefinitions, Tuple{GD, LD}, false),
        (LK.localDefinition, Tuple{GD, LD, D}, false),
        (LK.destroyLocalDefinition, Tuple{GD, D, Int}, false),
        (LK.destroyLocalDefinition, Tuple{GD, D, Int, LD}, false),
        (LK.getLocalProcDefinition, Tuple{GD, LD, D}, false),
        (LK.getProcDefinitionForThread, Tuple{D, Int}, false),
        # THR-T15 (pl-wam.h getProcDefinition)
        (LK.getProcDefinition, Tuple{GD, LD, PR}, false),
        (LK.pl_local_definitions2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13BH: '$foreign_predicate_source'/2 (pl-proc.c)
        (LK.pl_foreign_predicate_source2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # clause/2 (src/pl-comp.jl)
        (LK.pl_clause!, Tuple{GD, LD, D, Int, SNK}, false),
        (LK._head_argv, Tuple{LD, D, Int}, false),
        (LK.decompileHead!, Tuple{LD, C, Int}, false),
        (LK.decompile_head!, Tuple{LD, C, Int, Int}, false),
        (LK.get_arg_ref!, Tuple{LD, Int, Int}, false),
        (LK._arg_ref_at!, Tuple{LD, Int, Int}, false),
        (LK._head_compound!, Tuple{LD, Int, UInt64}, false),
        (LK.next_arg_ref!, Tuple{LD, Int}, false),
        (LK.set_bvar_argp!, Tuple{LD, Int}, false),
        (LK.unifyVar, Tuple{LD, Int, Int, UInt64}, false),
        (LK.unifyVarGC, Tuple{LD, Int, Int, UInt64}, false),
        (LK._next_arg!, Tuple{LD, Int, Int, Int, Bool}, false),
        (LK.PL_unify_compound, Tuple{LD, Int, UInt64}, false),
        # src/pl-proc.jl
        (LK.MODULE_user, Tuple{GD}, true),
        (LK.lookupProcedure, Tuple{T, Int, MOD}, false),
        # S13PTAB — the procedure table of a module (src/pl-incl.jl): a read allocates nothing (`call/N` makes one)
        (LK.procedure_kvs{PR}, Tuple{Int}, false), (LK.procedure_table{PR}, Tuple{}, false),
        (LK._procedure_home, Tuple{LK.procedure_kvs{PR}, Tuple{UInt64, Int}}, true),
        (LK._procedure_slot, Tuple{LK.procedure_kvs{PR}, Tuple{UInt64, Int}}, true),
        (
            LK._procedure_fill!,
            Tuple{LK.procedure_kvs{PR}, Int, Tuple{UInt64, Int}, PR},
            true
        ),
        (LK._procedure_grow!, Tuple{LK.procedure_table{PR}, Int}, false),
        (LK._procedure_put!, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}, PR}, false),
        (LK.addHTable, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}, PR}, false),
        (Base.get, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}, Nothing}, true),
        (Base.haskey, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}}, true),
        (Base.getindex, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}}, false),
        (Base.setindex!, Tuple{LK.procedure_table{PR}, PR, Tuple{UInt64, Int}}, false),
        (Base.delete!, Tuple{LK.procedure_table{PR}, Tuple{UInt64, Int}}, false),
        (Base.length, Tuple{LK.procedure_table{PR}}, true),
        (Base.iterate, Tuple{LK.procedure_table{PR}}, false),
        (Base.empty!, Tuple{LK.procedure_table{PR}}, false),
        # S13MODLK — the locks of a module, its operator table (`name_table`) and the order of its public table (`key_order`)
        (LK.LOCKMODULE, Tuple{MOD}, false),
        (LK.UNLOCKMODULE, Tuple{MOD}, false),
        (LK._clear_public!, Tuple{MOD}, false),
        (LK.name_table{UInt64, LK._operator{T}}, Tuple{}, false),
        (Base.get, Tuple{LK.name_table{UInt64, LK._operator{T}}, UInt64, Nothing}, false),
        (Base.haskey, Tuple{LK.name_table{UInt64, LK._operator{T}}, UInt64}, false),
        (Base.getindex, Tuple{LK.name_table{UInt64, LK._operator{T}}, UInt64}, false),
        (
            Base.setindex!,
            Tuple{LK.name_table{UInt64, LK._operator{T}}, LK._operator{T}, UInt64},
            false
        ),
        (Base.delete!, Tuple{LK.name_table{UInt64, LK._operator{T}}, UInt64}, false),
        (Base.empty!, Tuple{LK.name_table{UInt64, LK._operator{T}}}, false),
        (Base.length, Tuple{LK.name_table{UInt64, LK._operator{T}}}, true),
        (Base.iterate, Tuple{LK.name_table{UInt64, LK._operator{T}}}, false),
        (LK.key_order{Tuple{UInt64, Int}}, Tuple{}, false),
        (Base.push!, Tuple{LK.key_order{Tuple{UInt64, Int}}, Tuple{UInt64, Int}}, false),
        (Base.filter!, Tuple{typeof(isempty), LK.key_order{Tuple{UInt64, Int}}}, false),
        (Base.empty!, Tuple{LK.key_order{Tuple{UInt64, Int}}}, false),
        (Base.length, Tuple{LK.key_order{Tuple{UInt64, Int}}}, true),
        (Base.isempty, Tuple{LK.key_order{Tuple{UInt64, Int}}}, true),
        (Base.iterate, Tuple{LK.key_order{Tuple{UInt64, Int}}}, false),
        (
            Base.iterate,
            Tuple{
                LK.key_order{Tuple{UInt64, Int}},
                Tuple{LK.key_log{Tuple{UInt64, Int}}, Int, Int}
            },
            false
        ),
        (
            Base.deepcopy_internal,
            Tuple{LK.key_order{Tuple{UInt64, Int}}, IdDict{Any, Any}},
            false
        ),   # allow-any: deepcopy's own stack-dict type
        # V5c — the module path (src/pl-modul.jl, pl-proc.jl, pl-wam.jl, pl-comp.jl, pl-fli.jl,
        # pl-supervisor.jl)
        (LK.isCurrentModule, Tuple{MT, T}, false),
        (LK._lookupModule!, Tuple{MT, LK.PL_code_data, T}, false),
        (LK._lookupModule!, Tuple{MT, LK.PL_code_data, T, Bool}, false),    # S13TRAD
        (
            LK._lookupModule!,
            Tuple{MT, LK.PL_code_data, T, Bool, LK.atoms_t, LK.atom_symbols{T}},
            false
        ),    # S13AGCR1
        (LK.initModules!, Tuple{MT, LK.PL_code_data}, false),    # LEFTROWS3
        # MOD1 — the module table, the super modules, set_module/1, '$module_property'/2 (src/pl-modul.jl)
        # S13MODNAME — the modules by name (`module_table.names`)
        (LK.name_table{UInt64, MOD}, Tuple{}, false),
        (Base.get, Tuple{LK.name_table{UInt64, MOD}, UInt64, Nothing}, false),
        (Base.setindex!, Tuple{LK.name_table{UInt64, MOD}, MOD, UInt64}, false),
        (Base.delete!, Tuple{LK.name_table{UInt64, MOD}, UInt64}, false),
        (Base.empty!, Tuple{LK.name_table{UInt64, MOD}}, false),
        (Base.length, Tuple{LK.name_table{UInt64, MOD}}, true),
        (Base.iterate, Tuple{LK.name_table{UInt64, MOD}}, false),
        (LK.module_table{T}, Tuple{}, false), (Base.size, Tuple{MT}, false),
        (Base.getindex, Tuple{MT, Int}, true),
        (Base.IndexStyle, Tuple{Type{MT}}, false),
        # S13GDMOD — the records by index (`module_table.modules`)
        (LK.module_blocks{MOD}, Tuple{}, false),
        (Base.size, Tuple{LK.module_blocks{MOD}}, true),
        (Base.IndexStyle, Tuple{Type{LK.module_blocks{MOD}}}, false),
        (Base.getindex, Tuple{LK.module_blocks{MOD}, Int}, true),
        (Base.push!, Tuple{LK.module_blocks{MOD}, MOD}, false),
        (Base.empty!, Tuple{LK.module_blocks{MOD}}, false),
        (Base.setindex!, Tuple{LK.module_blocks{MOD}, MOD, Int}, false),                  # S13QREFS
        (LK.registry_add!, Tuple{LK.module_blocks{MOD}, MOD}, false),
        (Base.deepcopy_internal, Tuple{LK.module_blocks{MOD}, IdDict{Any, Any}}, false),
        (LK.ReadingSource, Tuple{LD}, true), (LK.MODULE_parse, Tuple{LD}, true),
        (LK.cannotSetSuperModule, Tuple{LD, MOD, MOD}, false),
        (LK.cannotSetSuperModule, Tuple{Nothing, MOD, MOD}, false),
        (LK.reachableModule, Tuple{MT, MOD, MOD}, false),
        (LK.isSuperModule, Tuple{MT, MOD, MOD}, false),
        (LK.updateLevelModule, Tuple{MT, MOD}, false),
        (LK.addSuperModule_no_lock, Tuple{MT, LD, MOD, MOD, Char}, false),
        (LK.addSuperModule_no_lock, Tuple{MT, Nothing, MOD, MOD, Char}, false),
        (LK.addSuperModule, Tuple{GD, LD, MOD, MOD, Char}, false),
        (LK.delSuperModule, Tuple{MT, MOD, MOD}, false),
        (LK.clearSupersModule_no_lock, Tuple{MOD}, false),
        (LK.clearSupersModule, Tuple{GD, MOD}, false),
        (LK.setSuperModule, Tuple{MT, LD, MOD, MOD}, false),
        (LK.setSuperModule, Tuple{MT, Nothing, MOD, MOD}, false),
        (LK.get_module, Tuple{GD, LD, Int, Bool}, false),
        (LK.set_module, Tuple{GD, LD, MOD, Int}, false),
        (LK.unify_export_list, Tuple{LD, Int, MOD}, false),
        (LK._sizeof_tableWP, Tuple{Int, Int}, false),
        (LK.sizeof_module, Tuple{GD, LD, MOD}, false),
        (LK.setLastModifiedPredicate!, Tuple{GD, D, UInt64}, false),
        (LK.setLastModifiedPredicate!, Tuple{GD, LD, D, UInt64, UInt32}, false),        # TX1c
        (LK.lookupModule, Tuple{GD, T}, false),
        (LK.inheritUnknown, Tuple{GD, MOD}, true),
        (LK.stripModuleName_cells, Tuple{LD, Int}, false),        # L1e e2c: on the cells
        (LK.stripModule_cells, Tuple{GD, LD, Int}, false),
        (LK.stripModule_cells, Tuple{GD, LD, Int, Int}, false),
        (LK._mpz_urandomm, Tuple{LD, BigInt}, false),               # arith-b, arith-c (GMP's)
        (LK.seed_from_dev, Tuple{LD, String}, false), (LK.seed_random, Tuple{LD}, false),
        (LK.seed_from_crypt_context, Tuple{LD}, false),             # ARITHGAP1
        (LK.init_random, Tuple{LD}, false),
        (LK._is_colon2_word, Tuple{LD, UInt8, UInt64}, false),
        (LK._slot_link_loc!, Tuple{LD, Int, Tuple{UInt8, UInt64, Int}}, false),
        (LK.linkValG, Tuple{LD, Int, Tuple{UInt8, UInt64, Int}}, false),
        (LK.PL_strip_module_ex, Tuple{GD, LD, Int, Int, Int}, false),
        (LK._impl_any_defined, Tuple{D}, true),
        (LK.autoImport, Tuple{GD, T, Int, MOD}, false),
        (LK.autoImport, Tuple{GD, T, Int, MOD, LD}, false),
        (LK.trapUndefined, Tuple{GD, LD, D}, false),
        (LK._autoload_predicate_name, Tuple{GD, D}, false),       # AUTOLOAD1 A3 (pl-util.c predicateName)
        (LK.isUserSystemPredicate, Tuple{GD, D}, false),          # CLAPROC2 (pl-util.c)
        (LK.clauseNo, Tuple{LD, LK.Clause{T}, UInt64}, false),    # CLAPROC2 (pl-util.c)
        (LK.procedureName, Tuple{GD, LK.Procedure{T}}, false),    # LEFTROWS22 (pl-util.c)
        (LK._atom_word_summary, Tuple{LD, UInt64, Int}, false),   # LEFTROWS22
        (LK.functorName, Tuple{LD, UInt64}, false),               # LEFTROWS22
        (LK.keyName, Tuple{LD, UInt64}, false),                   # LEFTROWS22
        (LK.sourceFileName, Tuple{LK.SourceFile{T}}, false),      # LEFTROWS22
        (LK.setInteger, Tuple{LD, Base.RefValue{Int}, Int, Int}, false),   # LEFTROWS22
        (LK.generationName, Tuple{UInt64}, false),                # pl-util.c generationName
        (LK.test_autoload_loop, Tuple{GD, LD, D}, false),
        (LK.autoLoader, Tuple{GD, LD, D}, false),
        (LK.createUndefSupervisor, Tuple{D}, false),
        (LK.getProcDefinedDefinition, Tuple{GD, LD, D}, false),
        # MOD2 — the context module (src/pl-wam.jl), strip_module/3 and context_module/1 (src/pl-modul.jl)
        (LK.contextModule, Tuple{GD, LD, Int}, true),
        (LK.setContextModule__!, Tuple{LK.localFrame{T}, Int}, true),
        (LK.setContextModule!, Tuple{LK.localFrame{T}, Int}, true),
        # WAM3 — pl-wam.c's leaves: do_undo, PL_open_signal_foreign_frame, findStartChoice, dbg_except_unwind_ltop, PL_query_arguments
        (LK.do_undo, Tuple{LD, LK.mark}, false),
        (LK.PL_open_signal_foreign_frame, Tuple{LD, Bool}, false),
        (LK.findStartChoice, Tuple{LD, Int, Int}, false),
        (LK.dbg_except_unwind_ltop, Tuple{LD}, false),
        (LK.PL_query_arguments, Tuple{LD, Int}, false),
        (LK.pl_strip_module3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_context_module, Tuple{LD, Int}, false),
        # MOD5a — export and import (pl-modul.c), exportProcedureSource (pl-srcfile.c), '$def_modules'/2
        (LK.isPublicModule, Tuple{MOD, PR}, false),
        (LK.exportProcedure, Tuple{MOD, PR}, false),
        (LK.exportProcedureSource, Tuple{LK.SourceFile{T}, MOD, PR}, false),
        (LK.export_pi1, Tuple{GD, LD, Int, Int}, false),
        (LK.export_pi, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.fixExportModule, Tuple{GD, MOD, D, D}, false),
        (LK.fixExport, Tuple{GD, D, D}, false),
        (LK.atomToImportStrength, Tuple{Type{T}, T}, false),
        (LK.import_, Tuple{GD, LD, Int, Int}, false),
        (
            LK.find_modules_with_defs,
            Tuple{GD, LD, MOD, Vector{Tuple{UInt64, Int, Int}}, Int, Int, Int},
            false
        ),
        (
            LK.PL_error,
            Tuple{LD, String, Int, String, LK.PL_error_code, PR, T, Union{Nothing, T}},
            false
        ),
        (
            LK._PL_error_close!,
            Tuple{LD, Union{Nothing, D}, Int, Int, Int, Int, String, Int, String, Int},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_export1_va, LK.pl_undefined_export2_va, LK.pl_import1_va,
                LK.pl_import2_va, LK.pl_def_modules2_va
            )
        ]...,
        # MOD5b — declaring and destroying modules (pl-modul.c), unlinkSourceFileModule (pl-srcfile.c)
        (LK.acquireModule, Tuple{GD, T}, false),
        (LK.acquireModulePtr, Tuple{GD, MOD}, false),
        (LK._statistics_modules, Tuple{GD}, false),
        (LK.unallocModule, Tuple{GD, LD, MOD}, false),
        (LK.unallocModuleSymbol, Tuple{GD, LD, MOD}, false),    # LEFTROWS16
        (LK.empty_module, Tuple{GD, LD, MOD}, false),           # LEFTROWS16
        (LK.cleanupModules!, Tuple{GD, LD}, false),             # LEFTROWS16
        (LK.markSourceFilesProcedure, Tuple{PR, BitVector}, false),
        (LK.unlinkSourceFilesModule, Tuple{GD, MOD}, false),
        (LK.unlinkSourceFileModule, Tuple{LK.SourceFile{T}, MOD}, false),
        (LK.unlinkSourceFileModule, Tuple{GD, LD, LK.SourceFile{T}, MOD}, false),
        (LK.releaseModule_unlocked, Tuple{GD, LD, MOD}, false),
        (LK.releaseModule, Tuple{GD, LD, MOD}, false),
        (LK.destroyModule, Tuple{GD, LD, MOD}, false),
        (LK._text_summary, Tuple{String, Int}, false),
        (LK.atom_summary, Tuple{T, Int}, false),                                  # LEFTROWS9
        (LK._text_summary, Tuple{String, Int, Char}, false),                      # SMALLGAP4
        (LK.string_summary, Tuple{T, Int}, false),                                # SMALLGAP4
        (
            LK.declareModule,
            Tuple{
                GD, LD, T, Union{Nothing, T}, Union{Nothing, T}, LK.SourceFile{T}, Int,
                Bool
            },
            false
        ),
        (LK._message_term, Tuple{LD, Symbol, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_declare_module6_va, LK.pl_destroy_module1_va
            )
        ]...,
        # MOD6 — the module enumerations (pl-modul.c): the module_enum functions, import_module/2, $current_module/2
        (LK.newModuleEnum, Tuple{LD, Int}, false),
        (LK.advanceModuleEnum, Tuple{GD, LD, LK.module_enum}, false),
        (LK.freeModuleEnum, Tuple{GD, LD, Int}, false),
        (LK.get_existing_source_file, Tuple{GD, LD, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_import_module2_va, LK.pl_current_module2_va
            )
        ]...,
        # f3b-4 — the definition's reference on term references
        (LK.unify_functor, Tuple{LD, Int, D, Int}, false),
        (LK.unify_definition, Tuple{GD, LD, MOD, Int, D, Int, Int}, false),
        # R1b — the operator tables (src/pl-op.jl) and the FLI getters op/3 uses (pl-fli.jl,
        # pl-error.jl)
        (LK.defOperator!, Tuple{GD, LD, MOD, T, UInt8, Int16, Bool}, false),
        (LK.defOperator!, Tuple{GD, Nothing, MOD, T, UInt8, Int16, Bool}, false),
        (LK.newOperatorTable, Tuple{Type{T}, Int}, false),
        (LK.visibleOperator, Tuple{GD, MOD, UInt64, Int}, false),
        (LK.currentOperator, Tuple{GD, MOD, T, Int}, false),
        (LK.currentOperator, Tuple{GD, Nothing, T, Int}, false),
        (LK.maxOp, Tuple{LK._operator{T}, Int, Int}, true),
        (LK.scanPriorityOperator, Tuple{GD, MOD, UInt64, Int, Int}, false),
        (LK.priorityOperator, Tuple{GD, MOD, T}, false),
        (LK.priorityOperator, Tuple{GD, Nothing, T}, false),
        (LK.atomToOperatorType, Tuple{Type{T}, T}, false),
        (LK.operatorTypeToAtom, Tuple{Type{T}, UInt8}, false),
        (LK.addOpToBuffer!, Tuple{Vector{Tuple{T, UInt8, Int16}}, T, UInt8, Int16}, false),
        [
            (
                LK.addOpsFromTable!,
                Tuple{
                    LK.name_table{UInt64, LK._operator{T}},
                    N,
                    UInt8,
                    Vector{Tuple{T, UInt8, Int16}}
                },
                false
            ) for N in (Nothing, T)
        ]...,
        [
            (
                LK.scanVisibleOperators!,
                Tuple{GD, MOD, N, UInt8, Vector{Tuple{T, UInt8, Int16}}, Bool},
                false
            ) for N in (Nothing, T)
        ]...,
        (LK.initOperators!, Tuple{GD}, false),
        (LK.pl_op3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.PL_get_atom, Tuple{LD, Int}, false),
        (LK.PL_get_integer, Tuple{LD, Int}, false),
        (LK.PL_get_uint, Tuple{LD, Int}, false),           # MOD4
        (LK.PL_cvt_i_uint, Tuple{LD, Int}, false),         # MOD4
        (LK.PL_cvt_i_bool, Tuple{LD, Int}, false),         # CLAFLI: pl-fli.c cvt rows
        (LK.PL_cvt_i_int, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_int32, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_uint32, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_long, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_size_t, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_float, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_single, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_atom, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_address, Tuple{LD, Int}, false),
        (LK.PL_cvt_o_int64, Tuple{LD, Int, Int}, false),
        (LK.PL_cvt_o_float, Tuple{LD, Float64, Int}, false),
        (LK.PL_cvt_o_single, Tuple{LD, Float32, Int}, false),
        (LK.PL_cvt_o_atom, Tuple{LD, T, Int}, false),
        (LK._PL_cvt_i_char, Tuple{LD, Int, Int, Int}, false),   # LEFTROWS8: pl-fli.c cvt rows
        (LK.PL_cvt_i_schar, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_uchar, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_char, Tuple{LD, Int}, false),
        (LK._PL_cvt_i_short, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_cvt_i_short, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_ushort, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_int64, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_llong, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_uint64, Tuple{LD, Int}, false),       # LEFTROWS8 + LEFTROWS7: pl-fli.c unsigned cvt rows
        (LK.PL_cvt_i_ulong, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_ullong, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_string, Tuple{LD, Int}, false),
        (LK.PL_cvt_i_codes, Tuple{LD, Int}, false),
        (LK.PL_unify_chars, Tuple{LD, Int, Int, Int, Vector{UInt8}}, false),
        (LK.PL_unify_chars, Tuple{LD, Int, Int, Int, Base.CodeUnits{UInt8, String}}, false),
        (LK.PL_cvt_o_string, Tuple{LD, String, Int}, false),
        (LK.PL_cvt_o_codes, Tuple{LD, String, Int}, false),
        (LK._wchars_text, Tuple{Int, Vector{UInt32}}, false),
        (LK.PL_new_atom_wchars, Tuple{LD, Int, Vector{UInt32}}, false),
        (LK.PL_unify_wchars_diff, Tuple{LD, Int, Int, Int, Int, Vector{UInt32}}, false),
        (LK.PL_unify_wchars, Tuple{LD, Int, Int, Int, Vector{UInt32}}, false),
        (LK.PL_put_wchars, Tuple{LD, Int, Int, Int, Vector{UInt32}}, false),
        (LK.PL_get_wchars, Tuple{LD, Int, UInt32}, false),
        (LK.PL_get_list_nchars, Tuple{LD, Int}, false),
        (LK.PL_get_list_chars, Tuple{LD, Int}, false),
        (LK.PL_get_list_nchars, Tuple{LD, Int, UInt32}, false),
        (LK.PL_get_list_chars, Tuple{LD, Int, UInt32}, false),
        (LK.PL_quote, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_get_term_value, Tuple{LD, Int}, false),     # LEFTROWS8
        (LK.PL_get_list, Tuple{LD, Int, Int, Int}, false),
        (LK._functor_at_sign1, Tuple{LD}, false),         # CLAFLI
        (LK.PL_get_head, Tuple{LD, Int, Int}, false),      # CLAFLI
        (LK.PL_get_tail, Tuple{LD, Int, Int}, false),
        (LK.PL_get_nil, Tuple{LD, Int}, false),
        (LK._PL_get_xpce_reference, Tuple{LD, Int}, false),
        (LK._PL_put_xpce_reference_i, Tuple{LD, Int, Int}, false),
        (LK._PL_put_xpce_reference_a, Tuple{LD, Int, T}, false),
        (LK._PL_unify_xpce_reference, Tuple{LD, Int, Tuple{Int, Union{Int, T}}}, false),   # LEFTROWS8
        (LK.protocol, Tuple{LD, Vector{UInt8}, Int}, false),      # LEFTROWS8
        (LK.PL_add_to_protocol, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.PL_open_resource, Tuple{GD, LD, Nothing, String, String, String}, false),
        (LK.resolveModule, Tuple{GD, LD, Nothing}, false),
        (LK.resolveModule, Tuple{GD, LD, String}, false),
        (LK.PL_new_nil_ref, Tuple{LD}, false),
        (LK.in_foreign_frame, Tuple{LD, Int}, false),
        (LK.PL_free_term_ref, Tuple{LD, Int}, false),
        (LK.PL_utf8_strlen, Tuple{Vector{UInt8}, Int}, false),   # CLAFLI
        (LK.PL_get_string, Tuple{LD, Int}, false),               # CLBFLI
        (LK._PL_cons_small_int, Tuple{Int64}, false),
        (LK.PL_atom_index, Tuple{LD, T}, false),
        (LK.PL_atom_from_index, Tuple{LD, Int}, false),
        (LK.PL_new_atom_nchars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_new_blob, Tuple{LD, Vector{UInt8}, Int, LK.PL_blob_t}, false),
        (LK._fli_lookupBlob, Tuple{LD, Vector{UInt8}, Int, LK.PL_blob_t, Nothing}, false),  # S13ACQ
        (LK.PL_functor_name, Tuple{LD, UInt64}, false),
        (LK.PL_functor_arity_sz, Tuple{LD, UInt64}, false),
        (LK.PL_cvt_o_address, Tuple{LD, Int, Int}, false),
        (LK.check_functor_t, Tuple{LD, UInt64}, false),
        (LK.check_atom_t, Tuple{LD, UInt64}, false),
        (LK.check_dict_key, Tuple{LD, UInt64}, false),
        # FLI2 P0 — the gate of the checks (pl-fli.h)
        (LK.validateAPI, Tuple{LD}, false),
        (LK.valid_term_t, Tuple{LD, Int}, false),
        (LK.valid_user_term_t, Tuple{LD, Int}, false),
        (LK.valid_atom_t, Tuple{LD, UInt64}, false),
        (LK.valid_functor_t, Tuple{LD, UInt64}, false),
        (LK.valid_dict_key, Tuple{LD, UInt64}, false),
        # FLI2 F2 — a poll(2) of the input stream (pl-fli.c)
        (LK._poll_input_ready, Tuple{Int}, false),
        (LK.linkValG, Tuple{LD, Int}, false),
        (LK.linkValNoG, Tuple{LD, Int}, false),
        (LK.globalizeTermRef, Tuple{LD, Int}, false),
        (LK.globalizeTermRef, Tuple{LD, Int, Int}, false),
        (
            LK.PL_get_list_slice,
            Tuple{LD, Int, Int, Int, typeof(_manifest_slice), UInt32},
            false
        ),
        (LK.PL_get_atom_nchars, Tuple{LD, Int}, false),
        (LK.PL_same_compound, Tuple{LD, Int, Int}, false),
        (LK.PL_is_list, Tuple{LD, Int}, false),
        (LK.PL_strip_module, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.PL_get_atom_ex, Tuple{LD, Int}, false),
        (LK.PL_get_integer_ex, Tuple{LD, Int}, false),
        (LK.PL_get_list_ex, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_get_nil_ex, Tuple{LD, Int}, false),
        (LK.PL_unify_list_ex, Tuple{LD, Int, Int, Int}, false),   # L1e e4 (=..)
        (LK.PL_unify_nil_ex, Tuple{LD, Int}, false),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code, T, T, Int}, false),
        # R1c — the scanner (src/pl-read.jl), atom_number/2 (pl-prims.jl): over the term type
        (LK.SkipSymbol, Tuple{Vector{UInt8}, Int64, LK.read_data{T}}, false),
        (LK.SkipAtomIdCont, Tuple{Vector{UInt8}, Int64, LK.PL_local_data{T}}, true),
        (LK.truePrologFlagNoLD_read, Tuple{LK.PL_local_data{T}, Int64}, true),
        (LK._atom_from_text, Tuple{Type{T}, String}, false),
        (LK._file_name_atom, Tuple{Type{T}, String}, false),
        (LK._rd_text, Tuple{LK.read_data{T}}, false),
        (LK._text_atom, Tuple{Type{T}, Vector{UInt8}, Int64, Int64}, false),
        (LK._text_term, Tuple{LK.PL_global_data{T}, Vector{UInt8}, Symbol}, false),
        (LK.addByteToBuffer, Tuple{Int64, LK.read_data{T}}, false),
        (LK.addToBuffer, Tuple{Int64, LK.read_data{T}}, false),
        (
            LK.ascii_to_double,
            Tuple{LK.PL_local_data{T}, Vector{UInt8}, Int64, Int64},
            false
        ),
        (LK.bidi_override_error, Tuple{Int64, LK.read_data{T}}, false),
        (LK.check_no_bidi_override, Tuple{Int64, Int64, LK.read_data{T}}, false),
        # ENC1: unicode_atoms (pl-read.c checkASCII)
        (LK.clearBuffer, Tuple{LK.read_data{T}}, false),
        (LK.ensure_space, Tuple{Int64, LK.read_data{T}, Bool}, false),
        (LK.errorWarning, Tuple{String, Nothing, LK.read_data{T}}, false),
        (LK.errorWarning, Tuple{String, T, LK.read_data{T}}, false),
        (LK.errorWarningA1, Tuple{String, Nothing, Nothing, LK.read_data{T}}, false),
        (LK.errorWarningA1, Tuple{String, Nothing, T, LK.read_data{T}}, false),
        (LK.errorWarningA1, Tuple{String, String, Nothing, LK.read_data{T}}, false),
        (LK.errorWarningA1, Tuple{String, String, T, LK.read_data{T}}, false),
        (LK.escape_char, Tuple{Vector{UInt8}, Int64, Int64, Nothing}, false),
        (LK.escape_char, Tuple{Vector{UInt8}, Int64, Int64, LK.read_data{T}}, false),
        (LK.get_string, Tuple{Int64, Int64, Vector{UInt8}, LK.read_data{T}}, false),
        (LK.get_token, Tuple{Bool, LK.read_data{T}}, false),
        (
            LK.get_unicode_quoted_string,
            Tuple{Int64, Int64, Int64, Vector{UInt8}, LK.read_data{T}},
            false
        ),
        (LK.getchr__, Tuple{LK.read_data{T}}, false),
        (LK.getchrq, Tuple{LK.read_data{T}}, false),
        (LK.growToBuffer, Tuple{Int64, LK.read_data{T}}, false),
        (LK.hashVariable, Tuple{LK.variable, LK.read_data{T}}, false),
        (
            LK.init_read_data,
            Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.IOSTREAM},
            false
        ),
        (LK.linkVariable, Tuple{LK.variable, LK.read_data{T}}, false),
        (LK.lookupVariable, Tuple{Int64, Int64, LK.read_data{T}}, false),
        # SURGE-S10 — pl-read.c class A (src/pl-read.jl)
        (LK.save_var_name, Tuple{Int64, Int64, LK.read_data{T}}, false),
        (LK.varInfo, Tuple{UInt64, LK.read_data{T}}, false),
        (LK.unify_ptr_location, Tuple{Int64, LK.read_data{T}}, false),
        (LK.makeErrorTerm, Tuple{String, Nothing, Nothing, LK.read_data{T}}, false),
        (LK.makeErrorTerm, Tuple{String, Nothing, T, LK.read_data{T}}, false),
        (LK.makeErrorTerm, Tuple{String, String, Nothing, LK.read_data{T}}, false),
        (LK.makeErrorTerm, Tuple{String, String, T, LK.read_data{T}}, false),
        (LK.numberError, Tuple{LK.strnumstat, LK.read_data{T}}, false),
        (
            LK.pl_atom_number2_va,
            Tuple{LK.PL_local_data{T}, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_atom_length2_va, LK.pl_name2_va, LK.pl_atom_chars2_va,
                LK.pl_atom_codes2_va,
                LK.pl_atom_concat3_va, LK.pl_atomic_concat3_va, LK.pl_number_chars2_va,
                LK.pl_number_codes2_va, LK.pl_number_string2_va, LK.pl_char_code2_va
            )
        ]...,
        (LK.text_length, Tuple{LD, Int, Int, UInt32}, false),
        (LK.x_chars, Tuple{LD, String, Int, Int, Int}, false),
        (
            LK.concat,
            Tuple{LD, Int, Int, Int, Bool, LK.foreign_context{T}, UInt32, Int},
            false
        ),
        (LK.PL_unify_text, Tuple{LD, Int, Int, LK.PL_chars_t, Int}, false),
        (LK.PL_unify_text_range, Tuple{LD, Int, LK.PL_chars_t, Int, Int, Int}, false),
        (LK.unify_text_between, Tuple{LD, Int, LK.PL_chars_t, Int, Int, Int}, false),
        (LK.text_error, Tuple{LD, Int}, false),
        (LK.PL_unify_text_units, Tuple{LD, Int, LK.PL_chars_t, Int, Int, Int}, false),   # LEFTROWS20: pl-text.c
        (LK.PL_canonicalise_text_ex, Tuple{LD, LK.PL_chars_t}, false),
        (LK.textToString, Tuple{LD, LK.PL_chars_t}, false),
        (LK.PL_demote_text, Tuple{LD, LK.PL_chars_t, UInt32}, false),
        # S13BUFRING (pl-text.c, pl-text.h, SWI-Prolog.h): the string buffers the text functions take
        (LK.PL_save_text, Tuple{LD, LK.PL_chars_t, Int}, false),
        (LK.PL_from_stack_text, Tuple{LD, LK.PL_chars_t, UInt32}, false),
        (LK.PL_promote_text, Tuple{LD, LK.PL_chars_t}, false),
        (LK.PL_canonicalise_text, Tuple{LK.PL_chars_t, LD}, false),
        (LK.textToAtom, Tuple{LD, LK.PL_chars_t}, false),
        (LK.PL_STRINGS_MARK, Tuple{LD}, true),
        (LK.PL_STRINGS_RELEASE, Tuple{LD, Int}, false),
        (LK.PL_STRINGS_MARK_IF_MALLOC, Tuple{LD, UInt32}, true),
        (LK.PL_STRINGS_RELEASE_IF_MALLOC, Tuple{LD, Int}, false),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code, String}, false),
        (LK.codeToAtom, Tuple{Type{T}, Int}, false),
        (LK.ptr_to_location, Tuple{Int64, LK.read_data{T}}, false),
        (LK.ptr_to_pos, Tuple{Int64, LK.read_data{T}}, false),
        (LK.rawSyntaxError, Tuple{String, LK.read_data{T}}, false),
        (LK.rawSyntaxError1, Tuple{String, Nothing, LK.read_data{T}}, false),
        (LK.rawSyntaxError1, Tuple{String, String, LK.read_data{T}}, false),
        (LK.raw_read, Tuple{LK.read_data{T}}, false),
        (LK.raw_read2, Tuple{LK.read_data{T}}, false),
        (
            LK.add_comment,
            Tuple{Vector{UInt8}, Union{Nothing, LK.IOPOS}, LK.read_data{T}},
            false
        ),
        (LK.raw_read_identifier, Tuple{Int64, LK.read_data{T}}, false),
        (LK.raw_read_quoted, Tuple{Int64, Int64, LK.read_data{T}}, false),
        (LK.read_unicode_quote_token, Tuple{Int64, Int64, LK.read_data{T}}, false),
        (LK.rehashVariables, Tuple{LK.read_data{T}}, false),
        (LK.setCurrentSourceLocation, Tuple{LK.read_data{T}}, false),
        (LK.setErrorLocation, Tuple{Nothing, Int, LK.read_data{T}}, false),
        (LK.setErrorLocation, Tuple{LK.IOPOS, Int, LK.read_data{T}}, false),
        (LK.rawSyntaxErrorAt, Tuple{String, Nothing, Int, LK.read_data{T}}, false),
        (LK.rawSyntaxErrorAt, Tuple{String, String, Int, LK.read_data{T}}, false),
        (LK.set_start_line, Tuple{LK.read_data{T}, Bool}, false),
        (
            LK.str_number,
            Tuple{LK.PL_local_data{T}, Vector{UInt8}, Int64, LK.number, UInt32},
            false
        ),
        (LK.syntaxError, Tuple{String, LK.read_data{T}}, false),
        (
            LK.to_double,
            Tuple{LK.PL_local_data{T}, Vector{UInt8}, Int64, Int64, Int64},
            false
        ),
        (LK.unify_location, Tuple{LK.source_location{T}, LK.read_data{T}}, false),
        (LK.var_from_index, Tuple{Int64, LK.read_data{T}}, false),
        (LK.isVarInfo, Tuple{UInt64}, true),
        (LK.consVarInfo, Tuple{Int64}, true),
        (LK.valVarInfo, Tuple{UInt64}, false),
        (LK._token_variable, Tuple{LK.token{T}}, false),
        (LK._strlen_stringAtom, Tuple{String}, false),
        # R1d — the parser (src/pl-read.jl), the quoting rule it asks (pl-write.jl), the text a
        # term holds (os/pl-text.jl, os/pl-codelist.jl), term_to_atom/2 and its kin
        (LK.raw_read_quasi_quotation, Tuple{Int64, LK.read_data{T}}, false),
        (LK.copy_op_entry, Tuple{LK.op_entry{T}}, false),
        (LK.init_term_stack, Tuple{LK.read_data{T}}, false),
        (LK.free_read_data, Tuple{LK.read_data{T}}, false),         # READ1
        (LK.discard_pframe, Tuple{LK.pframe{T}}, false),            # READ1
        (LK.read_blob_arg, Tuple{LK.pframe{T}, LK.ct_request}, false),   # READ2
        (LK.alloc_term, Tuple{LK.read_data{T}}, false),
        (LK.clear_term_stack, Tuple{LK.read_data{T}}, false),   # SURGE-S10
        (LK.readValHandleConst!, Tuple{Int64, LK.read_data{T}}, false),   # SURGE-S10
        (LK.ensureSpaceForTermRefs, Tuple{LK.PL_local_data{T}, Int64}, false),   # SURGE-S10
        (LK.term_av, Tuple{Int64, LK.read_data{T}}, true),
        (LK.truncate_term_stack, Tuple{Int64, LK.read_data{T}}, true),
        (LK._setHandle!, Tuple{Int64, T, LK.read_data{T}}, false),
        (LK._setHandle_w!, Tuple{Int64, UInt64, LK.read_data{T}}, false),   # L1e e6
        (LK.readValHandle!, Tuple{Int64, Int64, LK.read_data{T}}, false),   # L1e e6: into a cell
        (LK._ts_link_word!, Tuple{Int64, LK.read_data{T}}, false),
        (LK._error_term_ref, Tuple{String, LK.read_data{T}}, false),            # S13READ2
        (LK._raise_error_term, Tuple{String, LK.read_data{T}}, false),
        (LK._print_read_warning, Tuple{String, LK.read_data{T}}, false),
        (LK._check_name_ASCII, Tuple{Int64, String, LK.read_data{T}}, false),
        (LK.build_term, Tuple{T, Int64, LK.read_data{T}}, false),
        (LK.queue_side_op, Tuple{LK.op_entry{T}, LK.read_data{T}}, false),
        (LK.side_op, Tuple{Int64, LK.read_data{T}}, false),
        (LK.pop_side_op, Tuple{LK.read_data{T}}, false),
        (LK.side_p0, Tuple{LK.read_data{T}}, true),
        (LK.queue_out_op, Tuple{Int64, Int64, LK.read_data{T}}, false),
        (LK.out_op, Tuple{Int64, LK.read_data{T}}, true),
        (LK.pop_out_op, Tuple{LK.read_data{T}}, false),
        (LK.op_name, Tuple{LK.op_entry{T}, LK.read_data{T}}, false),
        (LK.build_op_term, Tuple{LK.op_entry{T}, LK.read_data{T}}, false),
        # LB1 — term positions (pl-read.c) and read_clause/3 (pl-read.c; pl-file.c getInputStream)
        (LK._unify_position!, Tuple{LD, Int64, Symbol, NTuple{2, Int64}, Tuple{}}, false),
        (
            LK._unify_position!,
            Tuple{LD, Int64, Symbol, NTuple{2, Int64}, NTuple{1, Int64}},
            false
        ),
        (
            LK._unify_position!,
            Tuple{LD, Int64, Symbol, NTuple{2, Int64}, NTuple{2, Int64}},
            false
        ),
        (LK._unify_position!, Tuple{LD, Int64, Symbol, NTuple{4, Int64}, Tuple{}}, false),
        (
            LK._unify_position!,
            Tuple{LD, Int64, Symbol, NTuple{4, Int64}, NTuple{1, Int64}},
            false
        ),
        (LK._position_list, Tuple{LD, NTuple{1, Int64}}, false),
        (LK._position_list, Tuple{LD, NTuple{2, Int64}}, false),
        (LK._position_list, Tuple{LD, NTuple{3, Int64}}, false),
        (LK.get_int_arg, Tuple{LD, Int64, Int64}, false),
        (LK.opPos, Tuple{LK.op_entry{T}, Int64, LK.read_data{T}}, false),
        (LK.unify_atomic_position, Tuple{LD, Int64, LK.token{T}}, false),
        (LK.unify_string_position, Tuple{LD, Int64, LK.token{T}}, false),
        (LK.set_range_position, Tuple{LD, Int64, Int64, Int64}, false),
        (LK.unify_read_term_position, Tuple{LD, Int64}, false),
        (LK.pl_read_clause3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.getInputStream, Tuple{LD, Int64, Int64}, false),
        (LK.getTextInputStream, Tuple{LD, Int64}, false),
        (LK.copy_cterm_state, Tuple{LK.cterm_state{T}}, false),
        (LK.isOp, Tuple{LK.op_entry{T}, Int64, LK.read_data{T}}, false),
        (LK.PopOp!, Tuple{LK.cterm_state{T}}, false),
        (LK.modify_op, Tuple{LK.cterm_state{T}, Int64}, false),
        (LK.bad_operator, Tuple{Int64, LK.op_entry{T}, LK.read_data{T}}, false),
        (LK.can_reduce, Tuple{LK.op_entry{T}, Int64, Int64, LK.read_data{T}}, false),
        (LK.must_reduce, Tuple{LK.op_entry{T}, LK.op_entry{T}, LK.reduce_side}, true),
        (LK.reduce_one_op, Tuple{LK.cterm_state{T}, LK.op_entry{T}, LK.reduce_side}, false),
        (LK.reduce_op, Tuple{LK.cterm_state{T}, LK.op_entry{T}}, false),
        (LK._token_atom, Tuple{LK.token{T}}, false),
        (LK.is_name_token, Tuple{LK.token{T}, Bool, LK.read_data{T}}, false),
        (LK.name_token, Tuple{LK.token{T}, LK.op_entry{T}, LK.read_data{T}}, false),
        (LK.name_token, Tuple{LK.token{T}, Nothing, LK.read_data{T}}, false),
        (LK.prepare_op, Tuple{LK.op_entry{T}, LK.token{T}, Int64, LK.read_data{T}}, false),
        (LK.finish_block_op, Tuple{LK.op_entry{T}, LK.read_data{T}}, false),
        (LK.complex_term, Tuple{Nothing, Int64, Int64, LK.read_data{T}}, false),
        (LK.complex_term, Tuple{String, Int64, Int64, LK.read_data{T}}, false),
        (LK.read_list_elem, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        (
            LK.read_list_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (
            LK.read_list_resume_elem,
            Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.read_list_resume_tail, Tuple{LK.pframe{T}, LK.read_data{T}}, false),
        (
            LK.read_bracket_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.read_bracket_resume, Tuple{LK.pframe{T}, LK.read_data{T}}, false),
        (LK.read_blob_end, Tuple{LK.pframe{T}, LK.token{T}, LK.read_data{T}}, false),
        (
            LK.read_blob_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.read_blob_resume, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        (LK.read_compound_end, Tuple{LK.pframe{T}, LK.token{T}, LK.read_data{T}}, false),
        (LK.read_compound_arg, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        (
            LK.read_compound_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (
            LK.read_compound_resume,
            Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.simple_term, Tuple{LK.token{T}, Int64, LK.read_data{T}}, false),
        (
            LK.start_pframe,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.resume_pframe, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        (LK.bind_variable_names, Tuple{LK.read_data{T}}, false),
        (LK.read_term, Tuple{Int64, LK.read_data{T}}, false),
        (LK.instantiate_template, Tuple{LD, Int64, Int64}, false),  # group F (D-0123): cycles(true)
        (LK.atom_to_term, Tuple{LD, Int64, Int64, Int64, Int64}, false),
        (LK.pl_atom_to_term3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_term_to_atom2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_term_string2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.checkASCII, Tuple{LD, Vector{UInt8}, String}, false),
        # the reader's two callers pass a view of the read buffer
        (
            LK.checkASCII,
            Tuple{
                LD, SubArray{UInt8, 1, Vector{UInt8}, Tuple{UnitRange{Int64}}, true}, String
            },
            false
        ),
        (LK.PL_put_term_from_chars, Tuple{LD, Int64, UInt32, Int64, Vector{UInt8}}, false),
        (LK.PL_chars_to_term, Tuple{LD, Vector{UInt8}, Int64}, false),
        (LK.PL_wchars_to_term, Tuple{LD, Vector{UInt32}, Int64}, false),
        (LK.unquoted_atom, Tuple{T}, false),
        (LK.PL_get_text, Tuple{LD, Int64, UInt32}, false),
        (LK._get_text_write, Tuple{LD, Int64, UInt32}, false),   # WR2: CVT_WRITE*
        (LK.codes_or_chars_to_buffer, Tuple{LD, Int64, Int64, Bool}, false),
        (LK.INIT_SEQ_STRING, Tuple{LD, Int}, false),                         # S13DIVSTR7: pl-codelist.h
        (LK.EXTEND_SEQ_CODES, Tuple{LD, Int, Int}, false),
        (LK.EXTEND_SEQ_CHARS, Tuple{LD, Int, Int}, false),
        (LK.CLOSE_SEQ_STRING, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK._cvt_arg, Tuple{LD, UInt8, LK.word, Int, Bool}, false),             # f3b-5a
        # R1e — the writer's core (src/pl-write.jl): quoting, the token layer, atoms, strings,
        # numbers, `'$VAR'`, the term state machine, `PL_write_term`
        (LK.bracketPairAtom, Tuple{T}, false),
        (LK.wframe{T}, Tuple{T}, false),
        (LK.write_options, Tuple{GD, LD, LK.IOSTREAM}, false),
        (LK._ison, Tuple{LK.write_options{T}, Int64}, true),
        (LK._is_text_atom_key, Tuple{T, UInt64}, true),
        (LK.out_var_prefix, Tuple{LK.write_options{T}}, true),
        (LK.PutComma, Tuple{LK.write_options{T}}, false),
        (LK.PutBar, Tuple{LK.write_options{T}}, false),
        (LK.PutVarPrefix, Tuple{LK.write_options{T}}, false),
        (LK.PutVarName, Tuple{String, LK.write_options{T}}, false),
        (LK.truePrologFlagNoLD, Tuple{LD, Int64}, false),
        (LK.truePrologFlagNoLD, Tuple{Int64}, false),
        (LK.PutElipsis, Tuple{Bool, LK.write_options{T}}, false),
        (LK.PutOpenBrace, Tuple{LK.write_options{T}}, false),
        (
            LK.write_chars,
            Tuple{Vector{Char}, Int64, Int64, Int64, LK.write_options{T}},
            false
        ),
        (LK.writeText, Tuple{String, Bool, Int64, LK.write_options{T}}, false),
        (LK.writeReservedSymbol, Tuple{LK.IOSTREAM, T, Int64}, false),
        (LK.blob_write_reserved_symbol, Tuple{LK.IOSTREAM, T, Int64}, false),
        (LK.writeUCSAtom, Tuple{String, LK.write_options{T}}, false),
        (LK.writeAtom, Tuple{T, LK.write_options{T}}, false),
        (LK.writeReleasedBlob, Tuple{T, LK.write_options{T}}, false),
        (LK._wr_value, Tuple{LD, Int64}, false),         # L1d step 7b: a value read on its word
        (LK.writeString, Tuple{Int64, LK.write_options{T}}, false),
        (LK.writeMPZ, Tuple{BigInt, LK.write_options{T}}, false),
        (LK.writeNumber, Tuple{Int64, LK.write_options{T}}, false),
        (LK._write_number_format, Tuple{Int64, T, String, LK.write_options{T}}, false),   # WR2
        (LK.varName, Tuple{LD, Int64}, false),
        (LK.writePrimitive, Tuple{Int64, LK.write_options{T}}, false),
        (LK.writeNumberVar, Tuple{Int64, LK.write_options{T}}, false),
        (LK.writeAttributes, Tuple{Int64, Int, LK.write_options{T}, Int}, false),   # AV5
        (LK._wr_is_att3, Tuple{LD, Int64, UInt64}, false),
        (LK.writeAttVar, Tuple{Int64, LK.write_options{T}}, false),
        (LK.writing_attvar, Tuple{LD, Int64, Int64}, false),                     # BP2 (upstream ace539d7)
        (LK.callPortray, Tuple{Int64, Int64, LK.write_options{T}}, false),
        (LK.enterPortray, Tuple{LD}, false),             # group F (D-0123): callPortray's nesting
        (LK.leavePortray, Tuple{LD}, false),
        (LK.isBlockOp, Tuple{Int64, Int64, T, LK.write_options{T}}, false),
        (
            LK.sub_term,
            Tuple{LK.wframe{T}, LK.wf_kind, LK.wsub, Int64, Int64, Int64},
            true
        ),
        (LK.writeDotListHead, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (
            LK.writeListStart,
            Tuple{Int64, LK.write_options{T}, LK.wframe{T}, LK.wsub},
            false
        ),
        (LK.writeListElemDone, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeCloseParens, Tuple{LK.write_options{T}, LK.wframe{T}}, false),
        (LK.writeDotHeadDone, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeDictKey, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (
            LK.writeDictStart,
            Tuple{Int64, LK.write_options{T}, LK.wframe{T}, LK.wsub},
            false
        ),
        (LK.discard_wframe, Tuple{LK.wframe{T}}, false),
        (LK.writePrefixArg, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writePostfixOp, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeInfixArg2, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeInfixOp, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeCanonArg, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (
            LK.writeTerm2,
            Tuple{Int64, Int64, LK.write_options{T}, Int64, LK.wframe{T}, LK.wsub},
            false
        ),
        (LK.writeTermResume, Tuple{LK.write_options{T}, LK.wframe{T}, LK.wsub}, false),
        (LK.writeTerm, Tuple{Int64, Int64, LK.write_options{T}, Int64}, false),
        (LK.writeTopTerm, Tuple{Int64, Int64, LK.write_options{T}}, false),
        (LK.reunify_acyclic_substitutions, Tuple{Int64, Int64, LK.write_options{T}}, false),
        (LK.PL_write_term, Tuple{GD, LD, LK.IOSTREAM, Int64, Int64, Int64}, false),
        # R1e — the write/1 family: the predicates (src/pl-write.jl), the standard streams
        # (src/os/pl-file.jl), option lists (src/os/pl-option.jl), and their FLI helpers
        (LK.pl_nl, Tuple{LD, Int64}, false),
        (LK.pl_nl1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_nl0_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.writeAttributeMask, Tuple{LD, T}, false),
        (LK.writeBlobMask, Tuple{LD, T}, false),
        (LK.BEGIN_NUMBERVARS, Tuple{LD, Bool}, false),
        (LK.END_NUMBERVARS, Tuple{LD, Bool, Int64}, false),
        (LK.bind_varnames, Tuple{LD, Int64}, false),
        (LK.pl_write_term3, Tuple{LD, Int64, Int64, Int64}, false),
        (LK._portray_is_last, Tuple{LD, Int64}, false),
        (LK.put_write_options, Tuple{LD, Int64}, false),    # group F (D-0123): portray_goal
        (LK.PL_qualify, Tuple{GD, LD, Int64, Int64}, false),
        (LK.pl_write_term2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_write_term3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.do_write2, Tuple{LD, Int64, Int64, Int64, Bool}, false),
        (LK.pl_write2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_writeln2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_writeq2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_print2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_write, Tuple{LD, Int64}, false),
        (LK.pl_writeq, Tuple{LD, Int64}, false),
        (LK.pl_print, Tuple{LD, Int64}, false),
        (LK.pl_writeln, Tuple{LD, Int64}, false),
        (LK._print_write_options, Tuple{LK.PL_global_data{T}}, false),
        (
            LK.PL_scan_options,
            Tuple{LD, Int64, Int64, String, typeof(LK.write_term_options)},
            false
        ),
        (
            LK.PL_scan_options,
            Tuple{LD, Int64, Int64, String, typeof(LK.read_term_options)},
            false
        ),
        (LK.get_optval, Tuple{LD, LK.PL_option_t, Int64}, false),
        # SMALL5 — option dicts (src/os/pl-option.jl): the callback `dict_option` and its closure `DictOptCtx`
        (
            LK.dict_option,
            Tuple{Int, Int, LK.DictOptCtx{T}, Bool},
            false
        ),
        (
            LK.dict_options,
            Tuple{
                LD, Int, Int, String, Vector{LK.PL_option_t},
                Vector{Union{Nothing, Bool, Int, Float64, Vector{UInt8}, T}}
            },
            false
        ),
        (
            LK.pl_for_dict,
            Tuple{
                LD, Int, typeof(LK.dict_option),
                LK.DictOptCtx{T}, Int
            },
            false
        ),
        (LK.setBackQuotes, Tuple{LD, T, UInt32}, false),
        # R2 F1a — the Prolog flags (src/os/pl-prologflag.jl, the table's types in src/pl-incl.jl)
        (LK.truePrologFlag, Tuple{LD, Int}, true),     # in ar_divide/ar_pow and the reader's token loop
        (LK.prologFlagMask, Tuple{Int}, true),
        (LK.accessed_prolog_flag, Tuple{GD, LK.prolog_flag{T}, UInt64}, false),
        (LK.lookupFlag, Tuple{GD, UInt64}, false),
        (LK._flag_ld, Tuple{GD}, false),
        (LK.lookupFlag, Tuple{GD, UInt64, LD, UInt32}, false),
        (LK.current_prolog_flag, Tuple{GD, String}, false),
        (LK.current_prolog_flag, Tuple{GD, String, LD}, false),
        (LK.deletePrologFlag!, Tuple{LK.prolog_flag_table{T}, UInt64}, false),
        (
            LK._add_prolog_flag!,
            Tuple{LK.prolog_flag_table{T}, UInt64, T, LK.prolog_flag{T}},
            false
        ),
        (LK.deletePrologFlag!, Tuple{GD, UInt64}, false),
        (LK._prolog_flag_slot!, Tuple{GD, String, UInt32}, false),
        (LK.setPrologFlag, Tuple{GD, String, UInt32, Bool, Int}, false),
        (LK.setPrologFlag, Tuple{GD, String, UInt32, Int}, false),
        (LK.setPrologFlag, Tuple{GD, String, UInt32, Float64}, false),
        (LK.setPrologFlag, Tuple{GD, String, UInt32, String}, false),
        (LK.setPrologFlag, Tuple{GD, LD, String, UInt32, Int64}, false),
        (LK.put_oneof, Tuple{LD, Int64, LK.oneof_t{T}}, false),
        (LK.initClauseIndexing!, Tuple{GD}, false),
        (LK.ci_is_flag, Tuple{T}, false),
        (LK.ci_get_flag, Tuple{GD, LD, Int64, T}, false),
        (LK.ci_set_flag, Tuple{GD, LD, Int64, T}, false),
        (
            LK.unify_prolog_flag_value,
            Tuple{GD, LD, Int64, T, LK.prolog_flag{T}, Int64},
            false
        ),
        (LK.unify_prolog_flag_access, Tuple{LD, LK.prolog_flag{T}, Int64}, false),
        (LK.unify_prolog_flag_type, Tuple{LD, LK.prolog_flag{T}, Int64}, false),
        (
            LK.pl_prolog_flag5,
            Tuple{GD, LD, Int64, Int64, Int64, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.PL_get_prolog_flag, Tuple{GD, LD, T, Int64}, false),
        (LK.PL_current_prolog_flag, Tuple{GD, T, Symbol}, false),
        (LK.current_prolog_flag_atom, Tuple{GD, T}, false),
        (LK.PL_current_prolog_flag, Tuple{GD, T, Symbol, LD}, false),
        (LK._prolog_flag_value, Tuple{GD, T, Symbol, Union{Nothing, LD}}, false),
        (LK.current_prolog_flag_atom, Tuple{GD, T, LD}, false),
        (LK.PL_current_prolog_flag, Tuple{GD, LD, T, Int64}, false),
        (
            LK.pl_dcurrent_prolog_flag5_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_current_prolog_flag2_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK._current_file_name_case_handling, Tuple{GD}, false),
        (LK._timezone_seconds, Tuple{}, false),
        (LK._utc_offset, Tuple{Float64}, false),
        (LK._init_tabling_flags!, Tuple{GD}, false),
        (LK._set_argv_prolog_flag!, Tuple{GD, LD, String, Vector{String}}, false),
        (LK.checkPrologFlagsAccess, Tuple{GD, LD}, false),
        (LK.initPrologFlags!, Tuple{GD}, false),
        # PFLAG1: the pieces of pl-prologflag.c's initPrologFlags and its cleanup
        (LK.set_arch, Tuple{GD}, false),
        (LK.set_libswipl, Tuple{GD}, false),
        (LK.setTmpDirPrologFlag, Tuple{GD}, false),
        (LK.setTZPrologFlag, Tuple{GD}, false),
        (LK.setVersionPrologFlag, Tuple{GD, LD}, false),
        (LK.initPrologFlagTable, Tuple{GD}, false),
        (LK.cleanupPrologFlags!, Tuple{GD, LD}, false),
        (LK.initPTMalloc, Tuple{GD}, false),
        (LK.initMalloc, Tuple{GD}, false),
        (LK.initArith!, Tuple{GD}, false),
        (LK.is_arith_flag, Tuple{T}, false),
        (LK.get_arith_flag, Tuple{LD, Int64, T}, false),
        # arith-c (AR1): set_arith_flag and its helpers, the rounding-mode tables
        (LK.set_arith_flag, Tuple{LD, Int64, T}, false),
        (LK._set_float_flag, Tuple{LD, T, UInt32, Symbol}, false),
        (LK.set_arith_restraint, Tuple{LD, Int64, Int}, false),
        (LK.set_arith_restraint_action, Tuple{LD, Int64, T}, false),
        (LK.atom_to_rounding, Tuple{Type{T}, T}, false),
        (LK.float_rounding_name, Tuple{Type{T}, Int}, false),
        (LK.set_rounding, Tuple{Int}, true),
        (LK.PL_unify_bool, Tuple{LD, Int64, Bool}, false),
        (LK.PL_unify_float, Tuple{LD, Int64, Float64}, false),
        (LK.PL_record, Tuple{LD, Int64}, false),
        (LK.PL_recorded, Tuple{LD, LK.record{T}, Int64}, false),
        (LK.PL_erase, Tuple{LD, LK.record{T}}, false),
        (LK.PL_duplicate_record, Tuple{LD, LK.record{T}}, false),
        (LK.atom_to_bool, Tuple{LD, T}, false),
        (LK.PL_get_stdbool, Tuple{LD, Int64}, false),
        (LK.PL_get_bool, Tuple{LD, Int64}, false),
        (LK.PL_get_stdbool_ex, Tuple{LD, Int64}, false),
        (LK.PL_get_bool_ex, Tuple{LD, Int64}, false),
        (LK.PL_unify_bool_ex, Tuple{LD, Int64, Bool}, false),
        (LK.PL_get_name_arity, Tuple{LD, Int64}, false),
        (LK._PL_get_arg, Tuple{LD, Int64, Int64, Int64}, false),
        (LK.PL_is_functor, Tuple{LD, Int64, T, Int64}, false),
        (LK.PL_is_pair, Tuple{LD, Int64}, false),         # L1d step 7b (pl-fli.c; the writer's isBlockOp)
        (LK.lengthList, Tuple{LD, Int64, Bool}, false),
        (LK.Suser_input, Tuple{LD}, false),
        (LK.Suser_output, Tuple{LD}, false),
        (LK.Suser_error, Tuple{LD}, false),
        (LK.Scurin, Tuple{LD}, false),
        (LK.Scurout, Tuple{LD}, false),
        (LK.Sinput, Tuple{LD}, false),                    # PORT-Q6: pl-stream.c S__iob on the engine's standard streams
        (LK.Soutput, Tuple{LD}, false),
        (LK.Serror, Tuple{LD}, false),
        (LK.S__getiob, Tuple{LD}, false),
        (LK.Sname, Tuple{LD, LK.IOSTREAM}, false),
        (LK.isSinput, Tuple{LK.IOSTREAM}, false),         # CLOSESTREAM (pl-file.c closeStream's `s == Sinput`)
        (LK.isSoutputOrSerror, Tuple{LK.IOSTREAM}, false),
        (LK.standardStreamIndexFromName, Tuple{LD, T}, false),
        (LK.standardStreamIndexFromStream, Tuple{LD, LK.IOSTREAM}, false),
        (LK.initIO, Tuple{LD}, false),
        (LK._bare_local_data, Tuple{GD}, false),   # setupProlog's engines: no stream (D-0431 item 5)
        (LK.set_standard_stream!, Tuple{LD, Int64, IOBuffer}, false),
        (LK.set_standard_stream!, Tuple{LD, Int64, IOStream}, false),
        (LK.no_stream, Tuple{LD, Int64, Symbol}, false),
        (LK.not_a_stream, Tuple{LD, Int64, Int64}, false),
        (LK.symbol_no_stream, Tuple{LD, T}, false),
        (LK.symbol_not_a_stream, Tuple{LD, T}, false),
        (LK.symbol_stream_wrong_mode, Tuple{LD, T, Symbol}, false),
        (LK.check_stream_mode, Tuple{LD, T, LK.IOSTREAM, Int64}, false),
        (LK.get_stream_handle, Tuple{LD, T, Int64}, false),
        (LK.PL_get_stream_from_blob, Tuple{LD, T, UInt32}, false),
        (LK.PL_get_stream, Tuple{LD, Int64, UInt32}, false),                 # LEFTROWS11
        (LK.checkStreamType, Tuple{LD, Int64, LK.IOSTREAM}, false),
        (LK.getOutputStream, Tuple{LD, Int64, Int64}, false),
        (LK.getTextOutputStream, Tuple{LD, Int64}, false),
        (LK.getBinaryOutputStream, Tuple{LD, Int64}, false),
        (LK.getBinaryInputStream, Tuple{LD, Int64}, false),
        (LK.PL_unify_stream_or_alias, Tuple{LD, Int64, LK.IOSTREAM}, false),
        # R2 F1b — writing a Prolog flag (pl-prologflag.c set_flag_value, set_prolog_flag, create_prolog_flag; the mask writers)
        (LK.setPrologFlagMask!, Tuple{LD, Int}, false),
        (LK.clearPrologFlagMask!, Tuple{LD, Int}, false),
        (LK.determinism_error_flag, Tuple{LD}, false),
        (LK._flag_atom_ref, Tuple{LD, T}, false),
        (LK.setRationalSyntax, Tuple{LD, T, UInt32}, false),
        (LK.var_prefix_code, Tuple{LD, T}, false),
        (LK.get_var_prefix_ex, Tuple{LD, Int64}, false),
        (LK.setVarPrefix, Tuple{LD, Int64, MOD}, false),
        (LK.setUnknown, Tuple{GD, LD, Int64, T, MOD}, false),
        (LK.setUnknownOption, Tuple{LD, Int64, T}, false),
        (LK.checkOnError, Tuple{LD, Int64, T, T}, false),
        (LK.setWriteAttributes, Tuple{LD, T}, false),
        (LK.setAccessLevelFromAtom, Tuple{LD, T}, false),
        (LK.getOccursCheckMask, Tuple{LD, T}, false),
        (LK.setOccursCheck, Tuple{LD, T}, false),
        (LK.setIncomparable, Tuple{LD, T}, false),   # CHEAPROWS4
        (LK.setEncoding, Tuple{LD, T}, false),         # OS2: pl-prologflag.c
        (LK.setUnicodeAtoms, Tuple{LD, T}, false),
        (LK.setStreamTypeCheck, Tuple{LD, T}, false),
        (LK.setFileNameCaseHandlingName, Tuple{LD, String}, false),
        (LK.setFileNameCaseHandling, Tuple{LD, T}, false),
        (LK.create_oneof, Tuple{LD, Int64}, false),
        (LK.set_oneof, Tuple{LD, LK.prolog_flag{T}, LK.oneof_t{T}, UInt32}, false),
        (LK.check_oneof_flag, Tuple{LD, LK.oneof_t{T}, T, Bool}, false),
        (LK.set_flag_type, Tuple{LK.prolog_flag{T}, UInt32}, false),
        (LK.set_flag_atom, Tuple{LD, LK.prolog_flag{T}, T}, false),
        (LK.clean_prolog_flag, Tuple{LD, LK.prolog_flag{T}}, false),
        # FLAGGAP1 — shared-value lock, free_oneof, thread-table elements, ABI dict (pl-prologflag.c)
        (LK.lock_shared_value, Tuple{GD, LK.prolog_flag{T}}, false),
        (LK.unlock_shared_value, Tuple{GD, LK.prolog_flag{T}}, false),
        (
            LK.unify_shared_prolog_flag,
            Tuple{GD, LD, Int64, T, LK.prolog_flag{T}, Int64, Int64, Int64},
            false
        ),
        (LK.free_oneof, Tuple{LD, LK.oneof_t{T}}, false),
        (LK.copySymbolPrologFlagTable, Tuple{LD, T, LK.prolog_flag{T}}, false),
        (LK.freePrologFlag, Tuple{LD, LK.prolog_flag{T}}, false),
        (LK.freeSymbolPrologFlagTable, Tuple{LD, T, LK.prolog_flag{T}}, false),
        (
            LK.register_local_flag,
            Tuple{LD, LK.prolog_flag_table{T}, T, LK.prolog_flag{T}},
            false
        ),
        (LK.register_local_flag, Tuple{LD, T, LK.prolog_flag{T}}, false),
        (LK.copyPrologFlagTable, Tuple{GD, LD}, false),
        (LK.destroyPrologFlagTable!, Tuple{GD, LD}, false),
        (LK.abi_version_dict, Tuple{LD, Int64, NTuple{6, Int}}, false),
        (LK.setABIVersionPrologFlag, Tuple{GD, LD, NTuple{6, Int}}, false),
        (LK.setABIVersionPrologFlag, Tuple{GD, LD}, false),
        (
            LK.keep_flag,
            Tuple{GD, LD, T, LK.prolog_flag{T}, UInt32, LK.oneof_t{T}, Int64},
            false
        ),
        (LK.new_prolog_flag, Tuple{LD, Int64, UInt32}, false),
        (LK.set_flag_value, Tuple{GD, LD, LK.prolog_flag{T}, MOD, T, Int64}, false),
        (LK.tbl_is_restraint_flag, Tuple{T}, false),
        (LK.check_flag_write_access, Tuple{LD, LK.prolog_flag{T}, T, UInt32}, false),
        (LK.check_create_flag, Tuple{GD, LD, T, UInt32}, false),
        (
            LK.set_prolog_flag_unlocked,
            Tuple{GD, LD, MOD, T, Int64, UInt32, LK.oneof_t{T}},
            false
        ),
        (LK.set_prolog_flag_ptr, Tuple{GD, LD, Int64, Int64, UInt32, LK.oneof_t{T}}, false),
        (LK.set_prolog_flag, Tuple{GD, LD, Int64, Int64, UInt32}, false),
        (LK.pl_set_prolog_flag2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_create_prolog_flag3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.PL_get_int64, Tuple{LD, Int64}, false),
        # R2 F2 — push_prolog_flag/2, pop_prolog_flag/1 (pl-prologflag.c copy_prolog_flag, put_saved_flag_value, push, pop)
        (LK.copy_prolog_flag, Tuple{LD, LK.prolog_flag{T}}, false),
        (LK.put_saved_flag_value, Tuple{LD, Int, LK.prolog_flag{T}}, false),
        (LK.ensure_local_flag, Tuple{LD, T, LK.prolog_flag{T}}, false),
        (LK._prolog_flag_table_get, Tuple{GD, UInt64}, false),
        (LK._prolog_flag_table_get, Tuple{LK.prolog_flag_table{T}, UInt64}, false),
        (LK._local_or_global_flag, Tuple{GD, LD, UInt64}, false),
        (LK.push_prolog_flag, Tuple{GD, LD, Int, Int}, false),
        (LK.pop_prolog_flag, Tuple{GD, LD, Int}, false),
        (LK.pl_push_prolog_flag2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_pop_prolog_flag1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.PL_put_float, Tuple{LD, Int, Float64}, false),
        # R2 S1 — stream blobs, aliases, open/3,4, close/1,2 (pl-file.c)
        (LK._sym_is, Tuple{T, Symbol}, false),
        (LK._stream_blob_term, Tuple{LD, LK.stream_ref}, false),
        (LK._stream_ref_of, Tuple{LD, T}, false),
        (LK._stream_of, Tuple{GD, Int64}, false),
        (LK._blob_stream, Tuple{GD, Int64}, false),
        (LK._forget_erased, Tuple{GD, Int64}, false),
        (LK._stream_context_flags, Tuple{GD, Int64}, false),
        (LK._stream_ref_hex, Tuple{Int64}, false),
        (LK.getStreamContext, Tuple{GD, LK.IOSTREAM}, false),
        (LK.getStreamContext, Tuple{LD, LK.IOSTREAM}, false),      # S13AY: the engine's, which the close hook needs
        (LK.getExistingStreamContext, Tuple{LK.IOSTREAM}, false),
        (LK.aliasStream, Tuple{LD, GD, LK.IOSTREAM, T}, false),
        (LK.unaliasStream, Tuple{LD, GD, LK.IOSTREAM, T}, false),
        (LK.unaliasStream, Tuple{LD, GD, LK.IOSTREAM, Nothing}, false),
        (LK.referenceStandardStreams, Tuple{LD}, false),
        (LK.unreferenceStandardStreams, Tuple{LD}, false),
        (LK.restoreStandardStream, Tuple{LD, Int64}, false),
        (LK.process_stream, Tuple{LD, Int64}, false),    # S13DIVSTR10
        (LK._new_process_stream, Tuple{LD, Int64}, false),
        # FILE1 (pl-file.c)
        (LK.PL_get_stream_handle, Tuple{LD, Int64}, false),
        (LK.setCloseOnExec, Tuple{LD, LK.IOSTREAM, Int64, Bool}, false),
        (LK.isConsoleStream, Tuple{LD, LK.IOSTREAM}, true),
        (LK.shareStandardStream, Tuple{LD, LK.IOSTREAM, Int64, Bool}, false),
        (LK.copyStandardStreams, Tuple{LD, LD, LD, Int64}, false),
        (LK._stream_ref_text, Tuple{LK.stream_ref}, false),
        (LK.gc_close_stream, Tuple{LD, LK.stream_ref, LK.IOSTREAM}, false),
        (LK.release_stream_ref, Tuple{LD, LK.stream_ref}, false),
        (LK.release_stream_ref, Tuple{LD, UInt64}, false),
        (LK.restoreStandardStreams, Tuple{LD}, false),    # LEFTROWS17
        (LK.freeStream, Tuple{LD, LK.IOSTREAM}, false),
        (LK.unify_stream_ref, Tuple{LD, Int64, LK.IOSTREAM}, false),
        (LK.PL_unify_stream, Tuple{LD, Int64, LK.IOSTREAM}, false),
        (LK._PL_streams, Tuple{LD}, false),
        (LK._PL_stream, Tuple{LD, Int64}, false),
        (LK.PL_current_input, Tuple{LD}, false),
        (LK.PL_current_output, Tuple{LD}, false),
        (LK.PL_release_stream_noerror, Tuple{LD, LK.IOSTREAM}, false),
        (LK.tryGetStream, Tuple{LK.IOSTREAM}, false),                         # LEFTROWS11
        (LK.closeFiles, Tuple{LD, Bool}, false),
        (LK.dieIO, Tuple{LD}, false),                                          # REMGAP2
        (LK.file_name_to_atom, Tuple{LD, Vector{UInt8}}, false),
        (LK.PL_atom_to_encoding, Tuple{T}, false),
        (LK.bad_encoding, Tuple{LD, String, T}, false),
        (LK.newline_domain_error, Tuple{LD, T, String}, false),                # BP2 (upstream cd67bb35e)
        (LK.atom_to_newline_mode, Tuple{LD, T, UInt32}, false),
        (LK.stream_encoding_options, Tuple{LD, T, Union{Nothing, T}, Int64}, false),
        (LK.set_eof_action, Tuple{LD, LK.IOSTREAM, T}, false),
        (LK.set_buffering, Tuple{LD, LK.IOSTREAM, T}, false),
        (LK._opt_atom, Tuple{Type{T}, Union{Nothing, Bool, Int64, T}}, false),
        (LK.openStream, Tuple{LD, Int64, Int64, Int64}, false),
        (LK.pl_open4_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_open3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_close1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_close2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_source_location2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),   # R2 LB2
        (
            LK.pl_set_source_location2_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.closeStream, Tuple{LD, LK.IOSTREAM}, false),
        (LK.do_close, Tuple{LD, Union{Nothing, LK.IOSTREAM}, Bool}, false),
        (LK.do_close, Tuple{LD, LK.IOSTREAM, Bool}, false),
        (LK.pl_close, Tuple{LD, Int64, Bool}, false),
        (LK.reportStreamError, Tuple{LD, LK.IOSTREAM}, false),
        (LK.Sset_exception, Tuple{LD, LK.IOSTREAM, Int64}, false),
        (LK.S__main_engine, Tuple{LD}, false),
        (LK.S__is_signalled, Tuple{LD}, false),
        (LK.S__record_exception, Tuple{LD, LK.IOSTREAM}, false),
        (LK.streamStatus, Tuple{LD, LK.IOSTREAM}, false),
        (LK.releaseStream, Tuple{LK.IOSTREAM}, false),
        # R1e — write_canonical/1,2 (pl-prims.c numberVars) and read_term_from_atom/3
        (LK.nv_options{T}, Tuple{T, Int64, LK.av_action, Int64, Bool}, false),
        (LK.numberVars, Tuple{LD, Int64, LK.nv_options{T}, Int64}, false),
        # L1d step 7a — numberVars on the cells; numbervars/4 (pl-prims.c) and numbervars/3 (boot/syspred.pl)
        (
            LK.do_number_vars_cells,
            Tuple{LD, Int64, LK.nv_options{T}, Int64, Int64, UInt64, UInt64, UInt64}, false
        ),
        (LK.PL_get_long, Tuple{LD, Int64}, false),
        (LK.PL_get_long_ex, Tuple{LD, Int64}, false),
        (LK.PL_get_intptr_ex, Tuple{LD, Int64}, false),
        (LK.unify_int64_ex, Tuple{LD, Int64, Int64, Bool}, false),
        (LK.PL_unify_int64, Tuple{LD, Int64, Int64}, false),
        (LK.PL_unify_uint64, Tuple{LD, Int64, UInt64}, false),         # AR1-D: get_arith_flag's sizes
        (LK.pl_write_canonical2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_write_canonical, Tuple{LD, Int64}, false),
        (LK.setDoubleQuotes, Tuple{LD, T, UInt32}, false),
        (LK.bind_variables, Tuple{LK.read_data{T}}, false),
        (LK.read_term_from_stream, Tuple{GD, LD, LK.IOSTREAM, Int64, Int64}, false),
        (
            LK.pl_read_term_from_atom3_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.isCurrentProcedure, Tuple{UInt64, Int, MOD}, false),
        (LK.hasClausesDefinition, Tuple{GD, D}, true),
        (LK.isDefinedProcedure, Tuple{GD, PR}, true),
        (LK.isDefinedOrAutoloadProcedure, Tuple{GD, PR}, true),
        (LK.visibleProcedure, Tuple{GD, T, Int, MOD}, false),
        (LK.resolveProcedure, Tuple{GD, T, Int, MOD}, false),
        (LK.setDynamicDefinition!, Tuple{D, Bool}, true),
        (LK.newClauseRef, Tuple{C, UInt64}, false),
        (LK.assertDefinition!, Tuple{GD, D, C, Int}, false),
        (LK.assertDefinition!, Tuple{GD, D, C, CR}, false),
        (LK.assertDefinition!, Tuple{GD, LD, D, C, Int}, false),     # SSU1: add_ssu_clause may refuse
        (LK.assertDefinition!, Tuple{GD, LD, D, C, CR}, false),
        (LK._assertDefinition!, Tuple{GD, D, C, Int}, false),
        (LK._assertDefinition!, Tuple{GD, D, C, CR}, false),
        (LK.add_ssu_clause, Tuple{LD, D, C}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, D}, false),        # ERR_PERMISSION_SSU_DEF
        (LK.retract_clause!, Tuple{GD, C, UInt64}, false),
        (LK.retract_clause!, Tuple{GD, LD, C, UInt64}, false),                          # TX1c
        (LK.retract_clause!, Tuple{GD, Nothing, C, UInt64}, false),
        (LK.retractClauseDefinition!, Tuple{GD, D, C, Bool}, false),
        (LK.find_prev, Tuple{D, CR, CR}, true), (LK.find_prev, Tuple{D, Nothing, CR}, true),
        (LK.cleanDefinition!, Tuple{D, DDI, UInt64}, false),
        (LK.mustCleanDefinition, Tuple{D}, true), (LK.ddi_new, Tuple{D}, false),
        (LK.ddi_reset!, Tuple{DDI}, true), (LK.ddi_contains_gen, Tuple{DDI, UInt64}, true),
        (LK.ddi_to_intervals!, Tuple{DDI, UInt64}, true),
        (LK.ddi_interval_add_access_gen!, Tuple{DDI, UInt64}, true),
        (LK.ddi_add_access_gen!, Tuple{DDI, UInt64}, true),
        (LK.ddi_is_garbage, Tuple{DDI, UInt64, C}, true),
        (LK.ddi_is_garbage, Tuple{DDI, UInt64, Vector{UInt64}, C}, true),
        (LK._cgc_message_start, Tuple{LD}, false),
        (LK._cgc_run!, Tuple{GD, LD}, false),
        (LK._cgc_message_done, Tuple{LD, Int, Int, Int, Float64}, false),
        (LK.ddi_oldest_generation, Tuple{DDI}, true),
        (LK.registerDirtyDefinition!, Tuple{GD, D}, false),
        (LK.registerDirtyDefinition!, Tuple{GD, LD, D}, false),
        (LK.registerDirtyDefinition!, Tuple{GD, Nothing, D}, false),
        (LK.unregisterDirtyDefinition!, Tuple{GD, D}, false),
        (LK.maybeUnregisterDirtyDefinition!, Tuple{GD, D}, false),
        (LK.maybeUnregisterDirtyDefinition!, Tuple{GD, D, LD}, false),
        (LK.pl_garbage_collect_clauses!, Tuple{GD, LD}, false),
        (LK.pl_retract!, Tuple{GD, LD, D, Int, SNK}, false),
        (LK.allVars, Tuple{LD, Int}, false),
        (LK.pl_retractall!, Tuple{GD, LD, D, Int}, false),
        (LK.mode_arg_is_unbound, Tuple{D, Int}, true),
        # the supervisors (src/pl-supervisor.jl): selecting one builds its code, so allocates
        (LK.arg1Key, Tuple{GD, PCd}, false),
        (LK._code_atom_key, Tuple{PCd}, true),
        (LK._code_smallint_key, Tuple{PCd}, true),
        (LK._shared_supervisor, Tuple{LK.PL_code_data, Vector{LK.code}}, true),
        (LK.freeSupervisor, Tuple{D, Vector{LK.code}, Bool}, true),
        # MISC2: pl-supervisor.c allocCodes, freeCodesMem, freeCodes, free_codes_ptr, copyCodes
        (LK.allocCodes, Tuple{Int}, false),          # a new block per call, as upstream's `allocHeapOrHalt`
        (LK.freeCodesMem, Tuple{Vector{LK.code}}, false),
        (LK.freeCodes, Tuple{Vector{LK.code}}, false),
        (LK.freeCodes, Tuple{Vector{LK.code}, GD}, false),    # S13AGCR1
        (LK.unregisterWrappedSupervisor, Tuple{GD, Vector{LK.code}}, false),
        (LK.free_codes_ptr, Tuple{Vector{LK.code}}, false),
        (LK.copyCodes, Tuple{Vector{LK.code}, Vector{LK.code}, Int}, false),
        (LK.freeCodesDefinition!, Tuple{D, Bool}, true),
        (
            LK.equalSupervisors,
            Tuple{
                LK.PL_code_data, Vector{LK.code}, Vector{CR}, Vector{LK.code}, Vector{CR}
            },
            true
        ),
        (LK.getClauses, Tuple{GD, D, Vector{CR}, Int}, false),
        (LK.undefSupervisor, Tuple{D}, false),
        (LK.singleClauseSupervisor, Tuple{GD, D}, false),
        (LK.listSupervisor, Tuple{GD, D}, false), (LK.dynamicSupervisor, Tuple{D}, false),
        (LK.multifileSupervisor, Tuple{D}, false), (LK.staticSupervisor, Tuple{D}, false),
        # SSU1: allocates the chained code of an SSU predicate (upstream: allocCodes, pl-supervisor.c:415)
        (LK.chainPredicateSupervisor, Tuple{D, Tuple{Vector{LK.code}, Vector{CR}}}, false),
        (LK.createSupervisor, Tuple{GD, D}, false),
        (LK.setDefaultSupervisor, Tuple{GD, D}, false),
        (LK.setDefaultSupervisor, Tuple{GD, D, LD}, false),
        # V4a — the run loop and the query API (src/pl-wam.jl, pl-inline.jl, pl-alloc.jl, pl-fli.jl,
        # pl-error.jl, pl-gc.jl), over DefaultTerm only: `PL_error` builds `Name/Arity` with
        # `mk_gnd(T, ::Int)`, which a payload without integers (`Term{Float64}`) cannot hold; the
        # other implementations run it in the suites. The ARGP value, the register save and load and
        # the record discipline allocate nothing (decision 2); the argument stack's push allocates
        # only where it grows — checked by its own AllocCheck test (static_analysis_body.jl).
        (LK.generationFrame, Tuple{LK.localFrame{T}}, true),
        (LK.isFrame, Tuple{LK.localFrame{T}}, true),
        (LK.setGenerationFrame, Tuple{GD, LD, Int}, true),
        (LK.QueryFromQid, Tuple{LD, Int}, true), (LK.QidFromQuery, Tuple{LD, Int}, true),
        (LK.pushArgumentStack, Tuple{LD, ASE}, false),
        (LK.f_pushArgumentStack, Tuple{LD, ASE}, false),
        (LK.pushQuery!, Tuple{LD, Int}, true),
        (LK._grow_pool!, Tuple{LD, Vector{LK.queryFrame{T}}, Int}, false),
        (LK.is_exception_finish, Tuple{LK.finished}, true),
        (LK.leaveFrame, Tuple{LD, Int}, true),
        # (not allocation-free since NF1: a discarded non-deterministic foreign frame calls its built-in with
        # FRG_CUTTED, through the dispatch tree, which reaches every built-in)
        (LK.discardFrame, Tuple{LD, Int}, false),
        # (not allocation-free since V9g: a discarded cleanup frame runs its handler, a goal)
        (LK.discardChoicesAfter, Tuple{LD, Int, LK.finished}, false),
        (LK.dbg_discardChoicesAfter, Tuple{LD, Int, LK.finished}, false),
        (LK.dbg_except_discard_frame, Tuple{LD}, false),
        (LK.protect_var, Tuple{LD, Int}, false),
        (LK.unify_gl, Tuple{LD, Int, Int, Bool}, false),
        (LK.put_call_goal, Tuple{LD, Int, LK.Procedure{T}}, false),
        (LK.grow_trail_ptr, Tuple{LD, Int}, false),
        (LK.isCaughtInOuterQuery, Tuple{LD, Int, Int}, false),
        (LK.exception_hook, Tuple{LD, Int, Int, Int}, false),
        (LK.dbg_except_start_tracer, Tuple{LD}, false),
        (LK.put_vm_call, Tuple{LD, Int, Int, Int, UInt64, Bool}, false),
        (LK.callBreakHook, Tuple{LD, Int, Int, Int, UInt64}, false),
        (LK._break_default_action, Tuple{LD}, false),
        (LK._vm_functor, Tuple{LD, Symbol, Int}, false),
        (LK.debug_yield, Tuple{LD, Int}, false),                               # SMALLGAP5
        (LK.is_yieled_exception, Tuple{LD, Int}, false),                       # SMALLGAP5 (needs wakeup_state_exception, SMALLGAP3)
        (LK.loffset, Tuple{Int}, true),                             # LEFTROWS18
        (LK.chp_chars, Tuple{GD, LD, Int}, false),                  # LEFTROWS18
        (LK.dbgRedoFrame, Tuple{LD, Int, LK.choice_type}, false),   # LEFTROWS18
        (LK.queryOfFrame, Tuple{LD, Int}, true), (LK.parentFrame, Tuple{LD, Int}, true),
        (LK.setLTop!, Tuple{LD, Int}, true),
        # (L1c: a store may copy a compound onto the stack — the cold import allocates)
        (LK._argp_store!, Tuple{LD, ARGP, T}, false),
        (LK._argp_add, Tuple{ARGP, Int}, true),
        (LK._hlistff_cross!, Tuple{LD, GD, Int, Int, Int}, false),  # f3-2: `$expr/3` on its cells
        (LK._argp_loc, Tuple{ARGP}, true),                      # do_unify_cells' location (L1c-4)
        (LK._argp_fresh_var!, Tuple{LD, ARGP, Int}, false),
        (LK._argp_void!, Tuple{LD, ARGP}, true),                # S13LV5: no global cell
        (LK._bind_const!, Tuple{LD, Int, UInt64}, false),       # a binding may grow the trail
        (LK.bindConst, Tuple{LD, Int, UInt64}, false),          # … through varBindConst (AV1)
        (LK._argp_deref_word, Tuple{LD, ARGP}, true),
        (LK._cell_link!, Tuple{LD, Int, Int}, false),
        (LK._cell_link_lower!, Tuple{LD, Int, Int}, false),
        (LK.bindConsVal, Tuple{LD, Int, Int}, false),
        (LK.bArgVar, Tuple{LD, Int, Int}, false),
        (LK._slot_from_cell!, Tuple{LD, Int, Int}, true),
        (LK._h_const_word!, Tuple{LD, Int, UInt64}, false),     # a binding may grow the trail
        (LK._h_const_cell!, Tuple{LD, Int, UInt64}, false),     # … from a global cell (L1d step 4)
        (LK._reset_argument_stack!, Tuple{LD, LK.queryFrame{T}}, true),
        (LK._slow_unify, Tuple{LD}, true),
        (
            LK._save_registers!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            true
        ),
        (LK._load_registers!, Tuple{LD, Int}, true),
        (LK.resumeAfterException, Tuple{LD, Bool, Nothing}, false),   # G1-C: `outofstack` is the stack's name or nothing
        (LK.resumeAfterException, Tuple{LD, Bool, Symbol}, false),
        (LK._reset_exception_slot!, Tuple{LD, Int, Int}, true),
        # V9f — catch/3: the catcher search and catch/3's exit position (src/pl-wam.jl)
        (LK.findCatcher, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.findCatchExit, Tuple{GD}, false),
        # …run with no exception pending (src/pl-attvar.jl)
        (LK.saveWakeup, Tuple{LD, Bool}, false),
        (LK.restore_exception, Tuple{LD, Int}, false),
        (LK.restoreWakeup, Tuple{LD, LK.wakeup_state}, false),
        (LK.wakeup_state_exception, Tuple{LD, LK.wakeup_state}, false),     # SMALLGAP3 (src/pl-attvar.jl)
        (LK.on_attvar_chain, Tuple{LD, Int}, false),
        # AV3 — the binding and the wakeup list (src/pl-attvar.jl; the wakeup itself is the run loop's)
        (LK._attvar_head_cell, Tuple{LD}, true),
        (LK._functor_wakeup3, Tuple{LD}, false),
        (LK.registerWakeup, Tuple{LD, Int, UInt64}, false),      # a wakeup cell and its trail entries
        (LK.assignAttVar, Tuple{LD, Int, Tuple{UInt8, UInt64, Int}}, false),
        (LK.bind_attvar_const, Tuple{LD, Int, UInt64}, false),
        (LK.restore_wakeup, Tuple{LD, Int}, true),
        (LK.updateAlerted, Tuple{LD}, true),
        (LK.findBuffer, Tuple{LD, Int}, false),                  # BUF1/S13ALBUF: sets ALERT_BUFFER
        (LK.buffer_string, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.foreignWakeup, Tuple{LD, Int}, false),               # AV4: runs '$wakeup'/1 in a query of its own
        # AV2 — the attribute store (src/pl-attvar.jl): the C functions, the FLI and the predicates
        (LK._functor_att3, Tuple{LD}, false),
        (LK._link_val_loc!, Tuple{LD, Tuple{UInt8, UInt64, Int}}, false),
        (LK.PL_get_attr, Tuple{LD, Int, Int}, false),
        (LK.PL_is_attvar, Tuple{LD, Int}, false),
        (LK.link_attvar, Tuple{LD}, false),
        (LK.make_new_attvar, Tuple{LD, Int}, false),
        (LK.alloc_attvar, Tuple{LD}, false),
        (LK.put_new_attvar, Tuple{LD, Int, UInt64, Tuple{UInt8, UInt64, Int}}, false),
        (LK.find_attr, Tuple{LD, Int, UInt64}, false),
        (LK.put_att_value, Tuple{LD, Int, UInt64, Tuple{UInt8, UInt64, Int}}, false),
        (LK.put_attr, Tuple{LD, Int, UInt64, Tuple{UInt8, UInt64, Int}}, false),
        (LK.get_attr, Tuple{LD, Int, UInt64, Int}, false),
        (LK.del_attr, Tuple{LD, Int, UInt64}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_attvar1_va, LK.pl_get_attrs2_va, LK.pl_get_attr3_va,
                LK.pl_put_attr3_va,
                LK.pl_put_attrs2_va, LK.pl_del_attr2_va, LK.pl_del_attrs1_va,
                LK.pl_attv_unify2_va, LK.pl_dfreeze2_va,
                LK.pl_deval_when_condition2_va, LK.pl_dsuspend3_va,
                LK.pl_dattvars_after_choicepoint2_va, LK.pl_dcall_residue_vars_start0_va,
                LK.pl_dcall_residue_vars_end0_va
            )
        ]...,
        # G1 — global variables (src/pl-gvar.jl, pl-gvar.c): the table, the set/get functions and the seven predicates
        (LK._gvar_no_value, Tuple{LD}, false),
        (LK._gvar_on_global, Tuple{UInt64}, false),
        (LK.new_gvar!, Tuple{LD, UInt64, UInt64}, false),
        (LK.lookup_gvar, Tuple{LD, UInt64}, false),
        (LK.destroyGlobalVars!, Tuple{LD}, false),
        (LK.free_nb_linkval_name!, Tuple{LD, UInt64}, false),
        (LK.free_nb_linkval_value!, Tuple{LD, UInt64}, false),
        (LK.free_nb_linkval_symbol!, Tuple{LD, UInt64, UInt64}, false),
        (LK.PL_getval, Tuple{LD, UInt64, Int}, false),
        (LK.PL_getval, Tuple{LD, UInt64, Int, UInt32}, false),
        (LK.word_is_attvar, Tuple{LD, UInt64}, false),
        (LK.setval_duplicate, Tuple{LD, UInt64, UInt64}, false),
        (LK.gvar_setval, Tuple{LD, Int, Int, UInt32}, false),
        (LK.auto_define_gvar, Tuple{LD, UInt64}, false),
        (LK.gvar_value, Tuple{LD, UInt64}, false),
        (LK.is_gval, Tuple{LD, UInt64}, false),
        (LK.gvar_getval, Tuple{LD, Int, Int, Bool}, false),
        (LK.duplicate_term, Tuple{LD, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_nb_setval2_va, LK.pl_nb_linkval2_va, LK.pl_nb_getval2_va,
                LK.pl_b_setval2_va, LK.pl_b_getval2_va, LK.pl_nb_delete1_va,
                LK.pl_nb_current2_va
            )
        ]...,
        # D2 — the recorded database (src/pl-rec.jl, src/pl-dbref.jl): the lists and their keys, the records and the `recorded/3` state
        (LK.lookupRecordList, Tuple{GD, UInt64}, false),
        (LK.isCurrentRecordList, Tuple{GD, UInt64, Bool}, false),
        (LK.firstRecordRecordList, Tuple{LK.recordList{T}}, false),
        (LK.cleanRecordList, Tuple{LD, LK.recordList{T}}, false),
        (LK.remove_record, Tuple{LD, LK.recordRef{T, LK.recordList{T}}}, false),
        (LK.freeRecordRef, Tuple{LD, LK.recordRef{T, LK.recordList{T}}}, false),
        (LK.unallocRecordList, Tuple{GD, LK.recordList{T}}, false),                 # REC1
        (LK.free_recordlist_symbol, Tuple{GD, UInt64, LK.recordList{T}}, false),    # REC1
        (LK.unallocRecordRef, Tuple{LK.recordRef{T, LK.recordList{T}}}, false), # REC1
        (LK.scanAtomsRecord, Tuple{LD, LK.record{T}, typeof(_manifest_sink)}, false),   # REC1: `func` is a type parameter, so the call is static
        (LK.acquire_record, Tuple{LK.recordRef{T, LK.recordList{T}}}, false),
        (LK.release_record, Tuple{LK.recordRef{T, LK.recordList{T}}}, false),
        (LK.release_record, Tuple{LD, UInt64}, false),          # S13BLOBREL3
        (
            LK.write_record_ref,
            Tuple{LK.IOSTREAM, LK.recordRef{T, LK.recordList{T}}, Int},
            false
        ),  # LEFTROWS17
        (LK.recref_record, Tuple{GD, T}, false),
        (LK._recref_bytes, Tuple{Int}, false),
        (LK.PL_get_recref, Tuple{GD, LD, Int}, false),
        (LK.PL_unify_recref, Tuple{GD, LD, Int, LK.recordRef{T, LK.recordList{T}}}, false),
        (LK.getKeyEx, Tuple{LD, Int}, false),
        (LK.unifyKey, Tuple{LD, Int, UInt64}, false),
        (LK.record_term, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.PL_record_az, Tuple{LD, UInt64, Int, Int, Int}, false),
        (LK.save_state, Tuple{LD, Int}, false),
        (LK.free_state, Tuple{LD, Int}, false),
        (LK.advance_state, Tuple{LD, LK.recorded_state{T}}, false),
        (LK._recorded_answer, Tuple{LD, GD, Int, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_recordava_va, LK.pl_recordzva_va, LK.pl_recordedva_va,
                LK.pl_current_key1_va
            )
        ]...,
        # FL1 — get_flag/2, set_flag/2 over the flag table (src/pl-flag.jl)
        (LK.lookupFlagEntry, Tuple{GD, UInt64}, false),
        (LK._lookup_flag, Tuple{GD, UInt64}, false),
        (LK._set_flag_number, Tuple{LD, LK.flag{T}, Int, LK.number}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for
            f in (LK.pl_get_flag2_va, LK.pl_set_flag2_va)
        ]...,
        (LK.nextCellAgenda!, Tuple{LD, LK.cell_agenda}, false),    # SMALL4 (pl-termwalk.c nextTermAgenda)
        (LK.initFlags, Tuple{GD}, false),
        (LK.cleanupFlags, Tuple{GD}, false),
        (LK.freeFlagValue, Tuple{LK.flag{T}}, false),
        (LK.freeFlagValue, Tuple{LK.flag{T}, LD}, false),
        (LK.freeFlagSymbol, Tuple{UInt64, LK.flag{T}}, false),   # TAIL5 (pl-flag.c freeFlagSymbol)
        (LK.pl_current_flag, Tuple{LD, Int, LK.foreign_context{T}}, false),    # S13AZ: current_flag/1 (an FRG entry: arguments, then the context)
        # AV9 — call_residue_vars/2's C half (src/pl-attvar.jl, src/pl-wam.jl)
        (LK.trail_new_attvar, Tuple{LD, Int}, false),
        (LK.get_value, Tuple{LD, Int}, false),
        (LK.deRefM, Tuple{LD, Int}, false),
        (LK.has_attributes_after, Tuple{LD, Int, Int}, false),
        (LK.scan_trail, Tuple{LD, Int, Bool}, false),
        (LK.existingChoice, Tuple{LD, Int}, false),
        (LK.existingFrame, Tuple{LD, Int}, false),           # DBG1: prolog_frame_attribute/3
        # AV8 — when/2's C half (src/pl-attvar.jl)
        (LK._when_functor, Tuple{LD, Symbol, Int}, false),
        (LK.is_or, Tuple{LD, UInt64}, false),
        (LK.add_or, Tuple{LD, UInt64, UInt64}, false),
        (LK.make_disj_list, Tuple{LD, UInt64, UInt64}, false),
        (LK.when_condition, Tuple{LD, Int, LK.when_state}, false),
        (LK._suspend_call_word!, Tuple{LD, Tuple{UInt8, UInt64, Int}}, false),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code, Int, Int}, false),   # ERR_UNINSTANTIATION
        # V9f — `$/1`, `$/0`: the determinism errors (src/pl-wam.jl, pl-comp.jl, pl-error.jl) and
        # the frame's variables made fresh before its goal is decompiled (src/pl-gc.jl)
        (LK.determinism_error, Tuple{LD, Int, Int, Symbol}, false),
        (LK.ssu_or_det_failed, Tuple{LD, Int}, false),
        (LK.frameFailed, Tuple{LD, Int}, false),
        (LK.det_goal_error, Tuple{LD, Int, Int, Symbol}, false),
        (LK.start_of_cdet, Tuple{GD, C, Int}, false),
        (LK.decompile_body_range, Tuple{LD, Int, Int, C, Int, UInt64}, false),
        (LK.clearUninitialisedVarsFrame, Tuple{LD, Int, Vector{LK.code}, Int}, false),
        (LK._setVar!, Tuple{LD, Int, Int}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, D, T, T, T}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, Int, T, T}, false),
        # V9g — the cleanup family: the handler and its callers (src/pl-wam.jl), calling a goal
        # from foreign code and sig_atomic/1 (src/pl-pro.jl), the boot clauses (src/pl-ext.jl)
        (LK.unify_finished, Tuple{LD, Int, LK.finished}, false),
        (LK.call1, Tuple{GD, LD, Int, Int}, false),        # MOD2: the module `mdef`
        (LK.call_term, Tuple{GD, LD, Int, Int}, false),
        (LK.m_qualify_argument, Tuple{GD, LD, Int, Int}, false),       # MOD4
        (LK.is_qualified, Tuple{LD, Int}, false),
        (LK.checkCallAtContextInstantiation, Tuple{LD, Int}, false),   # MOD3b
        (LK.call_internal_det_foreign, Tuple{GD, LD, LK.Procedure{T}, Int}, false),
        (LK.callCleanupHandler, Tuple{LD, Int, LK.finished}, false),
        (LK.frameFinished, Tuple{LD, Int, LK.finished}, false),
        (LK.mustBeCallable, Tuple{LD, Int}, false),
        (LK.callProlog, Tuple{GD, LD, Int, Int, UInt32}, false),
        # O1B — the output redirect and with_output_to/2 (pl-file.c; src/os/pl-file.jl), callProlog's `ex` (pl-pro.c)
        (LK.callProlog, Tuple{GD, LD, Int, Int, UInt32, Base.RefValue{Int}}, false),
        (LK.redir_context, Tuple{}, false),
        (LK.setStandardStream, Tuple{LD, Int, LK.IOSTREAM}, false),
        (LK.setStandardStream, Tuple{LD, Int, Nothing}, false),
        (LK.pushOutputContext, Tuple{LD, LK.IOSTREAM}, false),
        (LK.popOutputContext, Tuple{LD}, false),
        # TOP1b E — wrapping the stream set_prolog_IO/3 reads from (pl-file.c; src/os/pl-file.jl): the registered local data
        (LK.registerLocalData!, Tuple{LK.LDTable, LD}, false),
        (
            LK.Sread_user,
            Tuple{LD, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8}, Int, Int},
            false
        ),
        (LK.wrapIO, Tuple{GD, LD, LK.IOSTREAM, Bool}, false),
        (LK.setupOutputRedirect, Tuple{LD, Int, LK.redir_context, Bool}, false),
        (LK.Sopen_text, Tuple{LD, LK.PL_chars_t, String}, false),
        (LK._std_stream, Tuple{LD, IOBuffer, UInt32}, false),
        (LK._std_stream, Tuple{LD, IOStream, UInt32}, false),
        (LK.Snew, Tuple{LD, LK.memfile, UInt32, LK.IOFUNCTIONS}, false),
        (LK.Snew, Tuple{LD, LK.Sjulia_io, UInt32, LK.IOFUNCTIONS}, false),
        (LK.Snew, Tuple{LD, LK.IOSTREAM, UInt32, LK.IOFUNCTIONS}, false),
        (LK.Snew, Tuple{LD, Nothing, UInt32, LK.IOFUNCTIONS}, false),
        (LK.Sopen_string, Tuple{LD, Vector{UInt8}, Int64, String}, false),
        (
            LK.Sopenmem,
            Tuple{LD, Base.RefValue{Union{Nothing, Vector{UInt8}}}, Nothing, String},
            false
        ),
        (
            LK.Sopenmem,
            Tuple{
                LD, Base.RefValue{Union{Nothing, Vector{UInt8}}}, Base.RefValue{Int64},
                String
            },
            false
        ),
        (LK.initEncoding, Tuple{LD}, false),
        (LK.initUnicodeAtoms, Tuple{LD}, true),
        (LK.closeOutputRedirect, Tuple{LD, LK.redir_context}, false),
        (LK.discardOutputRedirect, Tuple{LD, LK.redir_context}, false),
        (LK.pl_with_output_to2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_with_tty_raw1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.tellString,
            Tuple{
                LD,
                Base.RefValue{Union{Nothing, Vector{UInt8}}},
                Base.RefValue{Int},
                LK.IOENC
            },
            false
        ),
        (LK.toldString, Tuple{LD}, false),
        # group F (D-0123): callPortray calls Prolog (src/pl-fli.jl)
        (LK.PL_call_predicate, Tuple{GD, LD, Nothing, UInt32, LK.Procedure{T}, Int}, false),
        (LK.PL_call, Tuple{GD, LD, Int, Int}, false),   # CLAFLI
        (LK.PL_warningX, Tuple{GD, LD, String}, false),
        (LK.PL_print_message, Tuple{LD, T, Int}, false),
        (LK.PL_module_name, Tuple{LK.module_t{T}}, false),
        (LK.pl_sig_atomic1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # Q10 (lane C): pl-alloc.c trim_heap/thread_idle, pl-setup.c $on_signal/4, $set_prolog_stack/4, trim_stacks/0 and the signal tables
        (LK.pl_trim_heap0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_thread_idle2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_on_signal4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_set_prolog_stack4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.get_meta_arg, Tuple{LD, Int, Int, Int}, false),
        (LK.signal_name, Tuple{Int}, false),
        (LK.SIGNAL_INDEX, Tuple{Int}, false),
        (LK.IS_VALID_SIGNAL, Tuple{Int}, false),
        (LK.IS_VSIG, Tuple{Int}, false),
        (LK.SIGMASK_MASK, Tuple{Int}, false),
        (LK.prepareSignal!, Tuple{Vector{LK.sig_handler{T}}, Int, Int}, false),
        (LK.unprepareSignal!, Tuple{Vector{LK.sig_handler{T}}, Int}, false),
        (LK._signal_install!, Tuple{Vector{LK.sig_handler{T}}, Int, Int, Int}, false),
        (LK.initSignals!, Tuple{Type{T}}, false),
        # V9g-b — the bags: recorded terms (src/pl-rec.jl), findall/3's bag (src/pl-bag.jl), the
        # sorts and '$length'/2 (src/pl-list.jl), what bagof/3 and setof/3 call of pl-prims.c, the
        # list and functor unifiers (src/pl-fli.jl), the boot clauses (src/pl-ext.jl)
        (LK.compileTermToHeap, Tuple{LD, Int, UInt32}, false),
        # L1f f1a — the record as upstream's byte code (src/pl-rec.jl)
        (LK.compile_term_to_heap, Tuple{LD, LK.cell_agenda, LK.compile_info{T}}, false),
        (LK.addOpCode, Tuple{LK.compile_info{T}, UInt8}, false),
        (LK.addSizeInt, Tuple{LK.compile_info{T}, Int}, false),
        (LK.addInt64, Tuple{LK.compile_info{T}, Int64}, false),
        (LK.addWord, Tuple{LK.compile_info{T}, UInt64}, false),
        (LK.unvisit, Tuple{LD, LK.compile_info{T}}, true),
        (LK.restoreVars, Tuple{LD, LK.compile_info{T}}, true),
        (LK.copy_record, Tuple{LD, Int, LK.record{T}, LK.copy_info}, false),
        (LK._vword_at!, Tuple{LD, T, Int}, false),
        (LK._rec_put!, Tuple{LD, Int, Int, UInt64}, true),
        (LK.copyRecordToGlobal, Tuple{LD, Int, LK.record{T}}, false),
        # REC2 — the byte code's helpers that have no caller yet (src/pl-rec.jl), the ones that name the engine's type
        (LK.init_cycle, Tuple{LD}, true),
        (LK.addChars, Tuple{LK.compile_info{T}, Int, Vector{UInt8}}, false),
        (LK.addAtomValue, Tuple{LK.compile_info{T}, LK.atom}, false),
        (LK.discard_record_data, Tuple{LK.record_data{T}}, false),
        (LK.rec_error, Tuple{LD, LK.compile_info{T}}, false),
        (LK.initRecords, Tuple{GD}, false),
        (LK.cleanupRecords, Tuple{GD}, false),
        (LK.readSizeInt, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.unregister_atom_rec, Tuple{LD, T}, false),
        (LK.fetchAtom, Tuple{LD, Vector{UInt8}, LK.copy_info}, false),
        (LK.fetchAtomW, Tuple{LD, Vector{UInt8}, LK.copy_info}, false),
        (LK._fetched_atom!, Tuple{LD, UInt64, Vector{UInt8}}, false),
        # RECB — the rest of the byte code's helpers and the lists' freeing (src/pl-rec.jl)
        (LK.addFloat, Tuple{LK.compile_info{T}, Float64}, false),
        (LK.addAtom, Tuple{LD, LK.compile_info{T}, UInt64}, false),
        (LK.addFunctor, Tuple{LD, LK.compile_info{T}, UInt64}, false),
        (LK.freeRecord, Tuple{LD, LK.record{T}}, false),
        (LK.freeRecord, Tuple{GD, LK.record{T}}, false),
        (LK._register_record_atoms!, Tuple{LD, LK.record{T}}, false),
        # RECB4 — the write side of the external record (src/pl-rec.jl)
        (LK._add_external_value, Tuple{LK.compile_info{T}, T}, false),
        (LK._new_record_data, Tuple{Type{T}}, false),
        (LK.compile_external_record, Tuple{LD, Int, LK.record_data{T}}, false),
        (LK.PL_record_external, Tuple{LD, Int}, false),
        (LK._external_record_bytes, Tuple{LK.record_data{T}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for
            f in (LK.pl_fast_term_serialized2_va, LK.pl_fast_write2_va, LK.pl_fast_read2_va)
        ]...,
        # RECB4 — the read side of the external record (src/pl-rec.jl)
        (LK.PL_recorded_external, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK._fast_read_size!, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK._rec_value!, Tuple{LD, Int, Int, LK.copy_info, T}, false),
        (LK._rec_integer!, Tuple{LD, Int, Int, LK.copy_info, T}, false),
        (LK.current_bag, Tuple{LD}, true),
        (LK.add_findall_bag, Tuple{LD, Int, Int}, false),
        (
            LK.pl_nat_sort,
            Tuple{LD, Int, Int, Bool, LK.sort_order, Bool, Vector{Union{Int, T}}},
            false
        ),
        (LK.pl_nat_sort, Tuple{LD, Int, Int, Bool, LK.sort_order, Bool}, false),
        # sort/4 (audit D-0127 item 2): the key path, the key argument, the existence_error/3 raiser
        (LK.extract_key_cells, Tuple{LD, Int, Vector{Union{Int, T}}}, false),
        (LK.get_key_arg_ex, Tuple{LD, Int, Bool}, false),
        (LK.PL_existence_error3, Tuple{LD, T, Int, Int}, false),
        (LK.PL_existence_error3, Tuple{LD, T, Int, Int, String}, false),
        (LK.PL_existence_error3, Tuple{LD, T, Int, Int, String, Int}, false),
        (LK.PL_existence_error3, Tuple{LD, T, Int, Int, String, Int, String}, false),
        (LK.PL_not_implemented_proc, Tuple{LD, String, Int}, false),   # SMALL5 (pl-util.c notImplemented)
        # the sort family on cells (L1d step 9)
        (LK.skip_list_cells, Tuple{LD, Int}, false),
        (LK._is_list_word, Tuple{LD, UInt8, UInt64}, true),
        (
            LK._sort_compare,
            Tuple{LD, LK.List_Record_cells, Int, Int, LK.sort_order, Vector{Int}},
            false
        ),
        (LK.nat_sort, Tuple{LD, LK.List_Record_cells, Int, Bool, LK.sort_order}, false),
        # CHEAPROWS4: the default `culprit` and `err` (the forwarding methods) and the full signature
        (
            LK.nat_sort,
            Tuple{LD, LK.List_Record_cells, Int, Bool, LK.sort_order, Vector{Int}},
            false
        ),
        (
            LK.nat_sort,
            Tuple{
                LD, LK.List_Record_cells, Int, Bool, LK.sort_order, Vector{Int},
                Base.RefValue{Int}
            },
            false
        ),
        (
            LK.prolog_list_to_sort_list_cells,
            Tuple{LD, Int, Bool, Bool, Vector{Union{Int, T}}},
            false
        ),
        (LK.prolog_list_to_sort_list_cells, Tuple{LD, Int, Bool, Bool}, false),
        (LK.put_sort_list_cells, Tuple{LD, Int, LK.List_Record_cells, Int}, false),
        (LK.term_variables, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.PL_cons_list, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_unify_list, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_unify_nil, Tuple{LD, Int}, false),
        (LK.PL_skip_list, Tuple{LD, Int}, false),
        (LK.PL_skip_list, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_functor, Tuple{LD, Int, T, Int}, false),
        (LK.PL_unify_arg, Tuple{LD, Int, Int, Int}, false),
        # FLI-API group 1 (pl-fli.c): the pointer, functor, list-cell and argument API
        (LK.PL_put_bool, Tuple{LD, Int, Bool}, false),
        (LK.PL_put_functor, Tuple{LD, Int, UInt64}, false),
        (LK.PL_put_list, Tuple{LD, Int}, false),
        (LK.PL_get_uintptr, Tuple{LD, Int}, false),
        (LK.PL_get_pointer, Tuple{LD, Int}, false),
        (LK.PL_unify_int64_ex, Tuple{LD, Int, Int}, false),
        # FLI-API group 2 (pl-fli.c): atoms and functors
        (LK.PL_new_atom, Tuple{LD, Vector{UInt8}}, false),
        (LK.PL_new_atom_mbchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_new_functor_sz, Tuple{LD, T, Int}, false),
        (LK.PL_new_functor, Tuple{LD, T, Int}, false),
        (LK.PL_functor_arity, Tuple{LD, UInt64}, false),
        (LK.PL_atom_chars, Tuple{LD, T}, false),
        (LK.PL_atom_nchars, Tuple{LD, T}, false),
        (LK.PL_atom_wchars, Tuple{LD, T}, false),
        (LK.PL_atom_mbchars, Tuple{LD, T, UInt32}, false),
        (LK.PL_get_atom_chars, Tuple{LD, Int}, false),
        # FLI-API group E1 (pl-fli.c): putting and unifying text
        (LK.PL_put_atom_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_put_string_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_put_list_codes, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_put_list_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_unify_atom_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_unify_string_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_unify_list_codes, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_unify_list_chars, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.PL_put_atom_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_put_string_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_put_list_ncodes, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_put_list_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_unify_atom_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_unify_string_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_unify_list_ncodes, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_unify_list_nchars, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.PL_put_chars, Tuple{LD, Int, Int, Int, Vector{UInt8}}, false),
        # FLI-API group E2 (pl-fli.c): getting text, the cvt_i family, the code-to-atom cache
        (LK.PL_cvt_encoding, Tuple{}, false),
        (LK.PL_cvt_set_encoding, Tuple{UInt32}, false),
        (LK.PL_get_nchars, Tuple{LD, Int, UInt32}, false),
        (LK.PL_get_chars, Tuple{LD, Int, UInt32}, false),
        (LK.uncachedCodeToAtom, Tuple{Type{T}, Int}, false),
        (LK.cleanupCodeToAtom, Tuple{}, false),
        # FLI-API group 3 (pl-fli.c): modules and predicates
        # FLI-API group D (pl-fli.c): the wide-atom blob type's hooks, the text of atoms, strings and values
        (LK.blob_write_usc_atom, Tuple{String, LK.write_options{T}}, false),
        (LK.initUCSAtoms, Tuple{LK.atoms_t}, false),
        (LK.isUCSAtom, Tuple{LK.atom}, false),
        (LK.get_atom_ptr_text, Tuple{LK.atom}, false),
        (LK.get_atom_text, Tuple{LK.atoms_t, UInt64}, false),
        (LK.get_string_text, Tuple{T}, false),
        (LK.is_text_value, Tuple{Int, UInt32}, true),
        (LK.get_value_text, Tuple{LD, Int, UInt32, UInt32}, false),
        (LK.PL_get_text_as_atom, Tuple{LD, Int, UInt32}, false),
        # FLI-API group F (pl-fli.c): the tagged-list term builder, atomic words, the term type
        (LK._PL_get_atomic, Tuple{LD, Int}, false),
        (LK.PL_term_type, Tuple{LD, Int}, false),
        (LK.PL_unify_output, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_termv, Tuple{GD, LD, Int, Vector{Any}}, false),
        (LK.PL_unify_termv, Tuple{GD, LD, Int, Tuple}, false),
        # FLI-API group G (pl-fli.c): blobs
        (LK._fli_ucs_canonical, Tuple{Vector{UInt8}, Int}, false),
        (LK._fli_blob_symbol!, Tuple{LD, UInt64}, false),
        (LK.PL_get_blob, Tuple{LD, Int}, false),
        # FLI-API group I (pl-fli.c): throwing, warnings and fatal errors
        (LK.PL_throw, Tuple{LD, Int}, false),
        (LK.PL_rethrow, Tuple{LD}, false),
        (LK._fli_stream_text, Tuple{Union{Nothing, LK.IOSTREAM}, String}, false),
        (LK.PL_warning, Tuple{GD, LD, String}, false),
        (LK.PL_fatal_error, Tuple{GD, LD, String}, false),
        # FLI-API group K (pl-fli.c): the state, the queries, the version (PL_action is varargs: no entry, as PL_unify_term)
        (LK.SP_set_state, Tuple{LD, Int}, false),
        (LK.SP_get_state, Tuple{LD}, false),
        (LK._fli_sfputs, Tuple{Union{Nothing, LK.IOSTREAM}, String}, false),
        (LK.PL_query, Tuple{GD, LD, Int}, false),
        (LK.PL_version_info, Tuple{Int}, false),
        (LK.PL_get_size_ex, Tuple{LD, Int}, false),
        (LK.PL_get_size_ex, Tuple{LD, Int, Type{UInt64}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_new_findall_bag0_va, LK.pl_add_findall_bag1_va,
                LK.pl_add_findall_bag2_va, LK.pl_collect_findall_bag2_va,
                LK.pl_destroy_findall_bag0_va, LK.pl_is_list1_va, LK.pl_dlength2_va,
                LK.pl_sort2_va, LK.pl_msort2_va, LK.pl_keysort2_va, LK.pl_sort4_va,
                LK.pl_ground1_va,
                LK.pl_add_import_module3_va, LK.pl_delete_import_module2_va,       # MOD1
                LK.pl_set_module1_va, LK.pl_module_property2_va,
                LK.pl_current_source_module1_va,
                LK.pl_set_source_module1_va, LK.pl_current_typein_module1_va,
                LK.pl_set_typein_module1_va,
                LK.pl_acyclic_term1_va, LK.pl_cyclic_term1_va, LK.pl_functor3_va,
                LK.pl_numbervars4_va, LK.pl_term_variables2_va,
                LK.pl_term_variables3_va, LK.pl_term_attvar_variables2_va,
                LK.pl_term_attvars2_va,
                LK.pl_deterministic1_va,
                LK.pl_free_variable_set3_va, LK.pl_skip_list3_va, LK.pl_univ2_va,
                LK.pl_arg3_va, LK.pl_compound_name_arity3_va,                       # P1
                LK.pl_compound_name_arguments3_va, LK.pl_subsumes_term2_va,
                LK.pl_factorize_term3_va, LK.pl_term_size3_va, LK.pl_term_singletons2_va,
                LK.pl_term_multitons2_va, LK.pl_is_most_general_term1_va,
                LK.pl_nonground2_va, LK.pl_functor4_va, LK.pl_filled_array4_va,     # PRIMS-C
                LK.pl_var_number2_va, LK.pl_term_id2_va,     # CLA-PRIMS (its pl_unbind_template1_va is REPLAY-EASY's, below)
                LK.pl_unbind_template1_va, LK.pl_is_char_code1_va, LK.pl_is_char1_va,
                LK.pl_is_code_list2_va, LK.pl_is_char_list2_va, LK.pl_collation_key2_va
            )
        ]...,
        (LK.match_functor_type, Tuple{LD, Int, LK.word, T}, false),
        (LK.is_code, Tuple{LD, UInt8, LK.word}, false),
        (LK.is_char, Tuple{LD, UInt8, LK.word}, false),
        (LK.is_text_list, Tuple{LD, Int, Int, Bool}, false),
        (LK.initVM, Tuple{PR}, false),
        (LK.PL_open_query, Tuple{GD, LD, Nothing, UInt32, PR, Int}, false),
        (LK.PL_open_query, Tuple{GD, LD, MOD, UInt32, PR, Int}, false),
        (LK.discard_query, Tuple{LD, Int}, false),
        (LK.restore_after_query, Tuple{LD, Int}, false),
        (LK._end_query, Tuple{LD, Int, Bool}, false),
        (LK.PL_cut_query, Tuple{LD, Int}, false),
        (LK.PL_close_query, Tuple{LD, Int}, false),
        (LK.PL_exception, Tuple{LD, Int}, false), (LK.PL_current_query, Tuple{LD}, true),
        (LK.PL_can_yield, Tuple{LD}, false),
        (LK.PL_yielded, Tuple{LD, Int}, false),
        (LK.PL_query_engine, Tuple{LD, Int}, true),
        (LK.PL_set_query_data, Tuple{LD, Int, Int, Ptr{Cvoid}}, false),
        (LK.PL_query_data, Tuple{LD, Int, Int}, false),
        (LK.uncachableException, Tuple{LD, Int}, false),
        (LK.resourceException, Tuple{LD, Int}, false),
        (LK.PL_next_solution, Tuple{GD, LD, Int}, false),
        (LK._next_solution_barrier, Tuple{GD, LD, Int, Bool}, false),
        (LK.PL_next_solution_guarded, Tuple{GD, LD, Int, Bool}, false),
        (LK._abandon_query, Tuple{LD, Int}, false),
        (LK._check_foreign_environment, Tuple{LD, String}, false),
        (LK.PL_raise_exception, Tuple{LD, Int}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, T, T}, false),
        (
            LK.PL_error,
            Tuple{
                LD, LK.PL_error_code, Tuple{UInt8, LK.word, Int}, Tuple{UInt8, LK.word, Int}
            },
            false
        ),   # f3b-4
        # f3b-4 — error and message terms on the cells (src/pl-error.jl, pl-fli.jl, pl-prims.jl)
        (LK._err_functor, Tuple{LD, Symbol, Int}, false),
        (LK._err_atom, Tuple{LD, T}, false),
        (LK._err_int, Tuple{LD, Int}, false),
        (LK._message_term, Tuple{LD, Symbol, Int, Int}, false),
        (LK._message_term, Tuple{LD, Symbol, Int, Int, Int, Int}, false),
        (LK.PL_put_variable, Tuple{LD, Int}, false),
        (LK.PL_get_functor, Tuple{LD, Int}, false),            # f3b-5a
        (LK._unify_const_loc, Tuple{LD, Int, T}, false),                        # f3b-5b
        (LK._argp_unify_const, Tuple{LD, LK.argp_t{T}, T}, false),              # f3b-5b
        (LK.PL_get_intptr, Tuple{LD, Int}, false),             # f3b-5a
        (LK.PL_put_atom, Tuple{LD, Int, T}, false),
        (LK.PL_put_nil, Tuple{LD, Int}, false),
        (LK.PL_put_int64, Tuple{LD, Int, Int}, false),
        (LK.PL_put_integer, Tuple{LD, Int, Int}, false),
        (LK._PL_put_number, Tuple{LD, Int, LK.number}, false),
        (LK.PL_cons_functor, Tuple{LD, Int, LK.word, Int}, false),
        (LK.PL_cons_functor, Tuple{LD, Int, LK.word, Int, Int}, false),
        (LK.PL_cons_functor, Tuple{LD, Int, LK.word, Int, Int, Int}, false),
        (LK.PL_cons_functor, Tuple{LD, Int, LK.word, Int, Int, Int, Int}, false),
        (LK.cons_functorv, Tuple{LD, Int, LK.word, NTuple{0, Int}}, false),
        (LK.cons_functorv, Tuple{LD, Int, LK.word, NTuple{1, Int}}, false),
        (LK.cons_functorv, Tuple{LD, Int, LK.word, NTuple{2, Int}}, false),
        (LK.cons_functorv, Tuple{LD, Int, LK.word, NTuple{3, Int}}, false),
        (LK.cons_functorv, Tuple{LD, Int, LK.word, NTuple{4, Int}}, false),
        (LK.pushWordAsTermRef, Tuple{LD, Tuple{UInt8, LK.word, Int}}, false),
        (LK.popTermRef, Tuple{LD}, false),
        (
            LK.failed_unify_with_occurs_check_cells,
            Tuple{
                LD,
                Tuple{UInt8, LK.word, Int},
                Tuple{UInt8, LK.word, Int},
                LK.occurs_check_t
            },
            false
        ),
        # V5a2 — the built-in call path (src/pl-ext.jl, pl-trace.jl, pl-error.jl, pl-fli.jl,
        # pl-supervisor.jl, pl-wam.jl, pl-prims.jl, pl-variant.jl), over DefaultTerm only, as V4a's
        (LK.PL_error, Tuple{LD, LK.PL_error_code}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, T, Int}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, String, Int}, false),
        (LK._PL_error_open, Tuple{LD}, false),
        (LK._PL_error_close!, Tuple{LD, Union{Nothing, D}, Int, Int, Int, Int}, false),
        (LK.PL_type_error, Tuple{LD, String, Int}, false),
        (LK.PL_domain_error, Tuple{LD, String, Int}, false),
        (LK.PL_resource_error, Tuple{LD, String}, false),   # group F (D-0123): enterPortray
        # SURGE-S18 (pl-error.c, pl-util.c)
        (LK.PL_instantiation_error, Tuple{LD, Int}, false),
        (LK.PL_uninstantiation_error, Tuple{LD, Int}, false),
        (LK.PL_no_memory, Tuple{LD}, false),
        (LK.put_name_arity, Tuple{LD, Int, Tuple{T, Int}}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, Tuple{String, Int}}, false),
        (LK.notImplemented, Tuple{LD, String, Int}, false),
        (LK.fits_size, Tuple{Int64}, true),
        (LK.PL_is_variable, Tuple{LD, Int}, false),   # L1c: the cold export (words: L1d/L1e)
        (LK.PL_unify, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_atomic, Tuple{LD, Int, T}, false),
        (LK.PL_unify_atom, Tuple{LD, Int, T}, false),
        (LK.PL_unify_integer, Tuple{LD, Int, Int}, false),
        (LK.PL_put_intptr, Tuple{LD, Int, Int}, false),
        (LK.PL_compare, Tuple{LD, Int, Int}, false),
        (LK.PL_clear_exception, Tuple{LD}, false),
        (LK.PL_clear_foreign_exception, Tuple{LD, Int}, false),
        (LK.vmi_fopen, Tuple{LD, Int, D}, true),
        (LK.error_foreign_return_code, Tuple{LD, UInt}, false),
        (LK.createForeignSupervisor!, Tuple{D, Int}, false),
        (LK.supervisorLength, Tuple{GD, LK.PL_code_data, Vector{LK.code}}, false),
        (LK.skipWrapperPrefix, Tuple{GD, Vector{LK.code}}, false),
        (LK.skipWrapperPrefix, Tuple{GD, Vector{LK.code}, Int}, false),
        (LK.builtin_pred_flags, Tuple{UInt8, UInt64}, true),
        (LK.registerBuiltins!, Tuple{GD, Vector{Tuple{String, Int, UInt8}}, Int}, false),
        (LK.initBuildIns!, Tuple{GD}, false),
        (LK.setBuiltinPredicateProperties!, Tuple{GD}, false),
        (LK.pl_true, Tuple{LD}, true), (LK.pl_fail, Tuple{LD}, true),   # V9f: true/0, fail/0, $fail/0
        (LK._fcall_va, Tuple{Int, LD, Int, Int, LK.foreign_context{T}}, false),
        (LK._fcall_det, Tuple{Int, LD, Int}, false),
        (LK._fcall_ndet, Tuple{Int, LD, Int, LK.foreign_context{T}}, false),   # NF4
        (LK.pl_repeat, Tuple{LD, LK.foreign_context{T}}, true),               # NF4: repeat/0
        (LK.MODULE_system, Tuple{GD}, true),
        (LK.PL_unify_frame, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_choice, Tuple{LD, Int, Int}, false),
        (LK.put_frame_goal, Tuple{LD, Int, Int}, false),     # SSU2: the matching-rule error's goal
        (LK.pl_prolog_current_frame, Tuple{LD, Int}, false),
        (LK.PL_get_frame, Tuple{LD, Int}, false),            # DBG1: prolog_frame_attribute/3 and its helpers
        (LK.is_meta_call, Tuple{LD, Int}, false),
        (LK.isDebugFrame, Tuple{LD, Int, Int}, false),
        (LK.findQuery, Tuple{LD, Int}, false),
        (LK.hasAlternativesFrame, Tuple{LD, Int}, false),
        (LK.alternativeFrame, Tuple{LD, Int}, false),
        (LK.clear_frame_vars, Tuple{LD, Int}, false),
        (LK.prolog_frame_attribute, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_put_choice, Tuple{LD, Int, Int}, false),      # THR-A7: prolog_choice_attribute/3 and its helpers
        (LK.valid_choice, Tuple{LD, Int}, false),
        (LK._choice_at, Tuple{LD, Int}, false),
        (LK.PL_get_choice, Tuple{LD, Int}, false),
        (LK.in_clause_jump, Tuple{LD, Int}, false),
        (LK.choice_type_atom, Tuple{LD, Int}, false),
        (LK.prolog_choice_attribute, Tuple{LD, Int, Int, Int}, false),
        (LK.have_space_for_debugging, Tuple{LD}, false),
        (LK.trace_if_space, Tuple{LD}, false),
        (LK._grow_width, Tuple{Int, String}, false),         # THR-A9: the help text's widths over main's Ref{Cint} set_max_len
        (LK.pl_trace, Tuple{LD}, false),                     # THR-A9: the port masks, trace/0 and friends, the port terms, the help texts
        (LK.pl_notrace, Tuple{LD}, false),
        (LK.pl_tracing, Tuple{LD}, false),
        (LK.pl_leash, Tuple{LD, Int, Int}, false),
        (LK.pl_visible, Tuple{LD, Int, Int}, false),
        (LK.pl_debuglevel, Tuple{LD, Int, Int}, false),
        (LK.portPrompt, Tuple{Int}, false),
        (LK.clear_skip, Tuple{LD, Int, Int, Int}, false),
        (LK.put_frame_port, Tuple{LD, Int, Int, Int, Union{Nothing, LK.Code{T}}}, false),
        (
            LK.put_frame_message,
            Tuple{LD, Int, Int, Int, Union{Nothing, LK.Code{T}}, Int},
            false
        ),
        (LK._help_trace_text, Tuple{}, false),
        (LK.helpTrace, Tuple{LD}, false),
        (LK.helpInterrupt, Tuple{LD}, false),
        (LK.PL_get_context, Tuple{LD, LK.pl_context_t{T}, Int}, false),
        (LK.PL_step_context, Tuple{LD, LK.pl_context_t{T}}, false),
        (LK.frameAtLevel, Tuple{LD, Int, Int, Bool}, false),
        (LK.PL_describe_context, Tuple{LD, LK.pl_context_t{T}, Int}, false),   # LB7: the printing of a backtrace (pl-trace.c)
        (
            LK.writeFrameGoal,
            Tuple{LD, LK.IOSTREAM, Int, Int, Union{Nothing, LK.Code{T}}, Int},
            false
        ),
        # TRACE1A: the callees of the tracer's action switch (pl-trace.c)
        (LK.exitFromDebugger, Tuple{LD, String, Int}, false),
        (LK.setPrintOptions, Tuple{LD, Union{Int, Symbol}}, false),
        (LK.alternatives, Tuple{LD, Int}, false),
        (LK.messageToString, Tuple{LD, Int}, false),
        (LK.exceptionDetails, Tuple{LD}, false),
        (LK.listGoal, Tuple{LD, Int}, false),
        (LK.saveGoal, Tuple{LD, Int, Int, Bool}, false),
        # TRACE1B: the `/` search of the tracer (pl-trace.c)
        (LK.canUnifyTermWithGoal, Tuple{LD, Int}, false),
        (LK.keep_searching, Tuple{LD, Int, Int}, false),
        (LK.setupFind, Tuple{LD, String}, false),
        # TRACE1C: the tracer's action switch (pl-trace.c)
        (LK._cmd_at, Tuple{Vector{UInt8}, Int}, false),
        (LK._trace_strtol, Tuple{Vector{UInt8}, Int}, false),
        (LK._trace_feedback, Tuple{LK.IOSTREAM, Bool, Bool, String}, false),
        (LK._trace_warn, Tuple{LD, LK.IOSTREAM, Bool, String}, false),
        (LK.traceAction, Tuple{LD, String, Int, Int, Int, Bool}, false),
        (LK._trace_atom_is, Tuple{LD, T, Symbol}, false),
        (LK.process_trace_action, Tuple{LD, Int, Int, Int, Base.RefValue{Bool}}, false),
        (LK.traceInterception, Tuple{LD, Int, Int, Int, Union{Nothing, LK.Code{T}}}, false),
        (LK.tracePort, Tuple{LD, Int, Int, Int, Union{Nothing, LK.Code{T}}}, false),
        # TRACE1D: the interrupt handler (pl-trace.c) and the terminal reset it calls (pl-os.c)
        (LK._tty_or_nothing, Tuple{Union{Nothing, LK.IOSTREAM}}, false),
        (LK.interruptHandler, Tuple{LD, Int}, false),
        (LK.PL_interrupt, Tuple{LD, Int}, false),
        (LK.pl_prolog_interrupt0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.ResetStdin, Tuple{LD}, false),
        (LK.ResetTty, Tuple{LD}, false),
        (LK.writeContextFrame, Tuple{LD, LK.IOSTREAM, LK.pl_context_t{T}, Int}, false),
        (LK.save_context, Tuple{LD, LK.pl_context_t{T}, LK.context_refs}, false),
        (LK.restore_context, Tuple{LD, LK.pl_context_t{T}, LK.context_refs}, false),
        (
            LK.writeContextFrameSafe,
            Tuple{LD, LK.IOSTREAM, LK.pl_context_t{T}, LK.pl_context_t{T}, Int},
            false
        ),
        (LK._PL_backtrace, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.PL_backtrace, Tuple{LD, Int, Int}, false),
        (LK.PL_backtrace_string, Tuple{LD, Int, Int}, false),
        (LK._copy_context!, Tuple{LK.pl_context_t{T}, LK.pl_context_t{T}}, false),
        (LK._show_frame, Tuple{LD, Int, Int}, false),
        (LK._snprintf_cut, Tuple{Int, String}, false),
        (LK._frame_attribute_unknown, Tuple{LD, Int}, false),
        (LK.can_unify_cells, Tuple{LD, Int, Int, Int}, false),   # L1e e4 (\\=)
        (LK.unifiable_occurs_check_cells, Tuple{LD, Int, Int}, false),   # L1e e4 (unifiable/3)
        (LK.unify_all_trail_ptrs_cells, Tuple{LD, Int, Int}, false),
        (LK._unifiable_single!, Tuple{LD, Int, Int, Int}, false),
        (LK.unifiable_cells, Tuple{LD, Int, Int, Int}, false),
        (LK._unifiable_restore_wakeup_cell!, Tuple{LD}, false),   # an attvar binding undone (AV3)
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_unify2_va, LK.pl_not_unify2_va, LK.pl_unify_with_occurs_check2_va,
                LK.pl_equal2_va, LK.pl_same_term2_va, LK.pl_compare3_va,
                LK.pl_partial_compare3_va,
                LK.pl_can_compare2_va,
                LK.pl_std_lt2_va, LK.pl_std_leq2_va, LK.pl_std_gt2_va, LK.pl_std_geq2_va,   # (L1d-1)
                LK.pl_unifiable3_va, LK.pl_throw1_va,
                LK.pl_variant2_va, LK.pl_not_variant2_va, LK.pl_prolog_current_choice1_va,
                LK.pl_prolog_frame_attribute3_va,                                    # DBG1
                LK.pl_prolog_choice_attribute3_va,                                   # THR-A7
                LK.pl_copy_term2_va, LK.pl_copy_term_nat2_va, LK.pl_duplicate_term2_va,
                LK.pl_fast_record2_va, LK.pl_fast_recorded2_va,                             # (FAST-RECORD)
                LK.pl_copy_term4_va, LK.pl_copy_term_nat4_va, LK.pl_size_abstract_term3_va,   # PRIMS-B2
                # V6b: the type checks and \\== (src/pl-prims.jl)
                LK.pl_nonvar1_va, LK.pl_var1_va, LK.pl_integer1_va, LK.pl_float1_va,
                LK.pl_rational1_va, LK.pl_string1_va, LK.pl_number1_va, LK.pl_atom1_va,
                LK.pl_atomic1_va, LK.pl_compound1_va, LK.pl_callable1_va,
                LK.pl_nonequal2_va,
                LK.pl_blob2_va,
                # ATOM-API — pl-atom.c's blob_type_property/2, set_blob_type/2, current_atom/1,
                # blob_released/1, '$complete_atom'/3 (src/pl-fli.jl)
                LK.pl_blob_type_property2_va, LK.pl_set_blob_type2_va,
                LK.pl_current_atom1_va,
                LK.pl_blob_released1_va, LK.pl_complete_atom3_va,
                LK.pl_atom_completions2_va                                     # LEFTROWS10 (not registered)
            )
        ]...,
        # ATOM-API — the workers of those predicates and the refusals of the atom reference API (src/pl-fli.jl)
        (LK.current_blob, Tuple{LD, Int64, Nothing, Int64, Int64}, false),
        (LK.extend_alternatives, Tuple{LD, LK.PL_chars_t}, false),             # LEFTROWS10 ($atom_completions/2)
        (LK.atom_generator, Tuple{LD, LK.PL_chars_t, Bool, Base.RefValue{Int}}, false),    # ATOMGAP1
        (LK.PL_atom_generator, Tuple{LD, Vector{UInt8}, Bool, Base.RefValue{Int}}, false),   # ATOMGAP1
        (
            LK.PL_atom_generator_w,
            Tuple{LD, Vector{UInt32}, Int, Bool, Base.RefValue{Int}},
            false
        ),   # ATOMGAP1
        (LK.blob_type_from_name, Tuple{LD, Int64}, false),
        (LK.unify_blob_property, Tuple{LD, Int64, LK.blob_registration, Int64}, false),
        (LK.PL_register_atom, Tuple{LD, T}, false),
        (LK.PL_unregister_atom, Tuple{LD, T}, false),
        (LK.PL_unregister_atom, Tuple{LK.atoms_t, LK.word, LD}, false), # S13AGCR2
        (LK.unregister_atom, Tuple{LK.atoms_t, LK.atom, LD}, false),   # S13AGC1
        (LK._PL_debug_register_atom, Tuple{LD, T, String, Int64, String}, false),
        (LK._PL_debug_unregister_atom, Tuple{LD, T, String, Int64, String}, false),
        # (L1c: they may reach the cold export on a compound — words at L1e, the FLI over cells)
        # (PL_is_blob is new with BLOB and allocates its String result: marked allocating, but NOT in
        # L1C_ALLOC_EXEMPT — that ratchet lists only what was allocation-free before L1c)
        [
            (f, Tuple{LD, Int}, false) for f in (
                LK.PL_is_integer, LK.PL_is_float, LK.PL_is_rational, LK.PL_is_compound,
                LK.PL_is_callable, LK.PL_is_string, LK.PL_is_atom, LK.PL_is_atomic,
                LK.PL_is_number, LK.PL_is_blob, LK._isInteger_p, LK._isFloat_p,
                LK._isRational_p, LK._isTerm_p, LK._isCallable_p, LK._isString_p
            )
        ]...,
        # V5b — the exception path's entries (src/pl-error.jl, pl-fli.jl, pl-modul.jl), over
        # DefaultTerm only, as V4a's: the undefined procedure's error and the exception classes
        (LK.PL_error, Tuple{LD, LK.PL_error_code, D, Union{Nothing, D}}, false),
        (LK._hasFunctor, Tuple{T, T, Int}, true),
        (LK.classify_exception_cells, Tuple{LD, UInt8, UInt64}, false),   # e5b
        (LK.classify_exception, Tuple{LD, Int}, false),
        (LK.getUnknownModule, Tuple{GD, MOD}, true),
        # V6c — arithmetic (src/pl-gmp.jl, pl-arith.jl, pl-error.jl), over DefaultTerm only, as V4a's:
        # its big results raise (the interim for Q-AR1), folded at compile time (`_holds_payload`)
        [
            (f, Tuple{T, LK.number}, false) for f in (
                LK.get_rational, LK.get_number, LK.get_bigint, LK.get_rational_no_int
            )
        ]...,
        (LK.put_mpz, Tuple{Type{T}, BigInt}, false),
        (LK._put_big, Tuple{Type{T}, BigInt}, false),
        (LK._put_big, Tuple{Type{T}, Rational{BigInt}}, false),
        (LK.put_number, Tuple{Type{T}, LK.number}, false),
        (LK.get_int64, Tuple{T}, false),
        (LK.put_int64, Tuple{Type{T}, Int64}, false),
        (LK.put_uint64, Tuple{Type{T}, UInt64}, false),
        (LK.PL_put_number, Tuple{LD, Int, LK.number}, false),
        (LK.PL_get_mpz, Tuple{LD, Int}, false),
        (LK.PL_get_mpq, Tuple{LD, Int}, false),
        (LK.PL_unify_mpz, Tuple{LD, Int, BigInt}, false),
        (LK.PL_unify_mpq, Tuple{LD, Int, Rational{BigInt}}, false),
        (LK.PL_unify_number, Tuple{LD, Int, LK.number}, false),
        (LK._unify_number_term, Tuple{LD, T, LK.number}, false),
        (LK.promoteToMPZNumber, Tuple{LK.number}, false),
        (LK.promoteToMPQNumber, Tuple{LD, LK.number}, false),
        (LK.promoteToFloatNumber, Tuple{LD, LK.number}, false),
        (LK.promoteNumber, Tuple{LD, LK.number, LK.numtype}, false),
        (LK.make_same_type_numbers, Tuple{LD, LK.number, LK.number}, false),
        (LK.same_type_numbers, Tuple{LD, LK.number, LK.number}, false),
        (LK._mpz_get_d, Tuple{BigInt}, false), (LK._mpz_tstbit, Tuple{BigInt, Int}, false),
        (LK._sa_minus_scan1, Tuple{BigInt, Int}, false),
        (LK.mpz_to_double, Tuple{BigInt}, false),
        (LK.mpz_wsize, Tuple{BigInt}, false),                    # ARITH2: pl-gmp.c rows
        (LK.mp_on_stack, Tuple{Int, Int}, false),
        (LK.strnlen, Tuple{Vector{UInt8}, Int}, false),
        (LK.__GSHandlerCheck, Tuple{}, true),
        (LK.mpz_fdiv, Tuple{BigInt, BigInt}, false),
        (LK.mpq_to_double, Tuple{Rational{BigInt}}, false),
        (LK.cmpFloatNumbers, Tuple{LK.number, LK.number}, false),
        (LK.cmpNumbers, Tuple{LD, LK.number, LK.number}, false),
        (LK._holds_payload, Tuple{Type{T}, Type{BigInt}}, true),
        (LK._number_alloc!, Tuple{LD}, false), (LK._number_free!, Tuple{LD, Int}, true),
        (LK.argvArithStack, Tuple{LD, Int}, false),
        (LK.cpNumber, Tuple{LK.number, LK.number}, true),
        (LK.freeArithLocalData, Tuple{LD}, false),               # LEFTROWS6: pl-arith.c rows
        (LK.clearInteger, Tuple{LK.number}, false),
        (LK.nan15, Tuple{LD}, false),                           # ARITH2: pl-arith.c nan15
        (LK.mpz_set_num, Tuple{LK.number}, false),
        (LK.c_signbit, Tuple{Float64}, true),
        (LK.c_copysign, Tuple{Float64, Float64}, true),
        (LK.moveNumber, Tuple{LK.number, LK.number}, true),
        (LK.check_float, Tuple{LD, LK.number}, false),
        (LK.check_mpq, Tuple{LD, LK.number}, false),               # AR1-D: its error path raises the tripwire
        # AR1-PORT: the result size check against max_integer_size (pl-gmp.c gmp_check_size, gmp_too_big): their error paths raise
        (LK.gmp_too_big, Tuple{LD, LK.gmp_tb}, false),
        (LK._mpz_limbs, Tuple{BigInt}, false),
        (LK.gmp_check_size, Tuple{LD, UInt64}, false),
        (LK.gmp_check_number, Tuple{LD, LK.number}, false),
        (LK._ar_operand_limbs, Tuple{LK.number}, false),
        (LK._ar_gmp_alloc_limbs, Tuple{Symbol, LK.number, LK.number}, false),
        (LK._ar_call2_dispatch, Tuple{LD, Int, LK.number, LK.number, LK.number}, false),
        (LK._ar_call1_dispatch, Tuple{LD, Int, LK.number, LK.number}, false),
        # L1f f2: its error path raises the global overflow (int_too_big builds the ball), as check_float's
        (LK.check_int_bits, Tuple{LD, UInt64}, false),
        # V8 — the integer size checks (GMP aborts where upstream does not check), A_ADD_FC's slow
        # path, the shifts and ERR_AR_TYPE
        (LK.int_too_big, Tuple{LD}, false),
        (LK.int_bits_ok, Tuple{LD, UInt64}, true),
        (LK.maxBigIntSize, Tuple{LD}, true),
        (LK.ar_add_si, Tuple{LD, LK.number, Int64}, false),
        (LK.double_in_int64_range, Tuple{Float64}, true),
        (LK.toIntegerNumber, Tuple{LD, LK.number, Int}, false),
        (LK.ar_sign_i, Tuple{LK.number}, true),
        (LK._succ_body, Tuple{LD, Int, Int, LK.number, LK.number, LK.number}, false),
        (LK.var_or_integer, Tuple{LD, Int, LK.number, Int, Int}, false),
        (LK.get_mpz, Tuple{LD, Int, LK.number}, false),
        (LK.shift_to_far, Tuple{LD, LK.number, LK.number, Int}, false),
        (LK.MSB64, Tuple{Int64}, true),
        (LK.ar_shift, Tuple{LD, LK.number, LK.number, LK.number, Int}, false),
        [
            (f, Tuple{LD, LK.number, LK.number, LK.number}, false) for
            f in (LK.ar_shift_left, LK.ar_shift_right)
        ]...,
        (
            LK.PL_error,
            Tuple{LD, String, Int, String, LK.PL_error_code, T, LK.number},
            false
        ),
        (LK.promoteIntNumber, Tuple{LK.number}, false),
        [
            (f, Tuple{LD, LK.number, LK.number, LK.number}, false) for
            f in (LK.pl_ar_add, LK.ar_minus, LK.ar_mul)
        ]...,
        (LK.mul64, Tuple{Int64, Int64}, true),
        (LK.ar_u_minus, Tuple{LD, LK.number, LK.number}, false),
        (LK.ar_u_plus, Tuple{LK.number, LK.number}, true),
        # arith-a (arith_funcs_design.md §2): division, sign and order, integer, bitwise, rounding
        (LK.sign_f, Tuple{Float64}, true),
        (LK.check_zero_div, Tuple{LD, Int, LK.number, String, Int}, false),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code}, false),
        (LK.mod_int64, Tuple{Int64, Int64}, true),
        (LK.i64_gcd, Tuple{Int64, Int64}, true),
        (LK.is_min_zero, Tuple{LK.number}, true),
        (LK.ar_signbit, Tuple{LK.number}, false),
        (LK.ar_sign, Tuple{LK.number, LK.number}, false),
        (LK.ar_copysign, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK.ar_rdiv_mpz, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK.ar_abs, Tuple{LK.number, LK.number}, false),
        (LK.ar_integer, Tuple{LK.number, LK.number}, false),
        (LK.same_positive_ints, Tuple{LD, String, LK.number, LK.number}, false),
        (LK.mustBePositive, Tuple{LD, String, Int, LK.number}, false),
        [
            (f, Tuple{LD, LK.number, LK.number, LK.number}, false) for f in (
                LK.ar_divide, LK.ar_mod, LK.ar_rem, LK.ar_tdiv, LK.ar_div, LK.ar_max,
                LK.ar_min,
                LK.ar_gcd, LK.ar_disjunct, LK.ar_conjunct, LK.ar_xor
            )
        ]...,
        [
            (f, Tuple{LD, LK.number, LK.number}, false) for f in (
                LK.ar_negation, LK.ar_msb, LK.ar_float, LK.ar_floor, LK.ar_ceil,
                LK.ar_float_fractional_part, LK.ar_float_integer_part, LK.ar_truncate
            )
        ]...,
        # arith-b: the float functions, ** and ^ with their branches, random/1
        [
            (f, Tuple{LD, LK.number, LK.number}, false) for f in (
                LK.ar_sin, LK.ar_cos, LK.ar_tan, LK.ar_atan, LK.ar_exp, LK.ar_sqrt,
                LK.ar_asin,
                LK.ar_acos, LK.ar_log, LK.ar_random
            )
        ]...,
        (LK.ar_atan2, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK.ar_pow, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK.bn_pow_ui, Tuple{LD, BigInt, UInt64}, false),
        (LK.get_int_exponent, Tuple{LD, LK.number}, false),
        (LK._ar_pow_doreal_mpq, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK._ar_pow_maybe_real_mpq, Tuple{LD, LK.number, LK.number, LK.number}, false),
        (LK._ar_pow_doreal, Tuple{LD, LK.number, LK.number, Int, LK.number}, false),
        (LK._ar_pow_mpq_int, Tuple{LD, LK.number, UInt64, Int, LK.number}, false),
        # arith-c: rationals, the order of reals, bits, the remaining float functions, powm/3
        [
            (f, Tuple{LD, LK.number, LK.number}, false) for f in (
                LK.ar_sinh, LK.ar_cosh, LK.ar_tanh, LK.ar_asinh, LK.ar_acosh, LK.ar_atanh,
                LK.ar_erf, LK.ar_erfc, LK.ar_log10, LK.ar_lgamma, LK.ar_rational,
                LK.ar_numerator, LK.ar_denominator, LK.ar_rationalize, LK.ar_lsb,
                LK.ar_popcount
            )
        ]...,
        [
            (f, Tuple{LD, LK.number, LK.number, LK.number}, false) for
            f in (
                LK.ar_nexttoward, LK.ar_rdiv, LK.ar_cmpr, LK.ar_lcm, LK.ar_getbit,
                LK.ar_roundtoward
            )
        ]...,
        (LK.ar_powm, Tuple{LD, LK.number, LK.number, LK.number, LK.number}, false),
        (LK.ar_random_float, Tuple{LD, LK.number}, false),
        (LK.notLessThanZero, Tuple{LD, String, Int, LK.number}, false),
        (LK.isCurrentArithFunction, Tuple{Type{T}, UInt64, Int}, false),
        (LK._ar_call2, Tuple{LD, Int, LK.number, LK.number, LK.number}, false),
        (LK._ar_call1, Tuple{LD, Int, LK.number, LK.number}, false),
        (LK._ar_call0, Tuple{LD, Int, LK.number}, false),
        (
            LK._ar_call3,
            Tuple{LD, Int, LK.number, LK.number, LK.number, LK.number},
            false
        ),
        (LK.indexArithFunction, Tuple{Type{T}, UInt64, Int}, false),
        (
            LK.registerFunction,
            Tuple{LK.ArithFunctionTable, Tuple{Symbol, Int}, Int},
            false
        ),                                                          # ARITHGAP1
        (LK.registerBuiltinFunctions, Tuple{LK.ArithFunctionTable}, false),
        (LK.cleanupArith, Tuple{LK.ArithFunctionTable}, false),
        (LK.functorArithFunction, Tuple{Int}, false),
        (LK.FunctionFromIndex, Tuple{Int}, false),
        (LK.ar_func_n, Tuple{LD, Int, Int}, false),
        # the cold VMI and VMH bodies outlined from the run loop (S13LOOP): each called by its label of PL_next_solution_guarded
        (
            LK._vmi_d_break!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, LK.code, Int},
            false
        ),
        (
            LK._vmi_s_undef!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmh_b_throw!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmh_b_throw_debug!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (
            LK._vmh_b_throw_unwind_debug!,
            Tuple{
                LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int,
                Int, Union{Nothing, Symbol}, Bool, Int
            },
            false
        ),
        (
            LK._vmh_b_throw_unwind!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (
            LK._vmh_b_throw_resume!,
            Tuple{
                GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int,
                Int, Union{Nothing, Symbol}
            },
            false
        ),
        (
            LK._vmh_debug_cut_call!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmh_yield_fail_resume!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmh_fail_port!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmh_next_choice_alerted!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, LK.choice{T}},
            false
        ),
        (
            LK._vmh_redo_port_jump!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (
            LK._vmh_next_clause_signals!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, CH},
            false
        ),
        (
            LK._vmh_redo_port_clause!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (
            LK._vmh_next_choice_catch!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, LK.choice{T}},
            false
        ),
        (
            LK._vmh_next_choice_debug!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, LK.choice{T}},
            false
        ),
        # the continuation and yield bodies outlined after them (S13LOOP2)
        (
            LK._vmi_i_yield!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmi_i_reset!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmi_i_exitreset!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmi_i_callcont!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int},
            false
        ),
        (
            LK._vmh_shift_common!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Bool},
            false
        ),
        (
            LK._vmi_s_virgin!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmi_s_wrap!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmi_s_trie_gen!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmi_s_tabled!,
            Tuple{GD, LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, D},
            false
        ),
        (
            LK._vmh_trie_gen_single!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, LK.trie{T}, Int},
            false
        ),
        # the A_* bodies outlined from the run loop (AR1, on T27's pattern): each called by its label of PL_next_solution_guarded
        (
            LK._vmi_a_var!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (
            LK._vmi_a_func!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int, Int},
            false
        ),
        (
            LK._vmi_a_roundtowards_v!,
            Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int, Int},
            false
        ),
        (LK._vmi_a_add!, Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int}, false),
        (LK._vmi_a_mul!, Tuple{LD, Int, Int, ARGP, Vector{LK.code}, Vector{T}, Int}, false),
        (LK._vmi_a_cmp!, Tuple{LD, Int, Int}, false),
        (LK._vmi_a_is!, Tuple{LD, Int, Int}, false),
        (LK._vmi_a_firstvar_is!, Tuple{LD, Int, Int, Int}, false),
        (LK.getCharExpression, Tuple{LD, T, LK.number}, false),
        (LK._len_not_one, Tuple{LD, T}, false),
        (LK._len_not_one_cells, Tuple{LD, Tuple{UInt8, LK.word, Int}}, false),
        # arithmetic on cells (L1d §3e): the term walk kept for the boundary; the error paths export
        (LK.arithChar_cells, Tuple{LD, Int}, false),
        (LK.getCharExpression_cells, Tuple{LD, Int, LK.number}, false),
        (LK.evalExpression_cells, Tuple{LD, Int, LK.number}, false),
        (LK._evalExpression_walk, Tuple{LD, Int, LK.number}, false),
        (LK.set_roundtoward, Tuple{LD, Int, LK.number}, false),
        (LK._ar_type_error_cells, Tuple{LD, Symbol, Tuple{UInt8, LK.word, Int}}, false),
        (LK.valueExpression, Tuple{LD, Int, LK.number}, false),
        (LK.ar_compare, Tuple{LD, LK.number, LK.number, Int}, false),
        (LK.compareNumbers, Tuple{LD, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_is2_va, LK.pl_lt2_va, LK.pl_gt2_va, LK.pl_leq2_va, LK.pl_geq2_va,
                LK.pl_neq2_va, LK.pl_eq2_va, LK.pl_between3_va, LK.pl_succ2_va,
                LK.pl_plus3_va,
                LK.pl_bounded_number3_va, LK.pl_divmod4_va,
                LK.pl_nth_integer_root_and_remainder4_va, LK.pl_rational3_va,
                LK.pl_float_parts4_va, LK.pl_float_class2_va, LK.pl_set_random1_va,
                LK.pl_random_property1_va, LK.pl_current_arithmetic_function1_va
            )
        ]...,
        # NF1 — the non-deterministic foreign calls: the return values, the context, the state pool
        (LK.PL_get_number, Tuple{LD, Int, LK.number}, false),
        (LK.PL_is_inf, Tuple{LD, Int}, false),
        (LK.PL_retry, Tuple{Int}, true), (LK.PL_retry_address, Tuple{Int}, true),
        (LK.PL_yield_address, Tuple{Int}, true),            # FLI2
        (LK.PL_foreign_control, Tuple{LK.foreign_context{T}}, true),
        (LK.PL_foreign_context, Tuple{LK.foreign_context{T}}, true),
        (LK.PL_foreign_context_address, Tuple{LK.foreign_context{T}}, true),
        (LK.PL_foreign_context_predicate, Tuple{GD, LK.foreign_context{T}}, false),   # CLAFLI
        # Y1 — getenv/2, setenv/2, unsetenv/1, get_time/1, sleep/1, statistics/2, delete_file/1
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_getenv2_va, LK.pl_setenv2_va, LK.pl_unsetenv1_va, LK.pl_get_time1_va,
                LK.pl_sleep1_va, LK.pl_statistics2_va, LK.pl_delete_file1_va,
                LK.pl_shell2_va    # (Q10)
            )
        ]...,
        (LK._sys_chars, Tuple{LD, Int}, false),
        # CT1a — setlocale/3 (src/pl-sys.jl; pl-ctype.c): the predicate and its text reader, over term type T
        (LK.pl_setlocale3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK._ctype_chars, Tuple{LD, Int}, false),
        # CT1b — char_type/2, code_type/2 (src/os/pl-ctype-pred.jl; pl-ctype.c), over term type T
        (LK.char_type_by_name, Tuple{T, Int}, false),
        (LK.unify_char_type, Tuple{LD, Int, LK.char_type, Int, Symbol}, false),
        (LK._ct_get_char_ex, Tuple{LD, Int}, false),
        (LK.do_char_type, Tuple{LD, Int, Int, LK.foreign_context{T}, Symbol}, false),
        (LK.pl_char_type2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_code_type2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_iswctype2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),    # CTYPE1: #if 0 upstream, not registered
        # CT1c — downcase_atom/2, upcase_atom/2, string_lower/2, string_upper/2, normalize_space/2
        (LK.modify_case_atom, Tuple{LD, Int, Int, Bool, Int}, false),
        (LK.write_normalize_space, Tuple{LD, LK.IOSTREAM, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_downcase_atom2_va, LK.pl_upcase_atom2_va, LK.pl_string_lower2_va,
                LK.pl_string_upper2_va, LK.pl_normalize_space2_va
            )
        ]...,
        # TAI1 — stamp_date_time/3, date_time_stamp/2 (src/os/pl-tai.jl; pl-tai.c)
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_stamp_date_time3_va, LK.pl_date_time_stamp2_va
            )
        ]...,
        (LK.get_taia, Tuple{LD, Int, Vector{UInt64}}, false),
        (LK.get_tz_arg, Tuple{LD, Int, Int, Int, LK.ftm}, false),
        [
            (f, Tuple{LD, Int, Int, Int}, false) for
            f in (LK.get_int_arg, LK.get_voff_arg, LK.get_dst_arg)
        ]...,
        (LK.get_v_float_arg, Tuple{LD, Int, Int, Int, Base.RefValue{Bool}, Float64}, false),
        (LK.get_v_int_arg, Tuple{LD, Int, Int, Int, Base.RefValue{Bool}, Int}, false),
        (LK._get_date9, Tuple{LD, Int, Int, LK.ftm}, false),
        (LK._ftm_fixup, Tuple{LD, Int, Int, LK.ftm, Bool}, false),
        (LK.get_ftm, Tuple{LD, Int}, false),
        (
            LK._unify_date9,
            Tuple{LD, Int, Int, Int, Int, Int, Int, Float64, Int, String, String},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_format_time3_va, LK.pl_format_time4_va
            )
        ]...,
        (LK.pl_format_time, Tuple{LD, Int, Int, Int, Bool}, false),
        (LK.fmt_domain_error, Tuple{LD, String, Int}, false),
        (LK.fmt_not_implemented, Tuple{LD, Int}, false),
        (
            LK.format_time,
            Tuple{LD, LK.IOSTREAM, Vector{Int}, LK.ftm, Bool, Vector{UInt64}},
            false
        ),
        (LK._atom_is, Tuple{T, String}, false),
        # CT1 LOCALE — locale_create/3, locale_property/2, locale_destroy/1, set_locale/1, current_locale/1 (src/os/pl-locale.jl; pl-locale.c)
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_locale_property2_va, LK.pl_locale_create3_va,
                LK.pl_locale_destroy1_va,
                LK.pl_set_locale1_va, LK.pl_current_locale1_va
            )
        ]...,
        # S13DQ — the tty_* predicates (src/pl-term.jl; pl-term.c)
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_tty_get_capability3_va, LK.pl_tty_goto2_va,
                LK.pl_tty_put2_va, LK.pl_tty_size2_va
            )
        ]...,
        (LK.cleanupTerm, Tuple{LK.PL_global_data{T}}, false),
        (LK.initTerm, Tuple{LD}, false),
        (LK.lookupEntry, Tuple{LD, T, T}, false),
        (LK._term_atom_text, Tuple{LD, T}, false),
        (LK._term_tgetstr, Tuple{LD, String}, false),
        (LK.tputc, Tuple{LD, Int}, false),
        (LK._term_tputs, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.init_locale_strings!, Tuple{LK.PL_locale_rec{T}, Nothing}, false),
        (
            LK.init_locale_strings!,
            Tuple{LK.PL_locale_rec{T}, NTuple{3, Vector{UInt8}}},
            false
        ),
        (LK.fill_locale_from_name!, Tuple{LK.PL_locale_rec{T}, String}, false),
        (LK.new_locale, Tuple{Type{T}, Nothing}, false),
        (LK.new_locale, Tuple{Type{T}, LK.PL_locale_rec{T}}, false),
        (LK.localeconv, Tuple{}, false),         # MISC2: pl-locale.c localeconv, my_wcsdup
        (LK.my_wcsdup, Tuple{String}, false),
        [
            (f, Tuple{LK.PL_locale_rec{T}}, false) for f in (
                LK.free_locale_strings!, LK.free_locale, LK.acquireLocale, LK.releaseLocale,
                LK.acquire_locale_ref
            )
        ]...,
        (LK.free_locale_symbol, Tuple{GD, LK.PL_locale_rec{T}}, false),   # S13AGCR6: it unregisters the alias
        (LK.update_locale, Tuple{LK.PL_locale_rec{T}, Cint, Nothing}, false),
        (LK.update_locale, Tuple{LK.PL_locale_rec{T}, Cint, String}, false),
        (LK._loc_atoms_equal, Tuple{T, T}, false),
        (LK._locale_table_index, Tuple{LK.PL_global_data{T}, T}, false),
        (LK._locale_lookup, Tuple{LK.PL_global_data{T}, T}, false),
        (LK._locale_table_at, Tuple{LK.PL_global_data{T}, Int}, false),                    # S13REGL
        (
            LK._alias_locale_table!,
            Tuple{LK.PL_global_data{T}, LK.PL_locale_rec{T}, T},
            false
        ),
        (LK.alias_locale, Tuple{LK.PL_global_data{T}, LD, LK.PL_locale_rec{T}, T}, false),
        (LK._locale_blob_ref, Tuple{LK.PL_global_data{T}, T}, false),
        # SMALLGAP1: the four hooks of the locale blob (pl-locale.c)
        (LK.release_locale_ref, Tuple{LK.PL_global_data{T}, T}, false),
        (LK.release_locale_ref, Tuple{LD, UInt64}, false),                  # S13B1B
        (LK._locale_serial!, Tuple{LK.PL_global_data{T}, LK.PL_locale_rec{T}}, false),
        (
            LK.unifyLocale,
            Tuple{LK.PL_global_data{T}, LD, Int, LK.PL_locale_rec{T}, Bool},
            false
        ),
        [
            (f, Tuple{LK.PL_global_data{T}, LD, Int}, false) for
            f in (LK.getLocale, LK.getLocaleEx)
        ]...,
        [
            (f, Tuple{LD, LK.PL_locale_rec{T}, Int}, false) for f in (
                LK.locale_alias_property, LK.locale_decimal_point_property,
                LK.locale_thousands_sep_property, LK.locale_grouping_property
            )
        ]...,
        (LK._lprop_call, Tuple{LD, Int, LK.PL_locale_rec{T}, Int}, false),
        (LK.advance_lstate, Tuple{LK.PL_global_data{T}, Int, Int, Int, Int}, false),
        (LK.free_lstate, Tuple{LK.PL_global_data{T}, Int, Int}, false),
        [
            (f, Tuple{LD, Int}, false) for f in (
                LK.get_atom_arg, LK.set_chars, LK.get_group_size_ex, LK.set_grouping
            )
        ]...,
        (LK._locale_text_string, Tuple{LK.PL_chars_t}, false),
        (LK.initLocale!, Tuple{LK.PL_global_data{T}}, false),
        (LK._locale_snapshot, Tuple{LK.PL_global_data{T}, LK.PL_locale_rec{T}}, false),
        (LK.initStreamLocale, Tuple{LK.PL_global_data{T}, LK.IOSTREAM}, false),
        (LK.initStreamLocale, Tuple{LD, LK.IOSTREAM}, false),
        (LK._locale_engine, Tuple{LK.PL_global_data{T}}, false),
        (
            LK.initDefaultsStreamsLocale,
            Tuple{LK.PL_global_data{T}, LK.IOSTREAM, LK.IOSTREAM}, false
        ),
        (LK.updateLocale, Tuple{LK.PL_global_data{T}, Cint, Nothing}, false),
        (LK.updateLocale, Tuple{LK.PL_global_data{T}, Cint, String}, false),
        (LK.cleanupLocale, Tuple{LK.PL_global_data{T}}, false),
        # DWIM1 — dwim_match/3 and '$dwim_predicate'/2 (pl-dwim.c)
        (LK.pl_dwim_match, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_dwim_predicate, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK._dwim_chars, Tuple{LD, Int}, false),
        (LK._dwim_get_functor, Tuple{LD, Int}, false),
        (LK._dwim_stringAtom, Tuple{T}, false),
        (LK.Setenv, Tuple{LD, String, String}, false),
        (LK._shell_stdios, Tuple{LD}, false),
        (LK.System, Tuple{LD, String}, false), (LK.prog_shell, Tuple{LD}, false),      # (Q10) shell/2
        (LK.PL_shell_signalled_error, Tuple{LD, String, Int}, false),
        (LK.Unsetenv, Tuple{LD, String}, false),
        # LOCGAP1: pl-os.c growEnviron, setEntry, Sread_terminal
        (LK.growEnviron, Tuple{LK.EnvironGrowState, LK.EnvironArray, Int}, false),
        (LK.setEntry, Tuple{LK.EnvironArray, Int, String, String}, false),
        (LK.Sread_terminal, Tuple{GD, LD, LK.IOSTREAM, Vector{UInt8}, Int, Int}, false),
        (LK.get_file_name, Tuple{LD, Int, Int}, false),
        (LK.PL_get_file_name, Tuple{LD, Int, Int}, false),
        (LK.PL_get_file_nameW, Tuple{LD, Int, Int}, false),                 # SMALLGAP4
        (LK.get_float, Tuple{LD, Int, Bool}, false),
        (LK.PL_get_float, Tuple{LD, Int}, false),
        (LK.PL_get_float_ex, Tuple{LD, Int}, false),
        (LK.pl_statistics_ld, Tuple{LD, Int, Int}, false),
        (LK.pl_statistics_ld, Tuple{LD, LD, Int, Int}, false),
        (LK.qp_statistics, Tuple{LD, Symbol, Vector{Int64}}, false),
        (LK.swi_statistics, Tuple{LD, Symbol, LK.number}, false),
        (LK._used_stack, Tuple{LD, Symbol}, false),
        (LK._size_stack, Tuple{LD, Symbol}, false), (LK._stack_space, Tuple{LD}, false),
        (LK._thread_stack_space, Tuple{LD}, false),
        (LK._room_stack, Tuple{LD, Symbol}, false), (LK.programSpace, Tuple{LD}, false),
        (LK._statistics_database, Tuple{LK.PL_global_data{T}}, false),
        (LK._statistics_erased, Tuple{LK.PL_global_data{T}}, false),
        (
            LK.PL_error,
            Tuple{LD, String, Int, String, LK.PL_error_code, T, T, Int, Int},
            false
        ),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code, String, Int}, false),
        (LK.alloc_foreign_state!, Tuple{LK.foreign_state_pool{LK.between_state}}, false),
        (
            LK.free_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.between_state}, Int},
            false
        ),
        (LK.live_states, Tuple{LD}, true),
        (LK.discardForeignFrame, Tuple{LD, Int}, false),
        # NF2 — retract/1 (src/pl-proc.jl) and clause/2 (src/pl-comp.jl), non-deterministic: their pools,
        # retract's context helpers, clause's GP_FIND lookup, head unification and protection check
        (LK.pl_retract1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.alloc_retract_context!, Tuple{LD, LK.retract_context{T}}, false),
        (LK.free_retract_context!, Tuple{LD, LK.retract_context{T}, Int}, false),
        (
            LK.alloc_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.retract_context{T}}},
            false
        ),
        (
            LK.free_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.retract_context{T}}, Int},
            false
        ),
        (LK.pl_clauseva_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.clause_ndet,
            Tuple{LD, Int, Int, Int, Int, Int, LK.foreign_context{T}, Int},
            false
        ),   # D1: ref, bindings
        (LK.decompile_bindings!, Tuple{LD, C, Int, Int}, false),
        (LK.pl_ruleva_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_nth_clause3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # LB2
        (LK.pl_break_pc3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # CHEAPROWS row 4
        (LK.pl_clause_term_position3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # PORT-I1
        (LK.find_code1, Tuple{LK.PL_global_data{T}, LK.Code{T}, UInt64, UInt64}, false),   # PORT-I1
        (LK.find_if_then_end, Tuple{LK.PL_global_data{T}, LK.Code{T}}, false),   # PORT-I1
        (LK.add_node, Tuple{LD, Int, Int}, false),   # PORT-I1
        (LK.add_1_if_not_at_end, Tuple{LD, LK.Code{T}, Int, Int}, false),   # PORT-I1
        (LK.lookup_vmi, Tuple{Type{T}, T}, false),   # PORT-I1
        (LK.pl_vmi_property2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # PORT-I1
        (LK.unify_vmi, Tuple{GD, LD, Int, PCd, Vector{PR}, Vector{CR}}, false),   # PORT-I1
        (LK.pl_fetch_vm4_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # PORT-I1
        (LK.clause_functor, Tuple{LD, UInt32}, false),
        (LK._rule_term, Tuple{LD, C, Int, Int}, false),
        (LK.alloc_foreign_state!, Tuple{LK.foreign_state_pool{CH}}, false),
        (LK.free_foreign_state!, Tuple{LK.foreign_state_pool{CH}, Int}, false),
        (LK.get_procedure_find, Tuple{GD, LD, Int}, false),
        (LK.get_procedure_resolve, Tuple{GD, LD, Int}, false),
        (LK.getDefinitionProc, Tuple{GD, D}, false),
        (LK.unify_atom_compound, Tuple{LD, Int, Int}, false),
        (LK.unify_head, Tuple{GD, LD, Int, Int}, false),
        (LK.protected_predicate, Tuple{GD, LD, D}, false),
        # NF3 — current_op/3 and '$local_op'/3 (src/pl-op.jl), non-deterministic: the enumeration, the module a
        # qualified name selects, the pool of their states
        (LK.pl_current_op3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_local_op3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.current_op_ndet,
            Tuple{LD, MOD, Bool, Int, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.get_op_module, Tuple{GD, LD, Int, Int, MOD}, false),
        (LK.alloc_foreign_state!, Tuple{LK.foreign_state_pool{LK.op_enum{T}}}, false),
        (
            LK.free_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.op_enum{T}}, Int},
            false
        ),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, Tuple{T, Int}}, false),
        (
            LK.PL_error,
            Tuple{LD, String, Int, String, LK.PL_error_code, T, Int},
            false
        ),
        (
            LK._PL_error_close!,
            Tuple{LD, Union{Nothing, D}, Int, Int, Int, Int, String, Int, String},
            false
        ),
        # V4b — the call path's helpers: the record checks and the procedure a call names allocate
        # nothing; the run loop's call-path labels are checked by their own test (static_analysis_body.jl)
        (LK._drop_unfilled_frame!, Tuple{LD, Int}, true),
        (LK._no_record_above, Tuple{LD, Int}, true),
        (LK.dropUnlinkedChoices!, Tuple{LD, Int}, true),
        (LK.dropDeadRecords!, Tuple{LD, Int}, true),     # CONT1 (D-0424): the LCO sites' slow path
        (LK._is_newest_live_frame, Tuple{LD, Int}, true),
        (LK._call_procedure, Tuple{LD, Int, LK.code}, true),
        # V9c — assert/1, assertz/1, asserta/1 (src/pl-comp.jl, pl-proc.jl, pl-error.jl), over
        # DefaultTerm only, as V4a's: their errors build `Name/Arity` with `mk_gnd(T, ::Int)`
        (LK.assert_term!, Tuple{GD, LD, Int, Int}, false),
        # R1f — the minimal loader: the consult path of assert_term (src/pl-comp.jl), the source
        # files (pl-srcfile.jl), the stream's file name (os/pl-file.jl), the predicate attributes
        # (pl-proc.jl), read_clause and the singletons (pl-read.jl), the messages (pl-error.jl); since
        # LB4 b2 `load_file!` is `user:load_files/2` through query_answers (src/pl-wam.jl)
        (LK.assert_term!, Tuple{GD, LD, Int, Int, Int, Nothing, Nothing, Int}, false),
        (LK.assert_term!, Tuple{GD, LD, Int, Int, Int, T, LK.sourceloc{T}, Int}, false),
        (LK.record_clause, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_record_clause3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_record_clause4_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_start_aux2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_end_aux2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_compile_predicates1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_predefine_foreign1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.mustBeVar, Tuple{LD, Int}, false),
        # R2 D1 — clause blobs (pl-dbref.c), assert/2 (pl-comp.c) and erase/1 (pl-rec.c)
        (LK.acquire_clause_blob, Tuple{GD, T}, false),
        (LK.release_clause_blob, Tuple{GD, LK.Clause{T}}, false),
        (LK.release_clause_blob, Tuple{LD, UInt64}, false),     # S13BLOBREL4
        (LK.clause_of_word, Tuple{GD, UInt64}, false),          # S13BLOBREL4
        (LK.write_clause_ref, Tuple{LK.IOSTREAM, GD, T, Int}, false),  # LEFTROWS17
        (LK.save_clause_ref, Tuple{GD, LD, T}, false),  # LEFTROWS17
        (LK.load_clause_ref, Tuple{LD, LK.IOSTREAM}, false),  # LEFTROWS17
        (LK.lookup_clref, Tuple{GD, C}, false),
        (LK.clause_clref, Tuple{GD, T}, false),
        (LK.PL_unify_clref, Tuple{GD, LD, Int, C}, false),
        (LK.PL_put_clref, Tuple{GD, LD, Int, C}, false),
        (LK.PL_is_dbref, Tuple{GD, LD, Int}, false),
        (LK.PL_get_dbref, Tuple{GD, LD, Int}, false),
        (LK.PL_get_clref, Tuple{GD, LD, Int}, false),
        (LK.pl_erase1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_instance2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.fixup_ssu, Tuple{LD, Int, Int}, false),
        (LK.registerSourceFile!, Tuple{GD, LK.SourceFile{T}}, false),
        (LK.indexToSourceFile, Tuple{GD, Int}, false),
        (LK.lookupSourceFile_unlocked, Tuple{GD, T, Bool}, false),
        (LK.lookupSourceFile, Tuple{GD, T, Bool}, false),
        (LK.acquireSourceFile, Tuple{LK.SourceFile{T}}, true),
        (LK.releaseSourceFile, Tuple{LK.SourceFile{T}}, false),
        (LK.releaseSourceFile, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (LK.releaseSourceFile, Tuple{GD, Nothing, LK.SourceFile{T}}, false),
        (LK._drop_source_reference!, Tuple{LD, LK.SourceFile{T}}, false),
        (LK._drop_source_reference!, Tuple{Nothing, LK.SourceFile{T}}, false),
        (LK._source_file_text, Tuple{T}, false),
        (LK.GEN_RELOAD, Tuple{LD}, false),
        (LK._reload_generation, Tuple{GD}, false),
        # LEFTROWS13 — pl-srcfile.c: the destruction of a source file and of the file table (src/pl-srcfile.jl)
        (LK.putSourceFileArray!, Tuple{GD, Int, LK.SourceFile{T}}, false),
        (LK.putSourceFileArray!, Tuple{GD, Int, Nothing}, false),
        (LK.freeList!, Tuple{Vector{PR}}, false),
        (LK.freeList!, Tuple{Vector{LK.module_t{T}}}, false),
        (LK.unallocSourceFile, Tuple{LK.SourceFile{T}}, false),
        (LK.freeSymbolSourceFile, Tuple{LK.SourceFile{T}}, false),
        (LK.cleanupSourceFileArray!, Tuple{GD}, false),
        (LK.cleanupSourceFiles!, Tuple{GD}, false),
        (LK.clearSourceAdmin, Tuple{GD, LD, T}, false),
        (LK.destroySourceFile!, Tuple{GD, LK.SourceFile{T}}, false),
        (LK.LOCKSRCFILE, Tuple{LK.SourceFile{T}}, false),
        (LK.UNLOCKSRCFILE, Tuple{LK.SourceFile{T}}, false),
        (LK.UNLOCKSRCFILE, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (Base.deepcopy_internal, Tuple{LK.SourceFile{T}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
        (LK.hasProcedureSourceFile, Tuple{LK.SourceFile{T}, PR}, true),
        (LK.addProcedureSourceFile, Tuple{LK.SourceFile{T}, PR}, false),
        (LK.assertProcedureSource, Tuple{GD, LD, LK.SourceFile{T}, PR, C}, false),
        (LK.assertProcedureSource, Tuple{GD, LD, Nothing, PR, C}, false),
        (LK.associateSource, Tuple{LD, LK.SourceFile{T}, PR}, false),
        (
            LK.setAttrProcedureSource,
            Tuple{GD, LD, LK.SourceFile{T}, PR, UInt64, Bool},
            false
        ),
        # R2 LB6a — reconsult: the leaf functions, the reload context and the assert path (pl-srcfile.c, pl-thread.c, pl-proc.c)
        (LK.popNPredicateAccess!, Tuple{LD, Int}, false),
        (LK.acquireSourceFileNo, Tuple{GD, Int}, false),
        (LK.releaseSourceFileNo, Tuple{GD, Int}, false),
        (LK.releaseSourceFileNo, Tuple{GD, Int, LD}, false),
        (LK.freeClause!, Tuple{GD, C}, false),
        (LK.freeClause!, Tuple{GD, C, LD}, false),
        (LK.find_clause, Tuple{CR, UInt64}, false),
        (LK.find_clause, Tuple{Nothing, UInt64}, false),
        (LK.advance_clause, Tuple{LK.p_reload{T}}, false),
        (LK.copy_clause_source, Tuple{GD, C, C}, false),
        (LK.copy_clause_source, Tuple{GD, C, C, LD}, false),
        (LK.keep_clause, Tuple{GD, LK.p_reload{T}, C}, false),
        (LK.keep_clause, Tuple{GD, LK.p_reload{T}, C, LD}, false),
        (LK.equal_clause, Tuple{C, C}, false),
        (LK.reloadHasClauses, Tuple{LK.SourceFile{T}, PR}, false),
        (LK.isRedefinedProcedure, Tuple{PR, UInt64}, false),
        (LK.startReconsultFile, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (LK.reloadContext, Tuple{GD, LD, LK.SourceFile{T}, PR}, false),
        (LK.fix_det, Tuple{GD, LK.p_reload{T}}, false),
        (LK.fix_ssu, Tuple{LK.p_reload{T}, C}, false),
        (LK.check_ssu, Tuple{GD, LD, LK.p_reload{T}}, false),
        (LK.fix_attributes, Tuple{GD, LK.SourceFile{T}, D, LK.p_reload{T}}, false),
        (LK.equal_meta, Tuple{D, Union{Nothing, Vector{LK.arg_info}}}, false),
        (LK.fix_metapredicate, Tuple{GD, LK.p_reload{T}}, false),
        (LK.clear_meta_declaration, Tuple{D}, false),
        (LK.startConsult, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (LK.endConsult, Tuple{GD, LD, LK.SourceFile{T}}, false),
        # PORT-D1 — the end of a reload (pl-srcfile.c endReconsult and the functions it runs)
        (LK.registerReloadModule, Tuple{LK.SourceFile{T}, MOD}, false),
        (LK.fix_module, Tuple{MOD, LK.m_reload{T}}, false),
        (LK.delete_old_predicate, Tuple{GD, LD, LK.SourceFile{T}, PR}, false),
        (LK.delete_old_predicates, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (
            LK.delete_pending_clauses,
            Tuple{GD, LD, LK.SourceFile{T}, D, LK.p_reload{T}},
            false
        ),
        (LK.end_reconsult_proc, Tuple{GD, LD, LK.SourceFile{T}, PR, LK.p_reload{T}}, false),
        (LK.endReconsult, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (
            LK.reconsultFinalizePredicate,
            Tuple{GD, LD, LK.sf_reload{T}, D, LK.p_reload{T}},
            false
        ),
        (LK.highSourceFileIndex, Tuple{GD}, false),
        (LK.addModuleSourceFile, Tuple{LK.SourceFile{T}, MOD}, false),
        (LK.delModuleSourceFile, Tuple{GD, LD, LK.SourceFile{T}, MOD}, false),
        (LK.delAllModulesSourceFile__unlocked, Tuple{GD, LK.SourceFile{T}}, false),
        (LK.unloadFile, Tuple{GD, LD, LK.SourceFile{T}}, false),
        (LK._atom_is, Tuple{LD, T, Symbol}, false),
        (LK.unify_src_file_time, Tuple{LD, Int, LK.SourceFile{T}}, false),
        (LK.get_procedure_findhere, Tuple{GD, LD, Int, MOD}, false),
        (LK.get_procedure_find_namearity, Tuple{GD, LD, Int, MOD}, false),
        (LK.get_procedure_namearity, Tuple{GD, LD, Int, MOD, Int}, false),
        (LK.get_functor_procedure, Tuple{LD, Int}, false),
        # MOD5a — get_functor, share/unshareDefinition (pl-proc.c)
        (LK.get_functor_procedure, Tuple{LD, Int, Int}, false),
        (LK.get_functor, Tuple{GD, LD, Int, Int, Int, Int}, false),
        (LK.shareDefinition, Tuple{D}, false),   # the assert allocates its message on failure
        (LK.unshareDefinition, Tuple{D}, true),
        # S13GCT4 — the atomic read-modify-writes of a plain field (pl-inline.h) and set/clear (pl-incl.h): no allocation
        (LK.ATOMIC_ADD, Tuple{LK.module_t{T}, Val{:code_size}, Int}, true),
        (LK.ATOMIC_SUB, Tuple{LK.module_t{T}, Val{:code_size}, Int}, true),
        (LK.ATOMIC_ADD, Tuple{D, Val{:shared}, Int}, true),
        (LK.ATOMIC_SUB, Tuple{D, Val{:shared}, Int}, true),
        (LK.ATOMIC_OR, Tuple{D, Val{:flags}, UInt64}, true),
        (LK.ATOMIC_AND, Tuple{D, Val{:flags}, UInt64}, true),
        (LK.COMPARE_AND_SWAP_UINT64, Tuple{D, Val{:flags}, UInt64, UInt64}, true),
        (LK.set, Tuple{D, UInt64}, true), (LK.clear, Tuple{D, UInt64}, true),
        (LK.pl_source_file2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (
            LK.pl_source_file_predicates2_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.pl_time_source_file3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (
            LK.pl_source_file_property3_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.pl_set_source_file3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_unload_file1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_start_consult2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_fixup_reconsult1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_end_consult1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # WRAPPERS-2 — pl-srcfile.c: $set_source_files/1, $clause_from_source/4, $flush_predicate/1, $flushed_predicate/1
        (LK.flush_procedure!, Tuple{GD, LD, LK.SourceFile{T}, LK.Procedure{T}}, false),
        (LK.flush_predicate, Tuple{LD, Int}, false),
        [
            (f, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false) for f in (
                LK.pl_set_source_files1_va, LK.pl_clause_from_source4_va,
                LK.pl_flush_predicate1_va, LK.pl_flushed_predicate1_va
            )
        ]...,
        (LK.fileNameStream, Tuple{GD, LK.IOSTREAM}, false),
        (LK.setFileNameStream_unlocked, Tuple{LD, GD, LK.IOSTREAM, T}, false),
        (LK.setFileNameStream_unlocked, Tuple{LD, GD, LK.IOSTREAM, Nothing}, false),
        (LK.setFileNameStream, Tuple{LD, GD, LK.IOSTREAM, T}, false),
        (LK.setFileNameStream, Tuple{LD, GD, LK.IOSTREAM, Nothing}, false),
        (LK.printMessage, Tuple{LD, Symbol, Int}, false),
        (LK.OsError, Tuple{Int}, false),                    # LEFTROWS7: pl-os.c rows
        (LK.OsError, Tuple{}, false),
        (LK.CpuCount, Tuple{}, false),
        (LK.setOSPrologFlags, Tuple{GD}, false),
        (LK.UsedMemory, Tuple{}, false),
        (LK.FreeMemory, Tuple{}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, T, T, PR}, false),
        (LK.overruleImportedProcedure, Tuple{GD, LD, PR, MOD}, false),
        (LK.redefineProcedure, Tuple{GD, LD, PR, LK.SourceFile{T}, Int}, false),
        (LK.remoduleClause!, Tuple{GD, C, LK.module_t{T}, LK.module_t{T}}, false),   # S13BI
        (LK.lookupProcedureToDefine, Tuple{GD, LD, T, Int, MOD}, false),
        (LK.attribute_mask, Tuple{LD, T}, false),
        (LK.get_bool_or_int_ex, Tuple{LD, Int}, false),
        (LK.get_procedure, Tuple{GD, LD, Int, Int}, false),
        (LK.get_procedure, Tuple{GD, LD, Int, Int, Int}, false),           # MOD4: `h`
        (LK.get_module_how, Tuple{GD, LD, UInt64, Int}, false),            # W1-SRC2: get_procedure's module rule
        (LK.get_procedure_create, Tuple{GD, LD, Int, Int}, false),
        (LK.pl_retractall1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.pl_set_predicate_attribute3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.pl_get_clause_attribute3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # LB2
        (LK.pl_cgc_params6_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # FILE2
        (LK.pl_copy_predicate_clauses2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),   # S13BI
        (
            LK.pl_set_candidate_indexes2_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),   # LEFTROWS15
        (LK.pl_candidate_indexes3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),   # LEFTROWS15
        (LK.init_dict_keys, Tuple{Type{T}}, false),   # LEFTROWS15
        (LK.put_args, Tuple{LD, Int, NTuple{4, UInt8}}, false),   # LEFTROWS15
        (LK.put_hints, Tuple{LD, Int, LK.hash_hints}, false),   # LEFTROWS15
        (LK.PL_error, Tuple{LD, LK.PL_error_code, D, String}, false),   # LB2 ERR_MODIFY_STATIC_PROC
        # PR1 — abolish/1,2, garbage_collect_clauses/0 (pl-proc.jl, pl-index.jl), `$c_current_predicate`/2, current_predicate/1 and
        # `$get_predicate_attribute`/3 (pl-proc.jl); the two state records and their pools (pl-incl.jl, pl-global.jl)
        (LK.deleteIndexes!, Tuple{D, CL, Bool}, false),
        (LK.resetProcedure!, Tuple{PR, Bool}, false),
        (LK.removeClausesPredicate!, Tuple{GD, D, Int, Bool}, false),
        (LK.removeClausesPredicate!, Tuple{GD, LD, D, Int, Bool}, false),
        (LK.removeClausesPredicate!, Tuple{GD, Nothing, D, Int, Bool}, false),
        (LK.abolishProcedure!, Tuple{GD, LD, PR, MOD}, false),
        (LK.get_arity, Tuple{LD, Int, Int, Int}, false),
        (LK.do_abolish, Tuple{GD, LD, MOD, Int, Int}, false),
        (LK.pl_abolish, Tuple{LD, Int, Int}, false),
        (LK.pl_abolish1, Tuple{LD, Int}, false),
        (LK.pl_require, Tuple{LD, Int}, false),            # S13BH: '$require'/1 (an FRG entry)
        # S13BH: '$default_predicate'/2 (pl-proc.c)
        (LK.pl_default_predicate2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_garbage_collect_clauses0, Tuple{LD}, false),
        (LK.PL_strip_module_nocreate, Tuple{GD, LD, Int, Int}, false),
        (LK._cp_get_functor, Tuple{LD, Int}, false),
        (LK.pl_current_predicate, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK._cur_enum_clean!, Tuple{GD, LD, Int}, false),
        (LK.pl_current_predicate1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.unify_meta_argument, Tuple{LD, Int, D, Int}, false),
        (LK.unify_meta_pattern, Tuple{LD, PR, Int}, false),
        (LK.num_visible_clauses, Tuple{GD, D, Bool}, false),
        (LK.num_visible_clauses, Tuple{GD, LD, D, Bool}, false),                        # TX1c
        (LK.sizeof_predicate, Tuple{D}, false),
        (LK.sizeof_erased_clauses, Tuple{D}, false),
        (
            LK.pl_get_predicate_attribute3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK._tbl_is_predicate_attribute, Tuple{Type{T}, UInt64}, false),
        (LK.cur_pred_enum, Tuple{}, false),
        (LK.cur_enum{T}, Tuple{}, false),
        (LK.foreign_state_pool{LK.cur_pred_enum}, Tuple{}, false),
        (LK.foreign_state_pool{LK.cur_enum{T}}, Tuple{}, false),
        (LK.alloc_foreign_state!, Tuple{LK.foreign_state_pool{LK.cur_pred_enum}}, false),
        (
            LK.free_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.cur_pred_enum}, Int},
            false
        ),
        (LK.alloc_foreign_state!, Tuple{LK.foreign_state_pool{LK.cur_enum{T}}}, false),
        (LK.free_foreign_state!, Tuple{LK.foreign_state_pool{LK.cur_enum{T}}, Int}, false),
        (LK.SYSTEM_MODE, Tuple{LD}, false),   # LB2
        (LK.setAccessLevel!, Tuple{LD, Int64}, false),   # LB2
        (LK.setClausableDefinition!, Tuple{GD, LD, D, Bool}, false),   # TAB1 (library(error) `$clausable`)
        (LK.setDetDefinition!, Tuple{GD, D, Bool}, false),   # SSU1b (`det/1`)
        (LK.setAttrDefinition, Tuple{LD, D, UInt64, Bool}, false),
        (LK.isTransparentMetamask, Tuple{D, Vector{LK.arg_info}}, false),  # MOD4
        (LK.setMetapredicateMask, Tuple{D, Vector{LK.arg_info}}, false),   # MOD4
        (LK.meta_declaration, Tuple{GD, LD, Int, Bool}, false),            # MOD4
        (LK.meta_predicate, Tuple{GD, LD, Int, Bool}, false),              # MOD4
        (LK.pl_meta_predicate1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),  # MOD4
        (LK.pl_mode1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),            # MOD4
        # PROC2 — pl-proc.c: activePredicate, importDefinitionModule, `$require`/1, `$default_predicate`/2,
        # reconsultFinalizePredicate, `$local_definitions`/2, `$foreign_predicate_source`/2, `$addr2line`/2, checkDefinition,
        # `$check_procedure`/1, `$check_definition`/1 (pl-proc.jl); addr2line (pl-cstack.jl)
        (LK.activePredicate, Tuple{Vector{D}, D}, false),
        (LK.activePredicate, Tuple{Nothing, D}, false),
        (LK.pl_addr2line2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.checkDefinition, Tuple{LD, D}, false),
        (LK.pl_check_procedure, Tuple{LD, Int}, false),
        (LK.pl_check_definition, Tuple{LD, Int}, false),
        (LK.addr2line, Tuple{UInt64}, false),
        # PROC5 — pl-proc.c: listGenerations, `$list_generations`/1, ddi_generation_name, the release forms of registerRetracted,
        # reclaimRetracted, protectCRef, unprotectCRef and isProtectedCRef; pl-util.c generationName (pl-proc.jl)
        (LK.ddi_generation_name, Tuple{DDI}, false),
        (LK.registerRetracted, Tuple{C}, true),
        (LK.reclaimRetracted, Tuple{C}, true),
        (LK.protectCRef, Tuple{CR}, true),
        (LK.unprotectCRef, Tuple{CR}, true),
        (LK.isProtectedCRef, Tuple{CR}, true),
        (LK.listGenerations!, Tuple{GD, LD, D, UInt64}, false),
        (LK.listGenerations!, Tuple{GD, LD, D}, false),
        (LK.pl_list_generations, Tuple{LD, Int}, false),
        # PROC6 — pl-proc.c: unallocClause, unregister_atom_clause, register_atom_clause, unallocDefinition (the tail of
        # destroyDefinition), destroyDefinition, delayedDestroyDefinition, unallocProcedure, free_ddi_symbol, initProcedures,
        # cleanupProcedures (pl-proc.jl)
        (LK.unallocClause!, Tuple{GD, C}, false),
        (LK.unregister_atom_clause, Tuple{UInt64, GD}, false),
        (LK.unregister_atom_clause, Tuple{UInt64, GD, LD}, false),
        (LK.register_atom_clause, Tuple{UInt64, GD}, false),
        (LK.unallocDefinition!, Tuple{GD, D}, false),
        (LK.unallocDefinition!, Tuple{GD, D, LD}, false),
        (LK.destroyDefinition!, Tuple{GD, D}, false),
        (LK.destroyDefinition!, Tuple{GD, D, LD}, false),
        (LK.delayedDestroyDefinition!, Tuple{GD, D}, false),
        (LK.delayedDestroyDefinition!, Tuple{GD, D, LD}, false),
        (LK.unallocProcedure!, Tuple{GD, LK.Procedure{T}}, false),
        (LK.unallocProcedure!, Tuple{GD, LK.Procedure{T}, LD}, false),
        (LK.free_ddi_symbol!, Tuple{GD, D, DDI}, false),
        (LK.free_ddi_symbol!, Tuple{GD, D, DDI, LD}, false),
        (LK.initProcedures!, Tuple{GD}, false),
        (LK.cleanupProcedures!, Tuple{GD}, false),
        (LK.cleanupProcedures!, Tuple{GD, LD}, false),
        # PROC7 — pl-proc.c: newDefinition (pl-proc.jl)
        (LK.newDefinition, Tuple{T, Int, MOD}, false),
        (
            LK.PL_meta_predicate,
            Tuple{Union{Nothing, LK.PL_local_data{T}}, LK.Procedure{T}, String},
            false
        ),     # MOD4
        (LK.setThreadLocalDefinition!, Tuple{LD, D, Bool}, false),   # LB2
        (LK.var_name_body, Tuple{VIEW}, true),
        (LK._cbyte, Tuple{VIEW, Int}, true),
        (LK.warn_singleton, Tuple{VIEW}, false),
        (LK.warn_multiton, Tuple{VIEW}, false),
        (LK.atom_is_named_var, Tuple{typeof(codeunits(""))}, false),
        (LK.is_singleton, Tuple{LK.variable, Int, LK.read_data{T}}, false),
        (LK.singletonWarning, Tuple{Int, String, Vector{String}, LK.read_data{T}}, false),
        (LK.check_singletons, Tuple{Int, LK.read_data{T}}, false),
        (LK.reportReadError, Tuple{LK.read_data{T}}, false),
        (LK.set_module_read_data, Tuple{LK.read_data{T}, Int}, false),
        # LOCGAP1: pl-read.c need_unlock / unlock (as unlock_atom)
        (LK.need_unlock, Tuple{Union{Nothing, T}, LK.read_data{T}}, false),
        (LK.unlock_atom, Tuple{T, LK.read_data{T}}, false),
        (LK.read_clause, Tuple{GD, LD, LK.IOSTREAM, Int, Int}, false),
        (
            LK.callCommentHook,
            Tuple{GD, LD, LK.Procedure{T}, Int64, Int64, Int64, Int64},
            false
        ),
        (LK.load_file!, Tuple{GD, LD, String}, false),
        (LK._redefine_indicator, Tuple{GD, LD, D}, false),
        (LK.get_head_and_body_clause, Tuple{GD, LD, Int, Int, Int, Int}, false),
        (LK.is_neck, Tuple{LD, Int}, false),
        (LK._query_gd, Tuple{LD}, false),
        (LK.get_head_functor, Tuple{LD, Int, Int}, false),
        (LK.checkModifySystemProc, Tuple{GD, LD, UInt64, Int}, false),
        (LK.isStaticSystemProcedure, Tuple{GD, LD, UInt64, Int}, false),
        (LK.assertProcedure!, Tuple{GD, LD, PR, C, Int}, false),
        (LK.rewrite_callable, Tuple{LD, T, Int}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, T}, false),
        (LK.PL_error, Tuple{LD, String, Int, String, LK.PL_error_code, T}, false),
        (LK.PL_error, Tuple{LD, LK.PL_error_code, PR}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for
            f in (
                LK.pl_assertz1_va, LK.pl_asserta1_va, LK.pl_assertz2_va, LK.pl_asserta2_va
            )
        ]...,
        # BOOTPRED — '$garbage_collect'/1 (src/pl-gc.jl), thread_self/1 (src/pl-thread.jl), with_mutex/2 (src/pl-mutex.jl)
        (LK.pl_garbage_collect, Tuple{LD, Int}, false),
        (LK.pl_atom_hashstat, Tuple{LD, Int, Int}, false),                                  # CLAATOM
        (LK.pl_thread_self, Tuple{LD, Int}, false),
        # THREAD-EXIT — pl-thread.c unify_thread_id, thread_exit/1 (src/pl-thread.jl)
        (LK.unify_thread_id, Tuple{LD, Int}, false),
        (LK.pl_thread_exit1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # `func`, `closure` are `_manifest_sink`'s type and an Int: `event_function(func, closure)` is then a static call
        (LK.PL_thread_at_exit, Tuple{LK.PL_global_data{T}, LD, SNK, Int, Bool}, false),
        (LK.pl_with_mutex, Tuple{LD, Int, Int}, false),
        # THR-QTS — pl-thread.c create_thread_message, free_thread_message (src/pl-thread.jl)
        (LK.create_thread_message, Tuple{LD, Int}, false),
        (LK.free_thread_message!, Tuple{LK.thread_message{T}}, false),
        # THR-QTS — pl-thread.c message queue: struct, init/destroy, queue_message, wait_queue_message, get_message, waits (src/pl-thread.jl)
        (LK.init_message_queue!, Tuple{LK.message_queue{T}, Int}, false),
        (LK.destroy_message_queue!, Tuple{LK.message_queue{T}}, false),
        (LK.free_queue_symbol, Tuple{Any, LK.message_queue{T}}, false),
        (LK.cv_signal, Tuple{Threads.Condition}, false),
        (LK.cv_broadcast, Tuple{Threads.Condition}, false),
        (LK.cv_destroy, Tuple{Threads.Condition}, false),
        (LK._alert_broadcast, Tuple{Threads.Condition}, false),
        (LK._alert_broadcast, Tuple{Threads.Condition, Bool}, false),
        (LK._cv_wake, Tuple{Threads.Condition, Bool}, false),
        (LK._stack_limit_bytes, Tuple{LD}, false),
        (
            LK.cv_timedwait,
            Tuple{
                LD,
                LK.message_queue{T},
                Threads.Condition,
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        (
            LK.cv_timedwait,
            Tuple{
                LD,
                Nothing,
                Threads.Condition,
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        (
            LK.dispatch_cond_wait,
            Tuple{
                LD,
                LK.message_queue{T},
                Int,
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        (
            LK.queue_message!,
            Tuple{
                LD,
                LK.message_queue{T},
                LK.thread_message{T},
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        (
            LK.wait_queue_message,
            Tuple{
                LD,
                Int,
                LK.message_queue{T},
                LK.thread_message{T},
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        (
            LK.get_message!,
            Tuple{
                LD,
                LK.message_queue{T},
                Int,
                Union{Nothing, Float64},
                Union{Nothing, Float64}
            },
            false
        ),
        # BOOTPRED — pl-dict.c: representation, lookup, ordering, creation (src/pl-dict.jl)
        (LK.dict_functor, Tuple{LD, Int}, false),
        (LK.is_dict_functor, Tuple{LD, UInt64}, false),
        (LK.is_dict_term, Tuple{LD, UInt8, UInt64}, false),
        (LK.is_dict_key, Tuple{UInt64}, false),
        (LK.get_dict_ex, Tuple{LD, Int, Bool}, false),
        (LK.dict_lookup_ptr, Tuple{LD, UInt64, UInt64}, false),
        (LK.PL_duplicate_key_error, Tuple{LD, Int}, false),
        (LK._dict_link!, Tuple{LD, Int, Int}, false),
        # both values of `want_dupl`: the `Val{false}` row is the raising arm's own analysis (no call in src/ asks it)
        (LK.dict_ordered, Tuple{LD, Int, Int, Val{true}}, false),
        (LK.dict_ordered, Tuple{LD, Int, Int, Val{false}}, false),
        (LK.dict_order, Tuple{LD, Int}, false),
        (LK.compare_dict_entry, Tuple{LD, Int, Int}, false),     # LEFTROWS6: pl-dict.c rows
        (LK._scalar_to_cmp, Tuple{UInt64, UInt64}, true),
        (LK.resort_dicts_in_term, Tuple{LD, Int}, false),
        (LK.resortDictsInTerm, Tuple{LD, Int}, false),
        (LK.get_name_ex, Tuple{LD, Int}, false),
        (LK.get_name_value, Tuple{LD, Int, Int, LK.mark}, false),
        (LK.PL_is_dict, Tuple{LD, Int}, false),
        (LK.PL_get_dict_ex, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.PL_put_dict, Tuple{LD, Int, Union{Nothing, T}, Int, Vector{T}, Int}, false),   # LEFTROWS15
        (LK.get_create_dict_ex, Tuple{LD, Int, Int}, false),
        # BOOTPRED — pl-dict.c: put_dict/3, select_dict/3, get_dict/3
        (LK.assign_in_dict, Tuple{LD, Int, Int}, false),
        (LK.put_dict, Tuple{LD, UInt64, Int, Int}, false),
        (LK._dict_unify_key, Tuple{LD, Int, UInt64}, false),
        (LK.unify_tags, Tuple{LD, Int, Int}, false),
        (LK.select_dict, Tuple{LD, UInt64, UInt64}, false),
        (LK.pl_get_dict, Tuple{LD, Int, Int, Bool, LK.foreign_context{T}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_is_dict1_va, LK.pl_is_dict2_va, LK.pl_dict_create3_va,
                LK.pl_put_dict3_va, LK.pl_select_dict3_va, LK.pl_get_dict3_va
            )
        ]...,
        # SETARG — pl-prims.c setarg/3, nb_setarg/3, nb_linkarg/3; pl-copyterm.c duplicate_term's nshare/share
        (LK.unify_vp, Tuple{LD, Int, Int}, false),
        (LK.may_share_in_duplicate, Tuple{LD, Int}, false),
        (LK.setarg, Tuple{LD, Int, Int, Int, UInt32}, false),
        (LK.setarg_t, Tuple{LD, Int, Int, Int, UInt32}, false),
        (LK.share_for_duplicate_cells, Tuple{LD, Int, LK.cp_options}, false),
        (LK.mark_for_duplicate_cells, Tuple{LD, Int, Int, LK.cp_options}, false),
        (LK.duplicate_term, Tuple{LD, Int, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_setarg3_va, LK.pl_nb_setarg3_va, LK.pl_nb_linkarg3_va
            )
        ]...,
        # O1A: src/os/pl-fmt.jl (pl-fmt.c), format/2,3. All `false`: the text and number paths build strings and vectors.
        (LK.PL_format_error, Tuple{LD, String}, false),
        (LK.PL_format_arg_error, Tuple{LD, String, Int}, false),
        (LK.COLUMN, Tuple{FST}, false),
        (LK.update_column, Tuple{FST, Int}, false),
        (LK.outchr, Tuple{FST, Int}, false),
        (LK.outstring, Tuple{FST, Vector{UInt8}, Int, Int}, false),
        (LK.oututf8, Tuple{FST, Vector{UInt8}, Int, Int}, false),
        (LK.oututf80, Tuple{FST, Vector{UInt8}}, false),
        (LK.outtext, Tuple{FST, Vector{Int}, Int, Bool}, false),
        (LK._fmt_text_wide, Tuple{Vector{Int}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_format_predicate2_va, LK.pl_current_format_predicate2_va,
                LK.pl_format2_va, LK.pl_format3_va
            )
        ]...,
        (LK.format_impl, Tuple{LD, LK.IOSTREAM, Int, Int, Int}, false),
        (LK.format_, Tuple{LD, Int, Int, Int}, false),
        (LK.prepare_sub_format, Tuple{LD, FST, LK.IOSTREAM}, false),
        (LK.end_sub_format, Tuple{LD, LK.sub_state, Bool}, false),
        (LK.get_chr_from_text, Tuple{Vector{Int}, Int}, false),
        (LK.get_int_expression, Tuple{LD, Int, LK.number}, false),
        (LK._fmt_need_arg, Tuple{LD, Int}, false),
        (LK._rub!, Tuple{FST, Int}, false),
        (LK.do_format, Tuple{LD, LK.IOSTREAM, LK.PL_chars_t, Int, Int, Int}, false),
        (LK.distribute_rubber, Tuple{Vector{LK.rubber}, Int, Int}, false),
        (LK.emit_rubber, Tuple{FST}, false),
        (LK.lappend, Tuple{Nothing, Char, Vector{UInt8}}, false),
        (LK.lappend, Tuple{String, Char, Vector{UInt8}}, false),
        (LK.digitName, Tuple{Int, Bool}, false),
        (LK.revert_string!, Tuple{Vector{UInt8}, Int}, false),
        [
            (
                LK.formatInteger,
                Tuple{L, Int, Int, Bool, LK.number, Vector{UInt8}},
                false
            ) for L in (Nothing, LK.PL_locale)
        ]...,
        (LK.countGroups, Tuple{Vector{Int}, Int}, false),
        (LK.ths_to_utf8, Tuple{String, Int}, false),
        (LK.utf8_dp, Tuple{LK.PL_locale}, false),
        (LK.find_decimal_point, Tuple{Vector{UInt8}}, false),
        (LK.localizeDecimalPoint, Tuple{LK.PL_locale, Vector{UInt8}}, false),
        (LK.groupDigits, Tuple{LK.PL_locale, Vector{UInt8}}, false),
        (LK.mpz_sizeinbase10, Tuple{BigInt}, false),
        (LK._fmt_pow10, Tuple{Int}, false),
        (LK._fmt_pow10q, Tuple{Int}, false),
        (LK._fmt_print_mpz_f!, Tuple{Vector{UInt8}, BigInt, Bool, Int}, false),
        [
            (
                LK._fmt_print_mpz_e!,
                Tuple{Vector{UInt8}, L, BigInt, Int, Int, Int, Bool},
                false
            ) for L in (Nothing, LK.PL_locale)
        ]...,
        [
            (LK._fmt_mpz_e!, Tuple{Vector{UInt8}, L, Int, Int, BigInt}, false) for
            L in (Nothing, LK.PL_locale)
        ]...,
        [
            (
                LK._fmt_mpq_e!,
                Tuple{Vector{UInt8}, L, Int, Int, Rational{BigInt}},
                false
            ) for L in (Nothing, LK.PL_locale)
        ]...,
        (LK._fmt_mpq_f!, Tuple{Vector{UInt8}, Rational{BigInt}, Int}, false),
        (LK._fmt_mpz_f!, Tuple{Vector{UInt8}, BigInt, Int}, false),
        (LK._fmt_mpf_set_z, Tuple{Int, BigInt}, false),
        (LK._fmt_mpf_set_q, Tuple{Int, Rational{BigInt}}, false),
        (LK._fmt_round_sig, Tuple{Rational{BigInt}, Int}, false),
        (
            LK._fmt_print_mpf_g!,
            Tuple{Vector{UInt8}, Rational{BigInt}, Bool, Int, Int},
            false
        ),
        (LK._fmt_mpz_g!, Tuple{Vector{UInt8}, Int, Int, BigInt}, false),
        (LK._fmt_mpq_g!, Tuple{Vector{UInt8}, Int, Int, Rational{BigInt}}, false),
        (LK._fmt_c_printf_float, Tuple{Float64, Int, Int}, false),
        [
            (LK.formatFloat, Tuple{LD, L, Int, Int, LK.number, Vector{UInt8}}, false) for
            L in (Nothing, LK.PL_locale)
        ]...,
        # Q10 — '$style_check'/2 (src/pl-prims.jl)
        (LK.pl_style_check2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        # P3 — call_with_depth_limit/3, call_with_inference_limit/3 (`$depth_limit*`, `$inference_limit*`) and `$urgent_exception/3`
        (LK.pl_depth_limit3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_depth_limit_true5_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_depth_limit_false3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_depth_limit_except3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_inference_limit2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_inference_limit_true3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.pl_inference_limit_false1_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_inference_limit_except3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.pl_urgent_exception3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.unify_det, Tuple{LD, Int}, false),
        (LK.unify_depth, Tuple{LD, Int, UInt}, false),
        (LK.get_depth, Tuple{LD, Int}, false),
        (LK.get_inference_limit, Tuple{LD, Int}, false),
        (LK.unify_inference_limit, Tuple{LD, Int, Int}, false),
        (LK.raiseInferenceLimitException, Tuple{GD, LD}, false),
        # RD1: pl-read.c's stream readers (read_term/2,3, $is_named_var/1, read/1,2, $raw_read/1,2)
        (LK.pl_read_term3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_read_term2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_is_named_var1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_code_class2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),    # LEFTROWS3
        (LK.pl_raw_read2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_char_conversion, Tuple{LD, Int64, Int64}, false),            # READ2
        (
            LK.pl_current_char_conversion,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),   # READ2
        (LK.initCharConversion, Tuple{Vector{Int64}}, false),               # READ2
        (LK.pl_raw_read, Tuple{LD, Int64}, false),
        (LK.pl_read2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_read, Tuple{LD, Int64}, false),
        # RD1b: pl-read.c's blob(Type) read option and the tokeniser's `<type>(` claim
        (LK.blob_syntax_available, Tuple{LK.read_data{T}}, false),
        (LK.blob_name_char, Tuple{Int}, false),
        (LK.scan_blob_name, Tuple{Type{T}, Vector{UInt8}, Int}, false),
        (LK.atom_to_blob_mode_ex, Tuple{LD, LK.read_data{T}, T}, false),
        # HALT1 — halt/1, abort/0 (pl-fli.c haltProlog/PL_halt/PL_abort_process, pl-init.c PL_cleanup,
        # pl-setup.c signal_index/PL_get_signum_ex, pl-pro.c abortProlog/raise_halt_exception, pl-wam.c handles_unwind)
        (LK.haltProlog, Tuple{GD, LD, Int}, false),
        (LK.PL_halt, Tuple{GD, LD, Int}, false),
        (LK.PL_abort_process, Tuple{GD, LD}, false),
        (LK.PL_cleanup, Tuple{GD, LD, Int}, false),
        (LK.warning, Tuple{GD, LD, String}, false),
        (LK._query_run_at_halt, Tuple{GD, LD}, false),
        (LK._reclaim_memory!, Tuple{GD, LD}, false),
        (LK._zero_global_data!, Tuple{GD}, false),
        (LK.signal_index, Tuple{String}, false),
        (LK.PL_get_signum_ex, Tuple{LD, Int}, false),
        (LK.pl_halt1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.abortProlog, Tuple{LD}, false),
        (LK.pl_abort0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.raise_halt_exception, Tuple{LD, Int, Bool}, false),
        (LK.handles_unwind, Tuple{LD, Int, UInt32}, false),
        (LK.print_unhandled_exception, Tuple{LD, Int, Int}, false),
        (LK._halt_exit!, Tuple{GD, Int}, false),
        # R2 F1c — the debug flag (pl-trace.c debugmode, tracemode; pl-incl.h run mode)
        (LK.debugmode, Tuple{LD, Bool, Nothing, UInt32}, false),
        (LK.debugmode, Tuple{LD, Bool, Base.RefValue{Bool}, UInt32}, false),
        (LK.tracemode, Tuple{LD, Bool, Nothing}, false),
        (LK.tracemode, Tuple{LD, Bool, Base.RefValue{Bool}}, false),
        (LK.setPrologRunMode!, Tuple{LD, UInt64}, false),
        (LK.clearPrologRunMode!, Tuple{LD, UInt64}, false),
        # BOOTPRED3 — '$memberchk'/3 (src/pl-list.jl), '$inc_message_count'/1 (src/pl-error.jl), '$notrace'/2 and
        # '$restore_trace'/2 (src/pl-pro.jl), prolog_listen/2,3 (src/pl-event.jl), variant_sha1/2 (src/pl-termhash.jl)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_memberchk3_va, LK.pl_inc_message_count1_va, LK.pl_notrace2_va,
                LK.pl_restore_trace2_va, LK.pl_prolog_skip_level2_va,
                LK.pl_notrace1_va,
                LK.pl_prolog_debug1_va, LK.pl_prolog_nodebug1_va,
                LK.pl_prolog_listen2_va,
                LK.pl_prolog_listen3_va,
                LK.pl_variant_sha1_2_va, LK.pl_prolog_unlisten2_va,
                LK.pl_variant_hash_2_va, LK.pl_term_hash_2_va, LK.pl_term_hash_4_va     # THASH1 (pl-termhash.jl, pl-prims.jl)
            )
        ]...,
        (LK.prolog_listen, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.get_callback, Tuple{GD, LD, Int, Int}, false),
        # EV1 — the event lists of pl-event.c (src/pl-event.jl) and the sites that raise them. The event's values are
        # `args...`: each entry names the commonest call's types (a clause for the assert, retract and erase events).
        (LK.event_list_at, Tuple{GD, LD, LK.event_location{T}}, false),
        (
            LK.event_list_set!,
            Tuple{GD, LD, LK.event_location{T}, Union{Nothing, LK.event_list{T, D}}},
            false
        ),
        (LK.link_event, Tuple{LK.event_list{T, D}, LK.event_callback{T, D}, Bool}, false),
        (
            LK.add_event_hook,
            Tuple{GD, LD, LK.event_list{T, D}, Union{Nothing, T}, Bool, Int, Int},
            false
        ),
        (LK.get_event_list!, Tuple{GD, LD, LK.event_location{T}}, false),
        (
            LK.register_event_hook,
            Tuple{GD, LD, LK.event_location{T}, Union{Nothing, T}, Bool, Int, Int},
            false
        ),
        (
            LK.register_event_function,
            Tuple{
                GD, LD, LK.event_location{T}, Union{Nothing, T}, Bool, SNK, Int, Int, UInt32
            },
            false
        ),
        (LK.get_event_listp, Tuple{GD, LD, Int}, false),
        (LK.event_atom_is, Tuple{T, Symbol}, false),
        (LK.event_name_is, Tuple{Union{Nothing, T}, T}, false),
        (LK.event_arg, Tuple{Type{C}, Tuple{C, Int}, Int}, false),
        (LK.event_arg, Tuple{Type{Int}, Tuple{C, Int}, Int}, false),
        (LK.prolog_unlisten, Tuple{GD, LD, Int, Int}, false),
        (LK.free_event_callback, Tuple{GD, LK.event_callback{T, D}}, false),
        (LK.free_event_callback, Tuple{LD, LK.event_callback{T, D}}, false),
        (LK.destroy_event_list!, Tuple{GD, LD, LK.event_location{T}}, false),
        (LK.destroy_event_list!, Tuple{LD, D}, false),
        (LK.destroy_event_list!, Tuple{GD, D}, false),
        (LK.destroy_event_list!, Tuple{GD, LD, D}, false),
        (LK.cleanupEvents, Tuple{GD, LD}, false),
        (
            LK.call_event_list,
            Tuple{GD, LD, Union{Nothing, LK.event_list{T, D}}, Int, Int},
            false
        ),
        (LK.delayEvent, Tuple{LD, Int, C, Int}, false),
        (LK.delayEvents, Tuple{LD}, false),
        (LK.sendDelayedEvents, Tuple{GD, LD, Bool}, false),
        (LK.callEventHook, Tuple{GD, LD, Int, C}, false),
        (LK.PL_call_event_hook, Tuple{GD, LD, Int, C}, false),
        (LK.PL_call_event_hook_va, Tuple{GD, LD, Int, C}, false),
        (LK.predicate_update_event, Tuple{GD, LD, D, T, C, UInt32}, false),
        (LK.table_answer_event, Tuple{GD, LD, D, T, Int}, false),
        (LK.retractall_event, Tuple{GD, LD, D, Int, Symbol}, false),
        (LK.term_to_fastheap, Tuple{LD, Int}, false),
        (LK.free_fastheap, Tuple{LD, LK.fastheap_term{T}}, false),
        (LK.free_fastheap, Tuple{GD, LK.fastheap_term{T}}, false),
        (LK.needs_relocation, Tuple{UInt64}, true),
        (LK.reloc_mask, Tuple{UInt64}, true),
        (LK.put_fastheap, Tuple{LD, LK.fastheap_term{T}, Int}, false),
        (LK.PL_put_frame, Tuple{LD, Int, Int}, false),
        (LK.get_procedure_resolve_namearity, Tuple{GD, LD, Int}, false),
        (LK._assertDefinition!, Tuple{GD, LD, D, C, Int}, false),
        (LK._assertDefinition!, Tuple{GD, LD, D, C, CR}, false),
        (LK.retractClauseDefinition!, Tuple{GD, LD, D, C, Bool}, false),
        (LK.announceErasedClause, Tuple{GD, LD, C}, false),
        (
            LK.cleanDefinition!,
            Tuple{GD, LD, D, DDI, UInt64, Vector{UInt64}, Base.RefValue{Bool}},
            false
        ),
        # BOOTPRED-dict — the remaining pl-dict.c predicates (src/pl-dict.jl)
        (LK.put_dict4, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.setdict, Tuple{LD, Int, Int, Int, UInt32}, false),
        (LK.pl_dict_pairs, Tuple{LD, Int}, false),
        (LK.pl_dict_sort_indexes, Tuple{LD, Int, Int}, false),
        (LK.cmp_dict_index, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_dict_pair, Tuple{LD, Int, Union{Nothing, Vector{Int}}, Int, Int}, false),
        # pl_for_dict's `func` and `closure` are type parameters (upstream's function pointer and closure): the one callback
        # in the tree is put_pair_cb with a PutPairClosure
        (
            LK.pl_for_dict,
            Tuple{LD, Int, typeof(LK.put_pair_cb), LK.PutPairClosure{T}, Int},
            false
        ),
        (LK.put_pair_cb, Tuple{Int, Int, LK.PutPairClosure{T}, Bool}, false),
        # the public FLI form: the callback and the closure are type parameters of `dict_helper`
        (LK.PL_for_dict, Tuple{LD, Int, typeof(_manifest_dict_cb), Int, Int}, false),
        (
            LK.public_for_dict_helper,
            Tuple{Int, Int, LK.dict_helper{LD, typeof(_manifest_dict_cb), Int}, Bool},
            false
        ),
        (LK.PL_get_dict_key, Tuple{LD, UInt64, Int, Int}, false),
        (LK.cmp_kv_pos, Tuple{LK.kv_code, LK.kv_code}, true),
        (LK.put_pair, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.del_dict, Tuple{LD, UInt64, UInt64}, false),
        (LK.partial_unify_dict, Tuple{LD, UInt64, UInt64}, false),
        (LK.unify_left_dict, Tuple{LD, UInt64, UInt64}, false),
        (LK.copy_keys_dict, Tuple{LD, UInt64}, false),
        (LK.same_keys_dict, Tuple{LD, UInt64, UInt64}, false),
        (LK.unify_dict_copy, Tuple{LD, Int, Int, UInt64}, false),
        (LK.get_dict_kv, Tuple{LD, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_get_dict_ex3_va, LK.pl_get_dict5_va, LK.pl_put_dict4_va,
                LK.pl_b_set_dict3_va, LK.pl_nb_set_dict3_va, LK.pl_nb_link_dict3_va,
                LK.pl_dict_pairs3_va, LK.pl_del_dict4_va, LK.pl_unify_left_dict2_va,
                LK.pl_punify_dict2_va, LK.pl_dict_same_keys2_va, LK.pl_get_dict_kv4_va,
                LK.pl_get_dict_kv6_va, LK.pl_get_dict_kv8_va, LK.pl_btree_find_node5_va
            )
        ]...,
        # DICT-REC — src/pl-btree.jl's btree_find_node
        (LK.btree_find_node, Tuple{LD, Int, Int, Int, Int, Int}, false),
        # RDDICT — the reader's dict branch (src/pl-read.jl), dict_order_term_refs (src/pl-dict.jl) and the
        # var_tag flag helpers (src/os/pl-prologflag.jl)
        (LK.is_key_token, Tuple{LK.token{T}, LK.read_data{T}}, false),
        (LK._key_atom, Tuple{LK.token{T}}, false),
        (LK.read_dict_end, Tuple{LK.pframe{T}, LK.token{T}, LK.read_data{T}}, false),
        (LK.read_dict_key, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        (
            LK.read_dict_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.read_dict_resume, Tuple{LK.pframe{T}, LK.ct_request, LK.read_data{T}}, false),
        # QQREAD — the reader's quasi-quotations (src/pl-read.jl: pl-read.c read_qq_start/read_qq_resume,
        # get_quasi_quotation, is_quasi_quotation_syntax, parse_quasi_quotations, qq_open)
        (LK._qq_register!, Tuple{LK.read_data{T}}, false),
        (LK._qq_unregister!, Tuple{LK.read_data{T}}, false),
        (LK._qq_lookup, Tuple{Type{T}, Int64}, false),
        (LK._ts_put_term!, Tuple{Int64, Int64, LK.read_data{T}}, false),
        (LK.get_quasi_quotation, Tuple{Int64, LK.read_data{T}}, false),
        (LK.is_quasi_quotation_syntax, Tuple{Int64, LK.read_data{T}}, false),
        (LK.parse_quasi_quotations, Tuple{LK.read_data{T}}, false),
        (
            LK.read_qq_start,
            Tuple{LK.pframe{T}, LK.token{T}, LK.ct_request, LK.read_data{T}},
            false
        ),
        (LK.read_qq_resume, Tuple{LK.pframe{T}, LK.read_data{T}}, false),
        (LK.pl_qq_open2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.end_range, Tuple{LD, Int}, false),
        (LK.setVarTagFlag, Tuple{LD, T, UInt32}, false),
        (LK.getVarTagFlag, Tuple{Type{T}, UInt32}, false),
        # READ-OPTIONS-1: the unicode_atoms option (pl-prologflag.c atom_to_unicode_atoms_ex, ensure_unicode_normalize_hook; pl-read.c get_token's policy)
        (LK.ensure_unicode_normalize_hook, Tuple{LD, Bool}, false),
        (LK.atom_to_unicode_atoms_ex, Tuple{LD, T, Bool}, false),
        (LK.atom_text_has_non_ascii, Tuple{Vector{UInt8}, Int, Int}, false),
        (LK.atom_text_not_in_nfc, Tuple{GD, Vector{UInt8}, Int, Int}, false),
        # S13O: the normalisation hook is a field of GD->atoms, installed on the first nfc request (pl-atom.c PL_atom_normalize_hook)
        (LK.PL_atom_normalize_hook, Tuple{GD, LD, typeof(LK._normalize_hook)}, false),
        (LK.PL_atom_normalize_hook, Tuple{GD, LD, Nothing}, false),
        (LK.hook_missing_error, Tuple{LD}, false),
        (LK.dict_order_term_refs, Tuple{LD, Vector{Int}, Int, Vector{Int}, Int}, false),
        (LK.compare_term_refs, Tuple{LD, Vector{Int}, Int, Int, Int}, false),
        (LK.build_dict, Tuple{Int, LK.read_data{T}}, false),
        (LK.build_attvar, Tuple{Int, LK.read_data{T}}, false),
        (LK.build_labeled_subterm, Tuple{Int, LK.read_data{T}}, false),
        # ENG3: pl-fli.c's API stubs PL_new_term_ref/PL_new_term_refs (the foreign-environment check, then the LD form)
        (LK.PL_new_term_ref_api, Tuple{LD}, false),
        (LK.PL_new_term_refs_api, Tuple{LD, Int}, false),
        # LB5 — set_stream/2 alias(Std), current_input/1, current_output/1, line_count/2, line_position/2, tab/1,2,
        # at_end_of_stream/0,1, get_code/1,2, put_code/1,2 (+ put_char, upstream's alias), write_size/4
        # (pl-file.c, pl-arith.c PL_eval_expression_to_int64_ex, pl-write.c write_size, pl-option.c OPT_INT64)
        (LK.is_stream_blob, Tuple{LD, Int64}, false),
        (LK.current_io, Tuple{LD, Int64, Union{Nothing, LK.IOSTREAM}, Symbol}, false),
        (LK.pl_current_input1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_current_output1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.getStreamWithPosition, Tuple{LD, Int64}, false),
        (LK.pl_line_count2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # FILE4 (pl-file.c): byte_count/2, character_count/2, set_input/1, set_output/1, open_null_stream/1
        (LK.pl_byte_count2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_character_count2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_set_input1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_set_output1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.getRepositionableStream, Tuple{LD, Int64}, false),
        (
            LK.pl_set_stream_position2_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.pl_seek4_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_wait_for_input3_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (
            LK.pl_set_end_of_stream1_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK.pl_line_position2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.tab, Tuple{LD, Int64, Int64}, false),
        (LK.pl_tab2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_tab1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.at_end_of_stream, Tuple{LD, Int64}, false),
        (LK.pl_at_end_of_stream1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_at_end_of_stream0_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.get_code2, Tuple{LD, Int64, Int64}, false),
        (LK.pl_get_code2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_get_code1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.noprotocol, Tuple{LD}, false),   # FILE2
        [
            (f, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false) for
            f in (LK.pl_noprotocol0_va, LK.pl_protocolling1_va)
        ]...,   # FILE2
        (LK.put_code, Tuple{LD, Int64, Int64}, false),
        (LK.pl_put_code2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_put_code1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_put2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_put1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.get_byte2, Tuple{LD, Int64, Int64}, false),
        (LK.get_nonblank, Tuple{LD, Int64, Int64}, false),                    # LEFTROWS11
        (LK.pl_get1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_get2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.size_stream, Tuple{LD, Int64, Int64}, false),
        (LK.pl_size_stream2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_get_byte2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_get_byte1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_peek_byte2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_peek_byte1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.put_byte, Tuple{LD, Int64, Int64}, false),
        (LK.pl_put_byte2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.pl_put_byte1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.PL_eval_expression_to_int64_ex, Tuple{LD, Int64}, false),
        (LK.write_size, Tuple{LD, Int64, Int64, Int64, Int64}, false),
        (LK.pl_write_size4_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # Q10 — '$put_token'/2 (src/pl-write.jl)
        (LK.put_token, Tuple{LD, Int64, Int64}, false),
        (LK.pl_put_token2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.needs_quotes, Tuple{LD, Int64}, false),
        (LK.pl_needs_quotes1_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        (LK.put_quoted_codes, Tuple{LD, Int64, Int64, Int64, Int64}, false),
        (LK.pl_put_quoted_codes4_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # Q10 — current_blob/2 (src/pl-fli.jl)
        (LK.current_blob, Tuple{LD, Int64, Int64, Int64, Int64}, false),
        (LK.pl_current_blob2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # CLAATOM — '$atom_references'/2 (src/pl-fli.jl)
        (LK.pl_atom_references2_va, Tuple{LD, Int64, Int64, LK.foreign_context{T}}, false),
        # Q10B — garbage_collect_atoms/0 (src/pl-fli.jl), '$suspend_findall_bag'/0 (src/pl-bag.jl), prolog_alert_signal/2 (src/pl-setup.jl)
        (LK.pl_garbage_collect_atoms0, Tuple{LD}, false),
        (LK.pl_garbage_collect_atoms, Tuple{GD, LD}, false),                    # S13G1A
        (LK._agc_message_start, Tuple{LD}, false),                              # S13G1A
        (LK._agc_run, Tuple{GD, LD, LK.atoms_t, Bool}, false),
        (LK._agc_message_done, Tuple{LD, Int, Int, Float64}, false),            # S13G1A
        (
            LK.pl_suspend_findall_bag0_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        (LK._sig_alert, Tuple{Vector{LK.sig_handler{T}}}, false),
        (
            LK.pl_prolog_alert_signal2_va,
            Tuple{LD, Int64, Int64, LK.foreign_context{T}},
            false
        ),
        # TAB1-min — '$tbl_trienode'/1, '$tbl_is_trienode'/1 (src/pl-tabling.jl) and '$c_wrap_predicate'/5 (src/pl-wrap.jl)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in
            (LK.pl_tbl_trienode1_va, LK.pl_tbl_is_trienode1_va, LK.pl_c_wrap_predicate5_va)
        ]...,
        # WRAP1 — unwrap_predicate/2, '$wrapped_predicate'/2, '$wrapped_implementation'/3, '$closure_predicate'/2 (src/pl-wrap.jl)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_unwrap_predicate2_va,
                LK.pl_wrapped_predicate2_va,
                LK.pl_wrapped_implementation3_va,
                LK.pl_closure_predicate2_va
            )
        ]...,
        # ALLOC1: pl-alloc.c leaf functions that name a term type (src/pl-alloc.jl)
        (LK.newTerm, Tuple{LD}, false),
        (LK.put_double, Tuple{Type{T}, Float64}, false),
        # ALLOC1 (string family): pl-alloc.c globalString, globalWString, getCharsString, getCharsWString, equalIndirect
        (LK.globalString, Tuple{Type{T}, Vector{UInt8}}, false),
        (LK.globalWString, Tuple{Type{T}, Vector{Int}}, false),
        (LK.getCharsString, Tuple{T}, false),
        (LK.getCharsWString, Tuple{T}, false),
        (LK.equalIndirect, Tuple{T, T}, false),
        # T2: the tabling properties of a predicate (src/pl-tabling.jl)
        (LK.tbl_reset_tabling_attributes!, Tuple{D}, false),
        (LK.get_predicate_table_props!, Tuple{GD, D}, false),
        (LK.tbl_get_predicate_attribute, Tuple{LD, D, T, Int}, false),
        (LK.get_size_or_inf, Tuple{LD, Int}, false),
        (LK.tbl_set_incremental_predicate, Tuple{GD, D, Bool}, false),
        (LK.set_bool_attr, Tuple{LD, D, UInt32, Int}, false),
        (LK.tbl_set_predicate_attribute, Tuple{LD, D, T, Int}, false),
        # TAB1 TB0: the allocation pool, the freed-object lists, initTabling!, setMonotonicMode (src/pl-allocpool.jl, src/pl-tabling.jl)
        (LK.alloc_from_pool, Tuple{LD, LK.alloc_pool, Int}, false),
        (LK.alloc_from_pool, Tuple{LD, Nothing, Int}, false),
        (
            LK.tbl_free_list,
            Tuple{LK.tbl_free_objects{T}, Val{LK.TBL_FREE_COMPONENT}},
            false
        ),
        (
            LK.tbl_free_list,
            Tuple{LK.tbl_free_objects{T}, Val{LK.TBL_FREE_WORKLIST_SET}},
            false
        ),
        (LK.tbl_free_list, Tuple{LK.tbl_free_objects{T}, Val{LK.TBL_FREE_WORKLIST}}, false),
        (LK.tbl_free_list, Tuple{LK.tbl_free_objects{T}, Val{LK.TBL_FREE_CLUSTER}}, false),
        (LK.tbl_alloc, Tuple{LD, Val{LK.TBL_FREE_COMPONENT}}, false),
        (LK.tbl_alloc, Tuple{LD, Val{LK.TBL_FREE_WORKLIST_SET}}, false),
        (LK.tbl_alloc, Tuple{LD, Val{LK.TBL_FREE_WORKLIST}}, false),
        (LK.tbl_alloc, Tuple{LD, Val{LK.TBL_FREE_CLUSTER}}, false),
        (LK.tbl_free, Tuple{LD, Val{LK.TBL_FREE_COMPONENT}, LK.tbl_component{T}}, false),
        (
            LK.tbl_free,
            Tuple{LD, Val{LK.TBL_FREE_WORKLIST_SET}, LK.worklist_set{LK.tbl_worklist{T}}},
            false
        ),
        (LK.tbl_free, Tuple{LD, Val{LK.TBL_FREE_WORKLIST}, LK.tbl_worklist{T}}, false),
        (LK.tbl_free, Tuple{LD, Val{LK.TBL_FREE_CLUSTER}, LK.cluster{T}}, false),
        (LK.free_tbl_free_objects, Tuple{LD, Bool}, false),
        (LK.initTabling!, Tuple{LD}, false),
        (LK.setMonotonicMode, Tuple{LD, T}, false),
        # TAB1 TB1: the start-node cache, the pointers to tries, the variant table and the answer tables, the status family and the
        # `$tbl_*` predicates over them (src/pl-tabling.jl); the named refusal of a later step's branch
        (LK.tbl_refuse, Tuple{Type{T}, Symbol, String, String}, false),
        (LK.new_node_array, Tuple{}, false),
        (LK.free_node_array, Tuple{Vector{Int}}, false),
        (LK.new_trie_array, Tuple{}, false),
        (LK.free_trie_array, Tuple{Vector{Int}}, false),
        (LK.table_needs_work, Tuple{LK.trie{T}}, false),
        (LK.claim_answer_table, Tuple{LD, LK.trie{T}, Int}, false),
        (LK.claim_answer_table, Tuple{LD, LK.trie{T}, Int, Base.RefValue{LK.word}}, false),
        (LK.cleanupTabling, Tuple{GD, LD}, false),
        (LK.start_node_id, Tuple{GD, LK.table_props}, false),
        (LK.start_node_array, Tuple{LD, Bool}, false),
        (LK.get_start_node, Tuple{Nothing, Int}, false),
        (LK.get_start_node, Tuple{Vector{Int}, Int}, false),
        (LK.set_start_node, Tuple{LD, LK.trie{T}, Int, Int}, false),
        (LK.isTriePtrValue, Tuple{UInt64}, false),
        (LK.triePtrValue, Tuple{LK.trie{T}}, false),
        (LK.valueTriePtr, Tuple{LK.trie_table{LK.trie{T}}, UInt64}, false),
        (LK.trie_table{LK.trie{T}}, Tuple{}, false),              # S13EJ: the type of `gd.tries`
        (Base.size, Tuple{LK.trie_table{LK.trie{T}}}, false),
        (Base.getindex, Tuple{LK.trie_table{LK.trie{T}}, Int}, false),
        (Base.push!, Tuple{LK.trie_table{LK.trie{T}}, LK.trie{T}}, false),
        (LK.trie_entry, Tuple{LK.trie_table{LK.trie{T}}, Int}, false),
        (LK.trie_forget!, Tuple{LK.trie_table{LK.trie{T}}, Int, LK.trie{T}}, false),
        (LK.trie_serial!, Tuple{GD, LK.trie{T}}, false),
        (LK.value_trie, Tuple{GD, UInt64}, false),
        (LK.variant_table, Tuple{LD, Bool}, false),
        (LK.variant_table_create, Tuple{LD, Bool}, false),
        (LK.reset_answer_table, Tuple{GD, LK.trie{T}, Int}, false),
        (LK.reset_answer_table, Tuple{GD, LK.trie{T}, Int, Union{Nothing, LD}}, false),
        (LK.release_variant_table_node, Tuple{GD, LK.trie{T}, Int}, false),
        (
            LK.release_variant_table_node,
            Tuple{GD, LK.trie{T}, Int, Union{Nothing, LD}},
            false
        ),
        (LK.is_variant_trie, Tuple{LK.trie{T}}, false),
        (LK.release_answer_node, Tuple{GD, LK.trie{T}, Int}, false),
        (LK.tbl_release_node, Tuple{GD, LK.trie{T}, Int}, false),
        (LK.tbl_release_node, Tuple{GD, LK.trie{T}, Int, Union{Nothing, LD}}, false),
        (LK.trie_ret_arity, Tuple{LD, Vector{Int}}, false),
        (LK.ret_functor, Tuple{LD, Int}, false),
        (LK.unify_trie_ret, Tuple{LD, Int, Vector{Int}}, false),
        (LK.pred_max_table_subgoal_size, Tuple{LD, D}, false),
        (LK.get_answer_table, Tuple{LD, D, Int, Int, Int}, false),
        (LK.get_answer_table, Tuple{LD, Nothing, Int, Int, Int}, false),
        (LK.get_answer_table, Tuple{LD, D, Int, Int, Int, Base.RefValue{LK.word}}, false),
        (LK.variant_node_value, Tuple{LK.PL_global_data{T}, LK.trie{T}, Int}, false),
        (
            LK.variant_lookup_abstract,
            Tuple{LD, LK.trie{T}, Int, Bool, LK.size_abstract, Vector{Int}},
            false
        ),
        (
            LK.variant_lookup_flat,
            Tuple{GD, LD, LK.trie{T}, UInt32, D, Vector{Int}, Vector{Int}},
            false
        ),
        (
            LK.start_node_lookup_flat,
            Tuple{GD, LD, LK.trie{T}, UInt32, D, Vector{Int}, Vector{Int}},
            false
        ),
        (
            LK.install_shared_table,
            Tuple{LK.PL_global_data{T}, LK.trie{T}, Int, LK.trie{T}},
            false
        ),
        (LK.unify_fresh, Tuple{LD, Int, LK.trie{T}, D, Bool}, false),
        (LK.unify_fresh, Tuple{LD, Int, LK.trie{T}, Nothing, Bool}, false),
        (LK.complete_or_invalid_status, Tuple{LD, LK.trie{T}, Bool}, false),
        (LK.unify_complete_or_invalid, Tuple{LD, Int, LK.trie{T}, D, Bool}, false),
        (LK.unify_complete_or_invalid, Tuple{LD, Int, LK.trie{T}, Nothing, Bool}, false),
        (LK.unify_table_status, Tuple{LD, Int, LK.trie{T}, D, Bool}, false),
        (LK.unify_table_status, Tuple{LD, Int, LK.trie{T}, Nothing, Bool}, false),
        (LK.table_status, Tuple{LD, LK.trie{T}}, false),
        (LK.table_is_incomplete, Tuple{LK.trie{T}}, false),
        # TAB1 batch 3: the destruction of a table and the orphan sweep (TB5's functions that TB2 and TB4 call; src/pl-tabling.jl; pl-tabling.c :4472-4690)
        (LK._wl_is, Tuple{LK.trie{T}, Int}, false),
        (LK.get_trie_from_node, Tuple{LD, LK.trie{T}}, false),
        (LK.destroy_answer_trie, Tuple{LD, LK.trie{T}}, false),
        (LK.delayed_destroy_table, Tuple{LK.trie{T}}, false),
        (LK.orphan_dynamic_table, Tuple{LK.trie{T}}, false),
        (LK.delete_dynamic_table, Tuple{LD, LK.trie{T}}, false),
        (LK.delete_orphan_dynamic_tables, Tuple{LD, Vector{LK.trie{T}}}, false),
        (LK.sweep_orphan_dynamic_tables, Tuple{LD}, false),
        (
            LK.collect_orphan_dynamic_table,
            Tuple{LK.PL_global_data{T}, LK.trie{T}, Int, Vector{LK.trie{T}}},
            false
        ),
        (LK.unify_skeleton, Tuple{LD, LK.trie{T}, Int, Int}, false),
        (LK.tbl_variant_table, Tuple{LD, Int, Int, Int, Int, Int, Int, Int, Int}, false),
        (LK.is_tabled, Tuple{D}, false),
        (LK.tbl_implementation, Tuple{LD, Int, Int, Bool}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_tbl_variant_table6_va,
                LK.pl_tbl_abstract_table6_va,
                LK.pl_tbl_moded_variant_table6_va,
                LK.pl_tbl_existing_variant_table5_va,
                LK.pl_tbl_local_variant_table1_va,
                LK.pl_tbl_global_variant_table1_va,
                LK.pl_tbl_variant_table1_va,
                LK.pl_tbl_table_status2_va,
                LK.pl_tbl_table_status4_va,
                LK.pl_tbl_table_pi2_va,
                LK.pl_tnot_implementation2_va,
                LK.pl_tbl_implementation2_va,
                LK.pl_is_answer_trie2_va
            )
        ]...,
        # TAB1 TB2: the components, worklists, clusters, suspension index, '$tbl_wkl_work'/6, completion, inspection
        # (src/pl-tabling.jl) and push_continuation_list (src/pl-cont.jl); the UNTESTED relay (nothing compiled or run)
        (LK.push_continuation_list, Tuple{GD, LD, Int, Int, PCd}, false),
        (LK.tbl_pointer!, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.tbl_pointer!, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.tbl_pointer_release!, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.tbl_pointer_release!, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.tbl_unify_pointer, Tuple{LD, Int, LK.tbl_worklist{T}}, false),
        (LK.tbl_unify_pointer, Tuple{LD, Int, LK.tbl_component{T}}, false),
        (LK.tbl_get_pointer, Tuple{LD, Int}, false),
        (LK.wl_table, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK._zero_component!, Tuple{LK.tbl_component{T}}, false),
        (LK.new_component, Tuple{LD}, false),
        (LK.set_component_status, Tuple{LD, LK.tbl_component{T}, Int}, false),
        (
            LK.uncount_created_worklists,
            Tuple{LD, LK.worklist_set{LK.tbl_worklist{T}}},
            false
        ),
        (
            LK.push_component_set,
            Tuple{Vector{LK.tbl_component{T}}, LK.component_set{LK.tbl_component{T}}},
            false
        ),
        (LK.free_component, Tuple{LD, LK.tbl_component{T}, Int}, false),
        (LK.add_child_component, Tuple{LK.tbl_component{T}, LK.tbl_component{T}}, false),
        (LK.del_child_component, Tuple{LK.tbl_component{T}, LK.tbl_component{T}}, false),
        (
            LK.free_components_set,
            Tuple{LD, LK.component_set{LK.tbl_component{T}}, Int},
            false
        ),
        (LK.merge_component, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.wl_set_component, Tuple{LD, LK.tbl_worklist{T}, LK.tbl_component{T}}, false),
        (
            LK.wls_set_component,
            Tuple{LD, LK.worklist_set{LK.tbl_worklist{T}}, Int, LK.tbl_component{T}},
            false
        ),
        (
            LK.merge_component_sets,
            Tuple{
                LD,
                LK.component_set{LK.tbl_component{T}},
                LK.component_set{LK.tbl_component{T}}
            },
            false
        ),
        (LK.merge_children, Tuple{LD, LK.tbl_component{T}, LK.tbl_component{T}}, false),
        (
            LK.merge_worklists,
            Tuple{
                LD, LK.worklist_set{LK.tbl_worklist{T}}, LK.worklist_set{LK.tbl_worklist{T}}
            },
            false
        ),
        (
            LK.merge_one_component,
            Tuple{LD, LK.tbl_component{T}, LK.tbl_component{T}},
            false
        ),
        (LK.new_worklist_set, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.wls_size, Tuple{LK.worklist_set{LK.tbl_worklist{T}}}, false),
        (LK.add_global_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.add_delay_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.negative_worklist, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.pop_worklist, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.reset_global_worklist, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.add_newly_created_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.reset_newly_created_worklists, Tuple{LD, LK.tbl_component{T}, Int}, false),
        (
            LK.worklist_set_to_array,
            Tuple{LK.worklist_set{LK.tbl_worklist{T}}, Type{T}},
            false
        ),
        (LK.free_worklist_set, Tuple{LD, LK.worklist_set{LK.tbl_worklist{T}}, Int}, false),
        (LK.wl_has_work, Tuple{LK.tbl_worklist{T}}, false),
        (LK.suspension_keys, Tuple{LD, Int}, false),
        (LK.answer_key, Tuple{LD, Int, UInt32}, false),
        (
            LK.suspension_matches_index,
            Tuple{LD, LK.suspension{T}, Vector{LK.sindex_key}, Int},
            false
        ),
        (LK.suspension_matches, Tuple{LD, Int, LK.suspension{T}}, false),
        (LK.suspension_key_at, Tuple{LK.suspension{T}, UInt32}, false),
        (LK._sindex_word_key, Tuple{LD, UInt8, LK.word, Int}, false),
        (LK.sindex_free, Tuple{LK.cluster{T}}, false),
        (LK.sindex_add, Tuple{LK.sindex_table, LK.suspension{T}, Int}, false),
        (LK.sindex_extend, Tuple{LK.cluster{T}, Int}, false),
        (LK.init_cluster_index, Tuple{LK.cluster{T}}, false),
        (LK.get_answer_from_cluster, Tuple{LK.cluster{T}, Int}, false),
        (LK.IS_TNOT, Tuple{LK.suspension{T}}, false),
        (LK.TNOT, Tuple{UInt, Bool}, false),
        (LK.UNTNOT, Tuple{UInt}, false),
        (LK.get_suspension_from_cluster, Tuple{LK.cluster{T}, Int}, false),
        (LK.acp_size, Tuple{LK.cluster{T}}, false),
        (LK.scp_size, Tuple{LK.cluster{T}}, false),
        (LK._new_cluster, Tuple{LD, LK.tbl_worklist{T}, Int}, false),
        (LK.new_answer_cluster, Tuple{LD, LK.tbl_worklist{T}, LK.answer}, false),
        (LK.free_answer_cluster, Tuple{LD, LK.cluster{T}}, false),
        (LK.add_to_answer_cluster, Tuple{LK.cluster{T}, LK.answer}, false),
        (LK.merge_answer_clusters, Tuple{LK.cluster{T}, LK.cluster{T}}, false),
        (LK.prune_answer_cluster, Tuple{GD, LK.trie{T}, LK.cluster{T}}, false),
        (
            LK.prune_answer_cluster,
            Tuple{GD, LK.trie{T}, LK.cluster{T}, Union{Nothing, LD}},
            false
        ),
        (LK.new_suspension, Tuple{LD, Int, Bool, Int}, false),
        (LK.new_suspension_cluster, Tuple{LD, LK.tbl_worklist{T}, Int, Bool, Int}, false),
        (LK.free_suspension_cluster, Tuple{LD, LK.cluster{T}}, false),
        (LK.add_to_suspension_cluster, Tuple{LD, LK.cluster{T}, Int, Bool, Int}, false),
        (LK.merge_suspension_cluster, Tuple{LK.cluster{T}, LK.cluster{T}, Bool}, false),
        (LK.free_cluster, Tuple{LD, LK.cluster{T}}, false),
        (LK.sindex_choose, Tuple{LK.cluster{T}, Vector{UInt32}}, false),
        (LK.scp_index, Tuple{LD, LK.cluster{T}, Int}, false),
        (LK._zero_worklist!, Tuple{LK.tbl_worklist{T}}, false),
        (LK.new_worklist, Tuple{LD, LK.trie{T}}, false),
        (LK.free_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.clean_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.conditional_answer_node, Tuple{LD, LK.trie{T}, Int}, false),
        (LK.answer_nodes_discardable, Tuple{LD, LK.trie{T}}, false),
        (LK.drop_trie, Tuple{LK.trie{T}}, false),
        (LK.take_trie, Tuple{LK.trie{T}, Int}, false),
        (LK.complete_worklist, Tuple{LD, LK.tbl_worklist{T}, Bool}, false),
        (LK.worklist_negative, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.worklist_work_done, Tuple{LK.tbl_worklist{T}}, false),
        (LK.prune_answers_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.wkl_append_left, Tuple{LK.tbl_worklist{T}, LK.cluster{T}}, false),
        (LK.wkl_append_right, Tuple{LK.tbl_worklist{T}, LK.cluster{T}}, false),
        (LK.update_riac, Tuple{LK.tbl_worklist{T}, LK.cluster{T}}, false),
        (
            LK.wkl_swap_clusters,
            Tuple{LK.tbl_worklist{T}, LK.cluster{T}, LK.cluster{T}},
            false
        ),
        (LK.potentially_add_to_global_worklist, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.wkl_add_answer, Tuple{LD, LK.tbl_worklist{T}, Int}, false),
        (LK.wkl_add_suspension, Tuple{LD, LK.tbl_worklist{T}, Int, Bool, Int}, false),
        (LK._unify_fresh_create, Tuple{LD, Int, LK.trie{T}, D}, false),
        (LK.get_scc, Tuple{LD, Int}, false),
        (LK.get_worklist, Tuple{LD, Int}, false),
        (LK.tnot_get_worklist, Tuple{LD, Int}, false),
        (LK.tbl_add_worklist, Tuple{LD, LK.trie{T}, LK.tbl_component{T}}, false),
        (LK.frame_worklist, Tuple{LD, Int}, false),
        (LK.tbl_reset_add_answer, Tuple{LD, Int}, false),
        (LK.sindex_candidates, Tuple{LD, LK.sindex_table, Int}, false),
        (LK.wkl_next_suspension, Tuple{LK.wkl_step_state{T}}, false),
        (LK.advance_wkl_state, Tuple{LD, LK.wkl_step_state{T}}, false),
        (LK.free_wkl_state, Tuple{LD, Int}, false),
        (LK.wls_reeval_complete, Tuple{LD, Vector{LK.tbl_worklist{T}}}, false),
        (LK.unify_leader_clause, Tuple{LD, LK.tbl_component{T}, Int}, false),
        (LK.table_complete_all, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.table_discard_all, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.tbl_leader_finished, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.tbl_create_subcomponent, Tuple{LD, LK.trie{T}}, false),
        (LK.unify_component_status, Tuple{LD, Int, LK.tbl_component{T}}, false),
        (LK.unify_wl_set, Tuple{LD, Int, LK.worklist_set{LK.tbl_worklist{T}}}, false),
        (LK.unify_scc_set, Tuple{LD, Int, LK.component_set{LK.tbl_component{T}}}, false),
        (LK.unify_pointer_or_nil, Tuple{LD, Int, LK.tbl_component{T}}, false),
        (LK.unify_pointer_or_nil, Tuple{LD, Int, Nothing}, false),
        (LK.unify_cluster, Tuple{LD, Int, LK.trie{T}, LK.cluster{T}, Bool}, false),
        (LK.unify_clusters, Tuple{LD, Int, LK.tbl_worklist{T}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_tbl_pop_worklist2_va,
                LK.pl_tbl_wkl_add_suspension2_va,
                LK.pl_tbl_wkl_add_suspension3_va,
                LK.pl_tbl_wkl_make_follower1_va,
                LK.pl_tbl_wkl_done1_va,
                LK.pl_tbl_wkl_answer_trie2_va,
                LK.pl_tbl_wkl_work6_va,
                LK.pl_tbl_table_complete_all3_va,
                LK.pl_tbl_leader_complete4_va,
                LK.pl_tbl_free_component1_va,
                LK.pl_tbl_table_discard_all1_va,
                LK.pl_tbl_scc1_va,
                LK.pl_tbl_scc_data2_va,
                LK.pl_tbl_worklist_data2_va,
                LK.pl_tbl_wkl_table2_va
            )
        ]...,
        # TAB1 TB3: the answers of a table, answer subsumption, the complete-table fast path (src/pl-tabling.jl; pl-tabling.c :4729-5554, :6269, :7061-7157, :12229-12636)
        (LK.global_delay_list_is_nil, Tuple{LD}, false),
        (LK.pred_max_table_answer_size, Tuple{LD, D}, false),
        (LK.tripwire_answers_for_subgoal, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.tbl_add_answer, Tuple{LD, LK.tbl_worklist{T}, Int, Int}, false),
        (LK.tbl_add_answer_found, Tuple{LD, LK.tbl_worklist{T}, Int, Int, Int, Int}, false),
        (LK.pl_tbl_wkl_add_answer4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.add_subsuming_answer,
            Tuple{LD, LK.tbl_worklist{T}, LK.trie{T}, Int, Int, Int, Int, Int},
            false
        ),
        (
            LK.add_subsuming_answer,
            Tuple{LD, Nothing, LK.trie{T}, Int, Int, Int, Int, Int},
            false
        ),
        (LK.update_subsuming_answer, Tuple{LD, LK.sa_context{T}, Int}, false),
        (LK.update_subsuming_answer, Tuple{LK.trie{T}, Int, LK.sa_context{T}}, false),
        (LK._map_subsuming_answers, Tuple{LK.sa_context{T}}, false),
        (
            LK.update_subsuming_answers,
            Tuple{LD, LK.tbl_worklist{T}, LK.trie{T}, Int, Int, Int, Int},
            false
        ),
        (
            LK.update_subsuming_answers,
            Tuple{LD, Nothing, LK.trie{T}, Int, Int, Int, Int},
            false
        ),
        (
            LK.wkl_mode_add_answer,
            Tuple{LD, LK.tbl_worklist{T}, LK.trie{T}, Int, Int},
            false
        ),
        (LK.wkl_mode_add_answer, Tuple{LD, Nothing, LK.trie{T}, Int, Int}, false),
        (LK.tbl_unify_answer, Tuple{LD, LK.trie{T}, Int, Int}, false),
        (LK.idg_set_current_wl, Tuple{LD, Int}, false),
        (LK.unify_arg_term, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.unify_dependency, Tuple{LD, Int, Int, LK.tbl_worklist{T}, Int, Bool}, false),
        (LK.tbl_put_moded_args, Tuple{LD, LK.trie{T}, Int, Int}, false),
        (LK.tbl_single_answer, Tuple{LK.trie{T}}, false),
        (LK.unify_delay_info, Tuple{LD, Int, LK.trie{T}, Int, Int}, false),
        (
            LK.put_delay_set,
            Tuple{LD, Int, LK.trie{T}, LK.delay_info, LK.delay_set, Int},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for
            f in (
                LK.pl_tbl_answer3_va,
                LK.pl_tbl_answer_c4_va,
                LK.pl_tbl_answer_dl3_va,
                LK.pl_tbl_answer_dl4_va
            )
        ]...,
        (LK.unify_delay_info_dl, Tuple{LD, Int, LK.trie{T}, Int}, false),
        (LK.reset_answer_table_worklist, Tuple{LD, LK.trie{T}, Int}, false),
        (LK.reset_answer_table_idg, Tuple{LD, LK.trie{T}, Int}, false),
        (LK.reset_shared_answer_table, Tuple{LD, LK.trie{T}}, false),
        (LK.abolish_shared_table, Tuple{LD, LK.trie{T}}, false),
        (LK._frame_arg_slot, Tuple{LD, Int, Int}, false),
        (LK.put_supervisor_goal, Tuple{LD, Int, D, Int, Bool}, false),
        (LK.complete_answer_clause, Tuple{LD, LK.trie{T}}, false),
        (LK.call_complete_table, Tuple{LD, LK.trie{T}, D, UInt64}, false),
        (LK.flat_skeleton, Tuple{LD, Vector{Int}}, false),
        (LK.tbl_complete_answer_clause, Tuple{LD, D, Int}, false),
        (LK.complete_answer_clause_term, Tuple{LD, D, Int, LK.trie{T}}, false),
        # TAB1 TB4: WFS and delays (src/pl-tabling.jl "TAB1 TB4" and "TB4b"); the functions that name no term type are in the type-free table below
        (LK.node_delayinfo, Tuple{GD, LK.trie{T}, Int}, false),
        (
            LK.set_node_delayinfo,
            Tuple{GD, LK.trie{T}, Int, Union{Nothing, LK.delay_info}},
            false
        ),
        (LK.answer_is_conditional, Tuple{GD, LK.trie{T}, Int}, false),
        (
            LK.answer_delay_info,
            Tuple{GD, LK.tbl_worklist{T}, LK.trie{T}, Int, Bool},
            false
        ),
        (LK.destroy_delay_info, Tuple{GD, LK.trie{T}, Int, Bool}, false),
        (LK.answer_set_general_undefined, Tuple{GD, LK.trie{T}, Int}, false),
        (
            LK.delete_depending_answers,
            Tuple{GD, LK.tbl_worklist{T}, Vector{LK.tbl_worklist{T}}},
            false
        ),
        (LK.destroy_depending_worklists, Tuple{LD, LK.tbl_worklist{T}}, false),
        (LK.destroy_delay_info_answer, Tuple{GD, LK.trie{T}, Int}, false),
        (LK.destroy_delay_info_worklist, Tuple{GD, LK.tbl_worklist{T}}, false),
        (LK.add_to_wl_delays, Tuple{LK.trie{T}, Int, Int, LK.tbl_worklist{T}}, false),
        (LK.add_to_wl_pos_undefined, Tuple{LK.tbl_worklist{T}, LK.trie{T}, Int}, false),
        (LK._udl_undefined, Tuple{GD, LK.trie{T}, Int}, false),
        (
            LK.update_delay_list_any,
            Tuple{LD, LK.tbl_worklist{T}, Int, Int, Int},
            false
        ),
        (LK.update_delay_list, Tuple{LD, LK.tbl_worklist{T}, Int, Int, Int}, false),
        (LK.init_delay_list, Tuple{LD}, false),
        (LK.PL_get_delay_list, Tuple{LD, Int}, false),
        (LK.push_delay_list, Tuple{LD, Int}, false),
        (LK.delay_to_data, Tuple{LD, LK.trie{T}, Int, Int, Int}, false),
        (LK.delay_to_data, Tuple{LD, Nothing, Int, Int, Int}, false),
        (LK.tbl_push_delay, Tuple{LD, LK.word, LK.trie{T}, Int, Int}, false),
        (LK.tbl_push_delay, Tuple{LD, LK.word, Nothing, Int, Int}, false),
        (LK.t_delay!, Tuple{LD, Int, Int}, false),
        (LK.init_spf_agenda, Tuple{Type{T}}, false),
        (LK.exit_spf_agenda, Tuple{LK.spf_agenda{T}}, false),
        (LK.push_propagate, Tuple{LK.spf_agenda{T}, LK.tbl_worklist{T}, Int, Bool}, false),
        (LK.pop_propagate, Tuple{LK.spf_agenda{T}}, false),
        (
            LK.make_answer_unconditional,
            Tuple{GD, LK.spf_agenda{T}, LK.trie{T}, Int},
            false
        ),
        (
            LK.remove_conditional_answer,
            Tuple{GD, LK.spf_agenda{T}, LK.trie{T}, Int},
            false
        ),
        (
            LK.propagate_to_answer,
            Tuple{GD, LK.spf_agenda{T}, LK.tbl_worklist{T}, Int, Bool, LK.trie{T}, Int},
            false
        ),
        (LK.answer_delays_on, Tuple{GD, LK.trie{T}, Int, Int}, false),
        (
            LK.propagate_result,
            Tuple{GD, LK.spf_agenda{T}, LK.tbl_worklist{T}, Int, Bool},
            false
        ),
        (LK._run_agenda, Tuple{GD, LK.spf_agenda{T}}, false),
        (LK._run_agenda, Tuple{GD, LK.spf_agenda{T}, Union{Nothing, LD}}, false),
        (LK.simplify_answer, Tuple{LD, LK.tbl_worklist{T}, Int, Bool}, false),
        (LK.live_answer_node, Tuple{LK.trie{T}, Int}, false),
        (LK.table_has_no_answers, Tuple{LK.trie{T}}, false),
        (LK.simplify_component, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.call_answer_completion, Tuple{LD, LK.trie{T}}, false),
        (LK.has_positive_dl, Tuple{GD, LK.trie{T}, Int}, false),
        (LK.is_ac_candidate_wl, Tuple{GD, LK.tbl_worklist{T}}, false),
        (LK.answer_completion, Tuple{LD, LK.tbl_component{T}}, false),
        (LK.answer_update_delay_list, Tuple{LD, Int, LK.trie{T}, Int}, false),
        # SURGE S22: the O_DEBUG prints of pl-tabling.c and `put_delay_info` (src/pl-tabling.jl; nothing calls them)
        (LK.put_delay_info, Tuple{LD, Int, LK.trie{T}, Int}, false),
        (LK._tbl_debug_term_text, Tuple{LD, Int, Int}, false),
        (LK.print_worklist, Tuple{LD, String, LK.tbl_worklist{T}}, false),
        (LK.print_dl_dependency, Tuple{LD, LK.trie{T}, LK.trie{T}}, false),
        (
            LK.print_delay,
            Tuple{LD, String, LK.trie{T}, Int, Union{Nothing, LK.trie{T}}, Int},
            false
        ),
        (LK.print_answer, Tuple{LD, String, LK.trie{T}, Int}, false),
        (LK.print_answer_table, Tuple{LD, LK.trie{T}, Union{Nothing, String}}, false),
        # the foreign predicates: '$tbl_delay_list'/1, '$tbl_set_delay_list'/1, '$tbl_add_global_delays'/2, '$tbl_force_truth_value'/3,
        # '$tbl_set_answer_completed'/1, '$tbl_is_answer_completed'/1, '$tbl_answer_update_dl'/2,3, '$tbl_wkl_negative'/1, '$tbl_wkl_is_false'/1
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_tbl_delay_list1_va,
                LK.pl_tbl_set_delay_list1_va,
                LK.pl_tbl_add_global_delays2_va,
                LK.pl_tbl_force_truth_value3_va,
                LK.pl_tbl_set_answer_completed1_va,
                LK.pl_tbl_is_answer_completed1_va,
                LK.pl_tbl_answer_update_dl2_va,
                LK.pl_tbl_answer_update_dl3_va,
                LK.pl_tbl_wkl_negative1_va,
                LK.pl_tbl_wkl_is_false1_va
            )
        ]...,
        # TAB1 TB8: the restraint flags, the tripwires, droppable_table and drop_intermediate_tables, '$tbl_sdg'/3 and '$tbl_incomplete'/3 (src/pl-tabling.jl)
        (LK._tbl_is, Tuple{Type{T}, T, Symbol}, false),
        (LK._trie_atom, Tuple{GD, LK.trie{T}}, false),
        (LK.unify_restraint, Tuple{LD, Int, Int}, false),
        (LK.tbl_get_restraint_flag, Tuple{LD, Int, T}, false),
        (LK.set_restraint_action, Tuple{LD, Int, T}, false),
        (LK.set_restraint, Tuple{LD, Int}, false),
        (LK.tbl_set_restraint_flag, Tuple{LD, Int, T}, false),
        (LK.generalise_answer_substitution, Tuple{LD, Int, Int}, false),
        (LK.add_answer_count_restraint, Tuple{LD}, false),
        (LK.add_radial_restraint, Tuple{LD}, false),
        (LK.tbl_wl_tripwire, Tuple{LD, LK.tbl_worklist{T}, T, T}, false),
        (LK.tbl_pred_tripwire, Tuple{LD, D, T, T}, false),
        (LK.tripwire_incomplete_subgoals, Tuple{LD, D}, false),
        (LK.tripwire_incomplete_subgoals, Tuple{LD, Nothing}, false),
        (LK.tripwire_scc_subgoals, Tuple{LD, LK.tbl_worklist{T}, Int}, false),
        (LK.droppable_table, Tuple{LD, LK.tbl_component{T}, LK.trie{T}}, false),
        # TABWAIT1 — the wait-for graph of the threads of shared tables (src/pl-tabling.jl), cv_wait (src/pl-thread.jl)
        (LK.register_waiting, Tuple{GD, Int, LK.trie{T}}, false),
        (LK.unregister_waiting, Tuple{GD, Int, LK.trie{T}}, false),
        (LK.thread_waits_for_trie, Tuple{GD, Int}, false),
        (LK.stat_deadlock, Tuple{GD, LK.trie{T}}, false),
        (LK.is_deadlock, Tuple{GD, LK.trie{T}}, false),
        (LK.wait_for_table_to_complete, Tuple{LD, LK.trie{T}}, false),
        (LK.cv_wait, Tuple{LD, Threads.Condition}, false),
        (
            LK.children_of_component,
            Tuple{LK.tbl_component{T}, Vector{LK.tbl_component{T}}},
            false
        ),
        (LK.drop_intermediate_tables, Tuple{LD, LK.tbl_component{T}}, false),
        (LK._tbl_put_pointer, Tuple{LD, Int, LK.tbl_worklist{T}}, false),
        (LK._tbl_put_pointer, Tuple{LD, Int, LK.tbl_component{T}}, false),
        (LK._tbl_put_pointer, Tuple{LD, Int, Nothing}, false),
        (LK.sdg_push_root, Tuple{Vector{LK.tbl_component{T}}, LK.tbl_component{T}}, false),
        (
            LK.sdg_collect,
            Tuple{
                Vector{LK.tbl_component{T}}, Vector{LK.tbl_component{T}},
                IdDict{LK.tbl_component{T}, Bool},
                Vector{LK.tbl_worklist{T}}, IdDict{LK.tbl_worklist{T}, Int}
            },
            false
        ),
        (
            LK.sdg_count_edges,
            Tuple{
                LD, LK.tbl_worklist{T}, IdDict{LK.tbl_worklist{T}, Int},
                Dict{Tuple{Int, Int, Bool}, Int},
                Vector{Tuple{Int, Int, Bool}}
            },
            false
        ),
        (LK.sdg_unify_table, Tuple{LD, Int, LK.tbl_worklist{T}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in
            (LK.pl_tbl_sdg3_va, LK.pl_tbl_incomplete3_va)
        ]...,
        # T4/T5: the closure blob and the wrapper supervisors (src/pl-wrap.jl, src/pl-supervisor.jl)
        (LK.closure_of_word, Tuple{GD, UInt64}, false),
        (LK.unify_closure, Tuple{GD, LD, Int, D, Vector{LK.code}, Vector{CR}}, false),
        (LK.get_closure_predicate, Tuple{GD, LD, Int}, false),
        (LK.resetWrappedSupervisor, Tuple{GD, D, Bool}, false),
        (LK.resetWrappedSupervisor, Tuple{GD, D, Bool, LD}, false),
        (LK.find_wrapper, Tuple{GD, D, UInt64}, false),
        (LK.assert_wrapper, Tuple{GD, LD, Int}, false),
        (LK.unify_wrapped, Tuple{LD, Int, T, Int}, false),
        (LK.wrapper_vmi, Tuple{D, T}, false),
        (LK.freeCodesDefinition!, Tuple{GD, D, Bool}, false),
        # WRAP1: the side table of the running supervisor, the innermost supervisor, GP_RESOLVE of a head (src/pl-wrap.jl)
        (LK.supervisor_crefs, Tuple{GD, D, Vector{LK.code}}, false),
        (LK.innermost_supervisor, Tuple{GD, D}, false),
        (LK.get_procedure_resolve_head, Tuple{GD, LD, Int, Int}, false),
        (LK.write_closure, Tuple{GD, LK.closure{T}}, false),
        (LK.acquire_closure, Tuple{LK.closure{T}}, false),  # LEFTROWS17
        (LK.release_closure, Tuple{LD, UInt64}, false),  # LEFTROWS17, S13BLOBREL2
        (LK.save_closure, Tuple{GD, LD, LK.closure{T}}, false),  # LEFTROWS17
        (LK.load_closure, Tuple{LD, LK.IOSTREAM}, false),  # LEFTROWS17
        # TAB1 TB5: the abolish and reclaim of the tables (src/pl-tabling.jl); the functions TB5 shares with batch 3's minimal ports
        # (`_wl_is`, `get_trie_from_node`, `destroy_answer_trie`, `delayed_destroy_table`, `orphan_dynamic_table`, `delete_dynamic_table`,
        # `delete_orphan_dynamic_tables`, `sweep_orphan_dynamic_tables`) have their entries in the TB4 block above; the
        # database-carrying callers of freeCodesDefinition! (setDynamicDefinition!, resetProcedure!: src/pl-proc.jl) and their one body
        (LK.collect_dynamic_children, Tuple{LD, LK.trie{T}}, false),
        (LK.abolish_table, Tuple{LD, LK.trie{T}}, false),
        (LK.destroy_delay_info_table, Tuple{GD}, false),
        (
            LK.reset_table_bulk,
            Tuple{
                LD,
                UInt64,
                Union{Nothing, LK.idg_registry{LK.idg_node{T}}},
                Base.RefValue{Int}
            },
            false
        ),
        (LK.idg_unlink_concurrent_table, Tuple{LD}, false),
        (LK.empty_variant_table, Tuple{LD, LK.trie{T}, Bool}, false),
        (LK.clear_variant_table, Tuple{LD}, false),
        (LK.clear_shared_variant_table, Tuple{LD}, false),
        (LK.shared_variant_table_create, Tuple{GD, LD}, false),
        (LK.set_shared_start_node, Tuple{LD, LK.trie{T}, Int, Int}, false),
        # TAB1 W2: pl-tabling.c save_tabling_status / restore_tabling_status (pl_break1, table_answer_event)
        (LK.save_tabling_status, Tuple{LD, LK.tbl_status{T}}, false),
        (LK.restore_tabling_status, Tuple{LD, LK.tbl_status{T}}, false),
        (LK.clearThreadTablingData, Tuple{LD, Bool}, false),
        (LK.untable_from_clause, Tuple{GD, LD, C}, false),
        (LK.untable_definition_clauses, Tuple{GD, LD, D}, false),
        (LK.isTabled2Definition, Tuple{D}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for
            f in (LK.pl_tbl_destroy_table1_va, LK.pl_tbl_abolish_local_tables0_va)
        ]...,
        (LK.setDynamicDefinition!, Tuple{GD, D, Bool}, false),
        (LK.setDynamicDefinition!, Tuple{GD, D, Bool, LD}, false),            # S13DIVPROC4
        (LK._setDynamicDefinition!, Tuple{GD, D, Bool}, false),
        (LK._setDynamicDefinition!, Tuple{Nothing, D, Bool}, false),
        (LK.setDynamicDefinition_unlocked!, Tuple{GD, LD, D, Bool}, false),   # FILE2
        (LK.resetProcedure!, Tuple{GD, PR, Bool}, false),
        (LK._resetProcedure!, Tuple{GD, PR, Bool}, false),
        (LK._resetProcedure!, Tuple{Nothing, PR, Bool}, false),
        # AUTOLOAD1 A4 — the autoload flag (pl-prologflag.c setAutoload, propagateAutoload; pl-fli.c PL_set_prolog_flag)
        (LK.setAutoload, Tuple{LD, T}, false),
        (LK.propagateAutoload, Tuple{GD, LD, Int}, false),
        # CHEAPROWS3 — the theme flag (pl-prologflag.c setTheme, lock_shared_value, unlock_shared_value)
        (LK.setTheme, Tuple{GD, LD, LK.prolog_flag{T}, T}, false),
        (LK.PL_set_prolog_flag, Tuple{GD, LD, String, Bool}, false),
        (LK.PL_set_prolog_flag, Tuple{GD, LD, String, String, UInt32}, false),
        (LK.PL_set_prolog_flag, Tuple{GD, LD, String, Int, UInt32}, false),
        # TOP1 — resetProlog, restore_after_exception, halt_from_exception, query_loop (pl-pro.c); resetTracer,
        # enable_debug_on_interrupt (pl-trace.c); validUserStreams, PrologPrompt, PL_write_prompt (pl-file.c);
        # PL_prompt_next (pl-fli.c); writeAtomToStream (pl-write.c)
        (LK.resetProlog, Tuple{LD, Bool}, false),
        (LK.restore_after_exception, Tuple{GD, LD, Int}, false),
        (LK.pl_call_no_catch1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),   # LEFTROWS12c
        (LK.pl_can_yield0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_current_functor_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),   # pl-funct.c, LEFTROWS12c
        (LK.pl_current_functor, Tuple{LD, LK.term_t, LK.term_t, LK.control_t{T}}, false),
        (LK.halt_from_exception, Tuple{GD, LD, Int}, false),
        (LK.query_loop, Tuple{GD, LD, T, Bool}, false),
        (LK.resetTracer, Tuple{LD}, false),
        (LK.enable_debug_on_interrupt, Tuple{LD, Bool}, false),
        # LEFTROWS — pl-trace.c portPrompt, set_max_len, initTracer, suspendTrace
        (LK.set_max_len, Tuple{Base.RefValue{Cint}, String}, false),
        (LK.initTracer, Tuple{LD}, false),
        (LK.suspendTrace, Tuple{LD, Bool}, false),
        # STRUCT-C — pl-alloc.c linger_always, free_lingering over `definition.lingering` (the wrapper reference of pl-wrap.c lingers)
        (LK.linger_always!, Tuple{GD, D, Int, LK.ClauseRef{T}}, false),
        (LK.linger_always!, Tuple{GD, D, Int, LK.ClauseIndex{T}}, false),
        (LK._realised_tables, Tuple{LK.ClauseIndex{T}}, false),
        (LK._realised_tables, Tuple{LK.ClauseList{T}}, false),
        (LK.unallocClauseIndexTable!, Tuple{LK.ClauseIndex{T}, GD}, false),
        (LK.deleteIndexes!, Tuple{Nothing, LK.ClauseList{T}, Bool, GD}, false),
        (LK.deleteIndexes!, Tuple{D, LK.ClauseList{T}, Bool, GD}, false),
        (LK.deleteIndex!, Tuple{D, LK.ClauseList{T}, LK.ClauseIndex{T}, GD}, false),
        (LK.linger_always!, Tuple{GD, D, Int, Vector{LK.code}}, false),
        (LK.free_lingering!, Tuple{D, UInt64}, false),
        (LK.free_lingering!, Tuple{D, UInt64, GD, LD}, false),
        (LK._linger_unalloc, Tuple{GD, LD, Int, Vector{LK.code}}, false),
        (LK.freeSupervisor, Tuple{GD, D, Vector{LK.code}, Bool}, false),
        # STRUCT-D — pl-proc.c lingerDefinition, unallocDefinition, pl-modul.c freeLingeringDefinitions over `module_t.lingering`
        (LK.lingerDefinition, Tuple{GD, D}, false),
        (LK.freeLingeringDefinitions, Tuple{GD, Nothing}, false),
        (LK.freeLingeringDefinitions, Tuple{GD, Nothing, LD}, false),
        (LK.freeLingeringDefinitions, Tuple{GD, LK.list_cell{D}}, false),
        (LK.freeLingeringDefinitions, Tuple{GD, LK.list_cell{D}, LD}, false),
        (LK.validUserStreams, Tuple{LD}, false),
        (LK.PrologPrompt, Tuple{LD}, false),
        (LK.PL_write_prompt, Tuple{GD, LD, Bool}, false),
        (LK.PL_prompt_next, Tuple{LD, LK.IOSTREAM}, false),
        (LK.writeAtomToStream, Tuple{GD, LD, LK.IOSTREAM, T}, false),
        # PICK-S12: the live-blob scan of blob(resolve) (pl-atom.c scanLiveBlobs, lookupLiveBlob; src/pl-write.jl)
        (
            LK._live_blob_writes_as,
            Tuple{LD, typeof(LK.write_stream_ref), LK.word, Vector{UInt8}, Int64},
            false
        ),
        (LK._write_unavailable_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int64}, false),
        (LK._blob_write_hook, Tuple{LK.PL_blob_t}, false),
        (
            LK.scanLiveBlobs,
            Tuple{GD, LD, String, UInt64, Bool, Vector{UInt8}, Int64},
            false
        ),
        (LK.lookupLiveBlob, Tuple{GD, LD, UInt64, Vector{UInt8}, Int64}, false),
        # TOP1b — currentBreakLevel (pl-pro.c); the break_level flag (pl-prologflag.c) reads it
        (LK.currentBreakLevel, Tuple{LD}, true),
        # PRO2 — setAccessLevel, getAccessLevelMask, accessLevel, pl_metacut, trap_gdb, `$trap_gdb`/0, is_ht_capacity, llvm_dummy (pl-pro.c)
        (LK.setAccessLevel, Tuple{LD, Int}, true),
        (LK.getAccessLevelMask, Tuple{T, Base.RefValue{Int}}, false),
        (LK.accessLevel, Tuple{LD}, false),
        (LK.pl_metacut, Tuple{LD}, true),
        (LK.trap_gdb, Tuple{}, true),
        (LK.pl_trap_gdb0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.is_ht_capacity, Tuple{Int}, true),
        (LK.llvm_dummy, Tuple{}, true),
        # TOP1b — PL_ttymode, PL_prompt_is_continuation, PL_prompt_string (pl-fli.c)
        (LK.PL_ttymode, Tuple{LD, LK.IOSTREAM}, false),
        (LK.PL_prompt_is_continuation, Tuple{LD, LK.IOSTREAM}, false),
        (LK.PL_prompt_string, Tuple{LD, LK.IOSTREAM}, false),
        # TOP1b — prologToplevel, pl_break1, pl_break (break/0) (pl-pro.c); PL_toplevel (pl-fli.c)
        (LK.prologToplevel, Tuple{GD, LD, T}, false),
        (LK.pl_break1, Tuple{GD, LD, T}, false),
        (LK.pl_break, Tuple{GD, LD}, false),
        (LK.pl_break_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.PL_toplevel, Tuple{GD, LD}, false)
    )
end

"The index's entry points, checked for every payload type."
_index_entry_points(T) = (
    (
        LK.compileClause,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, T, Nothing, LK.Procedure{T},
            LK.module_t{T}
        },
        false
    ),
    (
        LK.compileClause,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, T, T, LK.Procedure{T},
            LK.module_t{T}
        },
        false
    ),
    (LK.lookupBodyProcedure, Tuple{LK.PL_global_data{T}, T, LK.module_t{T}}, false),
    (
        LK.assertDefinition!,
        Tuple{LK.PL_global_data{T}, LK.Definition{T}, LK.Clause{T}, Int},
        false
    ),
    (
        LK.pl_retract!,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, LK.Definition{T}, Int,
            typeof(_manifest_sink)
        },
        false
    ),
    (
        LK.pl_garbage_collect_clauses!,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}},
        false
    ),
    (
        LK.firstClause!,
        Tuple{
            LK.PL_local_data{T}, LK.argv_frame{LK.PL_local_data{T}}, UInt64,
            LK.Definition{T},
            LK.ClauseChoice{T}
        },
        false
    ),
    (
        LK.nextClause!,
        Tuple{
            LK.PL_local_data{T}, LK.ClauseChoice{T},
            LK.argv_frame{LK.PL_local_data{T}}, UInt64,
            LK.Definition{T}
        },
        true
    ),
    (LK.unify_index_pattern, Tuple{LK.Definition{T}}, false),
    (LK.init_index_keys, Tuple{LK.PL_local_data{T}}, false),
    (LK.unify_index_property, Tuple{LK.PL_local_data{T}, Int, LK.index_property}, false),
    (LK.unify_index_pattern, Tuple{LK.PL_local_data{T}, LK.Definition{T}, Int}, false),
    # T2: the string predicates (src/pl-string.jl; pl-string.c and the string family of pl-prims.c)
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false) for
        f in (
            LK.pl_atom_string2_va, LK.pl_string_codes2_va, LK.pl_string_chars2_va,
            LK.pl_text_to_string2_va, LK.pl_string_length2_va, LK.pl_string_concat3_va,
            LK.pl_sub_string5_va, LK.pl_string_code3_va, LK.pl_get_string_code3_va,
            LK.pl_split_string4_va, LK.pl_string_bytes3_va, LK.pl_read_string5_va,
            LK.pl_read_string3_va, LK.pl_open_string2_va
        )
    ]...,
    # LB3: the boot loop (src/pl-qlf.jl) and the input context (src/os/pl-file.jl)
    (
        LK.directiveClause,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int, Symbol},
        false
    ),
    (
        LK.update_conditional_compilation,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, LK.condc},
        false
    ),
    (LK._qlf_Sdprintf!, Tuple{LK.PL_local_data{T}, String}, false),
    (LK._qlf_source_file_text, Tuple{LK.PL_local_data{T}}, false),
    (LK.qlfStartFile, Tuple{Nothing, LK.SourceFile{T}}, false),
    (LK.addDirectiveWic, Tuple{LK.PL_local_data{T}, Nothing, Int}, false),
    (
        LK.addClauseWic,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Nothing, Int, T},
        false
    ),
    (
        LK.compileFile,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Nothing, String},
        false
    ),
    # S13DIVQLF: the same loop writing a state file
    (
        LK.compileFile,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.wic_state{T}, String},
        false
    ),
    (
        LK.compileFileList,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Nothing, Vector{String}},
        false
    ),
    (
        LK.compileFileList,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.IOSTREAM, Vector{String}},
        false
    ),
    (
        LK.boot_from_source!,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Vector{String}},
        false
    ),
    # LEFTROWS13 — pl-qlf.c: the state file's numbers (write side), the public stream API, qlfCleanup, the GMP header helpers
    (LK.PL_qlf_put_atom, Tuple{LK.PL_local_data{T}, T, LK.IOSTREAM}, false),
    (LK.PL_qlf_get_atom, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK.qlfCleanup, Tuple{LK.PL_local_data{T}}, false),
    # QLFB — pl-qlf.c: the writer's side of the XR table, the source marks, the trailer, the file name
    (LK.savedXR, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, UInt64}, false),
    (LK.savedXRConstant, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, UInt64}, false),
    (LK.savedXRPointer, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Nothing}, false),
    (LK.savedXRPointer, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.PL_blob_t}, false),
    (LK.saveXRBlobType, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.PL_blob_t}, false),
    (LK.sourceMark, Tuple{LK.wic_state{T}}, false),
    (LK.writeSourceMarks, Tuple{LK.wic_state{T}}, false),
    (LK.writeWicTrailer, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.qlfSaveFileName, Tuple{LK.wic_state{T}, T}, false),
    # QLFB7a — pl-qlf.c: the save side of the XR table and of terms (pl-fli.c saveUCSAtom)
    (LK.saveUCSAtom, Tuple{LK.PL_local_data{T}, UInt64, LK.IOSTREAM}, false),
    (LK.loadUCSAtom, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK.putAtom, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, UInt64}, false),
    (LK.saveXR, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, UInt64}, false),
    (LK.saveXRModule, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Nothing}, false),
    (LK.saveXRModule, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.module_t{T}}, false),
    (LK.saveXRFunctor, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, UInt64}, false),
    (LK.saveXRProc, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Procedure{T}}, false),
    (LK.src_file_status, Tuple{LK.SourceFile{T}}, false),
    (LK.saveXRSourceFile, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Nothing}, false),
    (
        LK.saveXRSourceFile,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.SourceFile{T}},
        false
    ),
    (LK.do_save_qlf_term, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    (LK.saveQlfTerm, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    # QLF1B: `$file_hash` (hashStreamContent, fileContentHash) and the QLF header predicates (`$qlf_versions`, `$qlf_is_compatible`)
    (LK.PL_unify_uint64, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK.PL_put_uint64, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK.wic_state{T}, Tuple{String}, false),
    # QLFB: the read side of the state file's numbers, strings and doubles
    (LK.qlfGetString, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Bool}, false),
    (LK.qlfError, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, String}, false),
    (LK.qlfVersion, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, String}, false),
    (LK.qlfIsCompatible, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, String}, false),
    (LK.open_qlf_file, Tuple{LK.PL_local_data{T}, String}, false),
    (
        LK.qlfInfo,
        Tuple{LK.PL_local_data{T}, String, Int, Int, Int, Int, Int, Int, Int},
        false
    ),
    (
        LK.qlfInfo,
        Tuple{LK.PL_local_data{T}, String, Int, Int, Int, Int, Int, Int, Int, Int},
        false
    ),
    # QLFB: `$qlf_sources` and the path translation it reads the source names through (written against QLF2A's qlf_state{T})
    (
        LK.pushPathTranslation,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Union{Nothing, String}, Int},
        false
    ),
    (LK.popPathTranslation, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.qlfFixSourcePath, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, String}, false),
    (LK.loadFileName, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.qlfLoadFileHash, Tuple{LK.wic_state{T}}, false),
    (LK.qlfSourceInfo, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int, Int}, false),
    (LK.qlfFilesInfo, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    # QLFB4-2: the XR reader of the state file (xr_table's pointers, the id table, getAtom/getBlob, loadXR/loadXRc)
    (LK.pushXrIdTable, Tuple{LK.wic_state{T}}, false),
    (LK.popXrIdTable, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.storeXrId, Tuple{LK.wic_state{T}, UInt32, UInt64}, false),
    (LK.qlfLoadError, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK._xr_ptr2word, Tuple{LK.wic_state{T}, LK.SourceFile{T}}, false),
    (LK._xr_word2ptr, Tuple{LK.wic_state{T}, UInt64}, false),
    (LK._xr_word2ptr, Tuple{Type{LK.module_t{T}}, LK.wic_state{T}, UInt64}, false),
    (LK._xr_word2ptr, Tuple{Type{LK.Procedure{T}}, LK.wic_state{T}, UInt64}, false),
    (LK._xr_word2ptr, Tuple{Type{LK.SourceFile{T}}, LK.wic_state{T}, UInt64}, false),
    (LK._xr_word2ptr, Tuple{Type{LK.PL_blob_t}, LK.wic_state{T}, UInt64}, false),
    (LK._qlf_record_atom!, Tuple{LK.PL_local_data{T}, UInt64, Vector{UInt8}}, false),
    (LK._qlf_record_atom!, Tuple{LK.PL_local_data{T}, UInt64, Vector{UInt32}}, false),
    (
        LK.getAtom,
        Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Union{Nothing, LK.PL_blob_t}},
        false
    ),
    (LK.getBlobType, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK.getBlob, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.loadXR, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.loadXRc, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    # QLFB4-3: the module header of the state file (`$qlf_module`) and the include entries it skips
    (LK.qlfLoadSource, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.loadInclude, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Bool}, false),
    (LK.qlfLoadIncludes, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Bool}, false),
    (LK._qlf_unify_name_arity, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK.qlfModuleInfo, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    # QLF2A — pl-qlf.c class A: the flags, the XR table and the writer's administration, get_id, runInitialization (the type-free ones: below)
    (LK.clauseFlags, Tuple{LK.Clause{T}}, false),
    (LK.predicateFlags, Tuple{LK.Definition{T}, T}, false),
    (LK.lookupXrId, Tuple{LK.wic_state{T}, UInt32}, false),
    (
        LK.qlfLoadError_ctx,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, String, Int},
        false
    ),
    (LK.closePredicateWic, Tuple{LK.wic_state{T}}, false),
    (LK.initXR, Tuple{LK.wic_state{T}}, false),
    (LK.destroyXR, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.initSourceMarks, Tuple{LK.wic_state{T}}, false),
    (LK.get_id, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int}, false),
    (LK._map_id_word, Tuple{LK.PL_local_data{T}, T}, false),
    (LK._map_id_word, Tuple{LK.PL_local_data{T}, Tuple{T, Int}}, false),
    (
        LK.runInitialization,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Nothing},
        false
    ),
    (
        LK.runInitialization,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.SourceFile{T}},
        false
    ),
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.control_t{T}}, false) for
        f in (
            LK.pl_qlf_start_module1_va, LK.pl_qlf_start_sub_module1_va,
            LK.pl_qlf_start_file1_va, LK.pl_qlf_include5_va, LK.pl_qlf_end_part0_va,
            LK.pl_add_directive_wic1_va, LK.pl_import_wic3_va,
            LK.pl_qlf_assert_clause2_va,
            LK.pl_qlf_versions6_va, LK.pl_qlf_is_compatible1_va, LK.pl_qlf_sources2_va,
            LK.pl_file_hash2_va, LK.pl_qlf_module2_va, LK.pl_qlf_load2_va,
            LK.pl_qlf_current_source1_va, LK.pl_qlf_dependency1_va, LK.pl_qlf_open1_va,
            LK.pl_qlf_close0_va, LK.pl_open_wic2_va, LK.pl_close_wic0_va,
            LK.pl_map_id2_va,
            LK.pl_unmap_id1_va
        )
    ]...,
    # QLFB5: the load side's statements (do_load_qlf_term .. loadWicFile), importDefinitionModule
    (LK._qlf_atomic_term, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (
        LK.do_load_qlf_term,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Vector{Int}, Int},
        false
    ),
    (LK.loadQlfTerm, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    (
        LK.loadPredicateFlags,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Definition{T}, Bool},
        false
    ),
    (LK.loadClauseFlags, Tuple{LK.wic_state{T}, LK.Clause{T}, Bool}, false),
    (LK.qlf_clause_code, Tuple{LK.module_t{T}, Bool}, false),
    (LK._qlf_put_integer!, Tuple{LK.qlf_clause_code{T}, Symbol, Int64}, false),
    (
        LK._qlf_operand!,
        Tuple{
            LK.PL_local_data{T},
            LK.wic_state{T},
            LK.qlf_clause_code{T},
            Symbol,
            UInt8,
            Int
        },
        false
    ),
    (
        LK._qlf_instruction!,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.qlf_clause_code{T}, UInt32},
        false
    ),
    (LK.loadPredicate, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Bool}, false),
    # QLFB8a — pl-qlf.c: the save side of a clause (saveWicClause and its operand writers)
    (LK._qlf_literal_bigint, Tuple{T}, false),
    (
        LK._qlf_save_operand!,
        Tuple{
            LK.PL_local_data{T}, LK.wic_state{T}, LK.Clause{T}, LK.vm_wlabel_state,
            Symbol, UInt8, LK.code, Int, Int, Int
        },
        false
    ),
    (
        LK._qlf_save_instruction!,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Clause{T}, LK.vm_wlabel_state, Int},
        false
    ),
    (LK.saveWicClause, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Clause{T}}, false),
    # QLFB8b — pl-qlf.c: the predicate record and the header of a state file being written
    (
        LK.openPredicateWic,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Definition{T}, T},
        false
    ),
    (LK.writeWicHeader, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    # QLFB8c — pl-qlf.c: opening and closing a state file being written, the source entry
    (LK.qlfOpen, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.qlfClose, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.qlfSaveSource, Tuple{LK.wic_state{T}, LK.SourceFile{T}}, false),
    (LK.qlfStartModule, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.module_t{T}}, false),
    (
        LK.qlfStartSubModule,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.module_t{T}},
        false
    ),
    (LK.qlfStartFile, Tuple{LK.wic_state{T}, LK.SourceFile{T}}, false),
    (LK.qlfEndPart, Tuple{LK.wic_state{T}}, false),
    # QLFB9 — pl-qlf.c: addClauseWic, addDirectiveWic and importWic with a state
    (
        LK.addClauseWic,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.wic_state{T}, Int, T},
        false
    ),
    (LK.addDirectiveWic, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int}, false),
    (LK.importWic, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.Procedure{T}, T}, false),
    (LK.loadImport, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Bool}, false),
    (LK.atomFileContentHash, Tuple{T}, false),
    (LK.qlfSaveFileHash, Tuple{LK.wic_state{T}, T}, false),
    (LK.qlfActivateSource, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (
        LK.loadModuleProperties,
        Tuple{LK.PL_local_data{T}, LK.wic_state{T}, LK.module_t{T}, Bool},
        false
    ),
    (
        LK.loadPart,
        Tuple{
            LK.PL_local_data{T}, LK.wic_state{T},
            Union{Nothing, Base.RefValue{Union{Nothing, LK.module_t{T}}}}, Bool
        },
        false
    ),
    (
        LK.qlfLoad,
        Tuple{
            LK.PL_local_data{T}, LK.wic_state{T},
            Union{Nothing, Base.RefValue{Union{Nothing, LK.module_t{T}}}}
        },
        false
    ),
    (LK.loadInModule, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Bool}, false),
    (LK.loadStatement, Tuple{LK.PL_local_data{T}, LK.wic_state{T}, Int, Bool}, false),
    (LK.loadWicFd, Tuple{LK.PL_local_data{T}, LK.wic_state{T}}, false),
    (LK.loadWicFromStream, Tuple{LK.PL_local_data{T}, String, LK.IOSTREAM}, false),
    (LK.loadWicFile, Tuple{LK.PL_local_data{T}, String}, false),
    (
        LK.importDefinitionModule,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, LK.module_t{T},
            LK.Definition{T}, Int
        },
        false
    ),
    (LK.push_input_context, Tuple{LK.PL_local_data{T}, T}, false),
    (LK.pop_input_context, Tuple{LK.PL_local_data{T}}, false),
    (LK.pl_see, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.pl_seen, Tuple{LK.PL_local_data{T}}, false),
    # FILE6 (pl-file.c): see/1, seen/0, seeing/1, tell/1, append/1, telling/1, told/0, do_tell, findStreamFromFile
    (LK.do_tell, Tuple{LK.PL_local_data{T}, Int, T}, false),
    (LK.setStreamContextFlag, Tuple{LK.PL_global_data{T}, LK.IOSTREAM, Int}, false),
    (LK.findStreamFromFile, Tuple{LK.PL_global_data{T}, T, Int}, false),
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false) for
        f in (
            LK.pl_see1_va, LK.pl_seen0_va, LK.pl_seeing1_va, LK.pl_tell1_va,
            LK.pl_append1_va, LK.pl_telling1_va, LK.pl_told0_va
        )
    ]...,
    (LK.unify_text, Tuple{LK.PL_local_data{T}, Int, LK.PL_chars_t, Int}, false),
    (LK.string_x, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.get_positive_integer_or_unbound, Tuple{LK.PL_local_data{T}, Int}, false),
    (
        LK.sub_text,
        Tuple{LK.PL_local_data{T}, Int, Int, Int, Int, Int, LK.control_t{T}, Int},
        false
    ),
    (LK.PL_error_range, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.PL_get_char, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.PL_get_int64_ex, Tuple{LK.PL_local_data{T}, Int}, false),
    # MISC2: pl-privitf.c list building (src/pl-string.jl)
    (LK.allocList, Tuple{LK.PL_local_data{T}, Int, LK.list_ctx}, false),
    (LK.unifyList, Tuple{LK.PL_local_data{T}, Int, LK.list_ctx}, false),
    (LK.unifyDiffList, Tuple{LK.PL_local_data{T}, Int, Int, LK.list_ctx}, false),
    (LK.PL_get_pointer_ex, Tuple{LK.PL_local_data{T}, Int}, false),   # TB4e: pl-error.c PL_get_pointer_ex
    # LEFTROWS7: the remaining pl-error.c rows
    (LK.PL_get_char_ex, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.pl_get_uint64, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.PL_get_uint64_ex, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_get_arg_ex, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.PL_get_module_ex, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_representation_error, Tuple{LK.PL_local_data{T}, String}, false),
    (LK.PL_existence_error, Tuple{LK.PL_local_data{T}, String, Int}, false),
    (LK.PL_permission_error, Tuple{LK.PL_local_data{T}, String, String, Int}, false),
    (LK.evaluation_error, Tuple{LK.PL_local_data{T}, Int, T}, false),
    (LK.printMessagev, Tuple{LK.PL_local_data{T}, Symbol, Int}, false),
    (LK.PL_syntax_error, Tuple{LK.PL_local_data{T}, String, Nothing}, false),
    (LK.text_representation_error, Tuple{LK.PL_local_data{T}, LK.IOENC}, false),
    (LK.PL_text_recode, Tuple{LK.PL_local_data{T}, LK.PL_chars_t, LK.IOENC}, false),
    (LK.PL_release_stream, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    # P2: atomic_list_concat/2,3, atomics_to_string/2,3, sub_atom/5 (src/pl-prims.jl; pl-prims.c)
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false) for
        f in (
            LK.pl_atomic_list_concat3_va, LK.pl_atomic_list_concat2_va,
            LK.pl_atomics_to_string3_va, LK.pl_atomics_to_string2_va,
            LK.pl_sub_atom5_va,
            LK.pl_seek_list4_va, LK.pl_sub_atom_icasechk3_va                  # P2b
        )
    ]...,
    (
        LK.atomic_list_concat,
        Tuple{LK.PL_local_data{T}, Int, Int, Int, Int},
        false
    ),
    (LK.split_atom, Tuple{LK.PL_local_data{T}, Int, LK.PL_chars_t, Int}, false),
    # S2a: the boot-referenced stream predicates (src/os/pl-file.jl, src/os/pl-stream.jl; pl-file.c)
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false) for
        f in (
            LK.pl_prompt2_va, LK.pl_prompt1_1_va, LK.pl_push_input_context1_va,
            LK.pl_pop_input_context0_va, LK.pl_input_context1_va, LK.pl_ttyflush0_va,
            LK.pl_is_stream1_va, LK.pl_dalias_stream2_va, LK.pl_flush_output1_va,
            LK.pl_flush_output0_va, LK.pl_open_null_stream1_va,
            LK.pl_get_char2_va, LK.pl_peek_char2_va, LK.pl_skip2_va, LK.pl_get1_va,
            LK.pl_get2_va,
            LK.pl_get_char1_va, LK.pl_peek_char1_va, LK.pl_peek_code1_va,
            LK.pl_peek_code2_va,
            LK.pl_get_single_char1_va, LK.pl_dstream_property2_va,
            LK.pl_dstream_properties2_va, LK.pl_dstreams_properties2_va,
            LK.pl_set_stream2_va, LK.pl_set_prolog_IO3_va
        )
    ]...,
    # lane D: skip/1 (src/os/pl-file.jl; pl-file.c); flush_output/0 has its row in the S2a list above
    (LK.pl_skip1_va, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false),
    (LK.prompt1, Tuple{LK.PL_local_data{T}, T}, false),
    # FILE6 (pl-file.c): fill_buffer/1, peek_string/3, copy_stream_data/2,3
    (LK.copy_stream_data, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    [
        (f, Tuple{LK.PL_local_data{T}, Int, Int, LK.foreign_context{T}}, false) for
        f in (
            LK.pl_fill_buffer1_va, LK.pl_peek_string3_va, LK.pl_copy_stream_data3_va,
            LK.pl_copy_stream_data2_va, LK.pl_stream_pair3_va,
            LK.pl_read_pending_codes3_va, LK.pl_read_pending_chars3_va,
            LK.pl_protocol1_va, LK.pl_protocola1_va
        )
    ]...,
    (LK.unify_diff_list, Tuple{LK.PL_local_data{T}, Int, Int, Vector{Int}, Bool}, false),
    (LK.read_pending_input, Tuple{LK.PL_local_data{T}, Int, Int, Int, Bool}, false),
    (LK.openProtocol, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.flush_output, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_unify_char, Tuple{LK.PL_local_data{T}, Int, Int, Symbol}, false),
    (LK.get_char2, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.peek, Tuple{LK.PL_local_data{T}, Int, Int, Symbol}, false),
    (LK.skip, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.Sgetcode_intr, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Bool}, false),
    (LK.getSingleChar, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Bool}, false),
    (LK.PL_encoding_to_atom, Tuple{Type{T}, LK.IOENC}, false),
    (LK.unicode_atoms_to_atom, Tuple{Type{T}, LK.Sunicode_atoms_t}, false),
    (LK.term_stream_handle, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (
        LK.readLine,
        Tuple{LK.PL_local_data{T}, LK.IOSTREAM, LK.IOSTREAM, Vector{UInt8}},
        false
    ),
    (LK.acquire_stream_ref, Tuple{LK.PL_global_data{T}, LK.stream_ref}, false),
    (
        LK.save_stream_ref,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.stream_ref},
        false
    ),
    (LK.load_stream_ref, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK.write_stream_ref, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, LK.word, Int}, false),
    (LK.save_stream_ref, Tuple{LK.PL_local_data{T}, LK.word, LK.IOSTREAM}, false),
    (LK.getIOStreams, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),    # TOP1b F
    (LK._put_functor, Tuple{LK.PL_local_data{T}, Int, Symbol, Int}, false),
    [
        (f, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Int}, false) for
        f in (
            LK.stream_file_name_propery, LK.stream_mode_property, LK.stream_alias_prop,
            LK.stream_position_prop, LK.stream_end_of_stream_prop, LK.stream_error_prop,
            LK.stream_eof_action_prop, LK.stream_reposition_prop, LK.stream_tty_prop,
            LK.stream_bom_prop, LK.stream_newline_prop, LK.stream_encoding_prop,
            LK.stream_unicode_atoms_prop, LK.stream_reperror_prop,
            LK.stream_buffer_prop, LK.stream_buffer_size_prop,
            LK.stream_close_on_abort_prop,
            LK.stream_close_on_exec_prop, LK.stream_file_no_prop, LK.stream_locale_prop,
            LK.stream_nlink_prop, LK.stream_timeout_prop, LK.stream_type_prop,
            LK.stream_writeerror_prop
        )
    ]...,
    (LK.stream_input_prop, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK._std_fileno, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK.stream_output_prop, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (LK._unify_sym, Tuple{LK.PL_local_data{T}, Int, Symbol}, false),
    (LK.get_stream_property_def, Tuple{LK.PL_local_data{T}, Int}, false),
    (
        LK._call_stream_property,
        Tuple{LK.PL_local_data{T}, LK.IOSTREAM, LK.sprop, Int},
        false
    ),
    (LK.unify_stream_property_list, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Int}, false),
    (
        LK.unify_stream_property,
        Tuple{LK.PL_local_data{T}, LK.IOSTREAM, LK.sprop, Int},
        false
    ),
    (LK._PL_permission_error, Tuple{LK.PL_local_data{T}, Symbol, Symbol, Int}, false),
    (LK.set_stream, Tuple{LK.PL_local_data{T}, LK.IOSTREAM, Int, Symbol, Int}, false),
    (
        LK.prop_get_stream,
        Tuple{LK.PL_local_data{T}, T, Union{Nothing, LK.IOSTREAM}, Bool},
        false
    ),
    (LK.symbol_stream_pair_not_allowed, Tuple{LK.PL_local_data{T}, T}, false)
)

# TR1 A2b: the concrete stand-in for the map function `map_trie_node` takes (`map(tr, id)` returns `nothing` to go on).
_manifest_trie_map(tr, id) = nothing

# TR1 A2a — pl-trie.c: the trie, its children blocks, the node chunks and the blob (src/pl-trie.jl). The methods that take a
# trie (or the databases) are checked for every payload type; the ones on blocks, nodes and integers once, below.
# The functions a caller hands in (`vt` of clear_node, `free` of prune_trie) are `_manifest_sink`'s type, as elsewhere.
_manifest_tr1(T) = begin
    TR, GD, LD = LK.trie{T}, LK.PL_global_data{T}, LK.PL_local_data{T}
    ST = LK.trie_gen_state{T}
    SNK = typeof(_manifest_sink)
    (
        (LK.block_at, Tuple{TR, Int}, false),
        (LK.trie_create, Tuple{Type{T}}, false),
        (LK.release_node, Tuple{GD, TR, Int}, false),
        (LK.trie_discard_clause, Tuple{GD, TR}, false),
        (LK.trie_clause_refers_to_nodes, Tuple{GD, TR}, false),
        (LK.trie_discard_nodes, Tuple{GD, TR}, false),
        (LK.trie_restore_nodes, Tuple{GD, LD, TR}, false),
        (LK.trie_ensure_nodes, Tuple{GD, LD, TR}, false),
        (LK.clear_nodes, Tuple{GD, TR, Nothing}, false),
        (LK.clear_nodes, Tuple{GD, TR, SNK}, false),
        (LK.trie_clear_nodes, Tuple{GD, TR}, false),
        (LK.empty_trie, Tuple{GD, TR, Nothing}, false),
        (LK.empty_trie, Tuple{GD, TR, SNK}, false),
        (LK.trie_empty, Tuple{GD, TR}, false),
        (LK.trie_empty_take, Tuple{GD, TR, SNK}, false),
        (LK.trie_destroy, Tuple{GD, TR}, false),
        (LK.trie_clean, Tuple{GD, TR}, false),
        (LK.acquire_trie, Tuple{TR}, false),
        (LK.release_trie, Tuple{GD, TR}, false),
        (LK.get_child, Tuple{TR, Int, UInt64}, false),
        (LK.next_child!, Tuple{TR, LK.child_iter}, false),
        (LK.is_leaf_trie_node, Tuple{TR, Int}, false),
        (LK.trie_single_value_node, Tuple{TR}, false),
        (LK.free_block, Tuple{TR, Int}, false),
        (LK.retire_block, Tuple{TR, Int}, false),
        (LK.free_lingering_blocks, Tuple{TR}, false),
        (LK.new_block, Tuple{TR, Int}, false),
        (LK.add_child, Tuple{TR, Int, Int}, false),
        (LK.replace_block, Tuple{TR, Int, Int}, false),
        (LK.replace_block, Tuple{TR, Int, Int, Union{Nothing, LD}}, false),
        (LK.compact_children, Tuple{TR, Int}, false),
        (LK.compact_children, Tuple{TR, Int, Union{Nothing, LD}}, false),
        (LK.delete_child, Tuple{TR, Int, Int, Bool}, false),
        (LK.delete_child, Tuple{TR, Int, Int, Bool, Union{Nothing, LD}}, false),
        (LK.new_node_slot!, Tuple{TR, LK.trie_node}, false),
        (LK.alloc_trie_node, Tuple{TR}, false),
        (LK.new_trie_node, Tuple{TR, UInt64}, false),
        (LK.free_trie_node, Tuple{TR, Int, Union{Nothing, LK.PL_global_data{T}}}, false),
        (LK.free_node_chunks, Tuple{TR, Union{Nothing, LK.PL_global_data{T}}}, false),
        (LK.sweep_node_chunks, Tuple{TR, Union{Nothing, LK.PL_global_data{T}}}, false),
        (LK.clear_node, Tuple{GD, TR, Int, Int, Nothing}, false),
        (LK.clear_node, Tuple{GD, TR, Int, Int, SNK}, false),
        (LK.destroy_node, Tuple{GD, TR, Int}, false),
        (LK.prune_node, Tuple{GD, TR, Int}, false),
        (LK.prune_node, Tuple{GD, TR, Int, Union{Nothing, LD}}, false),
        (LK.prune_trie, Tuple{GD, TR, Int}, false),
        (LK.prune_trie, Tuple{GD, TR, Int, SNK}, false),
        (
            LK.prune_trie,
            Tuple{GD, TR, Int, Nothing, LD},     # the form the callers use (pl-tabling.jl: `free` nothing, `ld` given); an abstract `Function` makes `free(n)` a dispatch
            false
        ),
        (LK.insert_child, Tuple{TR, Int, UInt64}, false),
        (LK.follow_node, Tuple{TR, Int, UInt64, Bool}, false),
        # TRIECH: the allocation pool of a trie (pl-trie.c trie_create ... free_chunk_list)
        (LK.trie_create, Tuple{LD, Type{T}, Union{Nothing, LK.alloc_pool}}, false),
        (LK.trie_alloc_from_pool, Tuple{TR, Int}, false),
        (LK.trie_alloc_from_pool, Tuple{TR, Int, Union{Nothing, LD}}, false),
        (LK.free_trie_struct, Tuple{TR, Union{Nothing, LK.alloc_pool}}, false),
        (
            LK.free_chunk_list,
            Tuple{
                TR,
                Union{Nothing, LK.trie_node_chunk},
                Union{Nothing, LK.PL_global_data{T}}
            },
            false
        ),
        (LK.markAtomsInTries, Tuple{LK.PL_global_data{T}}, false),
        (LK.freeZombieTrieChunks, Tuple{LK.PL_global_data{T}}, false),
        (LK.new_block, Tuple{TR, Int, Union{Nothing, LD}}, false),
        (LK.add_child, Tuple{TR, Int, Int, Union{Nothing, LD}}, false),
        (LK.alloc_trie_node, Tuple{TR, Union{Nothing, LD}}, false),
        (LK.new_trie_node, Tuple{TR, UInt64, Union{Nothing, LD}}, false),
        (LK.insert_child, Tuple{TR, Int, UInt64, Union{Nothing, LD}}, false),
        (LK.follow_node, Tuple{TR, Int, UInt64, Bool, Union{Nothing, LD}}, false),
        (LK.prune_error, Tuple{GD, TR, Int}, false),
        (LK.prune_error, Tuple{GD, TR, Int, Union{Nothing, LD}}, false),
        (LK.trie_of_word, Tuple{GD, UInt64}, false),
        (LK.write_trie_ref, Tuple{GD, LK.IOSTREAM, UInt64, Int}, false),     # LEFTROWS14c (pl-trie.c)
        (LK.trie_symbol, Tuple{GD, TR}, false),
        (LK.symbol_trie, Tuple{GD, UInt64}, false),
        (LK.unify_trie, Tuple{GD, LD, Int, TR}, false),
        (LK.get_trie, Tuple{GD, LD, Int}, false),
        (LK.get_trie_noex, Tuple{GD, LD, Int}, false),
        (LK.trie_error, Tuple{LD, Int, Int}, false),
        (LK.trie_trie_error, Tuple{GD, LD, Int, TR}, false),
        # the children accessors, the no-op write lock and the atom-GC refusals of pl-trie.c
        (LK.load_children, Tuple{TR, Int}, false),
        (LK.publish_children!, Tuple{TR, Int, Int}, false),
        (LK.lock_children, Tuple{Union{Nothing, LD}, TR, Int}, false),
        (LK.lock_arena, Tuple{TR}, false),                         # S13TRIECAS
        (LK.TRIE_COUNT_INC, Tuple{TR, Val{:node_count}}, false),
        (LK.TRIE_COUNT_INC, Tuple{TR, Val{:value_count}}, false),
        (LK.TRIE_COUNT_DEC, Tuple{TR, Val{:node_count}}, false),
        (LK.TRIE_COUNT_DEC, Tuple{TR, Val{:value_count}}, false),
        (LK.write_trie_ref, Tuple{GD, UInt64}, false),
        (LK.release_trie_ref, Tuple{GD, UInt64}, false),
        # S13TRIEAG: the same with the thread's `ld`, for the atom releases
        (LK.release_node, Tuple{GD, TR, Int, LD}, false),
        (LK.release_trie_value, Tuple{GD, TR, LD}, false),
        (LK.release_value, Tuple{GD, TR, UInt64, LD}, false),
        (LK.trie_discard_clause, Tuple{GD, TR, LD}, false),
        (LK.trie_discard_nodes, Tuple{GD, TR, LD}, false),
        (LK.trie_maybe_discard_nodes, Tuple{GD, TR, LD}, false),
        (LK.clear_nodes, Tuple{GD, TR, Nothing, LD}, false),
        (LK.clear_nodes, Tuple{GD, TR, SNK, LD}, false),
        (LK.trie_clear_nodes, Tuple{GD, TR, LD}, false),
        (LK.empty_trie, Tuple{GD, TR, Nothing, LD}, false),
        (LK.empty_trie, Tuple{GD, TR, SNK, LD}, false),
        (LK.trie_empty, Tuple{GD, TR, LD}, false),
        (LK.trie_empty_take, Tuple{GD, TR, SNK, LD}, false),
        (LK.trie_destroy, Tuple{GD, TR, LD}, false),
        (LK.trie_clean, Tuple{GD, TR, LD}, false),
        (LK.release_trie, Tuple{GD, TR, LD}, false),
        (LK.free_trie_node, Tuple{TR, Int, Union{Nothing, GD}, LD}, false),
        (
            LK.free_chunk_list,
            Tuple{TR, Union{Nothing, LK.trie_node_chunk}, Union{Nothing, GD}, LD},
            false
        ),
        (LK.free_node_chunks, Tuple{TR, Union{Nothing, GD}, LD}, false),
        (LK.sweep_node_chunks, Tuple{TR, Union{Nothing, GD}, LD}, false),
        (LK.clear_node, Tuple{GD, TR, Int, Int, Nothing, LD}, false),
        (LK.clear_node, Tuple{GD, TR, Int, Int, SNK, LD}, false),
        (LK.destroy_node, Tuple{GD, TR, Int, LD}, false),
        (LK.set_trie_value_word, Tuple{GD, TR, Int, UInt64, LD}, false),
        (LK.trie_release_value, Tuple{GD, TR, UInt64, LD}, false),
        (LK.trie_delete, Tuple{GD, TR, Int, Bool, LD}, false),
        (LK.clear_trie_state!, Tuple{GD, LK.foreign_state_pool{ST}, Int, LD}, false),
        (LK.clear_trie_gen_state, Tuple{GD, LK.foreign_state_pool{ST}, Int, LD}, false),
        (LK.release_trie_ref, Tuple{GD, UInt64, LD}, false),
        (LK.release_key, Tuple{LK.atoms_t, UInt64, LD}, false),
        (LK.release_chunk_keys, Tuple{LK.atoms_t, LK.trie_node_chunk, LD}, false),
        (LK.save_trie, Tuple{GD, LD, UInt64}, false),
        (LK.load_trie, Tuple{LD, LK.IOSTREAM}, false),
        (LK.write_trie_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_trie, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.unify_node_id, Tuple{LD, Int, TR, Int, Nothing}, false),
        (LK.start_trie_code, Tuple{LK.trie_compile_state{T}}, false),
        (LK.clean_trie_compile_state, Tuple{LK.trie_compile_state{T}}, false),
        # TR1 A2b: the indirect table, the lookup, the flat lookup and insert, the walk and the statistics
        (LK.new_indirect_table, Tuple{Type{T}}, false),
        (LK.rehash_indirect_table, Tuple{LK.indirect_table{T}}, false),   # MISC2; false: it builds the new buckets
        (LK.destroy_indirect_table, Tuple{TR}, false),
        (LK.indirect_tagex, Tuple{T}, false),
        (LK.intern_indirect, Tuple{LK.indirect_table{T}, T, Bool}, false),
        (LK.extern_indirect, Tuple{LK.indirect_table{T}, UInt64}, false),
        (LK.extern_indirect_no_shift, Tuple{LK.indirect_table{T}, UInt64}, false),
        (LK.trie_intern_indirect, Tuple{TR, T, Bool}, false),
        (LK.trie_deref, Tuple{LD, Int}, false),
        (
            LK.trie_lookup_abstract,
            Tuple{
                LD,
                TR,
                Int,
                Int,
                Bool,
                Union{Nothing, LK.size_abstract},
                Union{Nothing, Vector{Int}}
            },
            false
        ),
        (LK.follow_node_add, Tuple{TR, Int, UInt64}, false),
        (LK.follow_node_add, Tuple{TR, Int, UInt64, Union{Nothing, LD}}, false),
        (
            LK.trie_lookup_flat,
            Tuple{GD, LD, TR, Int, LK.Definition{T}, Vector{Int}, Vector{Int}},
            false
        ),
        (LK.trie_insert_flat, Tuple{LD, TR, Int}, false),
        (LK.is_ground_trie_node, Tuple{TR, Int}, false),
        (LK.map_trie_node, Tuple{TR, Int, typeof(_manifest_trie_map)}, false),
        (
            LK.map_trie_node,
            Tuple{TR, Int, typeof(LK.update_subsuming_answer), LK.sa_context{T}},
            false
        ),
        (LK._map_without_context, Tuple{TR, Int, typeof(_manifest_trie_map)}, false),
        (LK.stat_node, Tuple{LK.trie_stats, TR, Int}, false),
        (LK.stat_trie, Tuple{LK.PL_global_data{T}, TR, LD}, false),
        (LK.trie_table_size, Tuple{TR}, false),
        # TR1 B1: the values of the nodes (`release_value` takes the trie since B1), the recorded value `variantRecords` compares
        (LK.release_value, Tuple{GD, TR, UInt64}, false),
        (LK.release_trie_value, Tuple{GD, TR}, false),
        (LK.variantRecords, Tuple{LK.record{T}, LK.record{T}}, false),
        (LK.new_record_value!, Tuple{TR, LK.record{T}}, false),
        (LK.record_of_value, Tuple{TR, UInt64}, false),
        (LK.erase_value!, Tuple{GD, TR, UInt64}, false),
        (LK.intern_value, Tuple{LD, TR, Int}, false),
        (LK.equal_value, Tuple{TR, UInt64, UInt64}, false),
        (LK.unify_value, Tuple{LD, TR, Int, UInt64}, false),
        (LK.put_trie_value, Tuple{LD, TR, Int, Int}, false),
        (LK.set_trie_value_word, Tuple{GD, TR, Int, UInt64}, false),
        (LK.set_trie_value, Tuple{GD, LD, TR, Int, Int}, false),
        (LK.trie_release_value, Tuple{GD, TR, UInt64}, false),
        (LK.trie_delete, Tuple{GD, TR, Int, Bool}, false),
        (LK.get_trie_nodes, Tuple{GD, LD, Int}, false),
        (LK.trie_lookup, Tuple{LD, TR, Int, Int, Bool, Union{Nothing, Vector{Int}}}, false),
        # TR1 B2: unifying a term with the keys of a node
        (LK.ukey_state, Tuple{TR, Int}, false),
        (LK.find_var!, Tuple{LK.ukey_state{T}, Int}, false),
        (LK.destroy_ukey_state, Tuple{LK.ukey_state{T}}, false),
        (LK.unify_key, Tuple{LD, LK.ukey_state{T}, UInt64}, false),
        (LK.unify_trie_term, Tuple{LD, TR, Int, Int}, false),
        (LK.unify_trie_term_pass, Tuple{LD, TR, Int, Int}, false),
        (LK.unify_trie_term_nolock, Tuple{LD, TR, Int, Int}, false),
        # TR1 B3: the predicates and the function trie_insert
        (
            LK.trie_insert,
            Tuple{GD, LD, Int, Int, Int, Bool, Union{Nothing, LK.size_abstract}},
            false
        ),
        (LK.trie_node_handle, Tuple{TR, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_trie_new1_va, LK.pl_is_trie1_va, LK.pl_trie_destroy1_va,
                LK.pl_trie_insert2_va, LK.pl_trie_insert3_va, LK.pl_trie_insert4_va,
                LK.pl_trie_insert_abstract3_va, LK.pl_trie_update3_va,
                LK.pl_trie_lookup3_va,
                LK.pl_trie_delete3_va, LK.pl_trie_term2_va,
                # SURGE-S24: the O_NESTED_TRIES functions (not registered)
                LK.pl_trie_insert_insert3_va, LK.pl_trie_lookup_gen3_va,
                LK.pl_trie_lookup_delete3_va
            )
        ]...,
        # TR2: trie_gen/2,3, $trie_gen_node/3 and $trie_property/2 (src/pl-trie.jl): the records, the pooled state, the walk
        (LK.trie_gen_state{T}, Tuple{}, false),
        (LK.foreign_state_pool{LK.trie_gen_state{T}}, Tuple{}, false),
        (
            LK.alloc_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.trie_gen_state{T}}},
            false
        ),
        (
            LK.free_foreign_state!,
            Tuple{LK.foreign_state_pool{LK.trie_gen_state{T}}, Int},
            false
        ),
        (LK.init_trie_state!, Tuple{LD, ST, TR, Int, Int}, false),
        (LK.add_branch!, Tuple{ST, Int, Int}, false),
        (LK.push_choice!, Tuple{ST}, false),
        (LK.pop_choice!, Tuple{ST, Int}, false),
        (LK.clear_trie_state!, Tuple{GD, LK.foreign_state_pool{ST}, Int}, false),
        (LK.clear_trie_gen_state, Tuple{GD, LK.foreign_state_pool{ST}, Int}, false),
        (LK.gen_state_leaf, Tuple{ST}, false),
        (LK.check_epoch!, Tuple{LD, ST}, false),
        (LK.drop_frames!, Tuple{ST, Int}, false),
        (LK.enter_query_compound!, Tuple{LD, ST, LK.qcursor, Int}, false),
        (LK.pop_query_frame!, Tuple{ST, LK.qcursor}, false),
        (LK.concrete_ahead, Tuple{ST, LK.qcursor}, false),
        (LK.peek_query, Tuple{LD, ST, LK.qcursor}, false),
        (LK.align_pruning_key!, Tuple{LD, ST, LK.qcursor, UInt64}, false),
        (LK.align_key!, Tuple{LD, ST, LK.qcursor, UInt64}, false),
        (LK.keep_cursor!, Tuple{ST, LK.trie_branch, LK.qcursor}, false),
        (LK.advance_node!, Tuple{ST, Int}, false),
        (LK.add_choice!, Tuple{LD, ST, LK.qcursor, Int}, false),
        (LK.descent_node!, Tuple{LD, ST, LK.qcursor, Int}, false),
        (LK.restore_cursor!, Tuple{LD, ST, Int, LK.qcursor}, false),
        (LK.next_choice0!, Tuple{LD, ST, Bool}, false),
        (LK.next_choice!, Tuple{LD, ST, Bool}, false),
        (LK.unify_trie_path!, Tuple{LD, ST, Int}, false),
        (LK.trie_gen_unify_data, Tuple{LD, TR, Int, Int, Int, Int}, false),
        (
            LK.trie_gen_raw,
            Tuple{LD, Union{Nothing, TR}, Int, Int, Int, Int, Int, LK.control_t{T}},
            false
        ),
        (LK.trie_gen, Tuple{GD, LD, Int, Int, Int, Int, Int, Int, LK.control_t{T}}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_trie_gen3_va, LK.pl_trie_gen2_va, LK.pl_trie_gen_node3_va,
                LK.pl_trie_property2_va
            )
        ]...
    )
end

# TR2: the entries of src/pl-trie.jl that name no term type (listed once, not once per type)
const _MANIFEST_TR2_FREE = (
    (LK.qcursor, Tuple{}, false), (LK.trie_choice, Tuple{}, false),
    (LK.trie_branch, Tuple{}, false),
    (LK.copy_cursor!, Tuple{LK.qcursor, LK.qcursor}, false),
    (LK.root_cursor!, Tuple{LK.qcursor, Bool}, false),
    (LK.skip_query!, Tuple{LK.qcursor}, false)
)

# TR4 — pl-trie.c compile_trie and its emitters (src/pl-trie.jl), the engine helpers of the T_* instructions (src/pl-wam.jl: the trie state
# words in four global cells, the `'$targp'/3` argument stack, the TRIE_TRY choice point). Every function takes a trie, the compile state or
# the local data, so each is checked for every payload type; none is type-free. The engine bodies themselves (S_TRIE_GEN, T_*) are labels of
# PL_next_solution_guarded, reached by its entry; the T_* bodies outlined from it (T27, `_vmi_t_*`) are entries of their own, below.
_manifest_tr4(T) = begin
    TR, GD, LD = LK.trie{T}, LK.PL_global_data{T}, LK.PL_local_data{T}
    ST, DEF, CL = LK.trie_compile_state{T}, LK.Definition{T}, LK.Clause{T}
    C, W, ARGP = LK.code, LK.word, LK.argp_t{T}
    (
        (LK.initTries!, Tuple{GD}, false),
        (LK.trie_maybe_discard_nodes, Tuple{GD, TR}, false),
        (LK._trie_clause_cref, Tuple{GD, TR, UInt64}, false),
        (LK.init_trie_compile_state, Tuple{TR}, false),
        (LK.add_vmi!, Tuple{ST, C}, false),
        (LK.add_vmi_d!, Tuple{ST, C, C}, false),
        (LK.add_vmi_w!, Tuple{ST, C, W}, false),
        (LK.add_else!, Tuple{ST}, false),
        (LK.add_vmi_else_d!, Tuple{ST, C, C}, false),
        (LK.add_vmi_else_w!, Tuple{ST, C, W}, false),
        (LK.fixup_else!, Tuple{ST}, false),
        (LK.add_literal!, Tuple{ST, T}, false),
        (LK.add_indirect!, Tuple{ST, C, T}, false),
        (LK.add_smallint!, Tuple{ST, C, C, W}, false),
        (LK.add_vmi_else_i!, Tuple{ST, C, C, W}, false),
        (LK.compile_trie_value, Tuple{LD, Int, ST}, false),
        (LK.compile_trie_node, Tuple{LD, Int, ST}, false),
        (LK.fixup_last_fail!, Tuple{ST}, false),
        (LK.create_trie_clause, Tuple{GD, DEF, ST}, false),
        (LK.compile_trie_code, Tuple{LD, TR, C, ST}, false),
        (LK.compile_trie, Tuple{GD, LD, DEF, TR}, false),
        (LK.set_trie_clause_general_undefined, Tuple{GD, CL}, false),
        (LK.pl_trie_compile2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # the engine helpers (src/pl-wam.jl)
        (LK._trie_state_cell, Tuple{LD, Int, Int}, false),
        (LK._trie_set_offset!, Tuple{LD, Int, W}, false),
        (LK._trie_var_slot, Tuple{LD, Int, Int}, false),
        (LK._trie_current, Tuple{LD, Int}, false),
        (LK._trie_deref_current, Tuple{LD, Int}, false),
        (LK._trie_save_state!, Tuple{LD, Int}, false),
        (LK._trie_next_arg!, Tuple{LD, Int}, false),
        (LK._functor_targp3, Tuple{LD}, false),
        (LK._functor_plus, Tuple{LD, Int}, false),
        (LK._trie_push_argp!, Tuple{LD, Int}, false),
        (LK._trie_pop_argp!, Tuple{LD, Int}, false),
        (LK._trie_unwind_argp!, Tuple{LD, Int}, false),
        (LK._trie_try!, Tuple{LD, Int, Int}, false),
        # the T_* bodies outlined from the run loop (T27): each called by its label of PL_next_solution_guarded
        (LK._vmi_t_try!, Tuple{LD, Int, Int, ARGP, Vector{C}, Vector{T}, Int, Int}, false),
        (
            LK._vmi_t_trie_gen!,
            Tuple{LD, Int, Int, ARGP, Vector{C}, Vector{T}, Int, Int, Int, W},
            false
        ),
        (
            LK._vmi_t_functor!,
            Tuple{LD, Int, Int, ARGP, Vector{C}, Vector{T}, Int, W},
            false
        ),
        (LK._vmi_t_popn!, Tuple{LD, Int, Int}, false),
        (LK._vmi_t_var!, Tuple{LD, Int, Int, ARGP, Vector{C}, Vector{T}, Int, Int}, false),
        (
            LK._vmi_t_attvara!,
            Tuple{LD, Int, Int, ARGP, Vector{C}, Vector{T}, Int, Int},
            false
        ),
        (LK._vmi_t_attvarz!, Tuple{LD, Int, Int, Bool}, false),
        (LK._vmi_t_float!, Tuple{LD, Int, Vector{C}, Vector{T}, Int}, false),
        (LK._vmi_t_string!, Tuple{LD, Int, Vector{C}, Vector{T}, Int}, false),
        (LK._vmi_t_const!, Tuple{LD, Int, W}, false),
        (LK._trie_const_word, Tuple{LD, W, Vector{T}}, false)    # S13COVK
    )
end

# TAB1 TB6 — the incremental dependency graph: pl-idgset.c (src/pl-idgset.jl) and the IDG blocks of pl-tabling.c
# (src/pl-tabling.jl). The pointer type of the edge sets is the node, `idg_node{T}`, so the sets, blocks, registry and the
# functions on them are checked for every payload type; the ones on integers and the no-op reader hooks once, below.
_manifest_tb6(T) = begin
    TR, D, LD = LK.trie{T}, LK.Definition{T}, LK.PL_local_data{T}
    IN, ES = LK.idg_node{T}, LK.idg_edge_state{T}
    SET, BLK, ENUM, REG = LK.idg_set{IN},
    LK.idg_set_block{IN}, LK.idg_set_enum{IN},
    LK.idg_registry{IN}
    PL, LING = Union{Nothing, LK.alloc_pool}, Union{Nothing, IN}
    CTX = Tuple{LD, IN}
    (
        # pl-idgset.c: blocks, sets, enumeration, the registry
        (LK.block_index, Tuple{BLK}, false),
        (LK.hash_slot, Tuple{IN, Int}, false),
        (LK.new_block, Tuple{LD, Type{IN}, Int, PL}, false),
        (LK.free_block_now, Tuple{BLK, PL}, false),
        (LK.free_block, Tuple{BLK, PL}, false),
        (LK.retire_block, Tuple{BLK, LING, PL}, false),
        (LK.idg_set_free_lingering, Tuple{IN, PL}, false),
        (LK.index_insert, Tuple{BLK, IN, Int}, false),
        (Base.deepcopy_internal, Tuple{BLK, IdDict{Any, Any}}, false),   # S13TAB4; allow-any: deepcopy's own stack-dict type
        (LK.find_pos, Tuple{BLK, IN}, false),
        (LK.append, Tuple{BLK, IN}, false),
        (LK.grow_block, Tuple{LD, BLK, PL}, false),
        (LK.lock_set, Tuple{LD, SET, LING}, false),
        (LK.idg_set_add, Tuple{LD, SET, IN, LING, PL}, false),
        (LK.idg_set_delete, Tuple{LD, SET, IN, LING, PL}, false),
        (LK.idg_set_contains, Tuple{SET, IN}, false),
        (LK.idg_set_size, Tuple{SET}, false),
        (LK.idg_set_sizeof, Tuple{SET}, false),
        (LK.sizeofTablePP, Tuple{IdDict{IN, LK.idg_mdep{T, IN}}}, false),
        (LK.idg_set_lingering_sizeof, Tuple{BLK}, false),
        (
            LK.idg_set_clear,
            Tuple{LD, SET, typeof(LK.idg_free_affected), CTX, LING, PL},
            false
        ),
        (
            LK.idg_set_clear,
            Tuple{LD, SET, typeof(LK.idg_free_dependent), CTX, LING, PL},
            false
        ),
        (
            LK.idg_set_clear,
            Tuple{LD, SET, typeof(LK.idg_free_mdeps_affected), CTX, LING, PL},
            false
        ),
        (LK.idg_set_clear, Tuple{LD, SET, Nothing, CTX, LING, PL}, false),
        (LK.idg_set_clear, Tuple{LD, SET, Nothing, Nothing, LING, PL}, false),
        (LK.idg_set_enum_init, Tuple{SET}, false),
        (LK.idg_set_is_empty, Tuple{SET}, false),
        (LK.idg_set_next, Tuple{ENUM}, false),
        (LK.idg_free_or_defer, Tuple{typeof(LK.free_block_now), BLK, PL}, false),
        (LK.idg_free_or_defer, Tuple{typeof(LK.free_registry_now), REG, Nothing}, false),
        (LK.idg_free_or_defer, Tuple{typeof(LK.idg_free_node), IN, PL}, false),
        (LK.idg_registry_new, Tuple{Type{IN}}, false),
        (LK.free_registry_now, Tuple{REG, Nothing}, false),
        (LK.idg_registry_add, Tuple{LD, REG, IN, PL}, false),
        (LK.idg_registry_delete, Tuple{REG, Int}, false),
        (LK.idg_registry_release, Tuple{REG}, false),
        (LK.idg_registry_release_n, Tuple{REG, Int}, false),
        (LK.idg_registry_count, Tuple{REG}, false),
        (LK.idg_registry_sizeof, Tuple{REG}, false),
        (LK.idg_registry_get, Tuple{REG, Int}, false),
        # pl-tabling.c: IDG construction, the current node, the dynamic-call edge
        (LK.idg_pool, Tuple{LD, IN}, false),
        (LK.idg_trie_pool, Tuple{LD, TR}, false),
        (LK.idg_new, Tuple{LD, TR}, false),
        (LK.idg_new_registered, Tuple{LD, TR}, false),
        (LK.idg_release_registry, Tuple{LD}, false),
        (LK.idg_mono_deps, Tuple{IN}, false),
        (LK.idg_mono_index, Tuple{IN}, false),
        (LK.idg_mono_index_deps, Tuple{IN}, false),
        (LK.idg_ensure_mono, Tuple{LD, IN}, false),
        (LK.idg_lingering, Tuple{LD, IN}, false),
        (LK.idg_mdeps, Tuple{IN, IN}, false),
        (LK.idg_clean_affected, Tuple{LD, IN}, false),
        (LK.idg_clean_dependent, Tuple{LD, IN}, false),
        (LK.idg_reset, Tuple{LD, IN}, false),
        (LK.idg_free_node, Tuple{IN, PL}, false),
        (LK.idg_destroy, Tuple{LD, IN}, false),
        (LK.idg_free_mdeps_affected, Tuple{IN, CTX}, false),
        (LK.idg_destroy_private, Tuple{LD, IN}, false),
        # `idg_free_mdeps` is listed in `_manifest_tb7` (its monotonic home); a second entry here made the manifest list it twice,
        # once per term type (2026-11-14, ci/tabint2 shard 3: 5583 entries, 5580 distinct)
        (LK.idg_free_affected, Tuple{IN, CTX}, false),
        (LK.idg_free_dependent, Tuple{IN, CTX}, false),
        (LK.idg_dependency_error, Tuple{LD, IN, IN}, false),
        (LK.idg_dependency_error_dyncall, Tuple{LD, IN, Int}, false),
        (LK.idg_add_child, Tuple{LD, IN, IN, Int, Int}, false),
        (LK.idg_add_edge_halves, Tuple{LD, IN, IN, Int}, false),
        (LK.idg_init_variant, Tuple{LD, TR, Union{Nothing, D}, Int}, false),
        (LK.set_idg_current, Tuple{LD, Union{Nothing, TR}}, false),
        (LK.idg_current, Tuple{LD}, false),
        (LK.idg_add_edge, Tuple{LD, TR, Union{Nothing, TR}}, false),
        (LK.trie_for_dynamic_predicate, Tuple{LD, Union{Nothing, D}, TR, Int}, false),
        (LK.idg_add_dyncall, Tuple{LD, Union{Nothing, D}, TR, Int}, false),
        (LK.incr_dynamic_call, Tuple{LD, D, Int, TR}, false),
        # pl-tabling.c: change propagation, edge enumeration, the summaries
        (LK.idg_changed_loop, Tuple{LD, LK.idg_propagate_state{T}, Int}, false),
        (LK.idg_propagate_change, Tuple{LD, IN, Int}, false),
        (LK.change_incomplete_error, Tuple{LD, TR}, false),
        (LK.idg_need_invalidated, Tuple{LD, IN}, false),
        (LK.idg_changed, Tuple{LD, TR, Int}, false),
        (LK.advance_idg_edge_state, Tuple{LD, ES}, false),
        (LK.free_idg_edge_state, Tuple{LD, ES, Int}, false),
        (LK.save_idg_edge_state, Tuple{LD, ES, Int}, false),
        (
            LK.idg_edge_gen,
            Tuple{LD, Int, Int, Int, Int, Int, Int, Int, Int, LK.control_t{T}},
            false
        ),
        (LK.table_status_reeval_wait, Tuple{LD, TR}, false),
        (LK.idg_reader_registry, Tuple{LD, Int}, false),
        (LK.idg_thread_summary, Tuple{LD, Int}, false),
        (LK.pair_map_init, Tuple{Type{T}}, false),
        (LK.pair_map_free, Tuple{LK.pair_map{T}}, false),
        (LK.pair_map_find, Tuple{LK.pair_map{T}, D, Union{Nothing, D}}, false),
        (LK.pair_map_get, Tuple{LK.pair_map{T}, D, Union{Nothing, D}}, false),
        (LK.unify_pred_pi, Tuple{LD, Int, D}, false),
        # pl-tabling.c: reevaluation
        (LK.tt_has_modified_dependencies, Tuple{LD, TR}, false),
        (LK.reeval_prep_node, Tuple{LD, TR, Int}, false),
        (LK.prepare_reeval, Tuple{LD, TR}, false),
        (LK.reeval_complete_node, Tuple{LD, TR, Int}, false),
        (LK.reeval_complete, Tuple{LD, TR}, false),
        (LK.reset_evaluate_node, Tuple{LD, TR, Int}, false),
        (LK.reset_reevaluation, Tuple{LD, TR}, false),
        # the foreign predicates (PL_predicates_from_tabling: the `$idg_*` and `$tbl_reeval_*` predicates)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_idg_add_edge1_va, LK.pl_idg_set_current2_va,
                LK.pl_idg_add_dyncall1_va,
                LK.pl_idg_set_current1_va, LK.pl_idg_reset_current0_va,
                LK.pl_idg_edge3_va,
                LK.pl_idg_false_edge3_va, LK.pl_idg_changed1_va,
                LK.pl_idg_falsecount2_va,
                LK.pl_idg_set_falsecount2_va, LK.pl_idg_forced1_va,
                LK.pl_idg_thread_summary3_va,
                LK.pl_idg_thread_space2_va, LK.pl_idg_predicate_edges3_va,
                LK.pl_tbl_reeval_wait2_va,
                LK.pl_tbl_reeval_prepare_top2_va, LK.pl_tbl_reeval_prepare2_va,
                LK.pl_tbl_reeval_abandon1_va
            )
        ]...
    )
end

# TAB1 TB6: the functions of pl-idgset.c that name no term type (src/pl-idgset.jl); the reader hooks are no-ops without threads
const _MANIFEST_TB6_FREE = (
    (LK.sizeof_block, Tuple{Int, Int}, false),
    (LK.initIDGReaders, Tuple{}, false),
    (LK.idg_reader_enter, Tuple{}, false),
    (LK.idg_reader_exit, Tuple{}, false),
    (LK.reg_block, Tuple{Int}, false),
    (LK.reg_block_size, Tuple{Int}, false)
)

# SMALLGAP3: pl-rsort.c `sort_r` (src/pl-rsort.jl): the comparison is a function argument, so the entry names a concrete one
_smallgap3_cmp(a::Int, b::Int, arg::Int)::Int = (a - b) * arg
const _MANIFEST_SMALLGAP3_FREE = (
    (LK.sort_r!, Tuple{Vector{Int}, typeof(_smallgap3_cmp), Int}, false),
    (LK.nested_cmp, Tuple{typeof(_smallgap3_cmp), Int, Int, Int}, false)
)

# TAB1 TB7 — monotonic tabling: the MONOTONIC TABLING block of src/pl-tabling.jl (pl-tabling.c:9883-11100) and its sixteen
# foreign predicates. The dependency chains are `idg_mdep{T, idg_node{T}}` (`LK.IdgMdep{T}`), so every function is checked for
# every payload type. `idg_free_mdeps` gained its `ld` argument (its TB6 entry changed with it).
_manifest_tb7(T) = begin
    TR, LD, GD = LK.trie{T}, LK.PL_local_data{T}, LK.PL_global_data{T}
    IN, MD = LK.idg_node{T}, LK.IdgMdep{T}
    UMD = Union{Nothing, IN, MD}
    (
        # the dependency records: references, hashing, find, free
        (LK.mono_trie_atom, Tuple{GD, TR}, false),
        (LK.mdep_ref!, Tuple{LD, MD}, false),
        (LK.mdep_of_ref, Tuple{LD, Int}, false),
        (LK.mdep_hash, Tuple{LD, Int}, false),
        (LK.new_mdep, Tuple{LD, Int, IN}, false),
        (LK.find_dep, Tuple{LD, Union{IN, MD}, Int}, false),
        (LK.free_mdep, Tuple{LD, MD}, false),
        # the mono index of a source node
        (LK.mono_index_key, Tuple{LD, IN, Int, Int}, false),
        (LK.mono_index_find, Tuple{LD, IN, IN, Int}, false),
        (LK.mono_index_insert, Tuple{LD, IN, IN, MD, Int}, false),
        (LK.mono_index_build, Tuple{LD, IN}, false),
        (LK.mono_index_release, Tuple{LK.PL_global_data{T}, IN}, false),
        (LK.mono_index_release, Tuple{LK.PL_global_data{T}, IN, Union{Nothing, LD}}, false),
        (LK.mono_indexable, Tuple{GD, IN}, false),
        # the answer queues
        (LK._unregister_queued, Tuple{LD, Vector{Int}, UnitRange{Int}}, false),
        (LK.mono_answer_live, Tuple{GD, TR, Int}, false),
        (LK.mdep_queue_answer, Tuple{LD, MD, Int}, false),
        (LK.mdep_unify_answers, Tuple{LD, TR, Int, MD}, false),
        (LK.mdep_empty_queue, Tuple{LD, MD, Int}, false),
        (LK.mdep_empty_queues, Tuple{LD, MD}, false),
        (LK.mdep_empty_queues, Tuple{LD, IN}, false),
        (LK.free_mdep_chain, Tuple{LD, IN, MD}, false),
        (LK.idg_free_mdeps, Tuple{LD, IN, IN}, false),
        # the edges
        (LK.idg_add_child_dep, Tuple{LD, IN, IN, Int}, false),
        (
            LK.idg_edge_dep_step,
            Tuple{LD, LK.idg_edge_state{T}, Int, Int, Int, Int, Int},
            false
        ),
        (LK.idg_dependency_error_mono, Tuple{LD, TR, TR}, false),
        (LK.idg_add_monotonic_edge, Tuple{LD, TR, TR, Int}, false),
        # change propagation and reevaluation
        (LK.mono_idg_changed, Tuple{LD, TR, Int}, false),
        (LK.force_reeval, Tuple{LD, IN}, false),
        (LK.mono_force_reeval, Tuple{LD, IN, IN}, false),
        (LK.prune_deleted_mdeps, Tuple{LD, IN}, false),
        (LK.mono_reeval_prep_node, Tuple{TR, Int}, false),
        (LK.mono_reeval_done_node, Tuple{TR, Int, Base.RefValue{Int}}, false),
        (LK.mdep_is_empty, Tuple{GD, TR, UMD}, false),
        (LK.mono_scc_is_complete_loop, Tuple{LD, LK.mono_scc_state{T}}, false),
        (LK.mono_scc_is_complete, Tuple{LD, IN}, false),
        (LK.has_queued_answers, Tuple{LD, IN}, false),
        (LK.invalid_dependencies, Tuple{LD, Int, IN}, false),
        (LK.inner_is_monotonic, Tuple{LD}, false),
        (LK.get_mono_answer, Tuple{LD, Int}, false),
        (LK.mono_queue_answer, Tuple{LD, TR, Int}, false),
        (LK.atrie_answer_event, Tuple{LD, TR, Int}, false),
        # the foreign predicates (PL_predicates_from_tabling: the sixteen monotonic entries)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_tbl_monotonic_add_answer2_va, LK.pl_idg_add_monotonic_dep3_va,
                LK.pl_idg_add_mono_dyn_dep3_va,
                LK.pl_idg_mono_affects3_va, LK.pl_idg_mono_affects_eager3_va,
                LK.pl_idg_mono_affects_lazy5_va,
                LK.pl_idg_mono_index2_va, LK.pl_idg_mono_index_deps4_va,
                LK.pl_tbl_propagate_start1_va,
                LK.pl_tbl_propagate_end1_va, LK.pl_tbl_collect_mono_dep0_va,
                LK.pl_mono_idg_changed2_va,
                LK.pl_mono_reeval_prepare2_va, LK.pl_mono_reeval_done3_va,
                LK.pl_idg_mono_empty_queue2_va,
                LK.pl_idg_mono_invalidate1_va, LK.pl_tbl_node_answer2_va       # TAB1 W2: '$tbl_node_answer'/2
            )
        ]...
    )
end

# TB9 — the transaction tables of pl-tabling.c (src/pl-tabling.jl: `tt_*`, `lg_clauses`, `transaction_commit_tables`,
# `transaction_rollback_tables`, `merge_tabling_trail`, `reset_answer_table_tracked`; the structs of src/pl-incl.jl). The methods that take the
# local data are checked for every payload type; the ones on the trail and its records alone once, below (`_MANIFEST_TB9_FREE`). Every method
# walks a Dict or a Vector of the trail or the tries, so none is held for AllocCheck (`false`); `tt_has_modified_dependencies` is in TB6's.
_manifest_tb9(T) = begin
    TR, LD = LK.trie{T}, LK.PL_local_data{T}
    MD = LK.IdgMdep{T}
    (
        (LK.lg_clauses, Tuple{LD, MD, LK.mono_dep_status}, false),
        (LK.tt_mono_status, Tuple{LD, TR}, false),
        (LK.tt_trail, Tuple{LD}, false),
        (LK.tt_add_table, Tuple{LD, TR, Int}, false),
        (LK.tt_alloc, Tuple{LD, TR, Int}, false),
        (LK.tt_add_answer, Tuple{LD, TR, Int}, false),
        (LK.tt_abolish_table, Tuple{LD, TR}, false),
        (LK.transaction_commit_tables, Tuple{LD}, false),
        (LK.tt_rollback_answer, Tuple{LD, TR, Int}, false),
        (LK.tt_rollback_tables, Tuple{LD, Dict{LK.word, Int}}, false),
        (LK.tt_rollback_actions, Tuple{LD, Vector{LK.tbl_trail_answer}}, false),
        (LK.transaction_rollback_tables, Tuple{LD}, false),
        (LK.reset_answer_table_tracked, Tuple{LD, TR}, false),
        (LK.tbl_trail_free, Tuple{LK.atoms_t, LK.tbl_trail, LD}, false),
        (LK.tt_free_table_symbol, Tuple{LK.atoms_t, LK.word, Int, LD}, false)
    )
end

# TB9: the entries of the trail that name no term type (listed once, not once per type)
const _MANIFEST_TB9_FREE = (
    (LK.mono_dep_status, Tuple{}, false),
    (LK.tbl_trail, Tuple{}, false),
    (LK.tbl_trail_answer, Tuple{Int, Int, Int}, false),
    (LK.tbl_trail_free, Tuple{LK.atoms_t, LK.tbl_trail}, false),
    (LK.tt_free_table_symbol, Tuple{LK.atoms_t, LK.word, Int}, false),
    (LK.merge_tabling_trail, Tuple{LK.tbl_trail, LK.tbl_trail}, false)
)

# TX1 — pl-transaction.c and pl-undo.c (src/pl-transaction.jl, src/pl-undo.jl): the transaction state, the tables of changed
# clauses and predicates, commit and discard, the updates, the predicates; the undo list, the undo blob and the scheduled goals.
# The methods that take the local data, the global data, a clause or a definition are checked for every payload type; the ones
# on plain integers and tables once, below. Anything that builds a Dict, a Vector or a term is held `false`.
_manifest_tx1(T) = begin
    GD, LD, C, D = LK.PL_global_data{T}, LK.PL_local_data{T}, LK.Clause{T}, LK.Definition{T}
    TR, UP = LK.ld_transaction{T}, LK.tr_update{T}
    TEN = LK.foreign_state_pool{LK.tr_enum{T}}
    CT, PT = Dict{C, UInt64}, Dict{D, UInt64}
    (
        (LK.ld_transaction{T}, Tuple{}, false),
        (LK.tr_enum{T}, Tuple{}, false),
        (LK.tr_update{T}, Tuple{C, Symbol}, false),
        (LK.foreign_state_pool{LK.tr_enum{T}}, Tuple{}, false),
        (LK.alloc_foreign_state!, Tuple{TEN}, false),
        (LK.free_foreign_state!, Tuple{TEN, Int}, false),
        (LK.tr_clause_table, Tuple{TR}, false),
        (LK.transaction_retract_clause, Tuple{GD, LD, C}, false),
        (LK.transaction_assert_clause, Tuple{LD, C, Int}, false),
        (LK.transaction_assert_clause, Tuple{LD, C, LK.ClauseRef{T}}, false),
        # the table is looked up by the clause's address (`Base.hash` of a clause, src/pl-incl.jl): `visibleClause` reaches it, and is `true`
        (LK.transaction_visible_clause, Tuple{TR, C, UInt64}, true),
        (Base.hash, Tuple{C, UInt}, true),
        (LK.LGEN, Tuple{TR, UInt64}, true),
        (LK.LGEN_FLAGS_VAL, Tuple{TR, UInt64, UInt32}, true),
        (LK.transaction_last_modified_predicate, Tuple{LD, D, UInt64}, false),
        (LK.transaction_set_last_modified, Tuple{LD, D, UInt64, UInt32}, false),
        (LK.set_modified, Tuple{GD, LD, UInt64}, false),
        (LK.retract_clause_gen, Tuple{C, UInt64}, false),
        (LK.transaction_commit, Tuple{GD, LD}, false),
        (LK.transaction_discard, Tuple{GD, LD}, false),
        (LK.merge_clause_tables, Tuple{CT, CT}, false),
        (LK.merge_pred_tables, Tuple{PT, PT}, false),
        (LK.update_gen, Tuple{UP}, true),
        (LK.cmp_updates, Tuple{UP, UP}, true),
        (LK.is_trie_clause, Tuple{GD, C}, true),
        (LK.transaction_updates, Tuple{GD, LD}, false),
        (LK.announce_updates, Tuple{GD, LD, Vector{UP}}, false),
        (LK.transaction, Tuple{GD, LD, Int, Int, Int, UInt32}, false),
        (LK.add_update, Tuple{GD, LD, C, Symbol, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_transaction2_va, LK.pl_transaction3_va, LK.pl_snapshot1_va,
                LK.pl_transaction_updates1_va, LK.pl_current_transaction1_va,
                LK.pl_undo1_va
            )
        ]...,
        # pl-undo.c: the undo list, the blob, the schedule and its run
        (LK.init_undo_list, Tuple{LD}, false),
        (LK.free_undo_data, Tuple{LD}, false),
        (LK.undo_blob_record, Tuple{GD, UInt64}, false),
        (LK.release_undo_blob, Tuple{LD, UInt64}, false),
        (LK._undo_serial, Tuple{GD, UInt64}, false),  # LEFTROWS17
        (LK.write_undo_ref, Tuple{LK.IOSTREAM, GD, UInt64, Int}, false),  # LEFTROWS17
        (LK.save_undo_ref, Tuple{GD, LD, UInt64}, false),  # LEFTROWS17
        (LK.load_undo_ref, Tuple{LD, LK.IOSTREAM}, false),  # LEFTROWS17
        (LK.save_undo, Tuple{GD, LD, Int}, false),
        (LK.put_undo, Tuple{GD, LD, Int, UInt64}, false),
        (LK.push_undo, Tuple{LD, Int}, false),
        (LK.UNDO_SCHEDULED, Tuple{LD}, true),
        (LK.put_scheduled_undo, Tuple{GD, LD, Int}, false),
        (LK.run_undo_hooks, Tuple{GD, LD}, false)
    )
end

# TX1: the entries of src/pl-transaction.jl and src/pl-undo.jl that name no term type (listed once, not once per type)
const _MANIFEST_TX1_FREE = (
    (LK.IS_ASSERT_GEN, Tuple{UInt64}, true),
    (LK.VAL_LGEN, Tuple{UInt64}, true),
    (LK.VAL_GEN_FLAGS, Tuple{UInt64}, true),
    (LK.VAL_ADD_FLAGS, Tuple{UInt64, UInt32}, true),
    (LK._undo_bytes, Tuple{Int}, false),
    (LK.initUndo!, Tuple{LK.atoms_t}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_transaction)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_undo)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_thread)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_mutex)}, false)
)

# LANE F — os/pl-cstack.c (src/os/pl-cstack.jl): the C-stack fallbacks. The functions that print or raise take the local data or the
# term type; the ones with an empty body take a string (or nothing) and are listed once, plain.
_manifest_cstack(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.print_backtrace, Tuple{LD, Int}, false),
        (LK.print_backtrace_named, Tuple{LD, String}, false),
        (LK.sigCrashHandler, Tuple{LK.PL_global_data{T}, LD, Int}, false),
        (LK.CStackSize, Tuple{LD}, false),
        # CSTACK1: the saved-trace ring's printers (the keyword `addr2line` is not part of the entry signature)
        (LK.print_trace, Tuple{LD, LK.btrace, Int}, false),
        (LK.bstore_print_backtrace_named, Tuple{LD, LK.btrace, String}, false),
        (LK.bstore_print_backtrace_named, Tuple{LD, Nothing, String}, false)
    )
end
_manifest_cstack_plain() = (
    (LK.save_backtrace, Tuple{String}, false),
    (LK.btrace_destroy, Tuple{Nothing}, false),
    (LK.print_c_backtrace, Tuple{String}, false),
    (LK.initBackTrace, Tuple{}, false),
    # CSTACK1: ring bookkeeping, c_stack_info, the addr2line(1)/atos(1) line parsers
    (LK.get_trace_store, Tuple{LK.btrace_store_ref, Bool}, false),
    (LK.get_trace_store, Tuple{Nothing, Bool}, false),
    (LK.next_btrace_id, Tuple{LK.btrace}, false),
    (LK._btrace_save!, Tuple{LK.btrace, String, Vector{UInt64}}, false),
    (LK._cstack_fmt_ptr, Tuple{UInt64}, false),
    (LK._cstack_no_addr2line, Tuple{UInt64}, false),
    (LK.c_stack_create_key, Tuple{}, false),
    (LK.thread_c_stack_info, Tuple{Nothing}, false),
    (LK.thread_c_stack_info, Tuple{LK.c_stack_info}, false),
    (LK._cstack_round_pages, Tuple{UInt64}, false),
    (LK._cstack_local_address, Tuple{}, false),
    (LK.c_stack_base, Tuple{LK.c_stack_info, UInt64}, false),
    (LK.add_str, Tuple{Vector{UInt8}, Int, String}, false),
    (LK.read_line, Tuple{IOBuffer, Int}, false),
    (LK.copy_field, Tuple{String, Int, String, Vector{UInt8}, Int}, false),
    (LK.read_addr2line, Tuple{IOBuffer, Int}, false),
    (LK.read_addr2line, Tuple{Val{:atos}, IOBuffer, Int}, false),
    # CSTACK1b: the addr2line(1) command, the socketpair server and its fallback
    (LK._cstack_addr2line_cmd, Tuple{String, UInt64}, false),
    (LK._cstack_close_fd, Tuple{Int32}, false),
    (LK._cstack_a2l_io_error, Tuple{Base.IOError}, false),
    (LK.addr2line_popen, Tuple{String, UInt64, Int}, false),
    (LK.a2l_stop, Tuple{LK.a2l_server}, false),
    (LK.a2l_socketpair, Tuple{}, false),
    (LK.a2l_start, Tuple{LK.a2l_server, String}, false),
    (LK.a2l_find, Tuple{LK.a2l_state, String}, false),
    (LK.a2l_query, Tuple{LK.a2l_server, UInt64, Int}, false),
    (LK.addr2line_server, Tuple{LK.a2l_state, String, UInt64, Int}, false),
    (LK.addr2line2, Tuple{LK.a2l_state, String, UInt64, Int}, false)
)

# PLAT1 — pl-dde.c (src/pl-dde.jl): the DDE client and server over a seam. The state and every function that reads the terms are checked
# for each term type over the seam's default, `dde_refusal_api{T}` (the DDEML calls refused by name); the UTF-16 helpers take no term type.
_manifest_dde(T) = begin
    LD = LK.PL_local_data{T}
    API = LK.dde_refusal_api{T}
    ST = LK.dde_state{T, API}
    (
        (LK.dde_state, Tuple{Type{T}, API}, false),
        (LK._dde_refuse, Tuple{API, String}, false),
        (LK.DdeGetLastError, Tuple{API, UInt32}, false),
        (LK.DdeQueryStringW, Tuple{API, UInt32, UInt, Int}, false),
        (LK.DdeCreateStringHandleW, Tuple{API, UInt32, Vector{UInt16}}, false),
        (LK.DdeFreeStringHandle, Tuple{API, UInt32, UInt}, false),
        (LK.DdeGetData, Tuple{API, UInt, Int}, false),
        (LK.DdeInitializeW, Tuple{API, UInt32}, false),
        (LK.DdeUninitialize, Tuple{API, UInt32}, false),
        (LK.DdeNameService, Tuple{API, UInt32, UInt, Int}, false),
        (LK.DdeConnect, Tuple{API, UInt32, UInt, UInt}, false),
        (LK.DdeDisconnect, Tuple{API, UInt}, false),
        (
            LK.DdeClientTransaction,
            Tuple{
                API,
                Union{Nothing, UInt, Vector{UInt16}},
                Int,
                UInt,
                UInt,
                Int,
                Int,
                Int
            },
            false
        ),
        (LK.DdeAccessData, Tuple{API, UInt}, false),
        (LK.DdeUnaccessData, Tuple{API, UInt}, false),
        (LK.DdeCreateDataHandle, Tuple{API, UInt32, Vector{UInt16}, Int, UInt, Int}, false),
        (LK.DdeFreeDataHandle, Tuple{API, UInt}, false),
        (LK.WinError, Tuple{API}, false),
        (LK.PL_dde_op_error, Tuple{LD, String, String}, false),
        (LK.dde_error_message, Tuple{ST, Int}, false),
        (LK.dde_warning, Tuple{LD, ST, String}, false),
        (LK.unify_hsz, Tuple{LD, ST, UInt32, Int, UInt}, false),
        (LK.unify_hdata, Tuple{LD, ST, Int, UInt}, false),
        (LK.get_hsz, Tuple{LD, ST, UInt32, Int}, false),
        (LK.allocServerHandle, Tuple{LD, ST, UInt}, false),
        (LK.findServerHandle, Tuple{ST, UInt}, false),
        (LK._dde_pred, Tuple{ST, Union{Nothing, Tuple{T, Int}}}, false),
        (
            LK.DdeCallback,
            Tuple{LD, ST, Int, Int, UInt, UInt, UInt, UInt, UInt, UInt},
            false
        ),
        (LK.dde_init_constants, Tuple{LD, ST}, false),
        (LK.dde_uninitialise, Tuple{ST}, false),
        (LK.dde_initialise, Tuple{LD, ST}, false),
        (LK.get_conv_handle, Tuple{LD, ST, Int}, false),
        (LK.dde_register_service, Tuple{LD, ST, Int}, false),
        (LK.open_dde_conversation, Tuple{LD, ST, Int}, false),
        (LK.close_dde_conversation, Tuple{LD, ST, Int}, false),
        (LK.dde_request, Tuple{LD, ST, Int}, false),
        (LK.dde_execute, Tuple{LD, ST, Int}, false),
        (LK.dde_poke, Tuple{LD, ST, Int}, false)
    )
end
_manifest_dde_plain() = (
    (LK._dde_utf16, Tuple{Vector{UInt32}}, false),
    (LK._dde_wchars, Tuple{Vector{UInt16}, Int}, false),
    (LK._dde_units, Tuple{Vector{UInt8}, Int}, false),
    (LK._dde_unitslen, Tuple{Vector{UInt16}}, false)
)

# PLAT3 — pl-ntconsole.c (src/pl-ntconsole.jl): the Windows console over a seam. Every function is checked over the seam's default,
# `console_refusal_api{T}` (the Win32 calls refused by name), for each term type (the refusal error carries a term).
_manifest_ntconsole(T) = begin
    API = LK.console_refusal_api{T}
    CS = LK.console_state{API}
    (
        (LK._console_refuse, Tuple{API, String}, false),
        (LK.WriteConsoleW, Tuple{API, UInt, Vector{UInt16}, Int, Int}, false),
        (LK.WriteFile, Tuple{API, UInt, Vector{UInt16}, Int, Int}, false),
        (LK.GetConsoleScreenBufferInfo, Tuple{API, UInt}, false),
        (LK.SetConsoleTextAttribute, Tuple{API, UInt, Int}, false),
        (LK.GetConsoleMode, Tuple{API, UInt}, false),
        (LK.SetConsoleMode, Tuple{API, UInt, Int}, false),
        (LK.ReadConsoleW, Tuple{API, UInt, Vector{UInt16}}, false),
        (LK.GetStdHandle, Tuple{API, Int}, false),
        (LK.WinError, Tuple{API}, false),
        (
            LK.console_state,
            Tuple{
                API,
                LK.ansi_iostream{LK.ansi_stream},
                LK.ansi_iostream{LK.ansi_stream},
                LK.ansi_iostream{LK.ansi_stream}
            },
            false
        ),
        (LK.flush_ansi, Tuple{API, LK.ansi_stream}, false),
        (LK.send_ansi, Tuple{API, LK.ansi_stream, Int}, false),
        (LK.set_ansi_attributes, Tuple{API, LK.ansi_stream}, false),
        (LK.put_ansi, Tuple{API, LK.ansi_stream, Int}, false),
        (LK.write_ansi, Tuple{API, LK.ansi_stream, Vector{UInt16}}, false),
        (LK.close_ansi, Tuple{CS, LK.ansi_stream}, false),
        (LK.control_ansi, Tuple{API, LK.ansi_stream, Int}, false),
        (LK.Sread_win32_console, Tuple{CS, LK.ansi_stream, Vector{UInt16}}, false),
        (
            LK.wrap_console,
            Tuple{API, UInt, LK.ansi_iostream{LK.ansi_stream}, LK.console_functions},
            false
        ),
        (LK.init_output, Tuple{API, LK.ansi_stream, LK.console_screen_buffer_info}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:user_input,), Tuple{LK.ansi_iostream{LK.ansi_stream}}},
                Type{LK.console_state},
                API,
                LK.ansi_iostream{LK.ansi_stream},
                LK.ansi_iostream{LK.ansi_stream},
                LK.ansi_iostream{LK.ansi_stream}
            },
            false
        ),
        (LK.win_isconsole, Tuple{API, UInt}, false),
        (LK.PL_w32_wrap_ansi_console, Tuple{CS}, false),
        (LK._ntc_Swinhandle, Tuple{API, LK.ansi_iostream{LK.ansi_stream}}, false),
        (
            LK.win32_console_size,
            Tuple{API, Union{Nothing, LK.ansi_iostream{LK.ansi_stream}}},
            false
        )
    )
end
_manifest_ntconsole_plain() = (
    (LK.rlc_need_arg, Tuple{LK.ansi_stream, Int, Int}, false),
)

# PLAT6 — the small platform names: pl-prologflag.c's `win_file_access_check` handlers (O_XOS, src/os/pl-prologflag.jl) and pl-gmp.c's
# `isascii` as `_gmp_isascii` (src/pl-gmp.jl).
_manifest_plat6(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.set_win_file_access_check, Tuple{LD, LK.XosState, Int64}, false),
    )
end
_manifest_plat6_plain() = (
    (LK.get_win_file_access_check, Tuple{LK.XosState}, false),
    (LK._gmp_isascii, Tuple{Int}, false)
)

# LANE F — os/pl-table.c (src/os/pl-table.jl): the hash tables, word -> word. Every function takes the table, its maps,
# `UInt64` keys and values and `Int` indexes (no term type): listed once, below; the two that take the local data
# (`addNewHTable`'s duplicate warning) are checked for every payload type.
_manifest_table(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.addNewHTable, Tuple{LD, LK.Table{Nothing, Nothing}, UInt64, UInt64}, false),
        (
            LK.PL_add_hash_table,
            Tuple{LD, LK.Table{Nothing, Nothing}, UInt64, UInt64, Int},
            false
        )
    )
end
_manifest_table_plain() = (
    (LK.symbol, Tuple{UInt64, UInt64}, false),
    (LK.KVS, Tuple{Int, Bool, Int, Nothing, Nothing, Vector{LK.symbol}}, false),
    (LK.Table, Tuple{Int, Bool, Nothing, Nothing, LK.KVS}, false),
    (LK.TableEnum, Tuple{LK.Table{Nothing, Nothing}, LK.KVS, Int}, false),
    (LK._htable_kvs_in_use, Tuple{LK.KVS}, true),
    (LK.htable_name, Tuple{LK.KVS, Int}, true),
    (LK.htable_value, Tuple{LK.KVS, Int}, true),
    (LK.htable_cas_name, Tuple{LK.KVS, Int, UInt64, UInt64}, false),
    (LK.htable_cas_value, Tuple{LK.KVS, Int, UInt64, UInt64}, false),
    (LK.htable_cas_new_kvs, Tuple{LK.KVS, LK.KVS}, false),
    (LK.htable_cas_cleanup, Tuple{LK.Table{Nothing, Nothing}, Bool, Bool}, false),
    (LK.htable_alloc_kvs, Tuple{Int}, false),
    (LK.htable_free_kvs, Tuple{LK.KVS}, false),
    (LK.htable_free_all_kvs, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.htable_maybe_free_kvs, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.htable_copy_kvs, Tuple{LK.Table{Nothing, Nothing}, LK.KVS, LK.KVS}, false),
    (LK.htable_resize, Tuple{LK.Table{Nothing, Nothing}, LK.KVS}, false),
    (LK.htable_get, Tuple{LK.Table{Nothing, Nothing}, LK.KVS, UInt64}, false),
    (LK.htable_put, Tuple{LK.Table{Nothing, Nothing}, LK.KVS, UInt64, UInt64, Int}, false),
    (LK.htable_iter, Tuple{LK.Table{Nothing, Nothing}, LK.KVS, Int}, false),
    (LK.newHTable, Tuple{Int}, false),
    (LK.newHTable, Tuple{Int, Nothing}, false),   # the one-hook form (copy_symbol only)
    (LK.newHTable, Tuple{Int, Nothing, typeof(LK.free_cov_symbol)}, false),   # a coverage table's hooks
    (LK.destroyHTable, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.lookupHTable, Tuple{LK.Table{Nothing, Nothing}, UInt64}, false),
    (LK.addHTable, Tuple{LK.Table{Nothing, Nothing}, UInt64, UInt64}, false),
    (LK.updateHTable, Tuple{LK.Table{Nothing, Nothing}, UInt64, UInt64}, false),
    (LK.deleteHTable, Tuple{LK.Table{Nothing, Nothing}, UInt64}, false),
    (LK.clearHTable, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.copyHTable, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.newTableEnum, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.freeTableEnum, Tuple{LK.TableEnum{Nothing, Nothing}}, false),
    (LK.advanceTableEnum, Tuple{LK.TableEnum{Nothing, Nothing}}, false),
    (LK.sizeofTable, Tuple{LK.Table{Nothing, Nothing}}, true),
    (LK.PL_new_hash_table, Tuple{Int, Nothing}, false),
    (LK.PL_free_hash_table, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.PL_lookup_hash_table, Tuple{LK.Table{Nothing, Nothing}, UInt64}, false),
    (LK.PL_del_hash_table, Tuple{LK.Table{Nothing, Nothing}, UInt64}, false),
    (LK.PL_clear_hash_table, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.PL_new_hash_table_enum, Tuple{LK.Table{Nothing, Nothing}}, false),
    (LK.PL_free_hash_table_enum, Tuple{LK.TableEnum{Nothing, Nothing}}, false),
    (LK.PL_advance_hash_table_enum, Tuple{LK.TableEnum{Nothing, Nothing}}, false)
)

# LANE F — pl-bisim.c (src/pl-bisim.jl): the bisimulation quotient (term_factorized/3,4, term_minimal/2, term_automaton/2,
# automaton_minimal/2,3, '$term_canonical_form'/2). Locations, node ids and counts are `Int`, words `UInt64`, `term_t` `Int`.
# The functions that take the local data are checked for every payload type; the ones on the graph alone, once, below.
_manifest_bisim(T) = begin
    LD = LK.PL_local_data{T}
    G = LK.bs_graph
    B = Vector{LK.bs_node}
    AU = LK.bs_automaton
    (
        (LK.build_graph, Tuple{LD, Int, B, UInt64}, false),
        (LK.restore_graph, Tuple{LD, B}, false),
        (LK.cmp_leaf, Tuple{LD, LK.leaf_order, Int, Int}, false),
        (LK.cmp_leaf_r, Tuple{LD, LK.leaf_order, Int, Int}, false),
        (LK.leaf_number, Tuple{LD, G, LK.leaf_order, Int}, false),
        (LK.number_leaves, Tuple{LD, G, Vector{Int}, Int}, false),
        (LK.split_colours, Tuple{LD, G}, false),
        (LK.fill_edges, Tuple{LD, G, Vector{Int}}, false),
        (LK.alloc_graph, Tuple{LD, G, B, Int}, false),
        (LK.setup_graph, Tuple{LD, G, B}, false),
        (LK.term_quotient, Tuple{LD, Int, G, B, UInt64, Bool}, false),
        (LK._bs_int_word, Tuple{LD, Int}, false),
        (LK._bs_leaf_word, Tuple{LD, Int}, false),
        (LK.fill_edges_automaton, Tuple{LD, Int, G, AU}, false),
        (LK.build_automaton, Tuple{LD, Int, G, B, AU}, false),
        (LK.resolve_states, Tuple{LD, G, AU, Vector{Int}}, false),
        (LK.automaton_quotient, Tuple{LD, Int, G, B, AU, Bool}, false),
        (LK.automaton_error, Tuple{LD, Int, AU}, false),
        (LK.get_automaton, Tuple{LD, Int}, false),
        (LK.canonicalise, Tuple{LD, G}, false),
        (LK.canonical_size, Tuple{LD, G}, false),
        (LK.build_canonical, Tuple{LD, G, Int}, false),
        (LK.minimal_size, Tuple{LD, G}, false),
        (LK.build_minimal, Tuple{LD, G, Int}, false),
        (LK.automaton_size, Tuple{LD, G}, false),
        (LK.build_automaton_result, Tuple{LD, G, Int}, false),
        (LK.build_map, Tuple{LD, G, AU, Int}, false),
        (LK.name_classes, Tuple{LD, G}, false),
        (LK.factorized_size, Tuple{LD, G}, false),
        (LK.build_factorized, Tuple{LD, G, Int}, false),
        (LK._bs_functor, Tuple{LD, Symbol, Int}, false),
        (LK.term_canonical_form, Tuple{LD, Int, Int}, false),
        (LK.do_term_factorized, Tuple{LD, Int, Int, Int, UInt64, Bool}, false),
        (LK.term_to_automaton, Tuple{LD, Int, Int}, false),
        (LK.automaton_to_term, Tuple{LD, Int, Int}, false),
        (LK.minimal_automaton_size, Tuple{LD, G, AU, Bool, Bool}, false),
        (LK.build_minimal_automaton, Tuple{LD, G, AU, Bool, Int, Bool}, false),
        (LK.do_automaton_minimal, Tuple{LD, Int, Int, Nothing}, false),
        (LK.do_automaton_minimal, Tuple{LD, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_term_minimal2_va, LK.pl_term_canonical_form2_va,
                LK.pl_term_factorized3_va,
                LK.pl_term_factorized4_va, LK.pl_term_automaton2_va,
                LK.pl_automaton_minimal2_va,
                LK.pl_automaton_minimal3_va
            )
        ]...
    )
end
_manifest_bisim_plain() = (
    (LK.bs_node, Tuple{Int, UInt64}, false),
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.bs_graph}}, false),
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.bs_automaton}}, false),
    (LK.leaf_order, Tuple{Bool}, false),
    (LK.bs_colour, Tuple{UInt64, Int}, false),
    (LK.bs_colour_lt, Tuple{LK.bs_colour, LK.bs_colour}, true),
    (LK._bs_scalar_cmp, Tuple{Int, Int}, true),
    (LK._bs_compound, Tuple{Int}, true),
    (LK.child_class, Tuple{LK.bs_graph, Int}, false),
    (LK.colour_nodes, Tuple{LK.bs_graph}, false),
    (LK.group_signature, Tuple{LK.bs_graph, Int, Int, Int}, false),
    (LK.new_class, Tuple{LK.bs_graph, Int, Int}, false),
    (LK.enqueue, Tuple{LK.bs_graph, Int}, false),
    (LK.mark_member, Tuple{LK.bs_graph, Int, Vector{Int}, Int}, false),
    (LK.refine, Tuple{LK.bs_graph}, false),
    (LK.identity_partition, Tuple{LK.bs_graph}, false),
    (LK.fill_pred, Tuple{LK.bs_graph}, false)
)

# LANE F — pl-coverage.c (src/pl-coverage.jl): the '$cov_*' predicates and the coverage records (the structs are in src/pl-incl.jl).
# `'$cov_start'/1` is the collection's start (COV1). The functions that take the local data or a
# record of a payload type are checked for every payload type; the ones on plain integers, once, below.
_manifest_coverage(T) = begin
    LD = LK.PL_local_data{T}
    GD = LK.PL_global_data{T}
    COV = LK.coverage{T}
    OBJ = LK.cov_obj{T}
    ST = LK.cov_data_state{T}
    (
        (LK.newCoverageData, Tuple{Type{T}}, false),
        (LK.share_coverage_data, Tuple{Union{Nothing, COV}}, false),
        (LK.unshare_coverage_data, Tuple{LK.atoms_t, COV}, false),
        (LK._cov_site_key, Tuple{COV, Int, Int}, false),
        (LK._cov_new_site_key, Tuple{COV, Int, Int}, false),
        (LK.pc_call_site, Tuple{GD, COV, LK.Clause{T}, Int}, false),
        (LK.clause_site, Tuple{GD, Union{Nothing, COV}, LK.Clause{T}}, false),
        (LK.unify_cov, Tuple{GD, LD, Int, OBJ}, false),
        (LK.free_cov_symbol, Tuple{LK.atoms_t, OBJ}, false),
        (LK.free_state, Tuple{LK.atoms_t, ST}, false),
        (LK.is_candidate, Tuple{ST, OBJ}, false),
        (LK.free_coverage_data, Tuple{LD}, false),
        # COV1: the VM's coverage hooks (the run loop calls `Coverage`, src/pl-wam.jl)
        (LK.running_static_predicate, Tuple{LK.localFrame{T}}, false),
        (LK.call_site, Tuple{GD, LD, LK.localFrame{T}}, false),
        (LK.clref_site, Tuple{GD, LD, LK.ClauseRef{T}}, false),
        (LK.record_coverage, Tuple{GD, LD, Int, Int}, false),
        (LK.Coverage, Tuple{GD, LD, Int, Int}, false),
        (LK.cov_obj{T}, Tuple{Int, T, Int, Int, Int, Int}, false),
        (
            LK.coverage{T},
            Tuple{LK.CovTable, Dict{Tuple{Int, Int}, UInt64}, Vector{OBJ}, Int, Int},
            false
        ),
        (LK.cov_data_state{T}, Tuple{}, false),
        (LK.ld_coverage{T}, Tuple{}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_cov_data3_va, LK.pl_cov_add3_va, LK.pl_cov_reset0_va,
                LK.pl_cov_start1_va,
                LK.pl_cov_stop1_va, LK.pl_cov_active1_va
            )
        ]...
    )
end
_manifest_coverage_plain() = (
    (LK.free_cov_symbol, Tuple{UInt64, UInt64}, false),
    (LK._cov_key, Tuple{Int, Int}, false),
    (LK._cov_pc_offset, Tuple{Int}, false),                  # S13COVK
    (LK._cov_near, Tuple{Int}, false),
    (LK.save_cov_state, Tuple{Int}, false),                  # UNAS1 (pl-coverage.c save_state)
    (LK.bump, Tuple{Union{Nothing, LK.cov_obj}, Int}, false)
)

# UNAS1 — six C names no lane had taken: pl-assert.c `__assert_fail` (src/pl-assert.jl; the context printer is `print_backtrace_named`'s
# type, a `(ld, String)` function), pl-os.c `skipNetBIOSName` (src/os/pl-os.jl; `isNetBIOSChar` is OS2's row), pl-cont.c `cleanupCont` (src/pl-cont.jl),
# pl-file.c `controlWrappedIO` (src/os/pl-file.jl): no control function, and the stream's own, as `S_control` passes it (S13DIVSTR8).
_manifest_unas1(T) = (
    (
    LK.__assert_fail,
    Tuple{
        LK.PL_global_data{T}, LK.PL_local_data{T}, String, String, UInt32, String,
        typeof(LK.print_backtrace_named)
    },
    false
),
)
_manifest_unas1_plain() = (
    (LK.skipNetBIOSName, Tuple{String}, false),
    (LK.cleanupCont, Tuple{}, false),
    (LK.controlWrappedIO, Tuple{Nothing, Int, Int, Int}, false),
    (
        LK.controlWrappedIO,
        Tuple{typeof(LK.S_control_wrapped), LK.IOSTREAM, Int, Nothing},
        false
    )
)

# LANE F — pl-prof.c (src/pl-prof.jl): the profiler's call tree, its readers and the '$prof_*' predicates (the structs are in
# src/pl-incl.jl), the clocks, the sampling timer, start and stop, and the profile types. Checked for every payload type; what takes
# no term type (the constructors, the timer and semaphore calls, `ld_profile_clock`), once.
_manifest_prof(T) = begin
    LD = LK.PL_local_data{T}
    GD = LK.PL_global_data{T}
    DEF = LK.Definition{T}
    NODE = LK.call_node{T}
    SUM = LK.node_sum{T}
    REF = LK.prof_ref{T}
    (
        (LK.PL_not_implemented_feature, Tuple{LD, String, String}, false),
        (LK._setitimer, Tuple{LD, Int, Int}, false),
        (LK._drain_ticks, Tuple{LD}, false),
        (LK.new_call_node!, Tuple{LD, Union{Nothing, DEF, Ptr{Cvoid}}, Int}, false),
        (LK.prof_node_at, Tuple{LD, Int}, false),
        (LK.get_prof_status, Tuple{LD, Int}, false),
        (LK.prof_status_atom, Tuple{Type{T}, Int}, false),
        (LK.get_node, Tuple{LD, Int}, false),
        (LK.unify_node, Tuple{LD, Int, Int}, false),
        (LK.identify_def, Tuple{GD, LD, Int, DEF}, false),
        (LK.unify_node_id, Tuple{GD, LD, Int, NODE}, false),
        (LK.node_redos, Tuple{NODE}, false),
        (
            LK.add_parent_ref!,
            Tuple{SUM, NODE, Int, Union{Nothing, DEF, Ptr{Cvoid}}, Int, Int},
            false
        ),
        (LK._prof_ref_kind, Tuple{NODE}, false),
        (LK._prof_type_unify, Tuple{GD, LD, Int, NODE}, false),
        (LK._prof_type_unify, Tuple{GD, LD, Int, REF}, false),
        (LK.add_recursive_ref!, Tuple{SUM, Int, Int}, false),
        (LK.add_sibling_ref!, Tuple{SUM, NODE, Int}, false),
        (LK.sumProfile, Tuple{LD, NODE, Union{DEF, Ptr{Cvoid}}, SUM, Int}, false),
        (LK.unify_relatives, Tuple{GD, LD, Int, Vector{REF}}, false),
        (LK.get_def, Tuple{GD, LD, Int}, false),
        (LK.get_handle, Tuple{GD, LD, Int}, false),
        (LK.prof_release_def, Tuple{GD, LD, DEF}, false),
        (LK.free_relatives, Tuple{Vector{REF}}, false),
        (LK.collectSiblingsNode, Tuple{LD, NODE}, false),
        (LK.collectSiblingsTime, Tuple{LD}, false),
        (LK.freeProfileNode, Tuple{LD, Int}, false),
        (LK.freeProfileData, Tuple{LD}, false),
        (LK.stopProfiler, Tuple{LD}, false),
        (LK.activateProfiler, Tuple{LD, Int}, false),
        (LK.startProfiler, Tuple{LD, Int}, false),
        (LK.resetProfiler, Tuple{LD}, false),
        (LK.profile!, Tuple{LD, Int}, false),
        (LK.call_node{T}, Tuple{Union{Nothing, DEF, Ptr{Cvoid}}, Int}, false),
        (LK.node_sum{T}, Tuple{}, false),
        (
            LK.prof_ref{T},
            Tuple{Int, Union{Nothing, DEF, Ptr{Cvoid}}, Int, Int, Int, Int, Int, Int, Int},
            false
        ),
        (LK.ld_profile{T}, Tuple{}, false),
        # the second half of pl-prof.c: the clocks, the charge functions and the tree builders
        (LK.prof_clock, Tuple{LD}, false),
        (LK.prof_mono_ns, Tuple{LD}, false),
        (LK.prof_thread_cpu_ns, Tuple{LD}, false),
        (LK.prof_clock_per_ns, Tuple{LD}, false),
        (LK.thread_prof_ticks, Tuple{LD}, false),
        (LK.invariant_tsc, Tuple{LD}, false),
        (LK.stopItimer, Tuple{LD}, false),
        (LK.sig_profile, Tuple{LD, Int}, false),
        (LK.prof_clock_cost_ns, Tuple{LD}, false),
        (LK.precise_thread_cpu_clock, Tuple{LD}, false),
        (LK.prof_close_window, Tuple{LD, Int, Union{Nothing, NODE}, Int}, false),
        (LK.prof_charge, Tuple{LD, Int, Bool}, false),
        (LK.prof_accounting_begin, Tuple{LD}, false),
        (LK.prof_accounting_end, Tuple{LD}, false),
        (LK.prof_convert_clock, Tuple{LD}, false),
        (LK.prof_call, Tuple{LD, Union{Nothing, DEF, Ptr{Cvoid}}, Int}, false),
        (LK.profCall, Tuple{LD, DEF}, false),
        (LK.profResumeParent, Tuple{LD, Int}, false),
        (LK.profExit, Tuple{LD, Int}, false),
        (LK.profFail, Tuple{LD, Int}, false),
        (LK.lookback, Tuple{LD, Int, Int}, false),
        (LK.profFailToCP, Tuple{LD, Int, Int}, false),
        (LK.profSetHandle, Tuple{NODE, Union{Nothing, DEF, Ptr{Cvoid}}}, false),
        (LK.PL_register_profile_type, Tuple{LD, LK.PL_prof_type_t}, false),
        (LK.PL_prof_call, Tuple{LD, Ptr{Cvoid}, LK.PL_prof_type_t}, false),
        (LK.PL_prof_exit, Tuple{LD, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_prof_sibling_of2_va, LK.pl_prof_node8_va,
                LK.pl_prof_procedure_data8_va,
                LK.pl_prof_statistics8_va, LK.pl_reset_profiler0_va, LK.pl_profiler2_va,
                LK.pl_profile4_va,
                LK.pl_prof_exact_ok1_va, LK.pl_prof_clock_cost1_va
            )
        ]...
    )
end
_manifest_prof_plain() = (
    (LK.ld_profile_clock, Tuple{}, false),
    (LK._llround, Tuple{Float64}, false),
    (LK.gd_profile, Tuple{}, false),
    (LK.prof_statics, Tuple{}, false),
    (LK.new_prof_types, Tuple{}, false),
    (LK.PL_prof_type_t, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK._timer_delete, Tuple{Ptr{Cvoid}}, false),
    (LK._sem_trywait, Tuple{Ptr{Cvoid}}, false),
    # `_cpuid` exists on x86_64 alone
    (Sys.ARCH === :x86_64 ? ((LK._cpuid, Tuple{UInt32}, false),) : ())...
)

# LB15: pl-alloc.c alloc_lazy_zeroed / free_lazy_zeroed (af9e2e7e): bytes, no term type
_manifest_lb15_plain() = (
    (LK.alloc_lazy_zeroed, Tuple{Int}, false),
    (LK.free_lazy_zeroed, Tuple{Vector{UInt8}, Int}, false)
)

# LANE F — pl-zip.c (src/pl-zip.jl): the argument checks of the zip predicates, every minizip call a named refusal (ZIP1): the
# refusals' entries only check that they infer. Checked for every payload type; `rc_strerror`, once.
_manifest_zip(T) = begin
    LD = LK.PL_local_data{T}
    GD = LK.PL_global_data{T}
    Z = LK.zipper{LD}       # concrete roots: an abstract `zipper` is a run-time dispatch at every reader/writer call
    E = LK.ZipEntry{LD}
    (
        (LK.get_zipper, Tuple{LD, Int}, false),
        (LK.zipper_of_word, Tuple{GD, UInt64}, false),
        # ZIPB: the blob of the archive (the hooks with the zipper as argument, `unify_zipper` with its registry)
        (LK.unify_zipper, Tuple{GD, LD, Int, Z, Vector{LK.zipper}}, false),
        (LK.unify_zipper, Tuple{LD, Int, Z}, false),
        # S13JT1: the functions of a zipper without a database argument, at the database's zipper type
        (LK.zdisown, Tuple{Z}, false),
        (LK.zrelease, Tuple{Z}, false),
        (LK.close_zipper, Tuple{Z}, false),
        (LK._zip_closer!, Tuple{LK.zip64_internal{LK.IOSTREAM, LK.ZFileSource}, LD}, false),
        (
            LK._zip_closer!,
            Tuple{LK.zip64_internal{LK.IOSTREAM, LK.ZStreamSource{LD}}, LD},
            false
        ),
        (LK._zip_closer!, Tuple{LK.unz64_s{LK.IOSTREAM, LK.ZFileSource}, LD}, false),
        (LK._zip_closer!, Tuple{LK.unz64_s{LK.ZMemStream, LK.ZMemSource}, LD}, false),
        (LK._zip_closer!, Tuple{Nothing, LD}, false),
        (LK.release_zipper, Tuple{LD, UInt64}, false),
        (LK.zip_close_archive, Tuple{Z}, false),
        (LK.zipper_file, Tuple{Z}, false),
        (LK.write_zipper, Tuple{LK.IOSTREAM, Z, Int}, false),
        (LK.write_zipper, Tuple{LD, LK.IOSTREAM, UInt64, Int}, false),
        (LK._zipper_number, Tuple{LD, UInt64}, false),
        (LK.acquire_zipper, Tuple{Z, UInt64}, false),
        (LK._zipper_pointer, Tuple{Z}, false),
        # the entry streams: the methods of `ZipEntry <: AbstractSfilter` (S13-ZIP2)
        (LK.Sfilter_read, Tuple{E, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{E, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_close, Tuple{E}, false),
        (LK.Sfilter_control, Tuple{E, Int, Base.RefValue{Int64}}, false),
        # S13BD: the writer barrier (src/pl-zip.jl): the function, the zipper and the 18 arguments after the archive of zipOpenNewFileInZip4_64,
        # with the concrete types of its two callers (`zipper_open_new_file_in_zip/4`, `SopenZIP`): a tuple of `Union`s is one no caller passes
        (
            LK._zip_on_writer,
            Tuple{typeof(LK.zipOpenNewFileInZip4_64), Z, _zip_new_file_args(Vector{UInt8})},
            false
        ),
        (LK.zown, Tuple{LD, Z}, false),
        (LK.zlock, Tuple{LD, Z}, false),
        (LK.zunlock, Tuple{LD, Z}, false),
        (LK.zacquire, Tuple{LD, Z, Int, String}, false),
        (LK._zip_permission_error, Tuple{LD, String, Int}, false),
        (LK.save_zipper, Tuple{GD, LD, Z, LK.IOSTREAM}, false),
        (LK.save_zipper, Tuple{LD, UInt64, LK.IOSTREAM}, false),
        (LK.load_zipper, Tuple{LD, LK.IOSTREAM}, false),
        (LK.zip_open_archive, Tuple{LD, String, Int}, false),
        (LK.zip_open_archive_mem, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.SopenZIP, Tuple{LD, Z, String, Int}, false),
        (LK.zclose_stream, Tuple{LD, Nothing, LK.IOSTREAM}, false),
        # S13AQ helper: the info/6 unifier of zip_file_info_/3
        (
            LK._unify_zip_info6,
            Tuple{LD, Int, Int, Int, Vector{UInt8}, Vector{UInt8}, Float64, Int},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_zip_open_stream3_va, LK.pl_zip_clone2_va, LK.pl_zip_close2_va,
                LK.pl_zip_lock1_va, LK.pl_zip_unlock1_va,
                LK.pl_zipper_open_new_file_in_zip4_va, LK.pl_zipper_goto2_va,
                LK.pl_zipper_open_current3_va, LK.pl_zip_file_info3_va,
                LK.pl_rc_handle1_va
            )
        ]...
    )
end
_manifest_zip_plain() = (
    (LK.rc_strerror, Tuple{Int}, false),
    (LK.replace_extension, Tuple{String, String}, false),   # S13AU: pl-init.c 1323-1339, no payload type
    # S13AM/S13AS helpers without a payload type: the NUL-terminated copy of a byte string, the bytes of a mapped file
    (LK._zip_cstr, Tuple{Vector{UInt8}}, false),
    (LK._zip_mapped_bytes, Tuple{LK.mapped_file}, false),
    # the same barrier for a writer already read from its zipper (close_zipper, Sfilter_close)
    (
        LK._zip_on_member,
        Tuple{typeof(LK.zipClose), LK._ZIP_WRITER_FILE, Tuple{Nothing}},
        false
    ),
    (
        LK._zip_on_member,
        Tuple{typeof(LK.zipCloseFileInZip), LK._ZIP_WRITER_FILE, Tuple{}},
        false
    ),
    # S13JT3: the same barrier for the reader of a zipper
    (
        LK._zip_on_reader,
        Tuple{
            typeof(LK.unzGetCurrentFileInfo64), LK._ZIP_READER_FILE,
            Tuple{LK.unz_file_info64, Nothing, UInt, Nothing, UInt, Nothing, UInt}
        },
        false
    ),
    # S13G: the methods check named NOT IN THE MANIFEST (evidence/S13G/manifest_missing.txt): the copies of the minizip
    # info records, the info-record assign, the internal current-file-info reader and the zlib version pointer
    (copy, Tuple{LK.tm_unz}, false),
    (copy, Tuple{LK.unz_global_info64}, false),
    (copy, Tuple{LK.unz_file_info64}, false),
    (copy, Tuple{LK.unz_file_info64_internal}, false),
    (LK._assign_file_info!, Tuple{LK.unz_file_info64, LK.unz_file_info64}, false),
    (LK._zlib_version_ptr, Tuple{}, false),
    (
        LK.unz64local_GetCurrentFileInfoInternal,
        Tuple{
            Nothing, Union{Nothing, LK.unz_file_info64},
            Union{Nothing, LK.unz_file_info64_internal}, Union{Nothing, Vector{UInt8}},
            UInt64,
            Union{Nothing, Vector{UInt8}}, UInt64, Union{Nothing, Vector{UInt8}}, UInt64
        },
        false
    ),
    # ZIP2: minizip's file functions over a memory region (the file and stream ones, zset_time and initZip follow in their commits)
    (LK.zopen64_mem, Tuple{Nothing, LK.mem_stream, Int}, false),
    (LK.zread_mem, Tuple{Nothing, LK.mem_stream, Vector{UInt8}, UInt64}, false),
    (LK.zwrite_mem, Tuple{Nothing, LK.mem_stream, Vector{UInt8}, UInt64}, false),
    (LK.ztell64_mem, Tuple{Nothing, LK.mem_stream}, false),
    (LK.zseek64_mem, Tuple{Nothing, LK.mem_stream, UInt64, Int}, false),
    (LK.zclose_mem, Tuple{Nothing, LK.mem_stream}, false),
    (LK.zerror_mem, Tuple{Nothing, LK.mem_stream}, false),
    (LK.zclone_mem, Tuple{Nothing, LK.mem_stream}, false),
    # …over a file
    (LK.zopen64_file, Tuple{Nothing, String, Int}, false),
    (LK.zread_file, Tuple{Nothing, LK.IOSTREAM, Vector{UInt8}, UInt64}, false),
    (LK.zwrite_file, Tuple{Nothing, LK.IOSTREAM, Vector{UInt8}, UInt64}, false),
    (LK.ztell64_file, Tuple{Nothing, LK.IOSTREAM}, false),
    (LK.zseek64_file, Tuple{Nothing, LK.IOSTREAM, UInt64, Int}, false),
    (LK.zclose_file, Tuple{Nothing, LK.IOSTREAM}, false),
    (LK.zerror_file, Tuple{Nothing, LK.IOSTREAM}, false),
    # …over a Prolog stream
    (LK.zopen64_stream, Tuple{Nothing, LK.IOSTREAM, Int}, false),
    # the date of an entry, the path of a zipper
    (LK.zset_time, Tuple{LK.zip_fileinfo, Float64}, false),
    (LK.zget_time, Tuple{LK.unz_file_info64}, false),
    # ZIPB: the blob of the archive
    (LK._zipper_bytes, Tuple{Int}, false),
    # ZIP1-MAP: the mapping of pl-zip.c (`map_file`, `unmap_file` and libc's five calls); no term type, once. They allocate (`stat`'s status).
    (LK.map_file, Tuple{String}, false),
    (LK.map_file, Tuple{String, typeof(LK.MAPFILE_LIBC)}, false),
    (LK.unmap_file, Tuple{LK.mapped_file}, false),
    (LK.unmap_file, Tuple{LK.mapped_file, typeof(LK.MAPFILE_LIBC)}, false),
    (LK._mapfile_open, Tuple{String}, false),
    (LK._mapfile_fstat, Tuple{Int}, false),
    (LK._mapfile_mmap, Tuple{Int64, Int}, false),
    (LK._mapfile_close, Tuple{Int}, false),
    (LK._mapfile_munmap, Tuple{Ptr{UInt8}, Int}, false)
)

# The rows of the packages that name no term type: here once. In a per-type group a row that does not name `T` comes three times, which the
# check of the manifest refuses.
const _MANIFEST_PKG_FREE = (
    (
        Core.kwcall,
        Tuple{
            NamedTuple{
                (:read, :write, :close, :control, :seek),
                Tuple{Symbol, Symbol, Symbol, Symbol, Nothing}
            },
            Type{LK.console_functions}
        },
        false
    ),
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:handle,), Tuple{Int}},
            Type{LK.ansi_iostream},
            UInt32
        },
        false
    ),
    # S13EDIT1 — library(editline) (packages/libedit/libedit4pl.jl)
    (LK.get_key, Tuple{Vector{UInt8}}, false),
    # S13EDIT2 — el_wrap, the stream functions, the line tail and the prompt
    (LK.read_char, Tuple{Ptr{Cvoid}, Ptr{Cwchar_t}}, false),
    (LK.prompt, Tuple{Ptr{Cvoid}}, false),
    (LK.electric_end, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK.prompt_with_literals, Tuple{Vector{UInt8}}, false),
    (LK.marked_prompt, Tuple{Vector{UInt8}, Bool}, false),
    # S13EDIT3 — libedit4pl.c from el_addfn on
    (LK.el_history_op, Tuple{Ptr{Cvoid}, Base.RefValue{LK.HistEvent}, Cint}, false),
    (LK.el_history_int, Tuple{Ptr{Cvoid}, Base.RefValue{LK.HistEvent}, Cint, Int}, false),
    (
        LK.el_history_str,
        Tuple{Ptr{Cvoid}, Base.RefValue{LK.HistEvent}, Cint, Vector{UInt8}},
        false
    ),
    (LK.el_cursor_cp_delta, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.prolog_function, Tuple{Ptr{Cvoid}, Cint}, false),
    # S13H1 — the foreign library http_stream (packages/http)
    (LK._strtol16, Tuple{Vector{UInt8}}, false),
    (LK._hexval, Tuple{UInt8}, false),
    # S13PCRE — packages/pcre (pcre4pl.c): the libpcre2 wrappers allocate, so no allocation claim
    (LK.re_utf8_skip_char, Tuple{Vector{UInt8}, Int}, false),
    (LK.re_cap_type_str, Tuple{Int}, false),
    (LK.re_init_data, Tuple{}, false),
    (LK.re_init_data, Tuple{String}, false),
    (LK.re_compare, Tuple{LK.re_data, LK.re_data}, false),
    (LK.re_reset_match_flags!, Tuple{LK.re_data}, false),
    (LK.re_lookup_optdef, Tuple{typeof(LK.re_optdefs), String}, false),
    (LK.re_utf8_seek, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.re_char_offset, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.re_bytep_to_charp, Tuple{LK.re_subject, Int}, false),
    (LK.init_subject!, Tuple{LK.re_subject}, false),
    (LK.re_save_options_flag, Tuple{LK.re_options_flags, LK.IOSTREAM}, false),
    (LK.re_load_options_flag, Tuple{LK.IOSTREAM, LK.re_options_flags}, false),
    (LK.pcre2_code_free, Tuple{Ptr{Cvoid}}, false),
    (LK.pcre2_compile, Tuple{Vector{UInt8}, UInt32, Ptr{Cvoid}}, false),
    (LK.pcre2_jit_compile, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.pcre2_compile_context_create, Tuple{}, false),
    (LK.pcre2_compile_context_free, Tuple{Ptr{Cvoid}}, false),
    (LK.pcre2_set_bsr, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.pcre2_set_newline, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.pcre2_set_compile_extra_options, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.pcre2_pattern_info, Tuple{Ptr{Cvoid}, UInt32, Type{UInt32}}, false),
    (LK.pcre2_pattern_info, Tuple{Ptr{Cvoid}, UInt32, Type{Ptr{UInt8}}}, false),
    (LK.pcre2_config, Tuple{UInt32, Vector{UInt8}}, false),
    (LK.pcre2_config_buf, Tuple{}, false),
    (LK.pcre2_config_u32, Tuple{Vector{UInt8}}, false),
    (LK.pcre2_config_i32, Tuple{Vector{UInt8}}, false),
    (LK.pcre2_config_str, Tuple{Vector{UInt8}}, false),
    (LK.pcre2_match_data_create_from_pattern, Tuple{Ptr{Cvoid}}, false),
    (LK.pcre2_match_data_free, Tuple{Ptr{Cvoid}}, false),
    (LK.pcre2_match, Tuple{Ptr{Cvoid}, Vector{UInt8}, Int, Int, UInt32, Ptr{Cvoid}}, false),
    (LK.pcre2_get_ovector_pointer, Tuple{Ptr{Cvoid}}, false),
    (LK.pcre2_ovector_copy, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.pcre2_get_error_message, Tuple{Int32, Int}, false),
    (LK.re_free, Tuple{LK.re_data}, false),
    (LK.re_copy_for_match, Tuple{LK.re_data}, false),
    (LK.re_next_config, Tuple{Int}, false),
    (LK.re_options_text, Tuple{LK.re_data}, false),
    (LK.re_get_pcre2_info, Tuple{IOBuffer, LK.re_data, UInt32, String}, false),
    (
        LK.re_write_option_str,
        Tuple{IOBuffer, Base.RefValue{String}, Base.RefValue{UInt32}, UInt32, String},
        false
    ),
    (LK.re_write_re_options, Tuple{IOBuffer, Base.RefValue{String}, LK.re_data}, false),
    (LK.re_atom_chars, Tuple{String}, false),
    (LK.re_blob_number, Tuple{Vector{UInt8}}, false),
    (
        LK._re_write_remainder,
        Tuple{IOBuffer, Base.RefValue{String}, Base.RefValue{UInt32}},
        false
    ),
    # S13ZY — zlib4pl.c of the foreign library zlib4pl (packages/zlib)
    (LK.gz_header_zero!, Tuple{Ptr{Cvoid}}, false),
    # S13JSON — the foreign library json (packages/json)
    (LK.json_put_code, Tuple{LK.IOSTREAM, Int, Int}, false),
    (LK.is_ws, Tuple{Int}, false),
    # S13RDF19 — packages/semweb/rdf_db_args.jl
    (LK.inverse_partial_triple, Tuple{LK.triple}, false),
    (LK.same_graph, Tuple{LK.triple, LK.triple}, false),
    (LK.transaction_depth, Tuple{LK.rdf_query}, false),
    # S13RDF14 — packages/semweb/query.jl
    (LK.rdf_thread_info, Tuple{LK.rdf_db, Int}, false),
    (LK.oldest_query_geneneration, Tuple{LK.rdf_db}, false),
    (LK.preinit_query, Tuple{LK.rdf_query, Union{Nothing, LK.rdf_query}, Int}, false),
    (LK.init_query_stack, Tuple{Int}, false),
    (LK.push_query, Tuple{LK.rdf_db, LK.rdf_query}, false),
    (LK.empty_transaction, Tuple{LK.rdf_query}, false),
    (LK.init_triple_buffer, Tuple{LK.triple_buffer}, false),
    (LK.is_empty_buffer, Tuple{LK.triple_buffer}, false),
    (LK.buffer_triple, Tuple{LK.triple_buffer, LK.triple}, false),
    (LK.free_triple_buffer, Tuple{LK.triple_buffer}, false),
    (LK.alive_lifespan, Tuple{LK.rdf_db, LK.rdf_query, LK.lifespan}, false),
    (LK.born_lifespan, Tuple{LK.rdf_query, LK.lifespan}, false),
    (LK.deref_triple, Tuple{LK.rdf_db, LK.triple}, false),
    (LK.alive_triple, Tuple{LK.rdf_db, LK.rdf_query, LK.triple}, false),
    (LK.overlap_lifespan, Tuple{LK.lifespan, LK.lifespan}, false),
    (LK.queryWriteGen, Tuple{LK.rdf_db, LK.rdf_query}, false),
    (LK.setWriteGen, Tuple{LK.rdf_db, LK.rdf_query, LK.gen_t}, false),
    (LK.query_max_gen, Tuple{LK.rdf_query}, false),
    (LK.transaction_max_gen, Tuple{LK.rdf_query}, false),
    (LK.is_wr_transaction_gen, Tuple{LK.rdf_query, LK.gen_t}, false),
    (LK.invalidate_lifespans_transaction, Tuple{LK.rdf_query}, false),
    (LK.rdf_is_broadcasting, Tuple{LK.rdf_db, UInt32}, false),
    # S13RDF13 — packages/semweb/query.jl
    (LK.gen_name, Tuple{LK.gen_t}, false),
    # S13RDF13 — packages/semweb/snapshot.jl
    (LK.unlink_snapshot, Tuple{LK.rdf_db, LK.snapshot}, false),
    (LK.update_keep_snapshot, Tuple{LK.rdf_db, LK.snapshot}, false),
    (LK.free_snapshot, Tuple{LK.rdf_db, LK.snapshot}, false),
    (LK.erase_snapshots, Tuple{LK.rdf_db}, false),
    (LK.snapshot_thread, Tuple{LK.snapshot}, false),
    # S13RDF13 — packages/semweb/resource.jl
    (LK.init_resource_hash, Tuple{LK.resource_db}, false),
    (LK.resize_resource_table, Tuple{LK.resource_db}, false),
    (LK.init_resource_db, Tuple{LK.rdf_db, LK.resource_db}, false),
    (LK.init_res_walker, Tuple{LK.resource_db, LK.word}, false),
    (LK.next_resource, Tuple{LK.res_walker}, false),
    (LK.existing_resource, Tuple{LK.resource_db, LK.word}, false),
    (LK.unregister_resource, Tuple{LK.resource_db, LK.word}, false),
    # S13DIVSEM — packages/semweb/debug.jl
    (LK.rdf_debuglevel, Tuple{LK.rdf_db}, false),
    (LK.triple_status_flags, Tuple{LK.triple}, false),
    # S13RDF5 — packages/semweb/rdf_db.jl
    (LK.new_cells, Tuple{LK.defer_free}, false),
    (LK.free_defer_list, Tuple{LK.defer_free, LK.defer_cell, LK.defer_cell}, false),
    (LK.alloc_defer_cell, Tuple{LK.defer_free}, false),
    (LK._push_freed, Tuple{LK.defer_free, LK.defer_cell}, false),
    (
        LK.deferred_free,
        Tuple{
            LK.defer_free,
            Union{LK.triple, LK.literal, LK.predicate_cloud{LK.predicate}, LK.graph}
        },
        false
    ),
    (
        LK.deferred_finalize,
        Tuple{
            LK.defer_free,
            Union{LK.triple, LK.literal, LK.predicate_cloud{LK.predicate}, LK.graph}
        },
        false
    ),
    (LK.enter_scan, Tuple{LK.defer_free}, false),
    (LK.init_atomset, Tuple{LK.atomset}, false),
    (LK.rehash_atom_set, Tuple{LK.atomset}, false),
    (LK.add_atomset, Tuple{LK.atomset, LK.word}, false),
    (LK.for_atomset, Tuple{typeof(iszero), LK.atomset}, false),
    (LK.init_triple_hash, Tuple{LK.rdf_db, Int, Int}, false),
    (LK.init_pred_table, Tuple{LK.rdf_db}, false),
    (LK.init_graph_table, Tuple{LK.rdf_db}, false),
    (LK.init_tables, Tuple{LK.rdf_db}, false),
    (LK.init_query_admin, Tuple{}, false),
    (LK.new_db, Tuple{}, false),
    (LK.check_index_tables, Tuple{}, false),
    (LK.new_prefix_table, Tuple{}, false),
    (LK.resize_prefix_table, Tuple{LK.prefix_table}, false),
    (LK.add_text, Tuple{Vector{UInt32}, LK.rdf_text}, false),
    (LK.add_list, Tuple{LK.rdf_db, LK.rdf_list{LK.predicate}, LK.predicate}, false),
    (LK.del_list, Tuple{LK.rdf_db, LK.rdf_list{LK.predicate}, LK.predicate}, false),
    (LK.free_list, Tuple{LK.rdf_db, LK.rdf_list{LK.predicate}}, false),
    (LK.predicate_hash, Tuple{LK.predicate}, false),
    (LK.subject_hash, Tuple{LK.triple}, false),
    (LK.graph_hash, Tuple{LK.triple}, false),
    (LK.init_tripleset, Tuple{LK.tripleset}, false),
    (LK.destroy_tripleset, Tuple{LK.tripleset}, false),
    (LK.alloc_array_slice, Tuple{Int, Int}, false),
    (
        LK.free_array_slice,
        Tuple{LK.triple_array, LK.triple_element, LK.triple_element},
        false
    ),
    (LK.init_triple_array, Tuple{LK.rdf_db}, false),
    (LK.destroy_triple_array, Tuple{LK.rdf_db}, false),
    (LK.reset_triple_array, Tuple{LK.rdf_db}, false),
    (LK.resize_triple_array, Tuple{LK.rdf_db}, false),
    (LK.fetch_triple_element, Tuple{LK.triple_array, LK.triple_id}, false),
    (LK.fetch_triple, Tuple{LK.triple_array, LK.triple_id}, false),
    (LK.register_triple, Tuple{LK.rdf_db, LK.triple}, false),
    (LK.unregister_triple, Tuple{LK.rdf_db, LK.triple}, false),
    (LK.triple_follow_hash, Tuple{LK.triple_array, LK.triple, Int}, false),
    (LK.T_ID, Tuple{LK.triple}, false),
    (LK.new_triple, Tuple{LK.rdf_db}, false),
    (LK.append_triple_bucket, Tuple{LK.rdf_db, LK.triple_bucket, Int, LK.triple}, false),
    (LK.triple_hash_bucket, Tuple{LK.triple_hash, Int}, false),
    (LK.rewind_triple_walker, Tuple{LK.triple_walker}, false),
    (LK.next_hash_triple, Tuple{LK.triple_walker}, false),
    (LK.next_triple, Tuple{LK.triple_walker}, false),
    (LK.destroy_triple_walker, Tuple{LK.rdf_db, LK.triple_walker}, false),
    # S13PROTO — library(protobufs) (packages/protobufs/protobufs.jl)
    (LK.cp_net_order, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK.union_codes, Tuple{UInt32}, false),
    (LK.union_value, Tuple{Type{UInt32}, Vector{UInt8}}, false),
    (LK.union_codes, Tuple{Int32}, false),
    (LK.union_value, Tuple{Type{Int32}, Vector{UInt8}}, false),
    (LK.union_codes, Tuple{UInt64}, false),
    (LK.union_value, Tuple{Type{UInt64}, Vector{UInt8}}, false),
    (LK.union_codes, Tuple{Int64}, false),
    (LK.union_value, Tuple{Type{Int64}, Vector{UInt8}}, false),
    (LK.union_codes, Tuple{Float32}, false),
    (LK.union_value, Tuple{Type{Float32}, Vector{UInt8}}, false),
    (LK.union_codes, Tuple{Float64}, false),
    (LK.union_value, Tuple{Type{Float64}, Vector{UInt8}}, false),
    # S13TAB2 — library(table): table.c (packages/table/table.jl)
    (LK.tbl_isBlank, Tuple{UInt8}, true),
    (LK._tab_byte, Tuple{LK.tabletag, Int}, false),
    (LK._tab_char, Tuple{LK.tabletag, Int}, false),
    (LK._tab_slice, Tuple{LK.tabletag, Int, Int}, false),
    (LK.default_escape_table, Tuple{LK.tabletag}, false),
    (LK._tab_mmap, Tuple{Int, Int}, false),
    (LK.find_next_record, Tuple{LK.tabletag, Int}, false),
    (LK.find_start_of_record, Tuple{LK.tabletag, Int}, false),
    (LK.digitval, Tuple{UInt8, Int}, true),
    (LK.tab_memcpy, Tuple{LK.tabletag, Int, Int, Int}, false),
    (LK._tab_isspace, Tuple{UInt8}, true),
    (LK._tab_strtod, Tuple{LK.tabletag, Int}, false),
    (LK._tab_strncmp, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK._tab_strncmp, Tuple{Vector{UInt8}, Vector{UInt8}, Int, Int}, false),
    # S13SSL1 — packages/ssl (cryptolib.jl, crypto4pl.jl)
    (LK.Sfilter_read, Tuple{LK.crypto_hash_context, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_write, Tuple{LK.crypto_hash_context, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_close, Tuple{LK.crypto_hash_context}, false),
    (LK.Sfilter_control, Tuple{LK.crypto_hash_context, Int, Nothing}, false),
    (LK.new_crypto_hash_context, Tuple{}, false),
    (LK.acquire_hash_context, Tuple{LK.crypto_hash_context, UInt64}, false),
    (LK.acquire_curve, Tuple{LK.PL_CRYPTO_CURVE, UInt64}, false),
    (LK.free_crypto_hash_context, Tuple{LK.crypto_hash_context}, false),
    (LK.crypto_hash_blob_number, Tuple{Vector{UInt8}}, false),
    (LK.crypto_get_hash_algorithm, Tuple{String}, false),
    (LK.crypto_hash_append, Tuple{LK.crypto_hash_context, Vector{UInt8}, Int}, false),
    # S13SSL4 — packages/ssl (crypt_blowfish.jl, crypto4pl.jl bcrypt)
    (LK.BF_safe_atoi64, Tuple{UInt8}, false),
    (LK.BF_decode, Tuple{Vector{UInt8}, Vector{UInt8}, Int, Int}, false),
    (LK.BF_encode, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK.BF_swap, Tuple{Vector{UInt32}, Int}, false),
    (LK.BF_ROUND, Tuple{Vector{UInt32}, Vector{UInt32}, UInt32, UInt32, Int}, false),
    (LK.BF_ENCRYPT, Tuple{Vector{UInt32}, Vector{UInt32}, UInt32, UInt32}, false),
    (LK.BF_body, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.BF_set_key, Tuple{Vector{UInt8}, Vector{UInt32}, Vector{UInt32}, UInt8}, false),
    (LK.BF_crypt, Tuple{Vector{UInt8}, Vector{UInt8}, UInt32}, false),
    (LK._crypt_blowfish_rn, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK._crypt_output_magic, Tuple{Vector{UInt8}, Int}, false),
    (LK._crypt_gensalt_blowfish_rn, Tuple{Vector{UInt8}, Int, Vector{UInt8}}, false),
    (LK.BN_free, Tuple{Ptr{Cvoid}}, false),
    (LK.OSSL_PARAM_BLD_push_BN, Tuple{Ptr{Cvoid}, String, Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_fromdata_, Tuple{Ptr{Cvoid}, Int, Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_free, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_CTX_free, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_MD_CTX_free, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_CTX_new, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_get_size, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_CTX_set_rsa_padding, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.rsa_digest_context, Tuple{Ptr{Cvoid}, Int, Bool}, false),
    (LK.crypto_padded, Tuple{Vector{UInt8}, Int}, false),
    (LK.EVP_CIPHER_CTX_free, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_get_cipherbyname, Tuple{Vector{UInt8}}, false),
    (
        LK.EVP_PKEY_sign,
        Tuple{Ptr{Cvoid}, Vector{UInt8}, Base.RefValue{Csize_t}, Vector{UInt8}, Int},
        false
    ),
    # S13SSL5 — packages/ssl/crypto4pl.jl: modular inverse, primes, curves, crypto_set_debug
    (LK.crypto_bn2hex, Tuple{Ptr{Cvoid}}, false),
    (LK.free_crypto_curve, Tuple{LK.PL_CRYPTO_CURVE}, false),
    (
        LK.crypto_handle_add!,
        Tuple{Vector{Union{Nothing, LK.AbstractSfilter}}, LK.PL_CRYPTO_CURVE},
        false
    ),
    (
        LK.crypto_handle_add!,
        Tuple{Vector{Union{Nothing, LK.AbstractSfilter}}, LK.crypto_hash_context},
        false
    ),
    (LK.crypto_handle, Tuple{Vector{Union{Nothing, LK.AbstractSfilter}}, Int}, false),
    (
        LK.crypto_handle_release!,
        Tuple{Vector{Union{Nothing, LK.AbstractSfilter}}, Int},
        false
    ),
    (LK.crypto_error_line, Tuple{Ptr{UInt8}, Csize_t, Ptr{Cvoid}}, false),
    (LK.ERR_print_errors_fp, Tuple{}, false),
    # S13SSLT — packages/ssl/ssl4pl.jl (with_read_bio takes a closure of each caller: no row)
    (LK.attr_set_string, Tuple{Union{Nothing, Vector{UInt8}}}, false),
    (LK.new_cacert_stack, Tuple{}, false),
    (LK.dup_cacert_stack, Tuple{Union{Nothing, LK.cacert_stack}}, false),
    (LK.free_cacert_stack, Tuple{Union{Nothing, LK.cacert_stack}}, false),
    (LK.OPENSSL_free, Tuple{Ptr{UInt8}}, false),
    (LK.ASN1_STRING_length, Tuple{Ptr{Cvoid}}, false),
    (LK.ASN1_STRING_get0_data, Tuple{Ptr{Cvoid}}, false),
    (LK.asn1_string_bytes, Tuple{Ptr{Cvoid}}, false),
    (LK.c_string_bytes, Tuple{Ptr{UInt8}}, false),
    (LK.algorithm_to_type, Tuple{Ptr{Cvoid}}, false),
    (
        LK.hash_X509_digest_wrapper,
        Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Vector{UInt8}, Base.RefValue{Cuint}},
        false
    ),
    (
        LK.hash_X509_crl_digest_wrapper,
        Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Vector{UInt8}, Base.RefValue{Cuint}},
        false
    ),
    (LK.BIO_reset, Tuple{Ptr{Cvoid}}, false),
    (LK.BIO_get_mem_data, Tuple{Ptr{Cvoid}, Base.RefValue{Ptr{UInt8}}}, false),
    (LK.BIO_free, Tuple{Ptr{Cvoid}}, false),
    (LK.EVP_PKEY_get_bn_param, Tuple{Ptr{Cvoid}, String}, false),
    (
        LK.get_raw_private_key!,
        Tuple{Ptr{Cvoid}, Vector{UInt8}, Base.RefValue{Csize_t}},
        false
    ),
    (LK.bio_stream, Tuple{Ptr{Cvoid}}, false),
    (LK.BIO_clear_retry_flags, Tuple{Ptr{Cvoid}}, false),
    (LK.BIO_set_retry_read, Tuple{Ptr{Cvoid}}, false),
    (LK.bio_read, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Cint}, false),
    (LK.bio_gets, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Cint}, false),
    (LK.bio_control, Tuple{Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}}, false),
    (LK.bio_create, Tuple{Ptr{Cvoid}}, false),
    (LK.bio_destroy, Tuple{Ptr{Cvoid}}, false),
    (LK.bio_read_method, Tuple{}, false),
    (LK.sk_new_null, Tuple{}, false),
    (LK.sk_push, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.sk_pop, Tuple{Ptr{Cvoid}}, false),
    (LK.sk_shift, Tuple{Ptr{Cvoid}}, false),
    (LK.sk_dup, Tuple{Ptr{Cvoid}}, false),
    (LK.sk_free, Tuple{Ptr{Cvoid}}, false),
    (LK.is_der, Tuple{LK.IOSTREAM}, false),
    (LK.X509_ext_d2i, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.X509_has_ext, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.sk_num, Tuple{Ptr{Cvoid}}, false),
    (LK.sk_value, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.general_name_type, Tuple{Ptr{Cvoid}}, false),
    (LK.general_name_text, Tuple{Ptr{Cvoid}}, false),
    (LK.x509_signature, Tuple{Ptr{Cvoid}}, false),
    (LK.bio_write_text, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Cint}, false),
    (LK.bio_write_text_method, Tuple{}, false),
    (LK.symbol_ssl, Tuple{Vector{UInt8}}, false),
    (LK.acquire_ssl, Tuple{Vector{UInt8}, LK.word}, false),
    (LK.ssl_bio_eof, Tuple{Ptr{Cvoid}, Bool}, false),
    (
        LK.ssl_config_dup,
        Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}},
        false
    ),
    (
        LK.ssl_config_free,
        Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Cint, Clong, Ptr{Cvoid}},
        false
    ),
    (
        LK.crypto_affine_coordinates,
        Tuple{LK.PL_CRYPTO_CURVE, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}},
        false
    ),
    # S13INCL — library(inclpr) (packages/inclpr/inclpr.jl)
    (LK.ia_fp, Tuple{Float64}, false),
    (LK.ia_add, Tuple{Float64, Float64}, false),
    (LK.ia_sub, Tuple{Float64, Float64}, false),
    (LK.ia_mul, Tuple{Float64, Float64}, false),
    (LK.ia_div, Tuple{Float64, Float64}, false),
    (LK.ia_fmin, Tuple{Float64, Float64}, false),
    (LK.ia_fmax, Tuple{Float64, Float64}, false),
    (LK.c_int, Tuple{Float64}, false),
    (LK.pos_int_canonical_interval, Tuple{LK.ia_interval}, false),
    (LK.ia_sum, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_difference, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_product, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_quotient, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_intersection, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_union, Tuple{LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_power, Tuple{LK.ia_interval, Int}, false),
    (LK.ia_root, Tuple{LK.ia_interval, Int}, false),
    (LK.ia_additive_inverse, Tuple{LK.ia_interval}, false),
    (LK.ia_quadratic_inverse, Tuple{LK.ia_interval, LK.ia_interval, LK.ia_interval}, false),
    (LK.ia_discriminant, Tuple{LK.ia_interval, LK.ia_interval, LK.ia_interval}, false),
    (LK.num_to_int, Tuple{Float64}, false),
    (LK.ia_split_excluding_zero, Tuple{LK.ia_interval}, false),
    (LK.ia_center, Tuple{LK.ia_interval}, false),
    (LK.ia_split, Tuple{LK.ia_interval, Float64}, false),
    (LK.ia_class, Tuple{LK.ia_interval}, false),
    (LK.ia_contains_value, Tuple{LK.ia_interval, Float64}, false),
    (LK.valid_interval, Tuple{LK.ia_interval}, false),
    (LK.finite_interval, Tuple{LK.ia_interval}, false),
    # S13REDIS — library(redis) (packages/redis/redis4pl.jl)
    (LK._rt_at, Tuple{Vector{LK.redis_type}, Int}, false),
    (LK._rt_set, Tuple{Vector{LK.redis_type}, Int, Int, Int, Int}, false),
    (LK.is_number_kind, Tuple{Int}, false),
    (LK._redis_strtoll, Tuple{Vector{UInt8}}, false),
    (LK.type_name, Tuple{LK.redis_type}, false),
    (LK.str_is_number, Tuple{Int, Vector{UInt8}}, false),
    (LK.compatible_num, Tuple{Int, Int}, false),
    (LK.expects_string, Tuple{LK.IOSTREAM, Int, Vector{UInt8}}, false),
    # S13UTF8 — library(unicode) (packages/utf8proc/unicode4pl.jl)
    (LK.utf8proc_get_property, Tuple{Int32}, false),
    (LK._pmaps, Tuple{Int, NTuple{4, String}}, false),
    (LK._utf8proc_map, Tuple{Vector{UInt8}, Int}, false),
    # S13UNI — library(uniname) (packages/utf8proc/uniname.jl, uniname4pl.jl)
    (LK._read_uniname_data, Tuple{Vector{UInt8}}, false),
    (LK.leb_get, Tuple{Int}, false),
    (LK.range_lookup, Tuple{UInt32}, false),
    (LK._uniname_words_into!, Tuple{Vector{UInt8}, Int, Int, Bool}, false),
    (LK.uniname_get, Tuple{UInt32, Vector{UInt8}, Int}, false),
    (LK.uniname_lookup, Tuple{Vector{UInt8}}, false),
    (LK.uniname_iter_init, Tuple{LK.uniname_iter}, false),
    (LK.uniname_iter_next, Tuple{LK.uniname_iter, Vector{UInt8}, Int}, false),
    # S13USEC — library(unicode_security) (packages/utf8proc/unicode_security4pl.jl)
    (LK._uts39_u16, Tuple{IOBuffer}, false),
    (LK._uts39_u32, Tuple{IOBuffer}, false),
    (LK._uts39_u64, Tuple{IOBuffer}, false),
    (LK._uts39_string, Tuple{IOBuffer}, false),
    (LK.bs_zero, Tuple{}, false),
    (LK.bs_get, Tuple{LK.uts39_bitset, Int}, false),
    (LK.bs_and, Tuple{LK.uts39_bitset, LK.uts39_bitset}, false),
    (LK.bs_empty, Tuple{LK.uts39_bitset}, false),
    (LK._uts39_load, Tuple{Vector{UInt8}}, false),
    (LK.script_long_atom, Tuple{Int}, false),
    (LK.idtype_lc_atom, Tuple{String}, false),
    (LK.range_lookup, Tuple{Vector{LK.uts39_range_t}, UInt32}, false),
    (LK.skeleton_lookup, Tuple{UInt32}, false),
    (LK.intentional_lookup, Tuple{UInt32, UInt32}, false),
    (LK.bs_set, Tuple{LK.uts39_bitset, Int}, false),
    (LK.bs_universal, Tuple{}, false),
    (LK.scx_of, Tuple{UInt32}, false),
    (LK.find_script, Tuple{String}, false),
    (LK.augment_scx, Tuple{LK.uts39_bitset}, false),
    (LK.nfd, Tuple{Vector{UInt8}}, false),
    (LK._utf8proc_iterate, Tuple{Vector{UInt8}, Int}, false),
    (LK.substitute_skeleton, Tuple{Vector{UInt8}, Bool}, false),
    (LK.skeleton, Tuple{Vector{UInt8}, Bool}, false),
    (LK.resolved_scripts, Tuple{Vector{UInt8}}, false),
    (LK.covers_profile, Tuple{Vector{UInt8}, LK.uts39_bitset}, false),
    (LK.profile_pair, Tuple{Int, Int}, false),
    (LK.classify_text, Tuple{Vector{UInt8}}, false),
    # S13YAML — library(yaml) (packages/yaml/yaml4pl.jl)
    (LK.yaml_is_number, Tuple{Vector{UInt8}}, false),
    (LK.yaml_is_null, Tuple{Vector{UInt8}}, false),
    (LK.yaml_is_true, Tuple{Vector{UInt8}}, false),
    (LK.yaml_is_false, Tuple{Vector{UInt8}}, false),
    (LK.yaml_is_special_float, Tuple{Vector{UInt8}}, false),
    (LK.yaml_implicit_tag, Tuple{Vector{UInt8}}, false),
    (LK.yaml_event, Tuple{Int}, false),
    (LK._yaml_cstring, Tuple{String}, false),
    (LK.yaml_new_anchor_table, Tuple{}, false),
    (LK.yaml_murmur_hash_aligned2, Tuple{Vector{UInt8}, Int, UInt32}, false),
    (LK._yaml_anchor_bucket, Tuple{String, Int}, false),
    (LK.yaml_rehash, Tuple{LK.yaml_htable}, false),
    (LK.yaml_find_anchor, Tuple{LK.yaml_htable, String}, false),
    (
        LK.yaml_push,
        Tuple{Base.RefValue{Union{Nothing, LK.yaml_node}}, LK.yaml_node},
        false
    ),
    (
        LK.yaml_pop,
        Tuple{Base.RefValue{Union{Nothing, LK.yaml_node}}, LK.yaml_node},
        false
    ),
    (LK._yaml_latin1_sym, Tuple{String}, false),
    (LK.yaml_alloc, Tuple{Int}, false),
    (LK.yaml_free, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_event_alloc, Tuple{}, false),
    (LK.yaml_parser_alloc, Tuple{}, false),
    (LK.yaml_emitter_alloc, Tuple{}, false),
    (LK.yaml_get_version_string, Tuple{}, false),
    (LK.yaml_get_version, Tuple{}, false),
    (LK.yaml_parser_initialize, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_parser_set_input, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.yaml_parser_parse, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.yaml_parser_delete, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_event_delete, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_emitter_initialize, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_emitter_set_output, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.yaml_emitter_set_canonical, Tuple{Ptr{Cvoid}, Bool}, false),
    (LK.yaml_emitter_set_unicode, Tuple{Ptr{Cvoid}, Bool}, false),
    (LK.yaml_emitter_delete, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_emitter_emit, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.yaml_stream_start_event_initialize, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.yaml_stream_end_event_initialize, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_document_start_event_initialize, Tuple{Ptr{Cvoid}, Bool}, false),
    (LK.yaml_document_end_event_initialize, Tuple{Ptr{Cvoid}, Bool}, false),
    (
        LK.yaml_mapping_start_event_initialize,
        Tuple{Ptr{Cvoid}, Union{Nothing, String}, Union{Nothing, String}, Bool, Int},
        false
    ),
    (LK.yaml_mapping_end_event_initialize, Tuple{Ptr{Cvoid}}, false),
    (
        LK.yaml_sequence_start_event_initialize,
        Tuple{Ptr{Cvoid}, Union{Nothing, String}, Union{Nothing, String}, Bool, Int},
        false
    ),
    (LK.yaml_sequence_end_event_initialize, Tuple{Ptr{Cvoid}}, false),
    (
        LK.yaml_scalar_event_initialize,
        Tuple{
            Ptr{Cvoid},
            Union{Nothing, String},
            Union{Nothing, String},
            String,
            Int,
            Bool,
            Bool,
            Int
        },
        false
    ),
    (LK.yaml_alias_event_initialize, Tuple{Ptr{Cvoid}, String}, false),
    (LK.yaml_cev_type, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_anchor, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_tag, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_scalar_length, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_value, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_plain_implicit, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_quoted_implicit, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_scalar_style, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_collection_implicit, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_collection_style, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_encoding, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_document_start_implicit, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_cev_document_end_implicit, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_parser_error, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_parser_problem, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_emitter_error, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_emitter_problem, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_read_handler, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ptr{Csize_t}}, false),
    (LK.yaml_write_handler, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Csize_t}, false),
    (LK.yaml_parsed_event, Tuple{Ptr{Cvoid}}, false),
    (LK.yaml_acquire_emitter, Tuple{Vector{UInt8}, LK.word}, false),
    # S13TIPC — library(tipc/tipc) (packages/tipc/tipc.jl)
    (LK.acquire_pcre, Tuple{LK.re_data, LK.word}, false),
    (LK.acquire_tipc_symbol, Tuple{LK.plsocket, LK.word}, false),
    # S13CLIBC2 — the program tipc-config (packages/tipc/tipcutils/tipc-config.jl)
    [
        (
            f,
            Tuple{
                LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
                String
            },
            false
        ) for f in (
            LK.tipc_config_set_node_addr, LK.tipc_config_set_remote_mng,
            LK.tipc_config_set_max_ports, LK.tipc_config_set_max_publ,
            LK.tipc_config_set_max_subscr, LK.tipc_config_set_max_zones,
            LK.tipc_config_set_max_clusters, LK.tipc_config_set_max_nodes,
            LK.tipc_config_set_max_slaves, LK.tipc_config_set_netid,
            LK.tipc_config_get_nodes,
            LK.tipc_config_get_linkset, LK.tipc_config_show_linkset_stats,
            LK.tipc_config_reset_linkset_stats, LK.tipc_config_show_name_table,
            LK.tipc_config_get_bearerset, LK.tipc_config_set_log_size,
            LK.tipc_config_set_linkset_tolerance, LK.tipc_config_set_linkset_priority,
            LK.tipc_config_set_linkset_window, LK.tipc_config_enable_bearer,
            LK.tipc_config_disable_bearerset, LK.tipc_config_get_media,
            LK.tipc_config_show_ports, LK.tipc_config_show_link_stats,
            LK.tipc_config_reset_link_stats, LK.tipc_config_get_bearer,
            LK.tipc_config_disable_bearer, LK.tipc_config_str2addr, LK.get_genl_family_id
        )
    ]...,
    (
        LK.tipc_config_own_node,
        Tuple{LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel}},
        false
    ),
    (
        LK.tipc_config_for_dest,
        Tuple{LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel}},
        false
    ),
    (
        LK.tipc_config_confirm,
        Tuple{
            LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
            String,
            UInt32
        },
        false
    ),
    (
        LK.genetlink_call,
        Tuple{
            LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
            UInt16, UInt8, Vector{UInt8}, Vector{UInt8}, Int, Vector{UInt8}
        }, false
    ),
    [
        (
            f,
            Tuple{
                LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
                UInt16, Vector{UInt8}, Int, Vector{UInt8}
            }, false
        ) for f in (
            LK.tipc_config_do_command_netlink, LK.tipc_config_do_command_tipc,
            LK.tipc_config_do_command
        )
    ]...,
    (
        LK.tipc_config_set_link_value,
        Tuple{
            LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
            String, UInt32, String, UInt16, UInt32
        }, false
    ),
    (
        LK.tipc_config_cmd_array,
        Tuple{
            LK.tipc_config_t{IOBuffer, IOBuffer, IOBuffer, LK.tipc_config_kernel},
            Int,
            String
        },
        false
    ),
    (
        LK.tipc_config_getopt_long_only,
        Tuple{LK.tipc_config_getopt, Vector{LK.tipc_config_option}, IOBuffer}, false
    ),
    (LK.tipc_config_main, Tuple{Vector{String}, IOBuffer, IOBuffer, IOBuffer}, false),
    # S13BDB — library(bdb) (packages/bdb/bdb4pl.jl)
    (LK.bdb_state, Tuple{}, false),
    (LK._bdb_fn, Tuple{Ptr{Cvoid}, Int}, false),
    (LK._bdb_strerror, Tuple{Cint}, false),
    (LK._bdb_dbt, Tuple{}, false),
    (LK._bdb_dbt, Tuple{Vector{UInt8}}, false),
    (LK._bdb_bytes, Tuple{LK.DBT}, false),
    (LK._bdb_number, Tuple{Vector{UInt8}}, false),
    (LK._bdb_blob_bytes, Tuple{Int}, false),
    (LK._bdb_drop_dbs, Tuple{LK.bdb_state, LK.dbenvh, Ptr{Cvoid}}, false),
    (LK.free_dbt, Tuple{LK.DBT, Int}, false),
    (LK.free_result_dbt, Tuple{LK.DBT}, false),
    (LK.bdb_close, Tuple{LK.dbh}, false),
    (LK._bdb_kv, Tuple{LK.dbh, Int, Ptr{Cvoid}, LK.DBT, LK.DBT, UInt32}, false),
    (LK._bdb_del, Tuple{LK.dbh, Ptr{Cvoid}, LK.DBT}, false),
    (LK._bdb_cursor, Tuple{LK.dbh, Ptr{Cvoid}}, false),
    (LK._bdb_c_get, Tuple{Ptr{Cvoid}, LK.DBT, LK.DBT, UInt32}, false),
    (LK._bdb_c_close, Tuple{Ptr{Cvoid}}, false),
    (LK.equal_dbt, Tuple{LK.DBT, LK.DBT}, false),
    (LK._bdb_do_del, Tuple{LK.dbget_ctx, Bool}, false),
    (LK.pl_bdb_error, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Ptr{UInt8}}, false),
    # S13CMEMF — library(memory_file) (packages/clib/memfile.jl)
    (LK._memfile_serial, Tuple{Vector{UInt8}}, false),
    # S13B1D
    (LK.acquire_memfile_symbol, Tuple{LK.clib_memfile, LK.word}, false),
    # S13ACQ
    (LK._execvp, Tuple{Vector{String}}, false),
    # S13CPROC — library(process) (packages/clib/process.jl)
    (LK.adopt_ctty, Tuple{Vector{UInt64}, Vector{UInt8}}, false),
    # S13B1E — the socket blob's references and release
    (LK._nbio_forget, Tuple{LK.plsocket}, false),
    (LK._nbio_register_symbol, Tuple{LK.plsocket}, false),
    (LK._nbio_unregister_symbol, Tuple{LK.plsocket}, false),
    # S13NLP — the foreign library isub (packages/nlp/isub.jl, pl-isub.jl)
    (LK.isub_wcslen, Tuple{Vector{UInt32}}, false),
    (LK.toLowerCase, Tuple{Vector{UInt32}}, false),
    (LK.normalizeString, Tuple{Vector{UInt32}, UInt32}, false),
    (LK.common_prefix_length, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.isub_score_inplace, Tuple{Vector{UInt32}, Vector{UInt32}, Int, Int}, false),
    (LK.isub_score, Tuple{Vector{UInt32}, Vector{UInt32}, Int, Int}, false),
    # S13NLP2 — the foreign library porter_stem (packages/nlp/porter_stem.jl)
    (LK.cons, Tuple{Int, LK.vars}, false),
    (LK.m, Tuple{LK.vars}, false),
    (LK.vowelinstem, Tuple{LK.vars}, false),
    (LK.doublec, Tuple{Int, LK.vars}, false),
    (LK.cvc, Tuple{Int, LK.vars}, false),
    (LK.ends, Tuple{String, LK.vars}, false),
    (LK.setto, Tuple{String, LK.vars}, false),
    (LK.r, Tuple{String, LK.vars}, false),
    (LK.step1ab, Tuple{LK.vars}, false),
    (LK.step1c, Tuple{LK.vars}, false),
    (LK.step2, Tuple{LK.vars}, false),
    (LK.step3, Tuple{LK.vars}, false),
    (LK.step4, Tuple{LK.vars}, false),
    (LK.step5, Tuple{LK.vars}, false),
    (LK.stem, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.unaccent, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int}, false),
    (LK.porter_isdigit, Tuple{UInt32}, false),
    # S13SNOW1 — the foreign library snowball (packages/nlp/snowball*.jl, libstemmer.jl, stemmer/)
    (LK.create_s, Tuple{}, false),
    (LK.SN_create_env, Tuple{Int, Int, Int}, false),
    (LK.SN_set_current, Tuple{LK.SN_env, Int, Vector{UInt8}}, false),
    (LK.skip_utf8, Tuple{Vector{UInt8}, Int, Int, Int, Int}, false),
    (LK.get_utf8, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.get_b_utf8, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.in_grouping_U, Tuple{LK.SN_env, Vector{UInt8}, Int, Int, Int}, false),
    (LK.in_grouping_b_U, Tuple{LK.SN_env, Vector{UInt8}, Int, Int, Int}, false),
    (LK.out_grouping_U, Tuple{LK.SN_env, Vector{UInt8}, Int, Int, Int}, false),
    (LK.out_grouping_b_U, Tuple{LK.SN_env, Vector{UInt8}, Int, Int, Int}, false),
    (LK.eq_s, Tuple{LK.SN_env, Int, Vector{UInt8}}, false),
    (LK.eq_s_b, Tuple{LK.SN_env, Int, Vector{UInt8}}, false),
    (LK.slice_from_s, Tuple{LK.SN_env, Int, Vector{UInt8}}, false),
    (LK.eq_v, Tuple{LK.SN_env, Vector{UInt8}}, false),
    (LK.eq_v_b, Tuple{LK.SN_env, Vector{UInt8}}, false),
    (LK.slice_from_v, Tuple{LK.SN_env, Vector{UInt8}}, false),
    (LK.slice_to, Tuple{LK.SN_env, Vector{UInt8}}, false),
    (LK.assign_to, Tuple{LK.SN_env, Vector{UInt8}}, false),
    (
        LK.find_among,
        Tuple{typeof(LK.finnish_among_call), LK.SN_env, Vector{LK.SN_among}, Int},
        false
    ),
    (
        LK.find_among_b,
        Tuple{typeof(LK.finnish_among_call), LK.SN_env, Vector{LK.SN_among}, Int},
        false
    ),
    (LK.replace_s, Tuple{LK.SN_env, Int, Int, Int, Vector{UInt8}}, false),
    (LK.slice_check, Tuple{LK.SN_env}, false),
    (LK.slice_del, Tuple{LK.SN_env}, false),
    (LK.insert_s, Tuple{LK.SN_env, Int, Int, Int, Vector{UInt8}}, false),
    (LK.insert_v, Tuple{LK.SN_env, Int, Int, Vector{UInt8}}, false),
    (LK.danish_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.danish_r_main_suffix, Tuple{LK.SN_env}, false),
    (LK.danish_r_consonant_pair, Tuple{LK.SN_env}, false),
    (LK.danish_r_other_suffix, Tuple{LK.SN_env}, false),
    (LK.danish_r_undouble, Tuple{LK.SN_env}, false),
    (LK.danish_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.danish_UTF_8_create_env, Tuple{}, false),
    (LK.danish_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.dutch_r_prelude, Tuple{LK.SN_env}, false),
    (LK.dutch_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.dutch_r_postlude, Tuple{LK.SN_env}, false),
    (LK.dutch_r_R1, Tuple{LK.SN_env}, false),
    (LK.dutch_r_R2, Tuple{LK.SN_env}, false),
    (LK.dutch_r_undouble, Tuple{LK.SN_env}, false),
    (LK.dutch_r_e_ending, Tuple{LK.SN_env}, false),
    (LK.dutch_r_en_ending, Tuple{LK.SN_env}, false),
    (LK.dutch_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.dutch_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.dutch_UTF_8_create_env, Tuple{}, false),
    (LK.dutch_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.english_r_prelude, Tuple{LK.SN_env}, false),
    (LK.english_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.english_r_shortv, Tuple{LK.SN_env}, false),
    (LK.english_r_R1, Tuple{LK.SN_env}, false),
    (LK.english_r_R2, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_1a, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_1b, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_1c, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_2, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_3, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_4, Tuple{LK.SN_env}, false),
    (LK.english_r_Step_5, Tuple{LK.SN_env}, false),
    (LK.english_r_exception2, Tuple{LK.SN_env}, false),
    (LK.english_r_exception1, Tuple{LK.SN_env}, false),
    (LK.english_r_postlude, Tuple{LK.SN_env}, false),
    (LK.english_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.english_UTF_8_create_env, Tuple{}, false),
    (LK.english_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.finnish_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.finnish_r_R2, Tuple{LK.SN_env}, false),
    (LK.finnish_r_particle_etc, Tuple{LK.SN_env}, false),
    (LK.finnish_r_possessive, Tuple{LK.SN_env}, false),
    (LK.finnish_r_LONG, Tuple{LK.SN_env}, false),
    (LK.finnish_r_VI, Tuple{LK.SN_env}, false),
    (LK.finnish_r_case_ending, Tuple{LK.SN_env}, false),
    (LK.finnish_r_other_endings, Tuple{LK.SN_env}, false),
    (LK.finnish_r_i_plural, Tuple{LK.SN_env}, false),
    (LK.finnish_r_t_plural, Tuple{LK.SN_env}, false),
    (LK.finnish_r_tidy, Tuple{LK.SN_env}, false),
    (LK.finnish_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.finnish_UTF_8_create_env, Tuple{}, false),
    (LK.finnish_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.french_r_prelude, Tuple{LK.SN_env}, false),
    (LK.french_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.french_r_postlude, Tuple{LK.SN_env}, false),
    (LK.french_r_RV, Tuple{LK.SN_env}, false),
    (LK.french_r_R1, Tuple{LK.SN_env}, false),
    (LK.french_r_R2, Tuple{LK.SN_env}, false),
    (LK.french_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.french_r_i_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.french_r_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.french_r_residual_suffix, Tuple{LK.SN_env}, false),
    (LK.french_r_un_double, Tuple{LK.SN_env}, false),
    (LK.french_r_un_accent, Tuple{LK.SN_env}, false),
    (LK.french_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.french_UTF_8_create_env, Tuple{}, false),
    (LK.french_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.german_r_prelude, Tuple{LK.SN_env}, false),
    (LK.german_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.german_r_postlude, Tuple{LK.SN_env}, false),
    (LK.german_r_R1, Tuple{LK.SN_env}, false),
    (LK.german_r_R2, Tuple{LK.SN_env}, false),
    (LK.german_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.german_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.german_UTF_8_create_env, Tuple{}, false),
    (LK.german_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.hungarian_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_R1, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_v_ending, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_double, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_undouble, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_instrum, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_case, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_case_special, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_case_other, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_factive, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_plural, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_owned, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_sing_owner, Tuple{LK.SN_env}, false),
    (LK.hungarian_r_plur_owner, Tuple{LK.SN_env}, false),
    (LK.hungarian_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.hungarian_UTF_8_create_env, Tuple{}, false),
    (LK.hungarian_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.italian_r_prelude, Tuple{LK.SN_env}, false),
    (LK.italian_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.italian_r_postlude, Tuple{LK.SN_env}, false),
    (LK.italian_r_RV, Tuple{LK.SN_env}, false),
    (LK.italian_r_R1, Tuple{LK.SN_env}, false),
    (LK.italian_r_R2, Tuple{LK.SN_env}, false),
    (LK.italian_r_attached_pronoun, Tuple{LK.SN_env}, false),
    (LK.italian_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.italian_r_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.italian_r_vowel_suffix, Tuple{LK.SN_env}, false),
    (LK.italian_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.italian_UTF_8_create_env, Tuple{}, false),
    (LK.italian_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.norwegian_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.norwegian_r_main_suffix, Tuple{LK.SN_env}, false),
    (LK.norwegian_r_consonant_pair, Tuple{LK.SN_env}, false),
    (LK.norwegian_r_other_suffix, Tuple{LK.SN_env}, false),
    (LK.norwegian_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.norwegian_UTF_8_create_env, Tuple{}, false),
    (LK.norwegian_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.porter_r_shortv, Tuple{LK.SN_env}, false),
    (LK.porter_r_R1, Tuple{LK.SN_env}, false),
    (LK.porter_r_R2, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_1a, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_1b, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_1c, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_2, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_3, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_4, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_5a, Tuple{LK.SN_env}, false),
    (LK.porter_r_Step_5b, Tuple{LK.SN_env}, false),
    (LK.porter_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.porter_UTF_8_create_env, Tuple{}, false),
    (LK.porter_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.portuguese_r_prelude, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_postlude, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_RV, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_R1, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_R2, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_residual_suffix, Tuple{LK.SN_env}, false),
    (LK.portuguese_r_residual_form, Tuple{LK.SN_env}, false),
    (LK.portuguese_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.portuguese_UTF_8_create_env, Tuple{}, false),
    (LK.portuguese_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.romanian_r_prelude, Tuple{LK.SN_env}, false),
    (LK.romanian_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.romanian_r_postlude, Tuple{LK.SN_env}, false),
    (LK.romanian_r_RV, Tuple{LK.SN_env}, false),
    (LK.romanian_r_R1, Tuple{LK.SN_env}, false),
    (LK.romanian_r_R2, Tuple{LK.SN_env}, false),
    (LK.romanian_r_step_0, Tuple{LK.SN_env}, false),
    (LK.romanian_r_combo_suffix, Tuple{LK.SN_env}, false),
    (LK.romanian_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.romanian_r_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.romanian_r_vowel_suffix, Tuple{LK.SN_env}, false),
    (LK.romanian_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.romanian_UTF_8_create_env, Tuple{}, false),
    (LK.romanian_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.russian_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.russian_r_R2, Tuple{LK.SN_env}, false),
    (LK.russian_r_perfective_gerund, Tuple{LK.SN_env}, false),
    (LK.russian_r_adjective, Tuple{LK.SN_env}, false),
    (LK.russian_r_adjectival, Tuple{LK.SN_env}, false),
    (LK.russian_r_reflexive, Tuple{LK.SN_env}, false),
    (LK.russian_r_verb, Tuple{LK.SN_env}, false),
    (LK.russian_r_noun, Tuple{LK.SN_env}, false),
    (LK.russian_r_derivational, Tuple{LK.SN_env}, false),
    (LK.russian_r_tidy_up, Tuple{LK.SN_env}, false),
    (LK.russian_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.russian_UTF_8_create_env, Tuple{}, false),
    (LK.russian_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.spanish_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.spanish_r_postlude, Tuple{LK.SN_env}, false),
    (LK.spanish_r_RV, Tuple{LK.SN_env}, false),
    (LK.spanish_r_R1, Tuple{LK.SN_env}, false),
    (LK.spanish_r_R2, Tuple{LK.SN_env}, false),
    (LK.spanish_r_attached_pronoun, Tuple{LK.SN_env}, false),
    (LK.spanish_r_standard_suffix, Tuple{LK.SN_env}, false),
    (LK.spanish_r_y_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.spanish_r_verb_suffix, Tuple{LK.SN_env}, false),
    (LK.spanish_r_residual_suffix, Tuple{LK.SN_env}, false),
    (LK.spanish_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.spanish_UTF_8_create_env, Tuple{}, false),
    (LK.spanish_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.swedish_r_mark_regions, Tuple{LK.SN_env}, false),
    (LK.swedish_r_main_suffix, Tuple{LK.SN_env}, false),
    (LK.swedish_r_consonant_pair, Tuple{LK.SN_env}, false),
    (LK.swedish_r_other_suffix, Tuple{LK.SN_env}, false),
    (LK.swedish_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.swedish_UTF_8_create_env, Tuple{}, false),
    (LK.swedish_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.turkish_r_check_vowel_harmony, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_suffix_with_optional_n_consonant, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_suffix_with_optional_s_consonant, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_suffix_with_optional_y_consonant, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_suffix_with_optional_U_vowel, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_possessives, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_sU, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_lArI, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yU, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_nU, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_nUn, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_nA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_DA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ndA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_DAn, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ndAn, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ylA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ki, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ncA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yUm, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_sUn, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yUz, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_sUnUz, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_lAr, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_nUz, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_DUr, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_cAsInA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yDU, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ysA, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_ymUs_, Tuple{LK.SN_env}, false),
    (LK.turkish_r_mark_yken, Tuple{LK.SN_env}, false),
    (LK.turkish_r_stem_nominal_verb_suffixes, Tuple{LK.SN_env}, false),
    (LK.turkish_r_stem_suffix_chain_before_ki, Tuple{LK.SN_env}, false),
    (LK.turkish_r_stem_noun_suffixes, Tuple{LK.SN_env}, false),
    (LK.turkish_r_post_process_last_consonants, Tuple{LK.SN_env}, false),
    (LK.turkish_r_append_U_to_stems_ending_with_d_or_g, Tuple{LK.SN_env}, false),
    (LK.turkish_r_more_than_one_syllable_word, Tuple{LK.SN_env}, false),
    (LK.turkish_r_is_reserved_word, Tuple{LK.SN_env}, false),
    (LK.turkish_r_postlude, Tuple{LK.SN_env}, false),
    (LK.turkish_UTF_8_stem, Tuple{LK.SN_env}, false),
    (LK.turkish_UTF_8_create_env, Tuple{}, false),
    (LK.turkish_among_call, Tuple{LK.SN_env, Int}, false),
    (LK.sn_module_create, Tuple{Int}, false),
    (LK.sn_module_stem, Tuple{Int, LK.SN_env}, false),
    (LK.sb_stemmer_list, Tuple{}, false),
    (LK.sb_stemmer_new, Tuple{String}, false),
    (LK.sb_stemmer_stem, Tuple{LK.sb_stemmer, Vector{UInt8}, Int}, false),
    (LK.stemwords_stem_file, Tuple{LK.sb_stemmer, IOBuffer, IOBuffer, Int}, false),
    (LK.stemwords_usage, Tuple{IOBuffer, String, Int}, false),
    (LK.stemwords_main, Tuple{Vector{String}, IOBuffer, IOBuffer, IOBuffer}, false),
    (LK.sb_stemmer_length, Tuple{LK.sb_stemmer}, false),
    (LK.ATOM_HASH, Tuple{LK.word}, false),
    # S13NLP3 — the foreign library double_metaphone (packages/nlp/double_metaphone.jl)
    (LK.NewMetaString, Tuple{Vector{UInt8}}, false),
    (LK.NewMetaString, Tuple{Nothing}, false),
    (LK.DestroyMetaString, Tuple{LK.metastring}, false),
    (LK.IncreaseBuffer, Tuple{LK.metastring, Int}, false),
    (LK.MakeUpper, Tuple{LK.metastring}, false),
    (LK.IsVowel, Tuple{LK.metastring, Int}, false),
    (LK.SlavoGermanic, Tuple{LK.metastring}, false),
    (LK.GetAt, Tuple{LK.metastring, Int}, false),
    (LK.SetAt, Tuple{LK.metastring, Int, UInt8}, false),
    (LK.StringAt, Tuple{LK.metastring, Int, Int, String, String}, false),
    (LK.MetaphAdd, Tuple{LK.metastring, String}, false),
    (LK.DoubleMetaphone, Tuple{Vector{UInt8}}, false),
    (LK._dmeta_cstring, Tuple{Vector{UInt8}}, false),
    (LK.tex_statics, Tuple{}, false),
    (LK._tex_CharType, Tuple{Int}, false),
    (LK._tex_isspace, Tuple{Int}, false),
    (LK._tex_isdigit, Tuple{Int}, false),
    (LK._tex_isalnum, Tuple{Int}, false),
    (LK._tex_wbreak, Tuple{Int}, false),
    (LK._tex_isbegingroup, Tuple{Int}, false),
    (LK._tex_iscommand, Tuple{Int}, false),
    (LK._tex_at, Tuple{Vector{UInt8}, Int}, false),
    (LK._tex_cstr, Tuple{Vector{UInt8}}, false),
    (LK._tex_mygetc, Tuple{LK.input}, false),
    (LK._tex_myungetc, Tuple{Int, LK.input}, false),
    (LK._tex_myfgets, Tuple{Int, LK.input}, false),
    (LK._tex_stringHashValue, Tuple{Vector{UInt8}, Int}, false),
    (LK._tex_save_string, Tuple{Vector{UInt8}}, false),
    (LK._tex_skipBanks, Tuple{Vector{UInt8}, Int}, false),
    (LK._tex_str, Tuple{Union{Nothing, String}}, false),
    (LK._tex_putc, Tuple{LK.ppcontext, UInt8}, false),
    (LK._tex_fputs, Tuple{LK.ppcontext, String}, false),
    (LK._tex_output, Tuple{LK.ppcontext, String}, false),
    (LK._tex_nl, Tuple{LK.ppcontext}, false),
    (LK._tex_outputBlank, Tuple{LK.ppcontext}, false),
    (LK._tex_newlines, Tuple{LK.ppcontext, Int}, false),
    (LK._tex_before_word, Tuple{LK.ppcontext, String}, false),
    (LK._tex_no_token, Tuple{}, false),
    (LK._tex_output_n, Tuple{LK.ppcontext, Vector{UInt8}}, false),
    (LK._tex_output_html, Tuple{LK.ppcontext, String}, false),
    (LK._tex_put_html_token, Tuple{LK.tex_token, LK.ppcontext}, false),
    (LK._tex_html_word!, Tuple{LK.tex_statics, LK.tex_token, String}, false),
    (LK._tex_html_form!, Tuple{LK.tex_token, Union{Nothing, String}, Int}, false),
    # S13JANUS — packages/swipy/janus.jl
    (LK.py_load_api, Tuple{}, false),
    (LK.delayed_decref, Tuple{LK.py_api_t}, false),
    (LK.MyPy_DECREF, Tuple{LK.py_api_t, LK.PyObjectPtr}, false),
    (LK._py_blob_object, Tuple{LK.atoms_t, LK.word}, false),
    (LK.acquire_python_object, Tuple{Vector{UInt8}, LK.word}, false),
    # S13JANUS — packages/swipy/janus_from_prolog.jl
    (LK.fix_ration_sep, Tuple{Vector{UInt8}}, false),
    (LK._py_unicode, Tuple{LK.py_api_t, Vector{UInt8}}, false),
    # S13JANUS — packages/swipy/janus_unify.jl
    (LK._unify_has_flag, Tuple{LK.py_api_t, LK.PyObjectPtr, Culong}, false),
    (LK._unify_is_a, Tuple{LK.py_api_t, LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._unify_decref, Tuple{LK.py_api_t, LK.PyObjectPtr}, false),
    # S13JANUS — packages/swipy/janus_call.jl
    (LK.janus_call_load_api, Tuple{LK.py_api_t}, false),
    # S13JANUS — packages/swipy/mod_swipl.jl
    (LK.mod_swipl_load_api, Tuple{}, false),
    (LK._py_type, Tuple{LK.PyObjectPtr}, false),
    (LK._py_unicode_check, Tuple{LK.mod_swipl_api_t, LK.PyObjectPtr}, false),
    (LK.mod_janus, Tuple{LK.mod_swipl_api_t}, false),
    (LK.Py_SetPrologErrorFromObject, Tuple{LK.mod_swipl_api_t, LK.PyObjectPtr}, false),
    (LK.Py_SetPrologErrorFromChars, Tuple{LK.mod_swipl_api_t, String}, false),
    (LK.keep_bindings, Tuple{LK.mod_swipl_api_t, LK.PyObjectPtr}, false),
    # S13JANUS — packages/swipy/mod_swipl_module.jl
    (LK.mod_swipl_module_load_api, Tuple{}, false),
    (LK._py_return_none, Tuple{LK.mod_swipl_api_t}, false),
    (LK._py_type_has_flag, Tuple{LK.mod_swipl_api_t, LK.PyObjectPtr, Int}, false),
    (LK.tuple_set_int, Tuple{LK.mod_swipl_module_api_t, Int, LK.PyObjectPtr, Int}, false),
    (LK.Py_GetInt64Arg, Tuple{LK.mod_swipl_module_api_t, Int, LK.PyObjectPtr}, false),
    (LK.query_parms, Tuple{LK.mod_swipl_module_api_t, LK.PyObjectPtr}, false),
    (
        LK.swipl_engine,
        Tuple{LK.mod_swipl_module_api_t, LK.PyObjectPtr, LK.PyObjectPtr},
        false
    ),
    (
        LK.swipl_detach_engine,
        Tuple{LK.mod_swipl_module_api_t, LK.PyObjectPtr, LK.PyObjectPtr},
        false
    ),
    (LK._swipl_call_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_cmd_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (
        LK._swipl_apply_once_entry,
        Tuple{LK.PyObjectPtr, LK.PyObjectPtr, LK.PyObjectPtr},
        false
    ),
    (LK._swipl_open_query_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_next_solution_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_close_query_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_engine_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_attach_engine_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_detach_engine_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK._swipl_erase_entry, Tuple{LK.PyObjectPtr, LK.PyObjectPtr}, false),
    (LK.py_add_hashmap, Tuple{Dict{String, LK.PyObjectPtr}, String, LK.PyObjectPtr}, false),
    (LK.py_lookup_hashmap, Tuple{Dict{String, LK.PyObjectPtr}, String}, false),
    (LK._py_method, Tuple{String, Ptr{Cvoid}, Cint, String}, false),
    (LK._swipl_build_module_def, Tuple{}, false),
    (LK.PyInit__swipl, Tuple{}, false),
    # S13JANUS — packages/swipy/janus_init.jl
    (LK.janus_init_load_api, Tuple{}, false),
    (LK.janus_init_api, Tuple{}, false),
    (LK.py_term_constructor, Tuple{LK.janus_init_api_t}, false),
    (LK.py_halt, Tuple{Cint, Ptr{Cvoid}}, false),
    (LK.py_gil_release, Tuple{LK.py_gil_state}, false),
    # S13JANUS — packages/swipy/janus_run.jl
    (LK.janus_run_load_api, Tuple{}, false),
    (LK.janus_run_api, Tuple{}, false),
    (LK.alloc_iter_state, Tuple{LK.iter_state}, false),
    (LK.free_iter_state, Tuple{LK.py_api_t, LK.iter_state}, false),
    (LK.py_yield_first, Tuple{LK.py_api_t}, false),
    (LK.py_yield, Tuple{LK.py_api_t, LK.py_gil_state}, false),
    (LK.py_resume, Tuple{LK.py_api_t, LK.py_gil_state}, false),
    (LK.py_finalize, Tuple{}, false),
    (LK.uninstall_janus, Tuple{}, false),
    (LK._tex_new_token, Tuple{Int}, false),
    (LK._tex_string, Tuple{Vector{UInt8}}, false),
    (LK._tex_as_command, Tuple{LK.environment}, false),
    (LK._tex_as_environment, Tuple{LK.tex_command}, false),
    (LK.pdt_handle, Tuple{LK.IOSTREAM}, false),
    (LK.pdt_has_close, Tuple{LK.IOFUNCTIONS}, false),
    (LK.pdt_is_wrapped, Tuple{LK.IOSTREAM, Bool}, false),
    # S13LEAFM4: the readers of the name tables, the sgml and crypt helpers
    (LK._ucoll_entry, Tuple{UInt32}, false),
    (LK.sb_stemmer_new, Tuple{String, Union{Nothing, String}}, false),
    (LK._sgml_put_cont, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK._bf_setting_at, Tuple{Vector{UInt8}, Int}, false),
    (LK._uniname_u16, Tuple{Vector{UInt8}, Int}, false),
    (LK._uniname_u32, Tuple{Vector{UInt8}, Int}, false),
    (LK._uniname_u32, Tuple{LK.uniname_bytes, Int}, false),
    (LK.str_at, Tuple{LK.uniname_bytes, UInt16}, false),
    (LK.build_word_index, Tuple{LK.uniname_bytes}, false),
    (LK._uniname_word, Tuple{UInt32}, false)
)

# FILESEX-1 — library(filesex)'s foreign half (packages/clib/error.jl, files.jl) and the static-extension route
# (src/pl-load.jl, bindForeign in src/pl-fli.jl). Checked for every payload type; statx, C's (long) and time(NULL), and the registration
# table, once.
_manifest_filesex(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    MOD = LK.module_t{T}
    W = LK.word
    (
        (LK.pl_error, Tuple{LD, Int, Int, String, String, Int}, false),
        # packages/clib/error.jl: the keyword methods (`pred`, `arity`)
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:pred, :arity), Tuple{String, Int}}, typeof(LK.pl_error),
                LD,
                Int, Int, Int, String
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:pred, :arity), Tuple{String, Int}}, typeof(LK.pl_error),
                LD,
                Int, Int, String, String, Int
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:pred, :arity), Tuple{String, Int}}, typeof(LK.pl_error),
                LD,
                Int, Int, String
            },
            false
        ),
        (LK.add_time_option, Tuple{LD, Int, Symbol, Int}, false),
        (LK.close_list, Tuple{LD, Int}, false),
        (LK.get_time_option, Tuple{LD, Int, Symbol, Int}, false),
        (LK.install_files, Tuple{GD, LD, MOD}, false),
        # S13CUID — library(uid) (packages/clib/uid.jl)
        (LK.install_uid, Tuple{GD, LD, MOD}, false),
        # S13EDIT1 — library(editline) (packages/libedit/libedit4pl.jl)
        (LK.get_context, Tuple{GD, Int}, false),
        (LK.get_std_context, Tuple{GD}, false),
        (LK.alloc_context, Tuple{GD, Int}, false),
        (LK.get_el_context, Tuple{LD, Int}, false),
        (LK.bind_command, Tuple{LD, LK.el_context{T}, Vector{UInt8}, Vector{UInt8}}, false),
        (LK.pl_is_wrapped1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_unwrap1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_source2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_el_bind2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13EDIT2 — el_wrap, the stream functions, the line tail and the prompt
        (LK.pl_wrap5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.el_replace_functions, Tuple{LK.IOSTREAM, LK.el_context{T}}, false),
        (LK.el_restore_functions, Tuple{LK.IOSTREAM, LK.el_context{T}}, false),
        (LK.Sread_libedit, Tuple{LK.el_stream{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Swrite_libedit, Tuple{LK.el_stream{T}, Vector{UInt8}, Int, Int}, false),
        (LK.note_output, Tuple{LK.el_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.line_tail_add, Tuple{LK.el_context{T}, Int, LK.el_tail_encoding, Bool}, false),
        (LK.update_prompt, Tuple{LD, LK.el_context{T}}, false),
        (LK.el_error, Tuple{LD, String}, false),
        (
            LK.send_one_buffer,
            Tuple{LK.el_context{T}, Vector{UInt8}, Vector{UInt8}, Int, Int},
            false
        ),
        # S13EDIT3 — libedit4pl.c from el_addfn on
        (LK.install_libedit4pl, Tuple{GD, LD, MOD}, false),
        (LK.append_ev, Tuple{LD, Int, Int, LK.HistEvent}, false),
        (LK.el_get_int_arg, Tuple{LD, Int, Int}, false),
        (LK.el_get_bool_arg, Tuple{LD, Int, Int}, false),
        (LK.get_str_arg, Tuple{LD, Int, Int}, false),
        (LK.el_unify_int_arg, Tuple{LD, Int, Int, Int}, false),
        (LK.unify_str_arg, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.q0_action, Tuple{T}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_el_add_history2_va, LK.pl_el_write_history2_va,
                LK.pl_el_read_history2_va, LK.pl_el_history_events2_va,
                LK.pl_el_history2_va, LK.pl_el_history_encoded2_va, LK.pl_el_version1_va
            )
        ]...,
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_el_set2_va, LK.pl_el_get2_va, LK.pl_el_cursor2_va,
                LK.pl_el_line2_va, LK.pl_el_insertstr2_va, LK.pl_el_deletestr2_va,
                LK.pl_el_getc2_va, LK.pl_el_push2_va, LK.pl_el_editmode2_va
            )
        ]...,
        (LK.continue_code, Tuple{LD, Int}, false),
        (LK.el_call_binding, Tuple{LD, LK.el_context{T}, LK.binding{T}, Int}, false),
        (LK.el_dispatch_binding, Tuple{LK.el_context{T}, Int}, false),
        (LK.pl_el_addfn4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.uid_error, Tuple{LD, Int, String, String, Int}, false),
        (LK._uid_get_int_ex, Tuple{LD, Int}, false),
        (LK._uid_unify_id, Tuple{LD, Int, UInt32}, false),
        (LK._uid_unify_arg_chars, Tuple{LD, Int, Int, Ptr{UInt8}}, false),
        (LK._uid_unify_arg_id, Tuple{LD, Int, Int, UInt32}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_getuid1_va, LK.pl_geteuid1_va, LK.pl_getgid1_va,
                LK.pl_getegid1_va, LK.pl_getgroups1_va, LK.pl_user_info2_va,
                LK.pl_group_info2_va, LK.pl_setuid1_va, LK.pl_setgid1_va,
                LK.pl_seteuid1_va, LK.pl_setegid1_va, LK.pl_initgroups2_va,
                LK.pl_setgroups1_va
            )
        ]...,
        # S13CUNIX — library(unix) (packages/clib/unix.jl)
        (LK.install_unix, Tuple{GD, LD, MOD}, false),
        # S13CURI — library(uri) (packages/clib/uri.jl)
        (LK.install_uri, Tuple{GD, LD, MOD}, false),
        (LK.get_text_arg, Tuple{LD, Int, Int, UInt32}, false),
        (LK.unify_range, Tuple{LD, Int, LK.uri_range}, false),
        (LK.unify_decoded_atom, Tuple{LD, Int, LK.uri_range, UInt16}, false),
        (LK.unify_query_string_components, Tuple{LD, Int, Vector{UInt32}}, false),
        (LK.add_query_and_fragment, Tuple{LD, Int, LK.charbuf}, false),
        (LK.add_encoded_term_charbuf, Tuple{LD, LK.charbuf, Int, Bool, UInt16}, false),
        (LK.unify_uri_authority_components, Tuple{LD, Int, Vector{UInt32}}, false),
        (LK._uri_unify_buf, Tuple{LD, Int, LK.charbuf}, false),
        (LK._uri_functor, Tuple{LD, Symbol, Int}, false),
        (LK.normalized, Tuple{LD, Int, Int, Bool, Bool}, false),
        (LK.base_ranges, Tuple{LD, Int}, false),
        (LK.resolve, Tuple{LD, Int, Int, Int, Bool, Bool, Bool}, false),
        (LK.resolve_guarded, Tuple{LD, Int, Int, Int, Bool, Bool, Bool}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.uri_components2_va, LK.uri_is_global1_va, LK.uri_normalized2_va,
                LK.iri_normalized2_va, LK.uri_normalized_iri2_va, LK.uri_resolve3_va,
                LK.uri_normalized3_va, LK.iri_normalized3_va, LK.uri_normalized_iri3_va,
                LK.uri_query_components2_va, LK.uri_authority_components2_va,
                LK.uri_encoded3_va, LK.uri_iri2_va
            )
        ]...,
        # S13H1 — the foreign library http_stream (packages/http)
        (LK.install_http_stream, Tuple{GD, LD, MOD}, false),
        (LK.pl_http_stream_debug1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_http_chunked, Tuple{GD, LD, MOD}, false),
        (LK.install_stream_range, Tuple{GD, LD, MOD}, false),
        (LK.alloc_chunked_metadata, Tuple{Type{T}}, false),
        (LK.free_chunked_metadata, Tuple{LD, LK.chunked_metadata{T}}, false),
        (LK.alloc_chunked_context, Tuple{GD, LD, LK.IOSTREAM}, false),
        (LK._callback_ld, Tuple{GD, LD}, false),
        (LK.free_chunked_context, Tuple{LD, LK.chunked_context{T}}, false),
        (
            LK.chunked_write_chunk,
            Tuple{LD, LK.IOSTREAM, LK.chunked_metadata{T}, Vector{UInt8}, Int, Int},
            false
        ),
        (LK.chunked_write_trailer, Tuple{LD, LK.IOSTREAM, LK.chunked_metadata{T}}, false),
        (LK.Sfilter_read, Tuple{LK.chunked_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.chunked_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.chunked_context{T}, Int, Nothing}, false),
        (LK.Sfilter_close, Tuple{LK.chunked_context{T}}, false),
        (LK.pl_http_chunked_open3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_http_chunked_flush2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_http_chunked_add_trailer3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_http_is_chunked1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.get_chunked_metadata, Tuple{LD, Int, Bool}, false),
        (LK.alloc_range_context, Tuple{GD, LD, LK.IOSTREAM}, false),
        (LK.free_range_context, Tuple{LD, LK.range_context{T}}, false),
        (LK.Sfilter_read, Tuple{LK.range_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.range_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.range_context{T}, Int, Base.RefValue{Int64}}, false),
        (LK.Sfilter_close, Tuple{LK.range_context{T}}, false),
        (LK.pl_stream_range_open3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13PCRE — packages/pcre (pcre4pl.c): the libpcre2 wrappers allocate, so no allocation claim
        (LK.re_save_fields, Tuple{LD, LK.re_data, LK.IOSTREAM}, false),
        (LK.re_load_fields, Tuple{LD, LK.IOSTREAM}, false),
        (LK.re_of_blob, Tuple{LD, LK.word}, false),
        (LK.re_blob_bytes, Tuple{LD, LK.re_data}, false),
        (LK.release_pcre, Tuple{LD, LK.word}, false),
        (LK.compare_pcre_blobs, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_pcre, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_pcre_blob, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.load_pcre, Tuple{LD, LK.IOSTREAM}, false),
        (LK.re_effective_bool, Tuple{LD, Int}, false),
        (LK.re_set_flag, Tuple{LD, Int, LK.re_options_flags, UInt32, UInt32, Bool}, false),
        (
            LK.re_lookup_and_apply_optdef,
            Tuple{LD, typeof(LK.re_optdefs), String, Int, Int, UInt32, LK.re_options_flags},
            false
        ),
        (
            LK.re_lookup_and_apply_optdef_arg,
            Tuple{LD, typeof(LK.re_optdefs), Int, Int, Int, UInt32, LK.re_options_flags},
            false
        ),
        (LK.re_get_options, Tuple{LD, Int, LK.re_data}, false),
        (LK.re_get_arg_1_if_any, Tuple{LD, Int}, false),
        (LK.re_ensure_compile_context, Tuple{LD, Base.RefValue{Ptr{Cvoid}}}, false),
        (LK.re_compile_impl, Tuple{LD, LK.re_data, Vector{UInt8}}, false),
        (LK.re_verify_pats, Tuple{LD, Vector{UInt8}}, false),
        (LK.re_init_capture_map, Tuple{LD, LK.re_data}, false),
        (LK.re_set_capture_name_and_type, Tuple{LD, Vector{UInt8}, LK.re_data, Int}, false),
        (LK.re_config_choice_, Tuple{LD, Int, LK.foreign_context{T}}, false),
        (LK.re_config_, Tuple{LD, Int}, false),
        (LK.re_get_subject, Tuple{LD, Int, LK.re_subject}, false),
        (LK.re_out_of_range, Tuple{LD, Int}, false),
        (LK.re_put_capname, Tuple{LD, Int, LK.re_data, Int}, false),
        (
            LK.re_put_capval,
            Tuple{LD, Int, LK.re_data, LK.re_subject, Int, Vector{UInt}},
            false
        ),
        (
            LK.re_unify_match,
            Tuple{LD, Int, LK.re_data, LK.re_subject, Int, Vector{UInt}},
            false
        ),
        (LK.re_error, Tuple{LD, Int32}, false),
        (LK.re_matchsub_, Tuple{LD, LK.re_data, Int, Int, Int}, false),
        (LK.re_match_, Tuple{LD, LK.re_data, Int, Int}, false),
        (LK.re_portray_, Tuple{LD, Int, Int}, false),
        (LK.re_portray_match_options_, Tuple{LD, Int, Int}, false),
        (LK.re_foldl_, Tuple{LD, LK.re_data, Int, Int, Int, Int, Int}, false),
        (LK.re_get_re, Tuple{LD, Int}, false),
        (LK.re_get_re_copy, Tuple{LD, Int}, false),
        (LK.re_compile_, Tuple{LD, Int, Int, Int}, false),
        (LK.install_pcre4pl, Tuple{GD, LD, MOD}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_re_compile3_va,
                LK.pl_re_match_3_va,
                LK.pl_re_matchsub_4_va,
                LK.pl_re_foldl_6_va,
                LK.pl_re_portray_2_va,
                LK.pl_re_portray_match_options2_va,
                LK.pl_re_config_1_va,
                LK.pl_re_config_choice1_va
            )
        ]...,
        (
            LK._re_compile_impl_try,
            Tuple{LD, LK.re_data, Vector{UInt8}, Base.RefValue{Ptr{Cvoid}}},
            false
        ),
        (
            LK._re_config_answer,
            Tuple{LD, LK.re_config_opt, Cint, Vector{UInt8}, Int},
            false
        ),
        # S13H3/S13H3B — cgi_stream.c and multipart.c of the foreign library http_stream (packages/http)
        (LK.install_cgi_stream, Tuple{GD, LD, MOD}, false),
        (LK.alloc_cgi_context, Tuple{GD, LD, LK.IOSTREAM}, false),
        (LK.free_cgi_context, Tuple{LD, LK.cgi_context{T}}, false),
        (LK.grow_data_buffer, Tuple{LK.cgi_context{T}, Int}, false),
        (LK.silent_release_stream, Tuple{LD, LK.IOSTREAM}, false),
        (LK.get_cgi_stream, Tuple{LD, Int}, false),
        (LK.unify_record, Tuple{LD, Int, Nothing}, false),
        (LK.set_term, Tuple{LD, Nothing, Int}, false),
        (LK.set_term, Tuple{LD, LK.record{T}, Int}, false),
        (LK.cgi_property_value, Tuple{LD, LK.cgi_context{T}, Int, Int}, false),
        (LK.set_atom, Tuple{LD, LK.cgi_context{T}, Int}, false),
        (LK.cgi_set_value, Tuple{LD, LK.cgi_context{T}, Int, Int}, false),
        (LK.set_stream_error, Tuple{LD, LK.cgi_context{T}, T, Int}, false),
        (LK.call_hook, Tuple{LD, LK.cgi_context{T}, T}, false),
        (LK.start_chunked_encoding, Tuple{LD, LK.cgi_context{T}}, false),
        (LK.find_data, Tuple{LK.cgi_context{T}, Int}, false),
        (LK.Sfilter_write, Tuple{LK.cgi_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.cgi_context{T}, Int, Nothing}, false),
        (LK.update_sent, Tuple{LK.cgi_context{T}}, false),
        (LK.Sfilter_close, Tuple{LK.cgi_context{T}}, false),
        (LK.cgi_send_buffered, Tuple{LD, LK.cgi_context{T}}, false),
        (LK.request_method, Tuple{LD, Int}, false),
        (LK.pl_is_cgi_stream1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_cgi_property2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_cgi_set2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_cgi_discard1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_cgi_open4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_cgi_statistics2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_multipart, Tuple{GD, LD, MOD}, false),
        (LK.alloc_multipart_context, Tuple{LD, LK.IOSTREAM}, false),
        (LK.free_multipart_context, Tuple{LD, LK.multipart_context{T}}, false),
        (LK.Sfilter_read, Tuple{LK.multipart_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.multipart_context{T}, Int, Nothing}, false),
        (LK.Sfilter_close, Tuple{LK.multipart_context{T}}, false),
        (LK.pl_multipart_open3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_multipart_open_next1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13ZY — zlib4pl.c of the foreign library zlib4pl (packages/zlib)
        (LK.install_zlib4pl, Tuple{GD, LD, MOD}, false),
        (LK.alloc_zcontext, Tuple{LD, LK.IOSTREAM}, false),
        (LK.free_zcontext, Tuple{LK.ZContext{T}}, false),
        (LK.sync_stream, Tuple{LK.ZContext{T}, Vector{UInt8}}, false),
        (LK._zseterr, Tuple{LK.ZContext{T}, String}, false),
        (LK._zdprintf_bytes, Tuple{LK.ZContext{T}, String, Vector{UInt8}, Int, Int}, false),
        (LK._zread_debug_error, Tuple{LK.ZContext{T}, Cint}, false),
        (LK._zread_init, Tuple{LK.ZContext{T}}, false),
        (LK.Sfilter_read, Tuple{LK.ZContext{T}, Vector{UInt8}, Int, Int}, false),
        (LK.zwrite4, Tuple{LK.ZContext{T}, Vector{UInt8}, Int, Int, Cint}, false),
        (LK.Sfilter_write, Tuple{LK.ZContext{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.ZContext{T}, Int, Nothing}, false),
        (LK.Sfilter_close, Tuple{LK.ZContext{T}}, false),
        (LK.pl_zopen3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_zdebug1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.multipart_parser_execute,
            Tuple{
                LK.multipart_context{T},
                Vector{UInt8},
                Int,
                Int,
                Vector{UInt8},
                Int,
                Int
            },
            false
        ),
        # S13JSON — the foreign library json (packages/json)
        (LK.install_json, Tuple{GD, LD, MOD}, false),
        (LK.pl_json_read_number3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_json_skip_ws3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_json_write_string2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_json_write_indent3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13RDF19 — packages/semweb/rdf_db_args.jl
        (LK.get_lit_atom_ex, Tuple{LD, Int, UInt8}, false),
        (LK.get_literal, Tuple{LD, LK.rdf_db, Int, LK.literal, UInt8}, false),
        (LK.get_object, Tuple{LD, LK.rdf_db, Int, LK.triple}, false),
        (LK.get_src, Tuple{LD, Int, LK.triple}, false),
        (LK.get_existing_predicate, Tuple{LD, LK.rdf_db, Int}, false),
        (LK.get_predicate, Tuple{LD, LK.rdf_db, Int, LK.rdf_query}, false),
        (
            LK.get_triple,
            Tuple{LD, LK.rdf_db, Int, Int, Int, LK.triple, LK.rdf_query},
            false
        ),
        (
            LK.get_partial_triple,
            Tuple{LD, LK.rdf_db, Int, Int, Int, Int, LK.triple},
            false
        ),
        (LK.get_graph, Tuple{LD, Int, LK.triple}, false),
        (LK.unify_graph, Tuple{LD, Int, LK.triple}, false),
        (LK.put_literal_value, Tuple{LD, Int, LK.literal}, false),
        (LK.unify_literal, Tuple{LD, Int, LK.literal}, false),
        (LK.unify_object, Tuple{LD, Int, LK.triple}, false),
        (LK.unify_triple, Tuple{LD, Int, Int, Int, Int, LK.triple, Bool}, false),
        (LK.mark_duplicate, Tuple{LD, LK.rdf_db, LK.triple, Nothing}, false),
        (LK.mark_duplicate, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.update_duplicates, Tuple{LD, LK.rdf_db}, false),
        (LK.start_duplicate_admin, Tuple{LD, LK.rdf_db}, false),
        (LK.put_begin_end, Tuple{LD, Int, String, Int}, false),
        (LK.rdf_transaction, Tuple{LD, Int, Int, Int}, false),
        (LK.rdf_active_transactions, Tuple{LD, Int}, false),
        (LK.rdf_assert4, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.rdf_assert3, Tuple{LD, Int, Int, Int}, false),
        # S13RDF14 — packages/semweb/query.jl
        (LK.alloc_query, Tuple{LD, LK.query_stack}, false),
        (LK.pop_query, Tuple{LD, LK.rdf_db, LK.rdf_query}, false),
        (LK.open_query, Tuple{LD, LK.rdf_db}, false),
        (
            LK.open_transaction,
            Tuple{
                LD,
                LK.rdf_db,
                LK.triple_buffer,
                LK.triple_buffer,
                LK.triple_buffer,
                Union{Nothing, LK.snapshot}
            },
            false
        ),
        (LK.close_query, Tuple{LD, LK.rdf_db, LK.rdf_query}, false),
        (LK.add_triples, Tuple{LD, LK.rdf_db, LK.rdf_query, Vector{LK.triple}, Int}, false),
        (LK.del_triples, Tuple{LD, LK.rdf_db, LK.rdf_query, Vector{LK.triple}, Int}, false),
        (
            LK.update_triples,
            Tuple{
                LD,
                LK.rdf_db,
                LK.rdf_query,
                Vector{LK.triple},
                Vector{Union{Nothing, LK.triple}},
                Int
            },
            false
        ),
        (LK.close_transaction, Tuple{LD, LK.rdf_db, LK.rdf_query}, false),
        (
            LK.commit_add,
            Tuple{LD, LK.rdf_db, LK.rdf_query, LK.gen_t, LK.gen_t, LK.triple},
            false
        ),
        (LK.commit_del, Tuple{LD, LK.rdf_db, LK.rdf_query, LK.gen_t, LK.triple}, false),
        (LK.commit_transaction, Tuple{LD, LK.rdf_db, LK.rdf_query}, false),
        (LK.discard_transaction, Tuple{LD, LK.rdf_db, LK.rdf_query}, false),
        (LK.prelink_triple, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.link_triple, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.postlink_triple, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.add_triple_consequences, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.del_triple_consequences, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.erase_triple, Tuple{LD, LK.rdf_db, LK.triple, LK.rdf_query}, false),
        (LK.consider_triple_rehash, Tuple{LK.PL_local_data{T}, LK.rdf_db, Int}, false),
        (LK.rdf_broadcast,
            Tuple{LD, LK.rdf_db, LK.broadcast_id,
                Union{Nothing, LK.triple, LK.literal, LK.graph, Int},
                Union{Nothing, LK.triple, Int}}, false),
        # S13RDF13 — packages/semweb/snapshot.jl
        (LK.new_snapshot, Tuple{LD, LK.rdf_db}, false),
        (LK.release_snapshot, Tuple{LD, W}, false),
        (LK.compare_snapshot, Tuple{LD, W, W}, false),
        (LK.write_snapshot, Tuple{LD, LK.IOSTREAM, W, Int}, false),
        (LK.unify_snapshot, Tuple{LD, LK.rdf_db, LK.term_t, LK.snapshot}, false),
        (LK.get_snapshot, Tuple{LD, LK.rdf_db, LK.term_t}, false),
        # S13RDF13 — packages/semweb/resource.jl
        (LK.free_resource_chain, Tuple{LD, Union{Nothing, LK.resource}}, false),
        (
            LK.free_resource_chains,
            Tuple{LD, Vector{Union{Nothing, LK.resource}}, Int},
            false
        ),
        (LK.erase_resource_hash, Tuple{LD, LK.resource_db}, false),
        (LK.erase_resources, Tuple{LD, LK.resource_db}, false),
        (LK.lookup_resource, Tuple{LD, LK.resource_db, W}, false),
        (LK.register_resource, Tuple{LD, LK.resource_db, W}, false),
        (LK.rdf_current_db, Tuple{LD}, false),
        (LK.rdf_resource, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.rdf_lookup_resource, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        # S13DIVSEM — packages/semweb/debug.jl
        (LK.rdf_debug, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK._rdf_atom_chars, Tuple{LD, W}, false),
        (LK.print_literal, Tuple{LD, LK.literal}, false),
        (LK.print_object, Tuple{LD, LK.triple}, false),
        (LK.print_src, Tuple{LD, LK.triple}, false),
        (LK.print_gen, Tuple{LD, LK.triple}, false),
        (LK.print_triple, Tuple{LD, LK.triple, UInt8}, false),
        (LK.print_triple_hash, Tuple{LD, LK.rdf_db, Int, Int}, false),
        (LK.print_reachability_cloud, Tuple{LD, LK.rdf_db, LK.predicate, Bool}, false),
        (LK.rdf_print_predicate_cloud, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (
            LK.rdf_checks_literal_references,
            Tuple{LD, LK.term_t, Int, LK.control_t{T}},
            false
        ),
        # S13RDF5 — packages/semweb/rdf_db.jl
        (LK.finalize_deferred, Tuple{LD, LK.rdf_db, LK.triple}, false),
        (LK.finalize_deferred, Tuple{LD, LK.rdf_db, LK.literal}, false),
        (
            LK.finalize_deferred,
            Tuple{LD, LK.rdf_db, LK.predicate_cloud{LK.predicate}},
            false
        ),
        (LK.finalize_deferred, Tuple{LD, LK.rdf_db, LK.graph}, false),
        (LK.exit_scan, Tuple{LK.defer_free, LD, LK.rdf_db}, false),
        (LK.empty_prefix_table, Tuple{LD, LK.rdf_db}, false),
        (LK.add_prefix, Tuple{LD, LK.rdf_db, LK.word, LK.word}, false),
        (LK.lookup_prefix, Tuple{LD, LK.rdf_db, LK.word}, false),
        (LK.expand_prefix, Tuple{LD, LK.rdf_db, LK.word, LK.word}, false),
        (LK.get_prefixed_iri, Tuple{LD, LK.rdf_db, Int}, false),
        (LK.get_iri_ex, Tuple{LD, LK.rdf_db, Int}, false),
        (LK.get_resource_or_var_ex, Tuple{LD, LK.rdf_db, Int}, false),
        (LK.literal_hash, Tuple{LD, LK.literal}, false),
        (LK.object_hash, Tuple{LD, LK.triple}, false),
        (LK.triple_hash_key, Tuple{LD, LK.triple, Int}, false),
        (
            LK.match_literals,
            Tuple{LD, UInt8, LK.literal, Union{Nothing, LK.literal}, LK.literal},
            false
        ),
        (
            LK.match_numerical,
            Tuple{LD, UInt8, LK.literal, Union{Nothing, LK.literal}, LK.literal},
            false
        ),
        (LK.match_object, Tuple{LD, LK.triple, LK.triple, UInt8}, false),
        (
            LK.match_triples,
            Tuple{LD, LK.rdf_db, LK.triple, LK.triple, Nothing, UInt8},
            false
        ),
        (LK.rehash_triple_set, Tuple{LD, LK.tripleset}, false),
        (LK.add_tripleset, Tuple{LD, LK.rdf_db, Nothing, LK.tripleset, LK.triple}, false),
        (LK.create_triple_hashes, Tuple{LD, LK.rdf_db, Int, Vector{Int}}, false),
        (LK.free_unallocated_triple, Tuple{LD, LK.rdf_db, LK.triple}, false),
        (LK.free_triple, Tuple{LD, LK.rdf_db, LK.triple, Bool}, false),
        (LK.link_triple_hash, Tuple{LD, LK.rdf_db, LK.triple}, false),
        (LK._is_sub_property_triple, Tuple{LD, LK.triple}, false),
        (
            LK.init_triple_walker,
            Tuple{LD, LK.triple_walker, LK.rdf_db, LK.triple, Int},
            false
        ),
        (
            LK.init_triple_literal_walker,
            Tuple{LD, LK.triple_walker, LK.rdf_db, LK.triple, Int, Int},
            false
        ),
        # S13CHASH — library(md5) (packages/clib/md5.jl)
        (LK.install_md54pl, Tuple{GD, LD, MOD}, false),
        # S13CCRY — library(crypt) (packages/clib/crypt.jl)
        (LK.install_crypt, Tuple{GD, LD, MOD}, false),
        (LK.system_crypt, Tuple{LD, Vector{UInt8}, Vector{UInt8}}, false),
        (LK.pl_crypt2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13CCRY — library(hash_stream) (packages/clib/hash_stream.jl)
        (LK.install_hashstream, Tuple{GD, LD, MOD}, false),
        (LK.hash_unify_digest, Tuple{LD, Int, Vector{UInt8}, Int}, false),
        (LK.get_hash_algorithm, Tuple{LD, Int}, false),
        (
            LK.hash_open_filter,
            Tuple{LD, Int, LK.hash_context{LK.md5_state_t}, LK.IOSTREAM},
            false
        ),
        (LK.pl_stream_hash_open3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_stream_hash2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13PROTO — library(protobufs) (packages/protobufs/protobufs.jl)
        (LK.install_protobufs, Tuple{GD, LD, MOD}, false),
        (LK.pl_uint32_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_int32_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_float32_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_uint64_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_int64_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_float64_codes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_int64_zigzag2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_uint32_int322_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_uint64_int642_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_int64_float642_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_int32_float322_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13H2 — library(http/websocket) (packages/http/websocket.jl)
        (LK.install_websocket, Tuple{GD, LD, MOD}, false),
        # S13TAB — library(table) (packages/table)
        (LK.install_order, Tuple{GD, LD, MOD}, false),
        (LK.init_constants, Tuple{GD}, false),
        (LK.register_table, Tuple{GD, LK.ordtable{T}}, false),
        (LK.findOrdTable, Tuple{GD, T}, false),
        (LK.get_char, Tuple{LD, Int}, false),
        (LK.parse_set, Tuple{LK.ordtable{T}, LD, T, Int}, false),
        (LK.copy_table, Tuple{LK.ordtable{T}, LK.ordtable{T}}, false),
        (LK.exact_table, Tuple{LK.ordtable{T}}, false),
        (LK.case_insensitive_table, Tuple{LK.ordtable{T}}, false),
        (LK.iso_latin_1_table, Tuple{LK.ordtable{T}}, false),
        (LK.iso_latin_1_case_table, Tuple{LK.ordtable{T}}, false),
        (LK.pl_new_order_table2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.unify_mapped_code, Tuple{LD, Int, Int32}, false),
        (LK.pl_order_table_mapping3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.get_order_table, Tuple{LD, Int}, false),
        (
            LK.compare_strings_,
            Tuple{Vector{UInt8}, Vector{UInt8}, Int, Int, LK.ordtable{T}},
            false
        ),
        (
            LK.compare_strings,
            Tuple{Vector{UInt8}, Vector{UInt8}, Int, LK.ordtable{T}, Int},
            false
        ),
        (LK.pl_compare_strings4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_prefix_string3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_prefix_string4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_sub_string3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13TAB2 — library(table): table.c (packages/table/table.jl)
        (LK._tbl_is, Tuple{T, Symbol}, false),
        (LK._tbl_raise, Tuple{LD, String, Int, String}, false),
        (LK.tbl_domain_error, Tuple{LD, Int, String}, false),
        (LK.tbl_type_error, Tuple{LD, Int, String}, false),
        (LK.tbl_existence_error, Tuple{LD, Int, String}, false),
        (LK.format_error, Tuple{LD, String, Int, LK.fieldtag{T}}, false),
        (LK.get_size_ex, Tuple{LD, Int}, false),
        (LK.get_offset_ex, Tuple{LD, Int}, false),
        (LK.get_table_ex, Tuple{LD, Int}, false),
        (LK.get_type, Tuple{T}, false),
        (LK.get_field_flag, Tuple{LD, T, Int, LK.fieldtag{T}}, false),
        (LK.pl_new_table4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK._open_table_errio, Tuple{LD, LK.tabletag}, false),
        (LK.open_table, Tuple{LD, LK.tabletag{T}}, false),
        (LK.pl_table_window3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_get_table_attribute3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.unify_field_info, Tuple{LD, Int, LK.fieldtag{T}}, false),
        (LK.pl_open_table1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK._close_table, Tuple{LD, Int}, false),
        (LK.pl_close_table1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_free_table1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_previous_record3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_start_of_record4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.field_boundaries, Tuple{LK.tabletag{T}, LK.fieldtag{T}, Int}, false),
        (LK.previous_record, Tuple{LK.tabletag{T}, Int}, false),
        (LK.unique_match, Tuple{LK.querytag{T}}, false),
        (
            LK.unify_field_text,
            Tuple{LD, LK.tabletag{T}, Int, Int, Int, Int, Int},
            false
        ),
        (LK.read_field, Tuple{LD, LK.tabletag{T}, LK.fieldtag{T}, Int, Int}, false),
        (LK.read_record, Tuple{LD, LK.tabletag{T}, Int, Int}, false),
        (LK.pl_read_record4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_read_record_data4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_read_fields4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.match_field,
            Tuple{LD, LK.tabletag{T}, LK.fieldtag{T}, LK.fieldquerytag{T}, Int, Bool},
            false
        ),
        (LK.match_record, Tuple{LD, LK.querytag{T}, Int, Int}, false),
        (LK.execute_binary_search, Tuple{LD, LK.querytag{T}}, false),
        (LK.rebind_query_vars, Tuple{LD, LK.querytag{T}, Int}, false),
        (LK.make_query, Tuple{LD, LK.tabletag{T}, Int}, false),
        (LK._save_query, Tuple{LD, LK.querytag{T}, Int}, false),
        (LK.free_query, Tuple{LD, Int}, false),
        (LK._in_table_done, Tuple{LD, Int, LK.foreign_t}, false),
        (LK.pl_in_table3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_table_version2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_table, Tuple{GD, LD, MOD}, false),
        (LK.error_func, Tuple{LD, Int, String, Int, Int}, false),
        (LK.alloc_ws_context, Tuple{GD, LD, LK.IOSTREAM, T}, false),
        (LK.free_ws_context, Tuple{LD, LK.ws_context{T}}, false),
        (LK.ws_grow_data_buffer, Tuple{LK.ws_context{T}, Int}, false),
        (LK.ws_discard_data_buffer, Tuple{LK.ws_context{T}}, false),
        (LK.get_ws_stream, Tuple{LD, Int, UInt32}, false),
        (LK.pl_is_ws_stream1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_property3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_set3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_open3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_start_message3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_send1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ws_read_header3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.init_state_names, Tuple{Type{T}}, false),
        (LK.ws_random, Tuple{LD, LK.ws_context{T}}, false),
        (LK.ws_send_partial, Tuple{LK.ws_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.ws_flush, Tuple{LK.ws_context{T}}, false),
        (LK.ws_next_header, Tuple{LK.ws_context{T}, Int}, false),
        (LK.ws_skip_payload, Tuple{LK.ws_context{T}}, false),
        (LK.ws_continuation_header, Tuple{LK.ws_context{T}}, false),
        (LK.ws_header, Tuple{Vector{UInt8}, LK.ws_context{T}, Bool, Int32, Int}, false),
        (LK.ws_send_message, Tuple{LD, Int, LK.ws_context{T}}, false),
        (LK.Sfilter_write, Tuple{LK.ws_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_read, Tuple{LK.ws_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.ws_context{T}, Int, Nothing}, false),
        (LK.Sfilter_close, Tuple{LK.ws_context{T}}, false),
        # S13ARCH — library(archive) (packages/archive/archive4pl.jl)
        (LK.install_archive4pl, Tuple{GD, LD, MOD}, false),
        (LK.archive_wrapper_init_value, Tuple{LD}, false),
        (LK.ar_set_status_error, Tuple{LK.archive_wrapper{T}, Bool}, false),
        (LK.archive_existence_error3, Tuple{LD, String, String, Int}, false),
        (LK.archive_free_handle, Tuple{LK.archive_wrapper{T}}, false),
        (LK.ar_w_acquire_cb, Tuple{LK.archive_wrapper{T}, LK.word}, false),
        (LK.ar_w_release_cb, Tuple{LD, LK.word}, false),
        (LK.ar_w_compare_cb, Tuple{LD, LK.word, LK.word}, false),
        (LK._archive_of_bytes, Tuple{GD, Vector{UInt8}}, false),
        (LK.ar_w_write_cb, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_archive, Tuple{LD, Int, LK.archive_wrapper{T}}, false),
        (LK.get_archive, Tuple{LD, Int}, false),
        (LK.archive_error, Tuple{LD, LK.archive_wrapper{T}, Int}, false),
        (LK.archive_get_atom_text, Tuple{LD, Int}, false),
        (LK.enable_type, Tuple{Ptr{Cvoid}, LK.archive_wrapper{T}, UInt32, String}, false),
        (LK.add_filter, Tuple{LD, LK.archive_wrapper{T}, Int}, false),
        (LK.add_format, Tuple{LD, LK.archive_wrapper{T}, Int}, false),
        (
            LK.scan_type_list,
            Tuple{LD, LK.archive_wrapper{T}, Int, typeof(LK.add_filter)},
            false
        ),
        (
            LK.scan_type_list,
            Tuple{LD, LK.archive_wrapper{T}, Int, typeof(LK.add_format)},
            false
        ),
        (LK.archive_library, Tuple{LD}, false),
        (LK.archive_open_read, Tuple{LD, LK.archive_wrapper{T}, Ptr{Cvoid}}, false),
        (LK.archive_open_write, Tuple{LD, LK.archive_wrapper{T}, Ptr{Cvoid}, Int}, false),
        (LK.archive_new_entry, Tuple{LD, LK.archive_wrapper{T}, Int, Int}, false),
        (LK.archive_header_field, Tuple{LD, Int, Int}, false),
        (LK.pl_archive_open_stream4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_archive_property3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_archive_close1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_archive_next_header2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_archive_header_prop2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.pl_archive_set_header_property2_va,
            Tuple{LD, Int, Int, LK.control_t{T}},
            false
        ),
        (LK.pl_archive_open_entry2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.Sfilter_read, Tuple{LK.archive_wrapper{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.archive_wrapper{T}, Vector{UInt8}, Int, Int}, false),
        (
            LK.Sfilter_control,
            Tuple{LK.archive_wrapper{T}, Int, Base.RefValue{Int64}},
            false
        ),
        (LK.Sfilter_close, Tuple{LK.archive_wrapper{T}}, false),
        (LK.md5_options, Tuple{LD, Int}, false),
        (LK.md5_unify_digest, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.pl_md5_hash3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13SSL1 — packages/ssl (cryptolib.jl, crypto4pl.jl)
        (LK.unify_bytes_hex, Tuple{LD, Int, Int, Vector{UInt8}}, false),
        (LK.ssl_library, Tuple{LD, String}, false),
        (LK.ssl_error_term, Tuple{LD, Culong}, false),
        (LK.raise_ssl_error, Tuple{LD, Culong}, false),
        (LK.ssl_missing, Tuple{LD, String}, false),
        (LK.install_crypto4pl, Tuple{GD, LD, MOD}, false),
        (LK.pl_crypto_data_hkdf, Tuple{LD, Int, Int, Int, Int, Int, Int, Int}, false),
        (LK.pl_crypto_data_hkdf7_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_open_hash_stream, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_crypto_stream_hash_context, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_open_hash_stream3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_stream_hash_context2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.crypto_hash_number_of_atom, Tuple{GD, LK.word}, false),
        (LK.release_hash_context, Tuple{LD, LK.word}, false),
        (LK.compare_hash_context, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_hash_context, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_hash_context, Tuple{LD, Int, LK.crypto_hash_context}, false),
        (LK.get_hash_context, Tuple{LD, Int}, false),
        (LK.get_text_representation, Tuple{LD, Int}, false),
        (LK.hash_options, Tuple{LD, Int, LK.crypto_hash_context}, false),
        (LK.pl_crypto_hash_context_new, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_hash_context_copy, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_update_hash_context, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_hash_context_hash, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_hash_context_new2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_update_hash_context2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_hash_context_copy2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_hash_context_hash2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_n_random_bytes, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_password_hash_pbkdf2, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_crypto_n_random_bytes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.pl_crypto_password_hash_pbkdf24_va,
            Tuple{LD, Int, Int, LK.control_t{T}},
            false
        ),
        # S13SSL4 — packages/ssl (crypt_blowfish.jl, crypto4pl.jl bcrypt)
        (LK.pl_crypto_password_hash_bcrypt, Tuple{LD, Int, Int, Int}, false),
        (
            LK.pl_crypto_password_hash_bcrypt3_va,
            Tuple{LD, Int, Int, LK.control_t{T}},
            false
        ),
        (LK.get_bn_arg, Tuple{LD, Int, Int}, false),
        (LK.recover_ec, Tuple{LD, Int}, false),
        (LK.recover_rsa, Tuple{LD, Int}, false),
        (LK.recover_rsa_params, Tuple{LD, Vector{Ptr{Cvoid}}}, false),
        (LK.recover_private_key, Tuple{LD, Int}, false),
        (LK.recover_public_key, Tuple{LD, Int}, false),
        (LK.get_padding, Tuple{LD, Int, Int}, false),
        (LK.get_enc_text, Tuple{LD, Int, Int}, false),
        (LK.parse_options, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.get_octets_ex, Tuple{LD, Int, Int}, false),
        (LK.raw_key, Tuple{LD, Int, Int, Bool}, false),
        (LK.get_digest_type, Tuple{LD, Int}, false),
        (LK.pl_ecdsa_sign, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_ecdsa_sign4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ecdsa_verify, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_ecdsa_verify4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ed25519_seed_public_key, Tuple{LD, Int, Int}, false),
        (LK.pl_ed25519_seed_public_key2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ed25519_sign, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_ed25519_sign4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ed25519_verify, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_ed25519_verify4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_curve25519_scalar_mult, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_curve25519_scalar_mult3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_private_decrypt, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_rsa_private_decrypt4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_private_encrypt, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_rsa_private_encrypt4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_public_decrypt, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_rsa_public_decrypt4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_public_encrypt, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_rsa_public_encrypt4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_sign, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.pl_rsa_sign5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_rsa_verify, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.pl_rsa_verify5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_data_decrypt, Tuple{LD, Int, Int, Int, Int, Int, Int, Int}, false),
        (LK.pl_crypto_data_decrypt7_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (
            LK.pl_crypto_data_encrypt,
            Tuple{LD, Int, Int, Int, Int, Int, Int, Int, Int},
            false
        ),
        (LK.pl_crypto_data_encrypt8_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13SSL5 — packages/ssl/crypto4pl.jl: modular inverse, primes, curves, crypto_set_debug
        (LK.crypto_unify_hex, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.pl_crypto_modular_inverse, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_crypto_modular_inverse3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_generate_prime, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_crypto_generate_prime4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_is_prime, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_is_prime2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_name_curve, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_name_curve2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_curve_order, Tuple{LD, Int, Int}, false),
        (LK.pl_crypto_curve_order2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_curve_generator, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_crypto_curve_generator3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_crypto_curve_scalar_mult, Tuple{LD, Int, Int, Int, Int, Int, Int}, false),
        (LK.pl_crypto_curve_scalar_mult6_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.crypto_set_debug, Tuple{LD, Int}, false),
        (LK.crypto_set_debug1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.crypto_curve_number_of_atom, Tuple{GD, LK.word}, false),
        (LK.release_curve, Tuple{LD, LK.word}, false),
        # S13SSLT — packages/ssl/ssl4pl.jl (with_read_bio takes a closure of each caller: no row)
        (LK.get_char_arg, Tuple{LD, Int, Int}, false),
        (LK.get_bool_arg, Tuple{LD, Int, Int}, false),
        (LK.unify_bignum, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_bignum_arg, Tuple{LD, Int, Int, Ptr{Cvoid}}, false),
        (LK.unify_asn1_time, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (
            LK.unify_hash,
            Tuple{LD, Int, Ptr{Cvoid}, typeof(LK.hash_X509_digest_wrapper), Ptr{Cvoid}},
            false
        ),
        (
            LK.unify_hash,
            Tuple{LD, Int, Ptr{Cvoid}, typeof(LK.hash_X509_crl_digest_wrapper), Ptr{Cvoid}},
            false
        ),
        (LK.unify_name, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_crl, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_rsa, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_ec, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_hex_key, Tuple{LD, Int, String, Int, Vector{UInt8}}, false),
        (LK.unify_raw_public_key, Tuple{LD, Int, Ptr{Cvoid}, String}, false),
        (LK.unify_ed25519, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_x25519, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_key, Tuple{LD, Ptr{Cvoid}, Union{Nothing, String}, Int}, false),
        (LK.unify_public_key, Tuple{LD, Ptr{Cvoid}, Int}, false),
        (LK.unify_private_key, Tuple{LD, Ptr{Cvoid}, Int}, false),
        (LK.certificate_of_atom, Tuple{LD, LK.word}, false),
        (LK.release_cert, Tuple{LD, LK.word}, false),
        (LK.write_cert, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_certificate_blob, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.unify_certificate_blob_copy, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.get_certificate_blob, Tuple{LD, Int}, false),
        (LK.unify_certificate_copies, Tuple{LD, Int, Int, Ptr{Cvoid}}, false),
        (LK.unify_certificate_copies_inorder, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.get_certificate_blobs, Tuple{LD, Int}, false),
        (LK.pl_load_public_key, Tuple{LD, Int, Int}, false),
        (LK.pl_load_private_key, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_load_crl, Tuple{LD, Int, Int}, false),
        (LK.pl_load_certificate, Tuple{LD, Int, Int}, false),
        (LK.load_certificates_from_file, Tuple{LD, String, Ptr{Cvoid}}, false),
        (LK.fetch_subject, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_issuer, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_version, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_serial, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_not_before, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_not_after, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_public_key, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_crls, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_sans, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_signature, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_signature_algorithm, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_hash, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_to_be_signed, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.fetch_certificate_field, Tuple{LD, String, Int, Ptr{Cvoid}}, false),
        (LK.fetch_field, Tuple{LD, Int, Ptr{Cvoid}}, false),
        (LK.pl_certificate_field, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_verify_certificate_issuer, Tuple{LD, Int, Int}, false),
        (LK.pl_same_certificate, Tuple{LD, Int, Int}, false),
        (LK.pl_write_certificate, Tuple{LD, Int, Int, Int}, false),
        (LK.ssl_root!, Tuple{LK.PL_SSL{T}}, false),
        (LK.ssl_unroot!, Tuple{LK.PL_SSL{T}}, false),
        (LK.ssl_exit, Tuple{Union{Nothing, LK.PL_SSL{T}}}, false),
        (LK.release_ssl, Tuple{LD, LK.word}, false),
        (LK.compare_ssl, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_ssl, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_conf, Tuple{LD, Int, LK.PL_SSL{T}}, false),
        (LK.get_conf, Tuple{LD, Int}, false),
        (LK.pl_pem_passwd_hook, Tuple{LD, LK.PL_SSL{T}, Int}, false),
        (LK.pl_sni_hook, Tuple{LD, LK.PL_SSL{T}, Vector{UInt8}}, false),
        (
            LK.pl_cert_verify_hook,
            Tuple{LD, LK.PL_SSL{T}, Ptr{Cvoid}, Ptr{Cvoid}, Vector{UInt8}, Bool},
            false
        ),
        (LK.syscall_error, Tuple{LD, String, Int}, false),
        (LK.unexpected_eof, Tuple{LD, LK.PL_SSL_INSTANCE{T}}, false),
        (
            LK.ssl_inspect_status,
            Tuple{LD, LK.PL_SSL_INSTANCE{T}, Int, LK.status_role},
            false
        ),
        (LK.ssl_new, Tuple{GD}, false),
        (LK.ssl_free, Tuple{Union{Nothing, LK.PL_SSL{T}}}, false),
        (LK.ssl_config_new, Tuple{GD, Ptr{Cvoid}}, false),
        (LK.compare_curve, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_curve, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_curve, Tuple{LD, Int, LK.PL_CRYPTO_CURVE}, false),
        (LK.get_curve, Tuple{LD, Int}, false),
        # S13INCL — library(inclpr) (packages/inclpr/inclpr.jl)
        (LK.install_inclpr, Tuple{GD, LD, MOD}, false),
        (LK.c_to_p, Tuple{LD, LK.ia_interval, Int}, false),
        (LK.two_c_to_p, Tuple{LD, LK.ia_interval, LK.ia_interval, Int}, false),
        (LK.p_to_c, Tuple{LD, Int}, false),
        (LK.pl_ia_sum3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_sum_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_difference3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_difference_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_product3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_product_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_quotient3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_quotient_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_additive_inverse2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_additive_inverse_24_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_power3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_power_25_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_root3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_root_25_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_slope_power_27_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_intersection3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_intersection_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_union3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_union_26_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_split4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_split_excluding_zero3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_exclude_zero_bound2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_center2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_negative_part2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_positive_part2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_class2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_contains2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ia_quadratic_inverse4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13CSHA — library(sha) (packages/clib/sha.jl)
        (LK.install_sha4pl, Tuple{GD, LD, MOD}, false),
        (LK.sha_options, Tuple{LD, Int}, false),
        (LK.pl_sha_hash3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_sha_new_ctx2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_sha_hash_ctx4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_hmac_sha4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_error, Tuple{LD, Int, Int, String}, false),
        # S13CPSTR — library(prolog_stream) (packages/clib/prolog_stream.jl)
        (LK.install_prolog_stream, Tuple{GD, LD, MOD}, false),
        (LK.alloc_stream_context, Tuple{GD, LD, MOD}, false),
        (LK.free_stream_context, Tuple{LK.stream_context{T}}, false),
        (LK.FUNCTOR_stream_write2, Tuple{LD}, false),
        (LK.FUNCTOR_stream_read2, Tuple{LD}, false),
        (LK.FUNCTOR_stream_close1, Tuple{LD}, false),
        (LK.stream_handler_failed, Tuple{LD, LK.stream_context{T}, String}, false),
        (LK.Sfilter_read, Tuple{LK.stream_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.stream_context{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_control, Tuple{LK.stream_context{T}, Int, Nothing}, false),
        (LK.Sfilter_close, Tuple{LK.stream_context{T}}, false),
        (LK.Sfilter_seek_slots, Tuple{LK.stream_context{T}}, false),
        (LK.Sfilter_seek64, Tuple{LK.stream_context{T}, Int64, Int}, false),
        (LK.pl_open_prolog_stream4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13CREAD — library(readutil) (packages/clib/readutil.jl)
        (LK.install_readutil, Tuple{GD, LD, MOD}, false),
        (LK.read_line_to_codes2, Tuple{LD, Int, Int}, false),
        (LK.read_line_to_codes3, Tuple{LD, Int, Int, Int}, false),
        (LK.read_stream_to_codes2, Tuple{LD, Int, Int}, false),
        (LK.read_stream_to_codes3, Tuple{LD, Int, Int, Int}, false),
        # S13REDIS — library(redis) (packages/redis/redis4pl.jl)
        (LK.PL_syntax_error, Tuple{LD, String, LK.IOSTREAM}, false),
        (LK._redis_functor, Tuple{LD, Symbol, Int}, false),
        (LK._redis_is_functor, Tuple{LD, Int, Symbol, Int}, false),
        (LK.redis_read_line, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.read_number_line, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.protocol_error, Tuple{LD, LK.IOSTREAM, String}, false),
        (LK.unexpected_eof, Tuple{LD, LK.IOSTREAM}, false),
        (LK.newline_expected, Tuple{LD, LK.IOSTREAM}, false),
        (LK.redis_error, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.read_number, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.read_length, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.read_double, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.expect_crlf, Tuple{LD, LK.IOSTREAM}, false),
        (LK.read_chunk, Tuple{LD, LK.IOSTREAM, Vector{UInt8}, Int}, false),
        (LK.read_bulk, Tuple{LD, LK.IOSTREAM, Vector{UInt8}}, false),
        (LK.dict_from_pairs, Tuple{LD, Int, Int}, false),
        (LK.map_length_error, Tuple{LD, Int, Int}, false),
        (LK._redis_unify_pair, Tuple{LD, Int, Int, Int}, false),
        (
            LK.read_map,
            Tuple{
                LD,
                LK.IOSTREAM,
                Vector{UInt8},
                Int,
                Int,
                Vector{LK.redis_type},
                Int,
                Bool
            },
            false
        ),
        (
            LK.read_array,
            Tuple{LD, LK.IOSTREAM, Vector{UInt8}, Int, Int, Vector{LK.redis_type}, Int},
            false
        ),
        (LK.is_tagged_integer, Tuple{LD, Int}, false),
        (
            LK.return_type_error,
            Tuple{LD, Int, String, LK.redis_type, Int, Vector{UInt8}},
            false
        ),
        (
            LK.fixup_number,
            Tuple{LD, Int, Int, Int, Int, Vector{UInt8}, LK.redis_type},
            false
        ),
        (
            LK.unify_bulk,
            Tuple{LD, Int, Int, Int, Vector{UInt8}, Vector{LK.redis_type}, Int},
            false
        ),
        (
            LK.redis_read_stream,
            Tuple{LD, LK.IOSTREAM, Int, Int, Int, Vector{LK.redis_type}, Int},
            false
        ),
        (LK.get_as_type, Tuple{LD, Int, Vector{LK.redis_type}, Int, Int}, false),
        (LK.pl_redis_read_msg5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_redis_resync2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.redis_write_one, Tuple{LD, LK.IOSTREAM, Int, UInt32}, false),
        (LK.redis_write_typed, Tuple{LD, LK.IOSTREAM, Int, Char, UInt32}, false),
        (LK.redis_write_key, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.redis_write_stream, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.write_msg, Tuple{LD, Int, Int, Bool}, false),
        (LK.pl_redis_write_msg2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_redis_write_msg_no_flush2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_redis4pl, Tuple{GD, LD, MOD}, false),
        # S13RDF1 — library(semweb/rdf_ntriples) (packages/semweb/ntriples.jl)
        (LK._nt_functor, Tuple{LD, Symbol, Int}, false),
        (LK.nt_syntax_error, Tuple{LD, LK.IOSTREAM, String}, false),
        (LK.skip_eol, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.read_subject, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_predicate, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_graph, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_object, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.check_full_stop, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.get_iri_code, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.get_string_code, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.read_hex, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_uniref, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_node_id, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_lan, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.read_literal, Tuple{LD, LK.IOSTREAM, Int, Int}, false),
        (LK.wrap_literal, Tuple{LD, Int}, false),
        (LK.read_ntuple, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_read_ntriple2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_read_nquad2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_read_ntuple2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_ntriples, Tuple{GD, LD, MOD}, false),
        # S13TTL — library(semweb/turtle) (packages/semweb/turtle.jl)
        (LK.ttl_new_resource_constants, Tuple{Type{T}}, false),
        (LK.ttl_RESOURCE, Tuple{LK.turtle_state{T}, Int}, false),
        (LK.ttl_print_message, Tuple{LD, LK.turtle_state{T}, Int, Bool}, false),
        (LK.ttl_syntax_message, Tuple{LD, LK.turtle_state{T}, String, Bool}, false),
        (LK.ttl_syntax_warning, Tuple{LD, LK.turtle_state{T}, String}, false),
        (LK.ttl_syntax_error, Tuple{LD, LK.turtle_state{T}, String}, false),
        (LK.ttl_skip_ws_no_comment, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_skip_comment_line, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_skip_ws, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_next, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_alloc_resource, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_set_uri_resource, Tuple{LK.ttl_resource{T}, Vector{UInt32}}, false),
        (LK.ttl_new_resource, Tuple{LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_set_atom_resource, Tuple{LD, LK.ttl_resource{T}, T}, false),
        (LK.ttl_atom_resource, Tuple{LD, LK.turtle_state{T}, T}, false),
        (LK.ttl_new_bnode_from_id, Tuple{LK.turtle_state{T}, Int}, false),
        (LK.ttl_new_bnode, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_clear_handle_resource, Tuple{LD, LK.ttl_resource{T}}, false),
        (LK.ttl_clear_resource, Tuple{LD, LK.ttl_resource{T}}, false),
        (LK.ttl_free_resource, Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}}, false),
        (LK.ttl_free_resources, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_existence_error, Tuple{LD, LK.turtle_state{T}, String, Int}, false),
        (
            LK.ttl_resolve_iri,
            Tuple{LD, LK.turtle_state{T}, Vector{UInt32}, Vector{UInt32}},
            false
        ),
        (LK.ttl_make_absolute_resource, Tuple{LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_new_turtle_parser, Tuple{LD, LK.IOSTREAM}, false),
        (LK.ttl_clear_turtle_parser, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_free_turtle_parser, Tuple{LD, LK.turtle_state{T}}, false),
        (
            LK.ttl_set_subject,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, Nothing},
            false
        ),
        (LK.ttl_set_anon_subject, Tuple{LD, LK.turtle_state{T}, Nothing}, false),
        (
            LK.ttl_set_predicate,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, Nothing},
            false
        ),
        (LK.ttl_set_format, Tuple{LK.turtle_state{T}, LK.ttl_format}, false),
        (
            LK.ttl_set_graph,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, Nothing},
            false
        ),
        (
            LK.ttl_set_default_graph,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, Nothing},
            false
        ),
        (LK.ttl_set_empty_prefix, Tuple{LK.turtle_state{T}, LK.ttl_resource{T}}, false),
        (LK.ttl_init_base_uri, Tuple{LK.turtle_state{T}}, false),
        (LK.ttl_set_base_uri, Tuple{LK.turtle_state{T}, LK.ttl_resource{T}}, false),
        (
            LK.ttl_set_prefix,
            Tuple{LK.turtle_state{T}, Vector{UInt32}, LK.ttl_resource{T}},
            false
        ),
        (LK.ttl_r_name, Tuple{LK.ttl_resource{T}}, false),
        (LK.ttl_o_name, Tuple{LK.ttl_object{T}}, false),
        (
            LK.ttl_put_resource,
            Tuple{LD, LK.turtle_state{T}, Int, LK.ttl_resource{T}},
            false
        ),
        (LK.ttl_put_object, Tuple{LD, LK.turtle_state{T}, Int, LK.ttl_object{T}}, false),
        (LK.ttl_put_graph, Tuple{LD, LK.turtle_state{T}, Int}, false),
        (
            LK.ttl_got_triple,
            Tuple{
                LD,
                LK.turtle_state{T},
                LK.ttl_resource{T},
                LK.ttl_resource{T},
                LK.ttl_object{T}
            },
            false
        ),
        (
            LK.ttl_got_resource_triple,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}},
            false
        ),
        (LK.ttl_got_anon_triple, Tuple{LD, LK.turtle_state{T}}, false),
        (
            LK.ttl_got_next_triple,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, LK.ttl_resource{T}},
            false
        ),
        (LK.ttl_got_literal_triple, Tuple{LD, LK.turtle_state{T}, LK.ttl_object{T}}, false),
        (
            LK.ttl_got_lang_triple,
            Tuple{LD, LK.turtle_state{T}, Int, Vector{UInt32}, Vector{UInt32}},
            false
        ),
        (
            LK.ttl_got_typed_triple,
            Tuple{LD, LK.turtle_state{T}, Int, Vector{UInt32}, LK.ttl_resource{T}},
            false
        ),
        (
            LK.ttl_got_plain_triple,
            Tuple{LD, LK.turtle_state{T}, Int, Vector{UInt32}},
            false
        ),
        (LK.ttl_numeric_type, Tuple{LK.turtle_state{T}, LK.ttl_number_type}, false),
        (
            LK.ttl_got_numeric_triple,
            Tuple{LD, LK.turtle_state{T}, Vector{UInt32}, LK.ttl_number_type},
            false
        ),
        (LK.ttl_got_boolean_triple, Tuple{LD, LK.turtle_state{T}, Bool}, false),
        (LK.ttl_read_hex, Tuple{LD, LK.turtle_state{T}, Int, Int}, false),
        (LK.ttl_read_uchar, Tuple{LD, LK.turtle_state{T}, Int}, false),
        (LK.ttl_read_plx, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_iri_ref, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_pn_prefix, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_pn_local, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_blank_node_label, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_iri, Tuple{LD, LK.turtle_state{T}, Int}, false),
        (LK.ttl_read_verb, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_echar_or_uchar, Tuple{LD, LK.turtle_state{T}, Int}, false),
        (
            LK.ttl_read_short_string,
            Tuple{LD, LK.turtle_state{T}, Int, Vector{UInt32}},
            false
        ),
        (
            LK.ttl_read_long_string,
            Tuple{LD, LK.turtle_state{T}, Int, Vector{UInt32}},
            false
        ),
        (LK.ttl_read_lang, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_string, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_digits, Tuple{LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_exponent, Tuple{LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_number, Tuple{LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_collection, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_blank_node_property_list, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_object, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_object_resource, Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}}, false),
        (LK.ttl_read_string_object, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_object_list, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_read_predicate_object_list, Tuple{LD, LK.turtle_state{T}, String}, false),
        (LK.ttl_read_directive_name, Tuple{LD, LK.turtle_state{T}, Vector{UInt32}}, false),
        (LK.ttl_read_end_of_clause, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_prefix_directive, Tuple{LD, LK.turtle_state{T}, Bool}, false),
        (LK.ttl_directive, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_sparql_base_directive, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_sparql_prefix_directive, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_final_predicate_object_list, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_starts_graph, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_NO_GRAPH, Tuple{LD, LK.turtle_state{T}}, false),
        (
            LK.ttl_graph_or_final_predicate_object_list,
            Tuple{LD, LK.turtle_state{T}, LK.ttl_resource{T}, Bool},
            false
        ),
        (LK.ttl_statement, Tuple{LD, LK.turtle_state{T}}, false),
        (LK.ttl_parser_number_of_atom, Tuple{GD, UInt64}, false),
        (LK.ttl_acquire_parser, Tuple{LD, UInt64}, false),
        (LK.ttl_release_parser, Tuple{LD, UInt64}, false),
        (LK.ttl_compare_parsers, Tuple{LD, UInt64, UInt64}, false),
        (LK.ttl_write_parser, Tuple{LD, LK.IOSTREAM, UInt64, Int}, false),
        (LK.ttl_get_turtle_parser, Tuple{LD, Int}, false),
        (LK.ttl_unify_turtle_parser, Tuple{LD, Int, LK.turtle_state{T}}, false),
        (LK.pl_create_turtle_parser3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_destroy_turtle_parser1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_parse3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_graph2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_set_graph2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_prefixes2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_base2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_error_count2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_format2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_pn_local1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_iri_turtle_prefix2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.ttl_put_character, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.ttl_put_echaracter, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.ttl_put_scharacter, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.ttl_write_quoted_text, Tuple{LD, LK.IOSTREAM, Vector{UInt32}, Bool}, false),
        (
            LK.ttl_write_quoted_text,
            Tuple{
                LD,
                LK.IOSTREAM,
                SubArray{UInt8, 1, Vector{UInt8}, Tuple{UnitRange{Int}}, true},
                Bool
            },
            false
        ),
        (LK.pl_turtle_write_quoted_string3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.ttl_put_ucharacter, Tuple{LD, LK.IOSTREAM, Int}, false),
        (LK.ttl_write_uri_text, Tuple{LD, LK.IOSTREAM, Vector{UInt32}}, false),
        (
            LK.ttl_write_uri_text,
            Tuple{
                LD,
                LK.IOSTREAM,
                SubArray{UInt8, 1, Vector{UInt8}, Tuple{UnitRange{Int}}, true}
            },
            false
        ),
        (LK.pl_turtle_write_uri2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_turtle_write_pn_local2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_turtle, Tuple{GD, LD, MOD}, false),
        # S13UTF8 — library(unicode) (packages/utf8proc/unicode4pl.jl)
        (LK.unify_symbol, Tuple{LD, Int, Int, NTuple{29, LK.pmap}}, false),
        (LK.get_map_mask, Tuple{LD, Int}, false),
        (LK.text_to_graphemes, Tuple{LD, Vector{UInt8}, Int, Int}, false),
        (LK.graphemes_to_text, Tuple{LD, Int, Int, Int}, false),
        (LK.text_graphemes, Tuple{LD, Int, Int, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_unicode_property3_va, LK.pl_unicode_map3_va,
                LK.pl_unicode_option_mask2_va, LK.pl_atom_graphemes2_va,
                LK.pl_string_graphemes2_va, LK.pl_unicode_version1_va,
                LK.pl_unicode_codepoint_valid1_va
            )
        ]...,
        (LK.install_unicode4pl, Tuple{GD, LD, MOD}, false),
        # S13UNI — library(uniname) (packages/utf8proc/uniname.jl, uniname4pl.jl)
        (LK.unify_name, Tuple{LD, Int, Vector{UInt8}, Int}, false),
        [(LK.pl_unicode_name2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false)]...,
        (LK.install_uniname4pl, Tuple{GD, LD, MOD}, false),
        # S13USEC — library(unicode_security) (packages/utf8proc/unicode_security4pl.jl)
        (LK.unify_script_set, Tuple{LD, Int, LK.uts39_bitset}, false),
        (LK.get_options_ignore_intentional, Tuple{LD, Int}, false),
        (LK._uts39_get_text, Tuple{LD, Int}, false),
        (LK.skeleton_for_term, Tuple{LD, Int, Bool}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_unicode_script2_va, LK.pl_unicode_script_extensions2_va,
                LK.pl_unicode_identifier_status2_va,
                LK.pl_unicode_identifier_type2_va, LK.pl_unicode_skeleton2_va,
                LK.pl_unicode_confusable2_va,
                LK.pl_unicode_confusable3_va, LK.pl_unicode_resolved_scripts2_va,
                LK.pl_unicode_restriction_level2_va
            )
        ]...,
        (LK.install_unicode_security4pl, Tuple{GD, LD, MOD}, false),
        # S13YAML — library(yaml) (packages/yaml/yaml4pl.jl)
        (LK.yaml_get_string_arg, Tuple{LD, Int, Int, Int}, false),
        (LK.yaml_get_value, Tuple{LD, Int, Union{Nothing, String}}, false),
        (LK.yaml_get_bool_arg, Tuple{LD, Int, Int, Int}, false),
        (LK.yaml_emit_error, Tuple{LD, Int, String}, false),
        (LK.yaml_add_anchor, Tuple{LD, LK.yaml_htable, String, Int}, false),
        (
            LK.yaml_store_anchor,
            Tuple{LD, Union{Nothing, LK.yaml_htable}, Int, Union{Nothing, String}},
            false
        ),
        (LK.yaml_extend, Tuple{LD, LK.yaml_node, Int, Int}, false),
        (LK._yaml_put_functor, Tuple{LD, Int, Symbol, Int}, false),
        (LK._yaml_unify_chars, Tuple{LD, Int, Int, Int, Vector{UInt8}}, false),
        (LK.yaml_put_scalar, Tuple{LD, Int, Bool, LK.yaml_event}, false),
        (LK.yaml_create_mapping, Tuple{LD, Int, LK.yaml_event}, false),
        (LK.yaml_get_mapping_mapping, Tuple{LD, Int}, false),
        (LK.yaml_create_sequence, Tuple{LD, Int, LK.yaml_event}, false),
        (LK.yaml_get_sequence_list, Tuple{LD, Int}, false),
        (LK.yaml_library, Tuple{LD, Symbol, String, String}, false),
        (LK.yaml_library, Tuple{LD, Symbol, String}, false),
        (LK.yaml_parse_document, Tuple{LD, Ptr{Cvoid}, LK.yaml_handler_data, Int}, false),
        (
            LK.yaml_parse_events,
            Tuple{LD, Ptr{Cvoid}, LK.yaml_handler_data, Int, Ptr{Cvoid}},
            false
        ),
        (LK.pl_yaml_parse_stream2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.yaml_write_emitter, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.yaml_release_emitter, Tuple{LD, LK.word}, false),
        (LK.yaml_save_emitter, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.yaml_load_emitter, Tuple{LD, LK.IOSTREAM}, false),
        (LK.yaml_unify_emitter, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.yaml_get_emitter, Tuple{LD, Int}, false),
        (LK.pl_yaml_emitter_create3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.yaml_emitter_settings, Tuple{LD, Ptr{Cvoid}, Int}, false),
        (LK.pl_yaml_emit_event2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.yaml_init_event, Tuple{LD, Ptr{Cvoid}, Int}, false),
        (LK.install_yaml4pl, Tuple{GD, LD, MOD}, false),
        # S13TIPC — library(tipc/tipc) (packages/tipc/tipc.jl)
        (LK.install_tipc, Tuple{GD, LD, MOD}, false),
        (LK.get_uint, Tuple{LD, Int}, false),
        (LK.nbio_get_tipc, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.nbio_get_tipc_sockaddr, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.unify_tipc_address, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK._tipc_unify_event, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.tipc_setopt, Tuple{LD, LK.plsocket, Int, Int}, false),
        (LK.tipc_get_socket, Tuple{LD, Int}, false),
        (LK.tipc_unify_socket, Tuple{LD, Int, LK.plsocket}, false),
        (LK.release_tipc_symbol, Tuple{LD, LK.word}, false),
        # S13CLIBC3 — the stream records of tipc.c
        (LK.tipc_get_socket_from_stream, Tuple{LD, Int}, false),
        (LK.Sfilter_read, Tuple{LK.tipc_readFunctions{T}, Vector{UInt8}, Int, Int}, false),
        (
            LK.Sfilter_write,
            Tuple{LK.tipc_writeFunctions{T}, Vector{UInt8}, Int, Int},
            false
        ),
        (LK.Sfilter_close, Tuple{LK.tipc_readFunctions{T}}, false),
        (LK.Sfilter_close, Tuple{LK.tipc_writeFunctions{T}}, false),
        (
            LK.Sfilter_control,
            Tuple{LK.tipc_readFunctions{T}, Int, Base.RefValue{Int64}},
            false
        ),
        (LK.create_tipc_socket, Tuple{LD, Int, Cint}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.tipc_socket2_va, LK.tipc_close_socket1_va, LK.pl_tipc_setopt2_va,
                LK.pl_tipc_bind3_va,
                LK.tipc_listen2_va, LK.tipc_open_socket3_va, LK.pl_tipc_accept3_va,
                LK.pl_tipc_connect2_va,
                LK.pl_tipc_get_name2_va, LK.pl_tipc_get_peer_name2_va,
                LK.pl_tipc_receive4_va,
                LK.pl_tipc_send4_va, LK.pl_tipc_subscribe5_va,
                LK.pl_tipc_receive_subscr_event2_va
            )
        ]...,
        # S13CLIBC2 — the program tipc-config (packages/tipc/tipcutils/tipc-config.jl)
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_read_line_to_codes3_va, LK.pl_read_line_to_codes2_va,
                LK.pl_read_stream_to_codes3_va, LK.pl_read_stream_to_codes2_va
            )
        ]...,
        # S13BDB — library(bdb) (packages/bdb/bdb4pl.jl)
        (LK._bdb_library, Tuple{LD, String}, false),
        (LK._bdb_hook_number, Tuple{LD, LK.word}, false),
        (LK.release_dbenv, Tuple{LD, LK.word}, false),
        (LK.compare_dbenvs, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_dbenv, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.get_dbenv, Tuple{LD, Int}, false),
        (LK.unify_dbenv, Tuple{LD, Int, LK.dbenvh}, false),
        (LK.release_db, Tuple{LD, LK.word}, false),
        (LK.compare_dbs, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_db, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.get_db, Tuple{LD, Int, Bool}, false),
        (LK.unify_db, Tuple{LD, Int, LK.dbh}, false),
        (LK.unify_dbt, Tuple{LD, Int, Int, LK.DBT}, false),
        (LK.get_dbt, Tuple{LD, Int, Int}, false),
        (LK.db_status, Tuple{LD, Cint, Int}, false),
        (LK.db_status_db, Tuple{LD, Cint, LK.dbh}, false),
        (LK.db_status_env, Tuple{LD, Cint, LK.dbenvh}, false),
        (LK.db_preoptions, Tuple{LD, Int, LK.dbenvh, Int}, false),
        (LK.get_dtype, Tuple{LD, Int}, false),
        (LK.db_options, Tuple{LD, Int, LK.dbh}, false),
        (LK.check_same_thread, Tuple{LD, LK.dbenvh}, false),
        (LK.pl_bdb_open, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.pl_bdb_close, Tuple{LD, Int}, false),
        (LK.pl_bdb_is_open, Tuple{LD, Int}, false),
        (LK.my_tr_stack, Tuple{LD}, false),
        (LK.begin_transaction, Tuple{LD, LK.dbenvh}, false),
        (LK.commit_transaction, Tuple{LD}, false),
        (LK.abort_transaction, Tuple{LD}, false),
        (LK.current_transaction, Tuple{LD}, false),
        (LK.bdb_transaction, Tuple{LD, Nothing, Int}, false),
        (LK.bdb_transaction, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_transaction2, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_transaction1, Tuple{LD, Int}, false),
        (LK.pl_bdb_put, Tuple{LD, Int, Int, Int}, false),
        (LK.pl_bdb_del2, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_getall, Tuple{LD, Int, Int, Int}, false),
        (LK._bdb_ctx_index, Tuple{LD, LK.dbget_ctx}, false),
        (LK._bdb_ctx, Tuple{LD, LK.control_t{T}}, false),
        (LK._bdb_out, Tuple{LD, Int, Nothing, Int, Cint, Bool}, false),
        (LK._bdb_out, Tuple{LD, Int, LK.dbget_ctx, Int, Cint, Bool}, false),
        (LK._bdb_enum_next, Tuple{LD, Int, Int, Int, LK.dbget_ctx, Int}, false),
        (LK.pl_bdb_enum, Tuple{LD, Int, Int, Int, LK.control_t{T}}, false),
        (LK._bdb_del_failed, Tuple{LD, Int, LK.dbget_ctx, Int, Cint}, false),
        (LK._bdb_getdel_next, Tuple{LD, Int, Int, LK.dbget_ctx, Int, Bool}, false),
        (LK.pl_bdb_getdel, Tuple{LD, Int, Int, Int, LK.control_t{T}, Bool}, false),
        (LK.pl_bdb_get, Tuple{LD, Int, Int, Int, LK.control_t{T}}, false),
        (LK.pl_bdb_del3, Tuple{LD, Int, Int, Int, LK.control_t{T}}, false),
        (LK.bdb_close_env, Tuple{LD, LK.dbenvh, Bool}, false),
        (LK.bdb_lookup_flag, Tuple{LD, typeof(LK.dbenv_flags), T, Int}, false),
        (LK.bdb_lookup_flag, Tuple{LD, typeof(LK.bdb_db_flags), T, Int}, false),
        (LK._bdb_init_db_error, Tuple{LD, Cint, LK.dbenvh}, false),
        (LK._bdb_init_pl_error, Tuple{LD, LK.dbenvh}, false),
        (LK._bdb_init_config, Tuple{LD, Int}, false),
        (LK.bdb_init, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_init1, Tuple{LD, Int}, false),
        (LK.pl_bdb_init2, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_close_environment, Tuple{LD, Int}, false),
        (LK.pl_bdb_is_open_env, Tuple{LD, Int}, false),
        (LK.pl_bdb_env_property, Tuple{LD, Int, Int}, false),
        (LK.pl_bdb_version, Tuple{LD, Int}, false),
        (LK.install_bdb4pl, Tuple{GD, LD, MOD}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_bdb_open4_va, LK.pl_bdb_close1_va, LK.pl_bdb_is_open1_va,
                LK.pl_bdb_put3_va, LK.pl_bdb_del2_va, LK.pl_bdb_del3_va,
                LK.pl_bdb_getall3_va, LK.pl_bdb_get3_va, LK.pl_bdb_enum3_va,
                LK.pl_bdb_init1_va, LK.pl_bdb_init2_va, LK.pl_bdb_close_environment1_va,
                LK.pl_bdb_is_open_env1_va, LK.pl_bdb_env_property2_va,
                LK.pl_bdb_transaction1_va,
                LK.pl_bdb_transaction2_va, LK.pl_bdb_version1_va
            )
        ]...,
        # S13CSTRI — library(streaminfo) (packages/clib/streaminfo.jl)
        (LK.install_streaminfo, Tuple{GD, LD, MOD}, false),
        (LK.pl_stream_info2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13CSTRI — library(uuid) (packages/clib/uuid.jl)
        (LK.install_uuid, Tuple{GD, LD, MOD}, false),
        (LK.pl_uuid2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK._uuid_warning, Tuple{LD, String, Cint}, false),
        (LK.pl_error, Tuple{LD, Int, Int, Int, String}, false),
        (LK._clib_raise, Tuple{LD, Int, Int, Int, Int, String, Int, String}, false),
        (LK.name_to_stream, Tuple{LD, String}, false),
        (LK.flush_stream, Tuple{LD, String}, false),
        (LK.get_stream_no, Tuple{LD, Int}, false),
        (LK._unify_status, Tuple{LD, Int, Symbol, Int}, false),
        # S13CSCHD — library(sched) (packages/clib/sched.jl)
        (LK.install_sched, Tuple{GD, LD, MOD}, false),
        (LK.get_which, Tuple{LD, Int}, false),
        # S13SG3 — sgml xsd.c (packages/sgml/xsd.jl)
        (LK._strtod, Tuple{Vector{UInt8}, Int64}, false),
        (LK.xsd_number_string, Tuple{LD, Int, Int}, false),
        (LK.xsd_time_string, Tuple{LD, Int, Int, Int}, false),
        (LK.xsd_time_string_from_term, Tuple{LD, Int, Int, Int}, false),
        (LK.xsd_time_string_from_text, Tuple{LD, Int, Int, Int}, false),
        (LK.xsd_get_int_arg, Tuple{LD, Int, Int}, false),
        (LK.get_int_args, Tuple{LD, Int, Vector{Cint}}, false),
        (LK.get_time_args, Tuple{LD, Int, Int, LK.xsd_time_t}, false),
        (LK.int_domain, Tuple{LD, String, Int}, false),
        (LK.float_domain, Tuple{LD, String, Float64}, false),
        (LK.valid_month, Tuple{LD, Int}, false),
        (LK.valid_day, Tuple{LD, Int}, false),
        (LK.valid_hour, Tuple{LD, Int}, false),
        (LK.valid_minute, Tuple{LD, Int}, false),
        (LK.valid_second, Tuple{LD, Int}, false),
        (LK.valid_second_f, Tuple{LD, Float64}, false),
        (LK.valid_date, Tuple{LD, Vector{Cint}}, false),
        (LK.valid_time, Tuple{LD, LK.xsd_time_t}, false),
        (LK.valid_tz, Tuple{LD, Int, Int}, false),
        (LK.valid_tzoffset, Tuple{LD, Int}, false),
        (LK.maybe_invalid_time_url, Tuple{LD, Int}, false),
        (LK._xsd_raise_error, Tuple{LD, Int}, false),
        (LK._xsd_time_of, Tuple{LD, String}, false),
        (LK.unify_parsed_type, Tuple{LD, Int, String}, false),
        (LK.incompatible_time_term, Tuple{LD, Int, String}, false),
        (LK.unify_prolog_type, Tuple{LD, Int, Int, String}, false),
        (
            LK._xsd_unify_compound,
            Tuple{LD, Int, Symbol, Vector{Int}, Int, Vector{Int}},
            false
        ),
        (LK._xsd_put_sec, Tuple{LD, Int, LK.xsd_time_t}, false),
        # S13CMEMF — library(memory_file) (packages/clib/memfile.jl)
        (LK.install_memfile, Tuple{GD, LD, MOD}, false),
        (LK.write_memfile_symbol, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.mf_get_encoding, Tuple{LD, Int}, false),
        (LK.unify_memfile, Tuple{LD, Int, LK.clib_memfile}, false),
        (LK.release_memfile_symbol, Tuple{LD, LK.word}, false),
        (LK.compare_memfile_symbols, Tuple{LD, LK.word, LK.word}, false),
        (LK.get_memfile, Tuple{LD, Int}, false),
        (LK.open_memory_file4, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.size_memory_file, Tuple{LD, Int, Int, Int}, false),
        (LK.mf_to_text, Tuple{LD, Int, LK.clib_memfile, Int, Int, Int, Int, Int}, false),
        (LK.mf_skip, Tuple{LD, LK.clib_memfile, LK.IOENC, Int, Int}, false),
        (LK.skip_lines, Tuple{LD, LK.clib_memfile, Int, Int}, false),
        (LK._memfile_data, Tuple{LD, LK.clib_memfile}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_fork_1_va, LK.pl_exec1_va, LK.pl_wait2_va, LK.pl_kill2_va,
                LK.pl_pipe2_va, LK.pl_dup2_va, LK.pl_environ1_va, LK.pl_detach_IO1_va,
                LK.pl_prctl1_va, LK.pl_sysconf1_va
            )
        ]...,
        # S13CPROC — library(process) (packages/clib/process.jl)
        (LK.install_process, Tuple{GD, LD, MOD}, false),
        (LK.fire_and_forget, Tuple{LK.p_options{T}}, false),
        (LK.get_echars_arg_ex, Tuple{LD, Int, Int, Int}, false),
        (LK.parse_environment, Tuple{LD, Int, LK.p_options{T}, Bool}, false),
        (LK._proc_atom_is, Tuple{T, Symbol}, false),
        (LK.get_type, Tuple{LD, Int}, false),
        (LK.get_encoding, Tuple{LD, Int}, false),
        (LK._process_fileno, Tuple{LD, LK.IOSTREAM}, false),
        (LK.get_stream, Tuple{LD, Int, LK.p_options{T}, LK.p_stream, Int}, false),
        (
            LK.PL_scan_options,
            Tuple{LD, Int, Int, String, typeof(LK.process_options)},
            false
        ),
        (
            LK.PL_scan_options,
            Tuple{LD, Int, Int, String, typeof(LK.process_wait_options)},
            false
        ),
        (LK.parse_options, Tuple{LD, Int, LK.p_options{T}}, false),
        (LK.get_exe, Tuple{LD, Int, LK.p_options{T}}, false),
        (LK.process_fd, Tuple{LK.Sprocess_pipe{T}}, false),
        (LK.Sfilter_read, Tuple{LK.Sprocess_pipe{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.Sprocess_pipe{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_close, Tuple{LK.Sprocess_pipe{T}}, false),
        (LK.Sfilter_control, Tuple{LK.Sprocess_pipe{T}, Int, Base.RefValue{Int}}, false),
        (
            LK.open_process_pipe,
            Tuple{LD, LK.process_context{T}, LK.p_options{T}, Int, Int},
            false
        ),
        (LK.create_pipes, Tuple{LD, LK.p_options{T}}, false),
        (LK.unify_exit_status, Tuple{LD, Int, Int}, false),
        (LK._waitpid_error, Tuple{LD, Cint, Int}, false),
        (LK.wait_for_pid, Tuple{LD, Cint, Int, Bool, Float64}, false),
        (LK.wait_success, Tuple{LD, T, Cint}, false),
        (LK.wait_for_process, Tuple{LD, LK.process_context{T}}, false),
        (LK.p_fdopen, Tuple{LK.p_options{T}, Int, Int, String}, false),
        (LK._own_stderr, Tuple{LD, LK.p_options{T}}, false),
        (LK.process_parent_side, Tuple{LD, LK.p_options{T}, Cint}, false),
        (LK.child_stdin_fd, Tuple{LD, LK.p_options{T}}, false),
        (LK.needs_ctty, Tuple{LD, LK.p_options{T}}, false),
        (LK._user_fileno, Tuple{LD, Int}, false),
        (LK._spawn_stream!, Tuple{LD, Vector{UInt64}, LK.p_stream, Int}, false),
        (LK.posix_init, Tuple{GD}, false),
        (LK.register_process, Tuple{GD, Cint}, false),
        (
            LK._failed_child,
            Tuple{LD, LK.p_options{T}, Int, Vector{UInt64}, Base.RefValue{Cint}},
            false
        ),
        (LK.do_create_process_fork, Tuple{LD, LK.p_options{T}, Int}, false),
        (LK.do_create_process, Tuple{LD, LK.p_options{T}}, false),
        (LK.get_pid, Tuple{LD, Int}, false),
        (LK.process_kill_posix, Tuple{LD, Int, Cint, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_process_create2_va, LK.pl_process_wait3_va,
                LK.pl_process_kill2_va, LK.pl_process_group_kill2_va,
                LK.pl_process_set_method1_va
            )
        ]...,
        # S13CCGI — library(cgi) (packages/clib/form.jl, cgi.jl)
        (LK.install_cgi, Tuple{GD, LD, MOD}, false),
        (LK.pl_cgi_get_form1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.add_to_form, Tuple{LD, Vector{UInt8}, Vector{UInt8}, Int}, false),
        (
            LK.mp_add_to_form,
            Tuple{LD, Vector{UInt8}, Vector{UInt8}, Union{Nothing, UnitRange{Int}}, Int},
            false
        ),
        (LK.unify_number, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.get_raw_form_data, Tuple{LD, Int}, false),
        (LK._form_no_data, Tuple{LD, Int}, false),
        (
            LK.break_form_argument,
            Tuple{LD, Vector{UInt8}, typeof(LK.add_to_form), Int},
            false
        ),
        (
            LK.break_multipart,
            Tuple{LD, Vector{UInt8}, Int, Vector{UInt8}, typeof(LK.mp_add_to_form), Int},
            false
        ),
        # S13CRLIM — library(rlimit) (packages/clib/rlimit.jl)
        (LK.install_rlimit, Tuple{GD, LD, MOD}, false),
        (LK.pl_rlimit3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # S13CRLIM — library(syslog) (packages/clib/syslog.jl)
        (LK.install_syslog, Tuple{GD, LD, MOD}, false),
        (LK.get_option, Tuple{LD, Int}, false),
        (LK.get_facility, Tuple{LD, Int}, false),
        (LK.get_priority, Tuple{LD, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in
            (LK.pl_openlog3_va, LK.pl_syslog2_va, LK.pl_closelog0_va)
        ]...,
        # S13CRLIM — library(mallocinfo) (packages/clib/mallocinfo.jl)
        (LK.install_mallocinfo, Tuple{GD, LD, MOD}, false),
        (LK.addNameInteger, Tuple{LD, Int, String, Int}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in
            (LK.pl_malinfo1_va, LK.pl_malloc_info1_va)
        ]...,
        (
            LK._activate_extension,
            Tuple{GD, LD, MOD, String, typeof(LK.static_extensions)},
            false
        ),
        # S13CSOCK — library(socket) (packages/clib/nonblockio.jl, socket.jl)
        (LK.install_socket, Tuple{GD, LD, MOD}, false),
        (LK.nbio_error, Tuple{LD, Int}, false),
        (LK.nbio_socket, Tuple{LD, Cint, Cint, Cint}, false),
        (LK.nbio_closesocket, Tuple{LD, LK.plsocket}, false),
        (LK.need_retry, Tuple{LD, Int}, false),
        (LK.allocSocket, Tuple{Cint, Cint, LD}, false),
        (LK.closeSocket, Tuple{LK.plsocket, LD}, false),
        (LK.nbio_close_input, Tuple{LK.plsocket, LD}, false),
        (LK.nbio_close_output, Tuple{LK.plsocket, LD}, false),
        (LK.nbio_setopt_int, Tuple{LD, LK.plsocket, Cint, Cint, Cint}, false),
        (LK.nbio_bind, Tuple{LD, LK.plsocket, Vector{UInt8}}, false),
        (LK.wait_socket, Tuple{LD, LK.plsocket}, false),
        (LK.nbio_wait, Tuple{LD, LK.plsocket}, false),
        (LK.nbio_connect, Tuple{LD, LK.plsocket, Vector{UInt8}}, false),
        (LK.nbio_accept, Tuple{LD, LK.plsocket, Vector{UInt8}}, false),
        # S13B1E — the socket blob's references and release
        (LK.release_socket_symbol, Tuple{LD, LK.word}, false),
        (LK.nbio_listen, Tuple{LD, LK.plsocket, Int}, false),
        (LK.nbio_read, Tuple{LD, LK.plsocket, Vector{UInt8}, Int, Int}, false),
        (LK.nbio_write, Tuple{LD, LK.plsocket, Vector{UInt8}, Int, Int}, false),
        (LK.nbio_get_port, Tuple{LD, Int}, false),
        (LK.nbio_get_sockaddr, Tuple{LD, LK.plsocket, Int, Vector{UInt8}, Nothing}, false),
        (
            LK.nbio_get_sockaddr,
            Tuple{LD, LK.plsocket, Int, Vector{UInt8}, Base.RefValue{Int}},
            false
        ),
        (LK.nbio_get_ip4, Tuple{LD, Int, Vector{UInt8}, Bool}, false),
        (LK.nbio_unify_ip4, Tuple{LD, Int, UInt32}, false),
        (LK.compare_socket_symbols, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_socket_symbol, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.tcp_unify_socket, Tuple{LD, Int, LK.plsocket}, false),
        (LK.tcp_get_socket, Tuple{LD, Int}, false),
        (LK.get_socket_from_stream, Tuple{LD, Int}, false),
        (LK.create_socket, Tuple{LD, Cint, Cint, Int}, false),
        (LK._atom_domain_error, Tuple{LD, String, T}, false),
        (LK.Sfilter_read, Tuple{LK.tcp_readFunctions{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_write, Tuple{LK.tcp_writeFunctions{T}, Vector{UInt8}, Int, Int}, false),
        (LK.Sfilter_close, Tuple{LK.tcp_readFunctions{T}}, false),
        (LK.Sfilter_close, Tuple{LK.tcp_writeFunctions{T}}, false),
        (
            LK.Sfilter_control,
            Tuple{LK.tcp_readFunctions{T}, Int, Base.RefValue{Int64}},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_setopt2_va, LK.pl_getopt2_va, LK.pl_open_socket3_va,
                LK.pl_listen2_va,
                LK.pl_close_socket1_va, LK.socket_create2_va, LK.tcp_socket1_va,
                LK.pl_connect2_va,
                LK.pl_bind2_va, LK.pl_accept3_va
            )
        ]...,
        (LK.notify_registered_foreign, Tuple{GD, LD, T, Int, MOD}, false),
        (LK.bindForeign!, Tuple{GD, LD, MOD, String, Int, Int, UInt8}, false),
        (LK.activate_static_extension, Tuple{GD, LD, MOD, String}, false),
        # LOADGAP1 — the shared-object loader (src/pl-load.jl)
        (LK.open_shared_object, Tuple{GD, LD, Int, Int, Int}, false),
        (LK.find_dl_entry, Tuple{GD, LD, Int}, false),
        (LK.blocked_unload_shared_objects, Tuple{GD}, false),
        (LK.cleanupForeign, Tuple{GD}, false),
        (LK.atom_domain_error, Tuple{LD, String, T}, false),
        (LK.PL_shared_object_op_error, Tuple{LD, Symbol, String}, false),
        (
            LK.PL_shared_object_op_error,
            Tuple{LD, Symbol, String, Union{Nothing, LK.Definition{T}}},
            false
        ),
        (LK._dl_atom_is, Tuple{Type{T}, T, Symbol}, false),
        (
            LK.PL_scan_options,
            Tuple{LD, Int, Int, String, typeof(LK.open_shared_object_options)},
            false
        ),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_set_time_file3_va, LK.pl_file_mode2_va, LK.pl_chmod2_va,
                LK.pl_link_file3_va, LK.pl_activate_static_extension1_va,
                LK.pl_open_shared_object3_va, LK.pl_open_shared_object2_va,
                LK.pl_close_shared_object1_va, LK.pl_call_shared_object_function2_va
            )
        ]...,
        # S13NLP — the foreign library isub (packages/nlp/isub.jl, pl-isub.jl)
        (LK.get_chars, Tuple{LD, Int}, false),
        (LK.pl_isub5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_isub, Tuple{GD, LD, MOD}, false),
        # S13NLP2 — the foreign library porter_stem (packages/nlp/porter_stem.jl)
        (LK.unify_tokenA, Tuple{LD, Vector{UInt8}, Int, Int, LK.list}, false),
        (LK.unify_tokenW, Tuple{LD, Vector{UInt32}, Int, Int, LK.list}, false),
        (LK.unify_stem, Tuple{LD, Vector{UInt8}, Int, Int, LK.list}, false),
        (
            LK.tokenizeA,
            Tuple{LD, Vector{UInt8}, Int, typeof(LK.unify_tokenA), LK.list},
            false
        ),
        (
            LK.tokenizeA,
            Tuple{LD, Vector{UInt8}, Int, typeof(LK.unify_stem), LK.list},
            false
        ),
        (
            LK.tokenizeW,
            Tuple{LD, Vector{UInt32}, Int, typeof(LK.unify_tokenW), LK.list},
            false
        ),
        (LK.pl_stem2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_unaccent2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_tokenize2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_atom_to_stem_list2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_porter_stem, Tuple{GD, LD, MOD}, false),
        # S13SNOW1 — the foreign library snowball (packages/nlp/snowball*.jl, libstemmer.jl, stemmer/)
        (LK.get_cache, Tuple{GD}, false),
        (LK.stem_destroy_cache, Tuple{GD, LD, Nothing}, false),
        (LK.get_lang_stemmer, Tuple{LD, Int}, false),
        (LK.pl_snowball3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_snowball_algorithms1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_snowball, Tuple{GD, LD, MOD}, false),
        # S13CHR — the foreign library chr_support (packages/chr/chr_support.jl)
        (LK.pl_lookup_ht1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_memberchk_eq_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_chr_support, Tuple{GD, LD, MOD}, false),
        # S13NLP3 — the foreign library double_metaphone (packages/nlp/double_metaphone.jl)
        (LK.double_metaphone3, Tuple{LD, Int, Int, Int}, false),
        (LK.double_metaphone2, Tuple{LD, Int, Int}, false),
        (LK.pl_double_metaphone2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_double_metaphone3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_double_metaphone, Tuple{GD, LD, MOD}, false)
    )
end
# S13T1, S13GCLIFT2 — the atom collector beside other threads (src/pl-thread.jl, src/pl-fli.jl).
_manifest_s13t1(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK._note_host_engine!, Tuple{GD, LD}, false),                          # S13GCLIFT3
        (LK._host_engines, Tuple{GD}, false),                                   # S13GCLIFT3
        (LK.markAtomsHostEngines, Tuple{GD, LD}, false),                        # S13GCLIFT3
        (LK._host_engines_share_bucket, Tuple{GD}, false),                      # S13GCLIFT3
        (LK.markPredicatesHostEngines, Tuple{GD, LD, Vector{UInt64}}, false),                   # S13CLGCHOST
        (LK.markAtomsCreatedThreads, Tuple{LD}, false),
        (LK._agc_claim!, Tuple{GD}, false)
    )
end
# S13CTIME — library(time)'s foreign half (packages/clib/time.jl, time_types.jl) and the three `pl_error` ids it adds.
# S13G1B — the automatic start of the atom GC: the forms that name the engine to signal
_manifest_s13g1b(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.considerAGC, Tuple{LK.atoms_t, LD}, false),
        (LK.considerAGCType, Tuple{LK.atoms_t, LK.blob_registration, LD}, false),
        (
            LK.lookupBlob,
            Tuple{LK.atoms_t, Vector{UInt8}, Int, LK.PL_blob_t, Nothing, LD},
            false
        ),
        (LK.reserveAtom, Tuple{LK.atoms_t, LD}, false),         # S13RESATOM
        (LK.releaseReservedAtoms, Tuple{LD}, false),            # S13RESATOM
        (LK.lookupAtom, Tuple{LK.atoms_t, Vector{UInt8}, Int, LD}, false),
        (LK.textToAtom, Tuple{LK.atoms_t, LK.PL_chars_t, LD}, false),
        (LK._atom_word!, Tuple{LK.atoms_t, LK.atom_symbols{T}, T, LD}, false)
    )
end
# S13T3B — the publication of the atom table and of the bucket a reader walks (pl-atom.c:703-735): the forms with local data or the
# database
_manifest_s13t3b(T) = begin
    LD, GD = LK.PL_local_data{T}, LK.PL_global_data{T}
    (
        (LK.acquire_atom_table, Tuple{LK.atoms_t, LD}, false),
        (LK.release_atom_table, Tuple{LK.atoms_t, LD}, false),
        (LK.acquire_atom_bucket, Tuple{LD, LK.atom_table, Int}, false),
        (LK.release_atom_bucket, Tuple{LD}, false),
        (LK._rehash_atoms_locked, Tuple{LK.atoms_t, LD}, false),
        (
            LK._call_acquire,
            Tuple{typeof(tuple), Vector{UInt8}, UInt64, LK.atoms_t, LD, Bool},
            false
        ),
        (LK.findAtomSelf, Tuple{LK.atoms_t, LK.atom, LD}, false),
        (LK.maybe_free_atom_tables, Tuple{LK.atoms_t, GD}, false),
        (
            LK.collectAtoms,
            Tuple{LK.atoms_t, Vector{LK.atom}, Nothing, Nothing, Nothing, GD},
            false
        )
    )
end

_manifest_s13ctime(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    MOD = LK.module_t{T}
    EV = LK.clib_event{T}
    S = LK.clib_schedule{T}
    (
        # S13CTIME — library(time)'s foreign half (packages/clib/time.jl, time_types.jl) and the three `pl_error` ids it adds.
        (LK.allocEvent, Tuple{LD, Int}, false),
        (LK.acquire_alarm_symbol, Tuple{EV, LK.word}, false),  # S13ACQ
        (LK.insertEvent, Tuple{S, EV}, false),
        (LK.unlinkEvent, Tuple{S, EV}, false),
        (LK.freeEvent, Tuple{LD, S, EV}, false),
        (LK.cleanupHandler, Tuple{GD}, false),
        (LK.installHandler, Tuple{GD, LD}, false),
        (LK.cleanup, Tuple{GD, LD}, false),
        (LK.cleanup_thread, Tuple{GD, LD, Nothing}, false),
        (LK.nextEvent, Tuple{S}, false),
        (LK.alarm_loop, Tuple{LD, S}, false),
        (LK.Pause, Tuple{LD, Float64}, false),
        (LK.on_alarm, Tuple{GD, LD, Int}, false),
        (LK.installEvent, Tuple{LD, EV}, false),
        (LK.uninstallEvent, Tuple{S, EV}, false),
        (LK.removeEvent, Tuple{LD, S, EV}, false),
        (LK.alarm_error, Tuple{LD, Int, Int}, false),
        (LK.get_timer, Tuple{LD, Int}, false),
        (LK.existence_error_removed, Tuple{LD, Int}, false),
        (LK.alarm4_gen, Tuple{LD, Bool, Int, Int, Int, Int}, false),
        (LK.unify_event_goal, Tuple{LD, Int, EV}, false),
        (LK.install_time, Tuple{GD, LD, MOD}, false),
        (LK.release_alarm_symbol, Tuple{LD, LK.word}, false),
        (LK.compare_alarm_symbols, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_alarm_symbol, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK._alarm_serial, Tuple{GD, LK.word}, false),
        (LK.pl_error, Tuple{LD, Int, String, String, Int}, false),
        (LK.pl_error, Tuple{LD, Int, String, Int, String, String}, false),
        [
            (f, Tuple{LD, Int, Int, LK.control_t{T}}, false) for f in (
                LK.pl_alarm_at4_va, LK.pl_alarm4_va, LK.pl_alarm_at3_va,
                LK.pl_alarm3_va,
                LK.pl_install_alarm1_va, LK.pl_install_alarm2_va,
                LK.pl_uninstall_alarm1_va,
                LK.pl_remove_alarm1_va, LK.pl_current_alarms5_va, LK.pl_time_debug1_va
            )
        ]...
    )
end
_manifest_s13ctime_plain() = (
    (LK._time_now_us, Tuple{}, false),
    (LK._time_us, Tuple{Float64}, false),
    (LK._alarm_timedwait, Tuple{Threads.Condition, Float64}, false)
)
_manifest_filesex_plain() = (
    # S13CURI — library(uri) (packages/clib/uri.jl)
    (LK.set_flags, Tuple{Vector{UInt16}, String, UInt16}, false),
    (LK.fill_flags, Tuple{}, false),
    (LK.no_escape, Tuple{Int, UInt16}, false),
    (LK.iri_no_escape, Tuple{Int, UInt16}, false),
    (LK._uri_at, Tuple{Vector{UInt32}, Int}, false),
    (LK.hex, Tuple{Vector{UInt32}, Int, Int}, false),
    (LK.get_encoded_utf8_cont_1, Tuple{Vector{UInt32}, Int}, false),
    (LK.get_encoded_utf8_cont, Tuple{Vector{UInt32}, Int, Int, Int}, false),
    (LK.get_encoded_utf8, Tuple{Vector{UInt32}, Int}, false),
    (LK._uri_norange, Tuple{}, false),
    (LK.init_charbuf, Tuple{}, false),
    (LK.init_charbuf_at_size, Tuple{Int}, false),
    (LK.add_charbuf, Tuple{LK.charbuf, Int}, false),
    (LK.hexdigit, Tuple{Int}, false),
    (LK.add_encoded_charbuf, Tuple{LK.charbuf, Int, UInt16}, false),
    (LK.iri_add_encoded_charbuf, Tuple{LK.charbuf, Int, UInt16}, false),
    (LK.add_nchars_charbuf, Tuple{LK.charbuf, Int, Vector{UInt32}, Int}, false),
    (LK.range_has_escape, Tuple{LK.uri_range, UInt16}, false),
    (LK.range_is_unreserved, Tuple{LK.uri_range, Bool, UInt16}, false),
    (LK.add_verb_range_charbuf, Tuple{LK.charbuf, LK.uri_range}, false),
    (LK.add_decoded_range_charbuf, Tuple{LK.charbuf, LK.uri_range, UInt16}, false),
    (LK.add_normalized_range_charbuf, Tuple{LK.charbuf, LK.uri_range, Bool, UInt16}, false),
    (LK.add_range_charbuf, Tuple{LK.charbuf, LK.uri_range, Bool, Bool, UInt16}, false),
    (LK.add_lwr_range_charbuf, Tuple{LK.charbuf, LK.uri_range, Bool, Bool, UInt16}, false),
    (LK._uri_noranges, Tuple{}, false),
    (LK.skip_not, Tuple{Vector{UInt32}, Int, Int, String}, false),
    (LK.parse_uri, Tuple{Vector{UInt32}}, false),
    (
        LK.normalize_query_and_fragment,
        Tuple{LK.charbuf, LK.uri_component_ranges, Bool, Bool},
        false
    ),
    (
        LK.normalize_in_charbuf,
        Tuple{LK.charbuf, LK.uri_component_ranges, Bool, Bool},
        false
    ),
    (LK.ranges_in_charbuf, Tuple{LK.charbuf, LK.uri_component_ranges}, false),
    (LK.remove_last_segment, Tuple{Vector{UInt32}, Int, Int}, false),
    (LK.uri_fetch, Tuple{Vector{UInt32}, Int, Int, Int}, false),
    (LK.removed_dot_segments, Tuple{Int, Vector{UInt32}, Int}, false),
    (LK._file_statx, Tuple{String}, false),
    (LK._c_long, Tuple{Float64}, false),
    (LK._c_time, Tuple{}, false),
    # S13CUID — library(uid) (packages/clib/uid.jl)
    (LK._uid_bytes, Tuple{Ptr{UInt8}}, false),
    # S13CUNIX — library(unix) (packages/clib/unix.jl)
    (LK._wifexited, Tuple{Int}, false),
    (LK._wifsignaled, Tuple{Int}, false),
    (LK._wifstopped, Tuple{Int}, false),
    (LK._clib_cstr, Tuple{Vector{UInt8}}, false),           # S13CRLIM
    (LK.close_underlying_fd, Tuple{Union{Nothing, LK.IOSTREAM}}, false),
    (LK.detach_process, Tuple{}, false),
    # S13SG3 — sgml xsd.c (packages/sgml/xsd.jl)
    (LK._xsd_at, Tuple{Vector{UInt8}, Int}, false),
    (LK.issign, Tuple{UInt8}, false),
    (LK.xsd_isdigit, Tuple{UInt8}, false),
    (LK.isexp, Tuple{UInt8}, false),
    (LK.isdot, Tuple{UInt8}, false),
    (LK.decimal_dot, Tuple{}, false),
    (LK.xsd_float_chars, Tuple{Vector{UInt8}}, false),
    (LK._xsd_addint, Tuple{Vector{Cint}, Int, Cint}, false),
    (LK._xsd_dv, Tuple{Vector{UInt8}, Int}, false),
    (LK.parse_date_parts, Tuple{Vector{UInt8}, Vector{Cint}}, false),
    (LK.valid_year, Tuple{Int}, false),
    (LK.mkyear, Tuple{Cint, Int}, false),
    (LK.is_time_seq, Tuple{Vector{Cint}, Int, LK.xsd_time_t}, false),
    (LK._xsd_0d, Tuple{Cint, Int}, false),
    (LK.time_sec_chars, Tuple{LK.xsd_time_t}, false),
    # S13CHASH — md5.c (packages/clib/md5.jl)
    (LK.md5_process, Tuple{LK.md5_state_t, Vector{UInt8}, Int}, false),
    (LK.md5_init, Tuple{LK.md5_state_t}, false),
    (LK.md5_append, Tuple{LK.md5_state_t, Vector{UInt8}, Int}, false),
    (LK.md5_finish, Tuple{LK.md5_state_t}, false),
    # S13CSHA — sha1/sha1.c, sha2.c, hmac.c (packages/clib/sha.jl)
    (LK.sha_word32, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha_word64, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha1_compile, Tuple{LK.clib_sha1_ctx}, false),
    (LK.sha1_begin, Tuple{LK.clib_sha1_ctx}, false),
    (LK.sha1_hash, Tuple{Vector{UInt8}, Int, LK.clib_sha1_ctx}, false),
    (LK.sha1_end, Tuple{LK.clib_sha1_ctx}, false),
    (LK.sha1, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha256_compile, Tuple{LK.sha256_ctx}, false),
    (LK.sha256_hash, Tuple{Vector{UInt8}, Int, LK.sha256_ctx}, false),
    (LK.sha_end1, Tuple{LK.sha256_ctx, Int}, false),
    (LK.sha224_begin, Tuple{LK.sha256_ctx}, false),
    (LK.sha224_end, Tuple{LK.sha256_ctx}, false),
    (LK.sha256_begin, Tuple{LK.sha256_ctx}, false),
    (LK.sha256_end, Tuple{LK.sha256_ctx}, false),
    (LK.sha512_compile, Tuple{LK.sha512_ctx}, false),
    (LK.sha512_hash, Tuple{Vector{UInt8}, Int, LK.sha512_ctx}, false),
    (LK.sha_end2, Tuple{LK.sha512_ctx, Int}, false),
    (LK.sha384_begin, Tuple{LK.sha512_ctx}, false),
    (LK.sha384_end, Tuple{LK.sha512_ctx}, false),
    (LK.sha512_begin, Tuple{LK.sha512_ctx}, false),
    (LK.sha512_end, Tuple{LK.sha512_ctx}, false),
    (LK.sha2_begin, Tuple{Int, LK.sha2_ctx}, false),
    (LK.sha2_hash, Tuple{Vector{UInt8}, Int, LK.sha2_ctx}, false),
    (LK.sha2_end, Tuple{LK.sha2_ctx}, false),
    (LK.sha2, Tuple{Int, Vector{UInt8}, Int}, false),
    (LK.sha224, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha256, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha384, Tuple{Vector{UInt8}, Int}, false),
    (LK.sha512, Tuple{Vector{UInt8}, Int}, false),
    (
        LK.derive_key,
        Tuple{Type{LK.clib_sha1_ctx}, Vector{UInt8}, Int, Vector{UInt8}, Int, Int, Int},
        false
    ),
    (
        LK.derive_key,
        Tuple{Type{LK.sha256_ctx}, Vector{UInt8}, Int, Vector{UInt8}, Int, Int, Int},
        false
    ),
    (LK.hmac_sha_start, Tuple{LK.clib_sha1_ctx}, false),
    (LK.hmac_sha_update, Tuple{Vector{UInt8}, Int, LK.clib_sha1_ctx}, false),
    (LK.hmac_sha_finish, Tuple{LK.clib_sha1_ctx}, false),
    (LK.hmac_sha_begin, Tuple{LK.hmac_ctx{LK.clib_sha1_ctx}}, false),
    (LK.hmac_sha_key, Tuple{Vector{UInt8}, Int, LK.hmac_ctx{LK.clib_sha1_ctx}}, false),
    (LK.hmac_sha_data, Tuple{Vector{UInt8}, Int, LK.hmac_ctx{LK.clib_sha1_ctx}}, false),
    (LK.hmac_sha_end, Tuple{Int, LK.hmac_ctx{LK.clib_sha1_ctx}}, false),
    (
        LK._hmac_copy!,
        Tuple{LK.hmac_ctx{LK.clib_sha1_ctx}, LK.hmac_ctx{LK.clib_sha1_ctx}},
        false
    ),
    (
        LK.hmac_sha,
        Tuple{LK.clib_sha1_ctx, Vector{UInt8}, Int, Vector{UInt8}, Int, Int},
        false
    ),
    (LK.hmac_sha_start, Tuple{LK.sha256_ctx}, false),
    (LK.hmac_sha_update, Tuple{Vector{UInt8}, Int, LK.sha256_ctx}, false),
    (LK.hmac_sha_finish, Tuple{LK.sha256_ctx}, false),
    (LK.hmac_sha_begin, Tuple{LK.hmac_ctx{LK.sha256_ctx}}, false),
    (LK.hmac_sha_key, Tuple{Vector{UInt8}, Int, LK.hmac_ctx{LK.sha256_ctx}}, false),
    (LK.hmac_sha_data, Tuple{Vector{UInt8}, Int, LK.hmac_ctx{LK.sha256_ctx}}, false),
    (LK.hmac_sha_end, Tuple{Int, LK.hmac_ctx{LK.sha256_ctx}}, false),
    (
        LK._hmac_copy!,
        Tuple{LK.hmac_ctx{LK.sha256_ctx}, LK.hmac_ctx{LK.sha256_ctx}},
        false
    ),
    (LK.hmac_sha, Tuple{LK.sha256_ctx, Vector{UInt8}, Int, Vector{UInt8}, Int, Int}, false),
    (LK.sha_context_bytes, Tuple{LK.sha4pl_context, Vector{UInt8}}, false),
    (LK.sha_put_words, Tuple{Vector{UInt8}, Vector{UInt32}}, false),
    (LK.sha_put_words, Tuple{Vector{UInt8}, Vector{UInt64}}, false),
    (LK._sha_put, Tuple{Vector{UInt8}, Int, Int, UInt64}, false),
    (LK._sha_get, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.sha_context_of, Tuple{Vector{UInt8}}, false),
    (LK.to64, Tuple{Vector{UInt8}, UInt32, Int}, false),
    (LK.md5_crypt, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.crypt_cstring, Tuple{Vector{UInt8}}, false),
    (LK.bsd_init_perm, Tuple{Vector{UInt64}, Vector{UInt8}, Int}, false),
    (LK.bsd_permute, Tuple{UInt64, Vector{UInt64}, Int}, false),
    (LK.bsd_to_six_bit, Tuple{UInt32}, false),
    (LK.bsd_init_des, Tuple{}, false),
    (LK.bsd_des_setkey, Tuple{UInt64}, false),
    (LK.bsd_des_cipher, Tuple{NTuple{16, UInt64}, UInt64, UInt32, Int}, false),
    (LK.bsd_crypt, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (
        LK.alloc_hash_context,
        Tuple{LK.IOSTREAM, Bool, LK.hash_algorithm, Int, LK.md5_state_t},
        false
    ),
    (LK.free_hash_context, Tuple{LK.hash_context{LK.md5_state_t}}, false),
    (LK.hash_append, Tuple{LK.hash_context{LK.md5_state_t}, Vector{UInt8}, Int}, false),
    (LK.hash_finish, Tuple{LK.hash_context{LK.md5_state_t}, Vector{UInt8}}, false),
    (LK.hash_digest_size, Tuple{LK.hash_algorithm}, false),
    (
        LK.Sfilter_read,
        Tuple{LK.hash_context{LK.md5_state_t}, Vector{UInt8}, Int, Int},
        false
    ),
    (
        LK.Sfilter_write,
        Tuple{LK.hash_context{LK.md5_state_t}, Vector{UInt8}, Int, Int},
        false
    ),
    (LK.Sfilter_close, Tuple{LK.hash_context{LK.md5_state_t}}, false),
    (Base.Enums._enum_hash, Tuple{LK.hash_algorithm, UInt64}, false),
    (LK.ws_apply_mask, Tuple{Vector{UInt8}, Int, Int, Int64, Int32}, false),
    (LK.ws_read_int, Tuple{LK.IOSTREAM, Int}, false),
    (Base.Enums._enum_hash, Tuple{LK.ws_mode, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ws_state, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.broadcast_id, UInt64}, false),   # S13RDF4
    (Base.Enums._enum_hash, Tuple{LK.PL_SSL_ROLE, UInt64}, false),   # S13SSL6
    (Base.Enums._enum_hash, Tuple{LK.SSL_PL_STATUS, UInt64}, false),   # S13SSL6
    (Base.Enums._enum_hash, Tuple{LK.status_role, UInt64}, false),   # S13SSL6
    (LK.cert_verify_error_name, Tuple{Int}, false),   # S13SSL7
    (LK.x509_name_oneline, Tuple{Ptr{Cvoid}}, false),   # S13SSL7
    (LK.ssl_cb_cert_verify, Tuple{Cint, Ptr{Cvoid}}, false),   # S13SSL7
    (
        LK.ssl_verify_report,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            Cint,
            Ptr{Cvoid}
        },
        false
    ),   # S13SSL7
    (LK.ssl_cb_pem_passwd, Tuple{Ptr{UInt8}, Cint, Cint, Ptr{Cvoid}}, false),   # S13SSL7
    (
        LK.ssl_pem_passwd_fill,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, Ptr{UInt8}, Int},
        false
    ),   # S13SSL7
    (LK.ssl_cb_sni, Tuple{Ptr{Cvoid}, Ptr{Cint}, Ptr{Cvoid}}, false),   # S13SSL7
    (
        LK.ssl_sni_select,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, Ptr{Cvoid}},
        false
    ),   # S13SSL7
    (LK.ssl_close, Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.ssl_peer_certificate, Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.ERR_print_errors_pl, Tuple{}, false),   # S13SSL7
    (
        LK.ssl_init,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_SSL_ROLE, Ptr{Cvoid}},
        false
    ),   # S13SSL7
    (
        LK.system_cacert_filename,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}},
        false
    ),   # S13SSL7
    (
        LK.ssl_cacerts_warning,
        Tuple{
            LK.PL_global_data{LK.DefaultTerm},
            LK.PL_local_data{LK.DefaultTerm},
            String,
            Vector{UInt8}
        },
        false
    ),   # S13SSL7
    (
        LK.load_system_cacerts_file,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Vector{UInt8}, Ptr{Cvoid}},
        false
    ),   # S13SSL7
    (
        LK.load_system_cacerts,
        Tuple{
            LK.PL_global_data{LK.DefaultTerm},
            LK.PL_local_data{LK.DefaultTerm},
            Ptr{Cvoid}
        },
        false
    ),   # S13SSL7
    (
        LK.ssl_system_verify_locations,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}},
        false
    ),   # S13SSL7
    (
        LK.system_root_certificates,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}},
        false
    ),   # S13SSL7
    (LK.ssl_init_verify_locations, Tuple{LK.PL_SSL{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.ssl_string_bio, Tuple{Vector{UInt8}}, false),   # S13SSL7
    (LK.raise_last_ssl_error, Tuple{LK.PL_local_data{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.ssl_ctx_ctrl, Tuple{Ptr{Cvoid}, Cint, Int, Ptr{Cvoid}}, false),   # S13SSL7
    (
        LK.ssl_use_certificate,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, Vector{UInt8}},
        false
    ),   # S13SSL7
    (
        LK.ssl_use_key,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, Vector{UInt8}},
        false
    ),   # S13SSL7
    (
        LK.ssl_use_certificates,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}},
        false
    ),   # S13SSL7
    (LK.ssl_init_sni, Tuple{LK.PL_SSL{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.ssl_init_min_max_protocol, Tuple{LK.PL_SSL{LK.DefaultTerm}}, false),   # S13SSL7
    (LK.get_dh2048, Tuple{}, false),   # S13SSL8
    (
        LK.ssl_server_alpn_select_cb,
        Tuple{Ptr{Cvoid}, Ptr{Ptr{UInt8}}, Ptr{UInt8}, Ptr{UInt8}, Cuint, Ptr{Cvoid}},
        false
    ),   # S13SSL8
    (
        LK.ssl_alpn_select,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            Ptr{Cvoid},
            Ptr{Ptr{UInt8}},
            Ptr{UInt8},
            Ptr{UInt8},
            Int
        },
        false
    ),   # S13SSL8
    (
        LK.ssl_alpn_hook,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            Ptr{Cvoid},
            Ptr{Ptr{UInt8}},
            Ptr{UInt8},
            Ptr{UInt8},
            Int
        },
        false
    ),   # S13SSL8
    (
        LK.ssl_alpn_call,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            Ptr{Cvoid},
            Ptr{Ptr{UInt8}},
            Ptr{UInt8},
            Ptr{UInt8},
            Int
        },
        false
    ),   # S13SSL8
    (LK.ssl_init_alpn_protos, Tuple{LK.PL_SSL{LK.DefaultTerm}}, false),   # S13SSL8
    (
        LK.set_malleable_options,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}},
        false
    ),   # S13SSL8
    (
        LK.ssl_config,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}},
        false
    ),   # S13SSL8
    (
        LK.ssl_instance_new,
        Tuple{
            LK.PL_SSL{LK.DefaultTerm},
            Union{Nothing, LK.IOSTREAM},
            Union{Nothing, LK.IOSTREAM}
        },
        false
    ),   # S13SSL8
    (
        LK.protocol_version_to_integer,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.term_t},
        false
    ),   # S13SSL8
    (
        LK.parse_malleable_options,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            LK.module_t{LK.DefaultTerm},
            LK.term_t
        },
        false
    ),   # S13SSL8
    (
        LK.ssl_set_callback!,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL_CALLBACK{LK.DefaultTerm},
            LK.module_t{LK.DefaultTerm},
            LK.term_t
        },
        false
    ),   # S13SSL8
    (
        LK.parse_disable_ssl_methods,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, LK.term_t},
        false
    ),   # S13SSL8
    (
        LK.parse_alpn_protocols,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.PL_SSL{LK.DefaultTerm}, LK.term_t},
        false
    ),   # S13SSL8
    (LK.BIO_set_retry_write, Tuple{Ptr{Cvoid}}, false),   # S13SSL10
    (LK.bio_write, Tuple{Ptr{Cvoid}, Ptr{UInt8}, Cint}, false),   # S13SSL10
    (LK.bio_write_method, Tuple{}, false),   # S13SSL10
    (LK.ssl_free_bio_methods, Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}}, false),   # S13SSL10
    (LK.ssl_lib_init, Tuple{LK.PL_global_data{LK.DefaultTerm}}, false),   # S13SSL10
    (LK.ssl_lib_exit, Tuple{}, false),   # S13SSL10
    (
        LK.ssl_ssl_bio,
        Tuple{
            LK.PL_local_data{LK.DefaultTerm},
            LK.PL_SSL{LK.DefaultTerm},
            LK.IOSTREAM,
            LK.IOSTREAM
        },
        false
    ),   # S13SSL10
    (LK.ssl_is_tlsv13, Tuple{Ptr{Cvoid}}, false),   # S13SSL10
    (
        LK.Sfilter_read,
        Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}, Vector{UInt8}, Int, Int},
        false
    ),   # S13SSL10
    (
        LK.Sfilter_write,
        Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}, Vector{UInt8}, Int, Int},
        false
    ),   # S13SSL10
    (LK.pl_ssl_set_options, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int}, false),   # S13SSL9
    (LK.pl_ssl_property, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int}, false),   # S13SSL9
    (LK.get_ssl_method, Tuple{Int}, false),   # S13SSL9
    (
        LK.add_system_root_certificates,
        Tuple{
            LK.PL_global_data{LK.DefaultTerm},
            LK.PL_local_data{LK.DefaultTerm},
            LK.cacert_stack
        },
        false
    ),   # S13SSL9
    (
        LK.get_cacerts_roots_only,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}, Int},
        false
    ),   # S13SSL9
    (
        LK.get_cacerts,
        Tuple{LK.PL_global_data{LK.DefaultTerm}, LK.PL_local_data{LK.DefaultTerm}, Int},
        false
    ),   # S13SSL9
    (LK.get_crls, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int}, false),   # S13SSL9
    (
        LK.get_cert_key_pairs,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, LK.PL_SSL{LK.DefaultTerm}, Int},
        false
    ),   # S13SSL9
    (LK.pl_ssl_context, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int, Int, Int}, false),   # S13SSL9
    (LK.pl_ssl_close, Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}}, false),   # S13SSL9
    (
        LK.pl_ssl_control,
        Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}, Int, Base.RefValue{Int}},
        false
    ),   # S13SSL9
    (LK.Sfilter_close, Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}}, false),   # S13SSL9
    (
        LK.Sfilter_control,
        Tuple{LK.PL_SSL_INSTANCE{LK.DefaultTerm}, Int, Base.RefValue{Int}},
        false
    ),   # S13SSL9
    (
        LK.pl_ssl_negotiate,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int, Int, Int, Int},
        false
    ),   # S13SSL9
    (
        LK.ssl_copy_callback,
        Tuple{
            LK.PL_global_data{LK.DefaultTerm},
            LK.PL_SSL_CALLBACK{LK.DefaultTerm},
            LK.PL_SSL_CALLBACK{LK.DefaultTerm}
        },
        false
    ),   # S13SSL9
    (LK.pl_ssl_copy_context, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int}, false),   # S13SSL9
    (
        LK.pl_ssl_add_certificate_key,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int, Int},
        false
    ),   # S13SSL9
    (LK.pl_ssl_debug, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int}, false),   # S13SSL9
    (
        LK.add_key_string,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, String, Int, Vector{UInt8}},
        false
    ),   # S13SSL9
    (LK.pl_system_root_certificates, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int}, false),   # S13SSL9
    (
        LK.pl_verify_certificate,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int, Int},
        false
    ),   # S13SSL9
    (LK.get_ssl_stream, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int}, false),   # S13SSL9
    (LK.pl_ssl_peer_certificate, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int}, false),   # S13SSL9
    (
        LK.pl_ssl_peer_certificate_chain,
        Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int},
        false
    ),   # S13SSL9
    (LK.pl_ssl_session, Tuple{LK.PL_local_data{LK.DefaultTerm}, Int, Int}, false),   # S13SSL9
    # S13ARCH — library(archive) (packages/archive/archive4pl.jl)
    (LK.libarchive_open_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.libarchive_close_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.libarchive_read_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Ptr{UInt8}}}, false),
    (LK.libarchive_write_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Ptr{UInt8}, Csize_t}, false),
    (LK.libarchive_skip_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int64}, false),
    (LK.libarchive_seek_cb, Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int64, Cint}, false),
    (LK.archive_wstring, Tuple{Ptr{UInt32}}, false),
    (LK.Sfilter_read, Tuple{LK.unix_dummy, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_write, Tuple{LK.unix_dummy, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_close, Tuple{LK.unix_dummy}, false),
    # S13CPROC — library(process) (packages/clib/process.jl)
    (LK.p_stream, Tuple{}, false),
    (LK._env_name_length, Tuple{Vector{UInt8}}, false),
    (LK.already_in_env, Tuple{Vector{Vector{UInt8}}, Int, Vector{UInt8}}, false),
    (LK._process_environ, Tuple{}, false),
    (LK._waitpid, Tuple{Cint, Cint}, false),
    (LK.close_ok, Tuple{Cint}, false),
    (LK._chdir_errno, Tuple{Vector{UInt8}}, false),
    (LK.unregister_process, Tuple{Cint}, false),
    (LK.kill_all_processes, Tuple{Cint, Ptr{Cvoid}}, false),
    (LK._cstrings, Tuple{Vector{Vector{UInt8}}}, false),
    (LK._ttyname, Tuple{Cint}, false),
    (LK._reap_detached, Tuple{}, false),
    # S13CMEMF — the stream functions of a memory file
    (LK.Sfilter_read, Tuple{LK.clib_memfile, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_write, Tuple{LK.clib_memfile, Vector{UInt8}, Int, Int}, false),
    (LK.Sfilter_close, Tuple{LK.clib_memfile}, false),
    (LK.seek64_memfile, Tuple{LK.clib_memfile, Int64, Int}, false),
    # S13CSTRI — library(streaminfo) (packages/clib/streaminfo.jl)
    (LK.print_byte, Tuple{LK.IOSTREAM, Int}, false),
    (LK.print_buffer, Tuple{LK.IOSTREAM, LK.IOSTREAM, Int, Int}, false),
    # S13CSTRI — library(uuid) (packages/clib/uuid.jl)
    (LK._uuid_create, Tuple{}, false),
    (LK._uuid_export, Tuple{Ptr{Cvoid}, Cint, Int}, false),
    (LK.Sfilter_seek_slots, Tuple{LK.clib_memfile}, false),
    (LK.Sfilter_seek64, Tuple{LK.clib_memfile, Int64, Int}, false),
    # S13CSOCK — library(socket) (packages/clib/nonblockio.jl)
    (LK.allocSocket, Tuple{Cint, Cint}, false),
    (LK.freeSocket, Tuple{LK.plsocket}, false),
    (LK.nbio_set_symbol, Tuple{LK.plsocket, LK.atoms_t, LK.word}, false),
    (LK.acquire_socket_symbol, Tuple{LK.plsocket, LK.word}, false),
    (LK.closeSocket, Tuple{LK.plsocket}, false),
    (LK.nbio_setopt_stream, Tuple{LK.plsocket, LK.IOSTREAM, Bool}, false),
    (LK.nbio_get_flags, Tuple{LK.plsocket}, false),
    (LK.nbio_close_input, Tuple{LK.plsocket}, false),
    (LK.nbio_close_output, Tuple{LK.plsocket}, false),
    (LK.is_nbio_socket, Tuple{LK.plsocket}, false),
    (LK.nbio_domain, Tuple{LK.plsocket}, false),
    (LK._store_ip4!, Tuple{Vector{UInt8}, UInt32}, false),
    (LK._socket_id, Tuple{Vector{UInt8}}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_load)}, false),
    # LOADGAP1 — dlopen(3) and friends (src/pl-load.jl)
    (LK.PL_dlopen, Tuple{String, Int}, false),
    (LK.PL_dlerror, Tuple{}, false),
    (LK.PL_dlsym, Tuple{Ptr{Cvoid}, String}, false),
    (LK.PL_dlclose, Tuple{Ptr{Cvoid}}, false),
    # S13CCGI — library(cgi): the byte helpers of packages/clib/form.jl and cgi.jl
    (LK.isnumber, Tuple{Vector{UInt8}}, false),
    (LK._form_at, Tuple{Vector{UInt8}, Int}, false),
    (LK._form_strchr, Tuple{Vector{UInt8}, Int, UInt8}, false),
    (LK._form_starts, Tuple{Vector{UInt8}, Int, Vector{UInt8}}, false),
    (LK.dehex, Tuple{UInt8}, false),
    (LK.isalnum_c, Tuple{UInt8}, false),
    (LK.form_argument_decode, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.find_boundary, Tuple{Vector{UInt8}, Int, Int, Vector{UInt8}}, false),
    (
        LK.attribute_of_multipart_header,
        Tuple{Vector{UInt8}, Vector{UInt8}, Int, Int},
        false
    ),
    (LK.looking_at_blank_lines, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.next_line, Tuple{Vector{UInt8}, Int}, false)
)

# ZIP1-1 — the minizip hand port (src/minizip/ioapi.jl, src/minizip/unzip.jl): the IO layer and the reader's first part. One entry set per source type
# (`S`, handle `H`, the open function's argument `P`): the file and the memory source carry no term type, once; the stream source holds the local data
# (`ZStreamSource{LD}`), checked for every payload type.
# the 18 arguments after the archive as the callers in src/pl-zip.jl pass them, `E` the type of the extra field and of the comment
_zip_new_file_args(E) = Tuple{
    Vector{UInt8}, LK.zip_fileinfo, E, UInt, Nothing, UInt, E, Cint, Cint, Cint, Cint,
    Cint, Cint, Nothing, UInt, UInt, UInt, Cint
}

# zipOpenNewFileInZip4_64's 19 arguments (src/minizip/zip.jl), `Z` the archive type or `Nothing`
_zip_open_new_args(Z) = Tuple{
    Z,
    Union{Nothing, Vector{UInt8}},
    Union{Nothing, LK.zip_fileinfo},
    Union{Nothing, Vector{UInt8}},
    UInt,
    Union{Nothing, Vector{UInt8}},
    UInt,
    Union{Nothing, Vector{UInt8}},
    Cint,
    Cint,
    Cint,
    Cint,
    Cint,
    Cint,
    Union{Nothing, Vector{UInt8}},
    UInt,
    UInt,
    UInt,
    Cint
}
_manifest_minizip_for(S, H, P) = begin
    FF, U = LK.ZFilefunc64_32{H, S}, LK.unz64_s{H, S}
    Z = LK.zip64_internal{H, S}
    BV = Vector{UInt8}
    OB = Union{Nothing, Vector{UInt8}}
    OR = Union{Nothing, Base.RefValue{Cint}}
    OGC = Union{Nothing, Base.RefValue{Union{Nothing, Vector{UInt8}}}}
    (
        (LK.zio_open, Tuple{S, P, Int}, false),
        (LK.zio_read, Tuple{S, H, BV, UInt}, false),
        (LK.zio_write, Tuple{S, H, BV, UInt}, false),
        (LK.zio_tell, Tuple{S, H}, false),
        (LK.zio_seek, Tuple{S, H, UInt64, Int}, false),
        (LK.zio_close, Tuple{S, H}, false),
        (LK.zio_error, Tuple{S, H}, false),
        (LK.zio_has_clone, Tuple{S}, false),
        (LK.zio_clone, Tuple{S, H}, false),
        (LK.ZREAD64, Tuple{FF, H, BV, Int}, false),
        (LK.ZWRITE64, Tuple{FF, H, BV, Int}, false),
        (LK.ZCLOSE64, Tuple{FF, H}, false),
        (LK.ZERROR64, Tuple{FF, H}, false),
        (LK.ZCLONE64, Tuple{FF, H}, false),
        (LK.call_zopen64, Tuple{FF, P, Int}, false),
        (LK.call_zseek64, Tuple{FF, H, UInt64, Int}, false),
        (LK.call_ztell64, Tuple{FF, H}, false),
        (LK.ZOPEN64, Tuple{FF, P, Int}, false),
        (LK.ZTELL64, Tuple{FF, H}, false),
        (LK.ZSEEK64, Tuple{FF, H, Int, Int}, false),
        (LK.unz64local_getShort, Tuple{FF, H}, false),
        (LK.unz64local_getLong, Tuple{FF, H}, false),
        (LK.unz64local_getLong64, Tuple{FF, H}, false),
        (LK.unz64local_SearchCentralDir, Tuple{FF, H}, false),
        (LK.unz64local_SearchCentralDir64, Tuple{FF, H}, false),
        (LK.unzOpenInternal, Tuple{P, FF, Cint}, false),
        (LK.unzOpen2_64, Tuple{P, S}, false),
        (LK._unz64_copy, Tuple{U}, false),
        (LK.unzClone, Tuple{U}, false),
        (LK.unzClose, Tuple{U}, false),
        (LK.unzGoToFirstFile, Tuple{U}, false),
        (
            LK.unz64local_GetCurrentFileInfoInternal,
            Tuple{
                U,
                LK.unz_file_info64,
                LK.unz_file_info64_internal,
                OB,
                UInt,
                OB,
                UInt,
                OB,
                UInt
            },
            false
        ),
        (
            LK.unzGetCurrentFileInfo64,
            Tuple{U, LK.unz_file_info64, OB, UInt, OB, UInt, OB, UInt},
            false
        ),
        (
            LK.unzGetCurrentFileInfo64,
            Tuple{U, Nothing, BV, UInt, Nothing, UInt, Nothing, UInt},
            false
        ),
        (LK.unzGoToNextFile, Tuple{U}, false),
        (LK.unzLocateFile, Tuple{U, BV, Int}, false),
        (LK.unzCloseCurrentFile, Tuple{U}, false),
        (LK.unz64local_CheckCurrentFileCoherencyHeader, Tuple{U}, false),
        (LK.unzOpenCurrentFile3, Tuple{U, OR, OR, Cint, OB}, false),
        (LK.unzOpenCurrentFile, Tuple{U}, false),
        (LK.unzReadCurrentFile, Tuple{U, BV, UInt}, false),
        (LK.unzGetOffset64, Tuple{U}, false),
        (LK.unzSetOffset64, Tuple{U, UInt64}, false),
        (LK.zip64local_putValue, Tuple{FF, H, UInt64, Int}, false),
        (LK.zipOpen3, Tuple{P, Cint, OGC, FF}, false),
        (LK.zipOpen2_64, Tuple{P, Cint, OGC, S}, false),
        (LK.Write_LocalFileHeader, Tuple{Z, BV, UInt, OB}, false),
        (LK.zipOpenNewFileInZip4_64, _zip_open_new_args(Z), false),
        (LK.zip64FlushWriteBuffer, Tuple{Z}, false),
        (LK.zipWriteInFileInZip, Tuple{Z, BV, UInt}, false),
        (LK.zipCloseFileInZipRaw64, Tuple{Z, UInt64, UInt}, false),
        (LK.zipCloseFileInZipRaw, Tuple{Z, UInt, UInt}, false),
        (LK.zipCloseFileInZip, Tuple{Z}, false),
        (LK.Write_Zip64EndOfCentralDirectoryLocator, Tuple{Z, UInt64}, false),
        (LK.Write_Zip64EndOfCentralDirectoryRecord, Tuple{Z, UInt, UInt64}, false),
        (LK.Write_EndOfCentralDirectoryRecord, Tuple{Z, UInt, UInt64}, false),
        (LK.Write_GlobalComment, Tuple{Z, OB}, false),
        (LK.zipClose, Tuple{Z, OB}, false)
    )
end
_manifest_minizip(T) =
    _manifest_minizip_for(LK.ZStreamSource{LK.PL_local_data{T}}, LK.IOSTREAM, LK.IOSTREAM)
_manifest_minizip_plain() = (
    _manifest_minizip_for(LK.ZFileSource, LK.IOSTREAM, String)...,
    _manifest_minizip_for(LK.ZMemSource, LK.ZMemStream, LK.ZMemStream)...,
    (LK.zlib_crc32, Tuple{UInt, Ptr{UInt8}, UInt32}, false),
    (LK.zip64local_putValue_inmemory, Tuple{Vector{UInt8}, Int, UInt64, Int}, false),
    (LK.zip64local_TmzDateToDosDate, Tuple{LK.tm_zip}, false),
    (LK.allocate_new_datablock, Tuple{}, false),
    (LK.init_linkedlist, Tuple{LK.linkedlist_data}, false),
    (LK.add_data_in_datablock, Tuple{LK.linkedlist_data, Vector{UInt8}, UInt}, false),
    (LK.add_data_in_datablock, Tuple{Nothing, Vector{UInt8}, UInt}, false),
    (LK.zipOpenNewFileInZip4_64, _zip_open_new_args(Nothing), false),
    (LK.zipWriteInFileInZip, Tuple{Nothing, Vector{UInt8}, UInt}, false),
    (LK.zipCloseFileInZipRaw64, Tuple{Nothing, UInt64, UInt}, false),
    (LK.zipCloseFileInZipRaw, Tuple{Nothing, UInt, UInt}, false),
    (LK.zipCloseFileInZip, Tuple{Nothing}, false),
    (LK.free_linkedlist, Tuple{LK.linkedlist_data}, false),
    (LK.zipClose, Tuple{Nothing, Union{Nothing, Vector{UInt8}}}, false),
    (LK.unzClone, Tuple{Nothing}, false),
    (LK.unzClose, Tuple{Nothing}, false),
    (LK.unzGoToFirstFile, Tuple{Nothing}, false),
    (LK.unzGoToNextFile, Tuple{Nothing}, false),
    (LK.unzCloseCurrentFile, Tuple{Nothing}, false),
    (LK.unzOpenCurrentFile, Tuple{Nothing}, false),
    (LK.unzReadCurrentFile, Tuple{Nothing, Vector{UInt8}, UInt}, false),
    (LK.unzGetOffset64, Tuple{Nothing}, false),
    (LK.unzSetOffset64, Tuple{Nothing, UInt64}, false),
    (LK.unzOpenCurrentFile3, Tuple{Nothing, Nothing, Nothing, Cint, Nothing}, false),
    (LK.unzLocateFile, Tuple{Nothing, Vector{UInt8}, Int}, false),
    (
        LK.unzGetCurrentFileInfo64,
        Tuple{
            Nothing,
            Nothing,
            Nothing,
            UInt,
            Nothing,
            UInt,
            Nothing,
            UInt
        },
        false
    ),
    (LK.unz64local_DosDateToTmuDate, Tuple{UInt, LK.tm_unz}, false),
    (LK.strcmpcasenosensitive_internal, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.unzStringFileNameCompare, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false)
)

# ZLIB1 — the libz carrier binding of packages/zlib (src/zlib4pl.jl): plain functions on pointers and integers, no term type, checked once.
_manifest_zlib_plain() = (
    # ZLIB1 piece Z1 — the typed ccall wrappers of libz (Zlib_jll, D-1002) and the z_stream/gz_header records (src/zlib4pl.jl); no allocation claim
    (LK.z_stream_alloc, Tuple{}, false),
    (LK.z_stream_free, Tuple{Ptr{Cvoid}}, false),
    (LK.gz_header_alloc, Tuple{}, false),
    (LK.gz_header_free, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_next_in, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_set_next_in!, Tuple{Ptr{Cvoid}, Ptr{UInt8}}, false),
    (LK.z_stream_avail_in, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_set_avail_in!, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.z_stream_total_in, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_next_out, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_set_next_out!, Tuple{Ptr{Cvoid}, Ptr{UInt8}}, false),
    (LK.z_stream_avail_out, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_set_avail_out!, Tuple{Ptr{Cvoid}, UInt32}, false),
    (LK.z_stream_total_out, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_adler, Tuple{Ptr{Cvoid}}, false),
    (LK.z_stream_msg, Tuple{Ptr{Cvoid}}, false),
    (LK.gz_header_done, Tuple{Ptr{Cvoid}}, false),
    (LK.gz_header_os, Tuple{Ptr{Cvoid}}, false),
    (LK.gz_header_xflags, Tuple{Ptr{Cvoid}}, false),
    (LK.gz_header_time, Tuple{Ptr{Cvoid}}, false),
    (LK.zlib_version, Tuple{}, false),
    (LK.zlib_inflate_init!, Tuple{Ptr{Cvoid}}, false),
    (LK.zlib_inflate_init2!, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK.zlib_inflate_get_header!, Tuple{Ptr{Cvoid}, Ptr{Cvoid}}, false),
    (LK.zlib_inflate!, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK.zlib_inflate_end!, Tuple{Ptr{Cvoid}}, false),
    (LK.zlib_deflate_init!, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK.zlib_deflate_init2!, Tuple{Ptr{Cvoid}, Cint, Cint, Cint, Cint, Cint}, false),
    (LK.zlib_deflate!, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK.zlib_deflate_end!, Tuple{Ptr{Cvoid}}, false)
)
# FLI3 — the API stubs of pl-fli.c, pieces S1 and S2 (src/pl-fli.jl): the validating forms a foreign caller reaches, per term type
_manifest_fli3(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.PL_free_term_ref_api, Tuple{LD, Int}, false),
        (LK.PL_reset_term_refs_api, Tuple{LD, Int}, false),
        (LK.PL_copy_term_ref_api, Tuple{LD, Int}, false),
        (LK.PL_new_functor_sz_api, Tuple{LD, T, Int}, false),
        (LK.PL_cons_functor_api, Tuple{LD, Int, LK.word}, false),
        (LK.PL_cons_functor_api, Tuple{LD, Int, LK.word, Int}, false),
        (LK.PL_cons_functor_api, Tuple{LD, Int, LK.word, Int, Int}, false),
        (LK.PL_cons_list_api, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_get_bool_api, Tuple{LD, Int}, false),
        (LK.PL_get_stdbool_api, Tuple{LD, Int}, false),
        (LK.PL_get_atom_api, Tuple{LD, Int}, false),
        (LK.PL_get_integer_api, Tuple{LD, Int}, false),
        (LK.PL_get_long_api, Tuple{LD, Int}, false),
        (LK.PL_get_int64_api, Tuple{LD, Int}, false),
        (LK.PL_get_uint64_ex_api, Tuple{LD, Int}, false),
        (LK.PL_get_intptr_api, Tuple{LD, Int}, false),
        (LK.PL_get_pointer_api, Tuple{LD, Int}, false),
        (LK.PL_get_name_arity_sz_api, Tuple{LD, Int}, false)
    )
end

# FLI5 — the API stubs of pl-fli.c, piece S3 and PL_is_list (src/pl-fli.jl): the validating forms a foreign caller reaches, per term type
_manifest_fli4(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.PL_get_functor_api, Tuple{LD, Int}, false),
        (LK.PL_get_attr_api, Tuple{LD, Int, Int}, false),
        (LK.PL_get_list_api, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_get_nil_api, Tuple{LD, Int}, false),
        (LK.PL_is_variable_api, Tuple{LD, Int}, false),
        (LK.PL_is_atom_api, Tuple{LD, Int}, false),
        (LK.PL_is_attvar_api, Tuple{LD, Int}, false),
        (LK.PL_is_list_api, Tuple{LD, Int}, false)
    )
end

# FLI6 — the API stubs of pl-fli.c, the rest of piece S4 and PL_put_term of S5 (src/pl-fli.jl), per term type
_manifest_fli5(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.PL_is_functor_api, Tuple{LD, Int, LK.word}, false),
        (LK.PL_is_atomic_api, Tuple{LD, Int}, false),
        (LK.PL_is_number_api, Tuple{LD, Int}, false),
        (LK.PL_put_variable_api, Tuple{LD, Int}, false),
        (LK.PL_put_atom_api, Tuple{LD, Int, LK.word}, false),
        (LK.PL_put_int64_api, Tuple{LD, Int, Int}, false),
        (LK.PL_put_integer_api, Tuple{LD, Int, Int}, false),
        (LK.PL_put_term_api, Tuple{LD, Int, Int}, false),
        # S13DIVFLI — the last sixteen stubs, in the C's order
        (LK.PL_unify_atom_api, Tuple{LD, Int, T}, false),
        (LK.PL_unify_functor_api, Tuple{LD, Int, T, Int}, false),
        (LK.PL_unify_integer_api, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_int64_api, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_pointer_api, Tuple{LD, Int, Int}, false),
        (LK.PL_unify_float_api, Tuple{LD, Int, Float64}, false),
        (LK.PL_unify_bool_api, Tuple{LD, Int, Bool}, false),
        (LK.PL_unify_arg_api, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_unify_list_api, Tuple{LD, Int, Int, Int}, false),
        (LK.PL_unify_nil_api, Tuple{LD, Int}, false),
        (LK.PL_unify_termv_api, Tuple{LK.PL_global_data{T}, LD, Int, Vector{Any}}, false),
        (LK.PL_unify_term_api, Tuple{LK.PL_global_data{T}, LD, Int, Int, Int}, false),
        (LK.PL_unify_atomic_api, Tuple{LD, Int, T}, false),
        (LK.PL_get_blob_api, Tuple{LD, Int}, false),
        (LK.PL_unify_api, Tuple{LD, Int, Int}, false),
        (LK.PL_strip_module_api, Tuple{LK.PL_global_data{T}, LD, Int, Int, Int}, false)
    )
end

# LB2b — locating files: os/pl-files.c, os/pl-glob.c and the file-name helpers of os/pl-os.c
# (src/os/pl-files.jl, src/os/pl-glob.jl, src/os/pl-os.jl). The methods that take the local data (`ld`) are
# checked for every payload type; the ones on plain strings, integers and byte vectors once, below.
_manifest_lb2b(T) = begin
    LD = LK.PL_local_data{T}
    GD = LK.PL_global_data{T}
    (
        [
            (f, Tuple{LD, Int, Int, LK.foreign_context{T}}, false) for f in (
                LK.pl_time_file2_va, LK.pl_size_file2_va, LK.pl_access_file2_va,
                LK.pl_read_link3_va, LK.pl_exists_file1_va, LK.pl_exists_directory1_va,
                LK.pl_is_absolute_file_name1_va, LK.pl_same_file2_va,
                LK.pl_file_base_name2_va, LK.pl_file_directory_name2_va,
                LK.pl_tmp_file2_va,
                LK.pl_tmp_file_stream4_va, LK.pl_delete_directory1_va,
                LK.pl_make_directory1_va, LK.pl_rename_file2_va,
                LK.pl_absolute_file_name2_va, LK.pl_cwd1_va, LK.pl_chdir1_va,
                LK.pl_file_name_extension3_va, LK.pl_prolog_to_os_filename2_va,
                LK.pl_mark_executable1_va, LK.pl_my_file1_va, LK.pl_wildcard_match2_va,
                LK.pl_wildcard_match3_va, LK.pl_expand_file_name2_va,
                LK.pl_directory_files2_va
            )
        ]...,
        (LK.DeRefLink, Tuple{LD, String}, false),
        (LK.SameFile, Tuple{LD, String, String}, false),
        (LK.MarkExecutable, Tuple{LD, String}, false),
        (
            LK.call_iri_hook,
            Tuple{LK.PL_global_data{T}, LD, Int, Int, Int, T, Int},
            false
        ),
        (LK.iri_hook_va, Tuple{LD, String, Int, Int, T, Int}, false),
        (LK.iri_hook, Tuple{LD, String, Int, Int}, false),
        (LK.iri_hook, Tuple{LD, String, Int}, false),
        (LK.iri_hook, Tuple{LD, String, Int, Int, T}, false),
        (LK.iri_hook, Tuple{LD, String, Int, Int, T, Int}, false),
        # W12-TMPFILES: the registry of the temporary names (pl-os.c)
        (LK.tmp_dir, Tuple{LD}, false), (LK.verify_tmp_dir, Tuple{LD, String}, false),
        (LK.TemporaryFile, Tuple{LD, String, String, Bool}, false),
        (LK.DeleteTemporaryFile, Tuple{LK.PL_global_data{T}, String}, false),
        (LK.RemoveTemporaryFiles, Tuple{LK.PL_global_data{T}}, false),
        (LK.has_extension, Tuple{LD, String, String}, false),
        (LK.name_too_long, Tuple{LD}, false),
        (LK.setGITVersion, Tuple{LK.PL_global_data{T}}, false),
        (LK._unify_atom_chars, Tuple{LD, Int, String}, false),
        (LK._is_atom_named, Tuple{T, Type{T}, Symbol}, false),
        (LK.canonicalisePath, Tuple{LD, String}, false),
        # LEFTROWS7: pl-os.c canonical directory cache (`dir_key`, `_stat_id` name no term type: listed once in the main tuple)
        (LK.lookupCanonicalDir, Tuple{GD, String}, false),
        (LK.lookupCanonicalDirFromId, Tuple{GD, UInt, UInt}, false),
        (LK.createCanonicalDir, Tuple{GD, String, String, UInt, UInt}, false),
        (LK.deleteCanonicalDir, Tuple{GD, LK.canonical_dir}, false),
        (LK.cleanupExpand!, Tuple{GD}, false),
        (LK.verify_entry, Tuple{GD, LK.canonical_dir}, false),
        (LK.canonicaliseDir_sync, Tuple{GD, String}, false),
        (LK.canonicaliseDir, Tuple{GD, String}, false),
        (LK.initExpand!, Tuple{GD}, false),
        (LK.takeWord, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK.expandVars, Tuple{LD, String}, false),
        (LK.AbsoluteFile, Tuple{LD, String}, false),
        (LK.PL_changed_cwd, Tuple{LD}, false),
        (LK.cwd_unlocked, Tuple{LD}, false),
        (LK.PL_cwd, Tuple{LD}, false),
        (LK.is_cwd, Tuple{LD, String}, false), (LK.ChDir, Tuple{LD, String}, false),
        (LK.compile_pattern, Tuple{LD, Vector{Int}, Vector{Int}, Int, Int, Int}, false),
        (LK._my_home, Tuple{GD}, false), (LK._user_home, Tuple{GD, String, Int}, false),
        (LK.ar_cputime, Tuple{LD, LK.number}, false),
        (LK.CpuTime, Tuple{LD, Int}, false),
        (LK.WallTime, Tuple{LD}, false),
        (LK.compilePattern, Tuple{LD, Vector{Int}, Int}, false),
        (LK.wildcard_match, Tuple{LD, Int, Int, Nothing}, false),
        (LK.wildcard_match, Tuple{LD, Int, Int, Int}, false),
        (LK.expand, Tuple{LD, String}, false),
        (LK.compareBagEntries, Tuple{LD, String, String}, false),
        (LK.sort_expand, Tuple{LD, Vector{String}}, false)
    )
end

# the same, on plain values: one entry each
const _MANIFEST_LB2B_FREE = (
    (LK._passwd_dir_offset, Tuple{Bool, Bool, Int}, false),
    (LK._getpwnam_dir, Tuple{String, Int}, false),
    (LK.file_name_is_iri, Tuple{String}, false), (LK.statfunc, Tuple{String}, false),
    (LK.LastModifiedFile, Tuple{String}, false), (LK.SizeFile, Tuple{String}, false),
    (LK.access_mode, Tuple{Int}, false), (LK.AccessFile, Tuple{String, Int}, false),
    (LK.free_tmp_name, Tuple{String}, false), (LK._os_file_name, Tuple{String}, false),
    # OS2 — pl-os.c: isNetBIOSChar, isDriveRelativePath, free_tmp_symbol, matchName (src/os/pl-os.jl)
    (LK.isNetBIOSChar, Tuple{Int}, false), (LK.isDriveRelativePath, Tuple{String}, false),
    (LK.free_tmp_symbol, Tuple{String}, false),
    (LK.matchName, Tuple{String, String}, false),
    (LK.AccessDirectory, Tuple{String, Int}, false), (LK.ExistsFile, Tuple{String}, false),
    (LK.ExistsDirectory, Tuple{String}, false), (LK.ReadLink, Tuple{String}, false),
    (LK.DeRefLink1, Tuple{String}, false), (LK._ascii_lower, Tuple{Vector{UInt8}}, false),
    (LK._ascii_lower, Tuple{String}, false), (LK.RenameFile, Tuple{String, String}, false),
    (LK._umask, Tuple{Int}, false), (LK._rmdir, Tuple{String}, false),
    (LK._mkdir, Tuple{String, Int}, false), (LK.PrologPath, Tuple{String}, false),
    (LK.OsPath, Tuple{String}, false), (LK.IsAbsolutePath, Tuple{String}, false),
    (LK._cfn_at, Tuple{Vector{UInt8}, Int}, false),
    (LK.canonicaliseFileName, Tuple{String}, false),
    (LK.utf8_path_lwr, Tuple{String}, false),
    (LK.BaseName, Tuple{String}, false), (LK.DirName, Tuple{String}, false),
    (LK._glob_codes, Tuple{String}, false), (LK._glob_at, Tuple{Vector{Int}, Int}, false),
    (LK._glob_lower, Tuple{Int}, false),
    (LK._glob_ubyte, Tuple{Vector{UInt8}, Int}, false),
    (LK._fname_at, Tuple{Base.CodeUnits{UInt8, String}, Int, Int}, false),
    (LK.match_pattern, Tuple{Vector{Int}, Int, Vector{Int}, Int, Int}, false),
    (LK.matchPattern, Tuple{Vector{Int}, Vector{Int}, Int}, false),
    (LK._glob_isspecial, Tuple{UInt8}, false),
    (LK.un_escape, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.utf8_exists_file, Tuple{String}, false),
    (LK.utf8casecmp, Tuple{String, String}, false),
    # NEXT3: the helpers of pl-glob.c's `expand` and `compile_pattern`
    (LK.initPattern, Tuple{}, false), (LK.discardPattern, Tuple{Vector{Int}}, false),
    (LK.utf8_peek, Tuple{Vector{Int}, Int, Int}, false),
    (LK.mb_add_path, Tuple{String, LK.glob_info}, false),
    (LK.utf8_add_path, Tuple{String, LK.glob_info}, false),
    (LK.expand_str, Tuple{LK.glob_info, Int}, false),
    (LK.expand_entry, Tuple{LK.glob_info, Int}, false),
    (LK.free_expand_info, Tuple{LK.glob_info}, false),
    (LK.utf8_opendir, Tuple{String}, false), (LK._readdir_names, Tuple{String}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_glob)}, false)
)

# LB7 — the command line and the start-up of pl-init.c, and pl-prims.c's `$cmd_option_val/2` and `$cmd_option_set/2`
# (src/pl-init.jl, src/pl-prims.jl; `_stream_or_alias_term` is pl-read.c's unify_location helper, src/pl-read.jl). The methods
# that take the databases are checked for every payload type; the ones on strings and the options structs once, below.
_manifest_lb7(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.memarea_limit, Tuple{LD, String}, false),
        (
            LK.parseCommandLineOptions,
            Tuple{GD, LD, LK.pl_options_t, LK.pl_cmdline_t, Vector{String}},
            false
        ),
        (
            LK._parse_long_option!,
            Tuple{GD, LD, LK.pl_options_t, LK.pl_cmdline_t, String},
            false
        ),
        (LK.usage, Tuple{LD}, false),
        (LK.version, Tuple{LD}, false),                 # CLBINIT
        (LK.arch, Tuple{LD}, false),                    # CLBINIT
        (LK.giveVersionInfo, Tuple{LD, String}, false),
        (LK.warn_bad_home, Tuple{LD, String, String, Int}, false),
        (LK.findHomeFromExecutable, Tuple{LD, Union{Nothing, String}}, false),
        (LK.findRelHome, Tuple{LD, Union{Nothing, String}, String}, false),     # LEFTROWS16
        (LK.loadStateOptions, Tuple{GD, LD, LK.IOSTREAM}, false),               # LEFTROWS16
        (LK.PL_set_resource_db_mem, Tuple{LD, Vector{UInt8}, Int}, false),      # LEFTROWS16
        (LK.PL_winitialise!, Tuple{GD, LD, Vector{Vector{Int32}}}, false),
        (LK.pl_run_state1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_usage0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.apply_options_to_flags!, Tuple{GD, LD}, false),
        (LK.PL_initialise_tail!, Tuple{GD, LD}, false),
        (LK.PL_is_initialised, Tuple{GD}, false),                       # INIT2
        (LK.PL_initialise!, Tuple{GD, LD, Vector{String}}, false),
        (LK.PL_initialise!, Tuple{Type{T}, Vector{String}}, false),
        # INIT2: the class-A helpers of pl-init.c that take the databases
        (LK.cleanupPaths!, Tuple{GD}, false),
        (LK.initDefaults!, Tuple{GD, LD}, false),
        (LK.setupGNUEmacsInferiorMode, Tuple{GD, LD}, false),
        (LK.run_on_halt!, Tuple{LD, Vector{LK.OnHalt}, Int}, false),
        (LK.PL_on_halt, Tuple{GD, Ptr{Cvoid}, Ptr{Cvoid}}, false),             # INIT3
        (LK.PL_exit_hook, Tuple{GD, Ptr{Cvoid}, Ptr{Cvoid}}, false),            # INIT3
        (LK.abort_sig, Tuple{GD, Int}, false),
        (LK.set_cleanup_timeout, Tuple{GD, Int}, false),
        # INIT2b: the error family of pl-init.c, fatalNoResources, setEarlyDefines
        (LK.printCrashContext, Tuple{GD, LD, String}, false),
        (LK.vfatalError, Tuple{GD, LD, String}, false),
        (LK.vsysError, Tuple{GD, LD, String, String}, false),
        (LK.sysError, Tuple{GD, LD, String}, false),
        (LK.fatalError, Tuple{GD, LD, String}, false),
        (LK.fatalError, Tuple{LD, String}, false),             # S13FATAL1
        (LK.sysError, Tuple{LD, String}, false),               # S13FATAL2
        (LK.PL_api_error, Tuple{LD, String}, false),           # S13FATAL2
        (LK.sysError, Tuple{GD, String}, false),               # S13FATAL2
        (LK.fatalError_noreturn, Tuple{LD, String}, false),    # S13FATAL3: always throws
        (LK.sysError_noreturn, Tuple{LD, String}, false),      # S13FATAL3: always throws
        (LK.PL_api_error_noreturn, Tuple{LD, String}, false),  # S13FATAL3: always throws
        (LK._gc_marked_twice, Tuple{LD, Int, LK.word}, false), # S13FATAL2
        (LK.PL_system_error, Tuple{GD, LD, String}, false),
        (LK.PL_api_error, Tuple{GD, LD, String}, false),
        (LK.fatalNoResources, Tuple{GD, LD}, false),
        (LK.setEarlyDefines, Tuple{GD, LD, Vector{String}}, false),
        (LK._set_early_define, Tuple{LD, String, String}, false),
        (LK._init_Serror!, Tuple{LD, String}, false),
        (LK.findHomeFromExecutable, Tuple{LD, String}, false),
        (LK._optdef_get, Tuple{GD, Symbol}, false),
        (LK.pl_cmd_option_val2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.set_pl_option, Tuple{GD, LD, String, String}, false),
        (LK.pl_cmd_option_set2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK._stream_or_alias_term, Tuple{LD, LK.IOSTREAM}, false)
    )
end

# GMPGAP1 (pl-gmp.c: the number system's once-flag and the byte form of a record's numbers). `get_mpz_from_code` and `get_mpq_from_code`
# are the GMP1 text (cells of the code, rows below); the literal-index form GMPGAP1 wrote was dropped in S15 (one definition per C
# name). The initGMP!/cleanupGMP! rows name a term type; the byte-form functions (the RECB4 rows of
# `addMPZToBuffer` .. `loadMPQFromCharp` are listed with wip/recb d780054d8; they are repeated here only because this lane carries
# the same text of src/pl-gmp.jl, DROP the ten rows below marked RECB4 when both land) and the two skips name none.
_manifest_gmpgap1(::Type{T}) where {T} = (
    (LK.initGMP!, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}}, false),      # GMPLIC1
    (LK.cleanupGMP!, Tuple{LK.PL_global_data{T}}, false)                         # GMP2
)
# INIT5 — the signal handlers of pl-setup.c (src/pl-setup.jl): the handlers take the databases, the table functions the
# handler table (so every payload type); `is_fatal_signal` is independent of it, below.
_manifest_init5(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.abort_handler, Tuple{LD, Int}, false),
        (LK.halt_handler, Tuple{GD, LD, Int}, false),
        (LK.hupHandler, Tuple{GD, LD, Int}, false),
        (LK.terminate_handler, Tuple{GD, LD, Int}, false),
        (LK.cgc_handler, Tuple{GD, LD, Int}, false),
        (LK.terminate_on_signal!, Tuple{Vector{LK.sig_handler{T}}, Int}, false),
        (LK.initTerminationSignals!, Tuple{Vector{LK.sig_handler{T}}}, false),
        (LK.cleanupSignals!, Tuple{Vector{LK.sig_handler{T}}}, false)
    )
end

const _MANIFEST_INIT5_FREE = ((LK.is_fatal_signal, Tuple{Int}, false),)

# INIT7 — the licenses of pl-fli.c (src/pl-fli.jl): the pre-registered licenses live in the database, `PL_license` and
# `registerForeignLicenses` take both.
_manifest_init7(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.PL_license, Tuple{GD, LD, String, String}, false),
        (LK.registerForeignLicenses, Tuple{GD, LD}, false)
    )
end

# INIT12 — the functions of pl-os.c that take the databases (src/os/pl-os.jl) and the home search of pl-init.c (src/pl-init.jl):
# `searchHome`/`findHome`/`initPaths` have a keyword `plhome`, so each has the positional row and the two keyword rows.
_manifest_init12(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.clock_jitter, Tuple{LD, Float64}, false),
        (LK.initOs, Tuple{GD, LD}, false),
        (LK.print_abi_version, Tuple{LD, String}, false),
        (LK.giveVersionInfo, Tuple{LD, String, String}, false),
        (LK.searchHome, Tuple{GD, LD, String, Bool, String}, false),
        (LK.searchHome, Tuple{GD, LD, Nothing, Bool, String}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{Nothing}}, typeof(LK.searchHome), GD, LD,
                String, Bool, String
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{String}}, typeof(LK.searchHome), GD, LD,
                String, Bool, String
            },
            false
        ),
        (LK.findHome, Tuple{GD, LD, String, Vector{String}, String}, false),
        (LK.findHome, Tuple{GD, LD, Nothing, Vector{String}, String}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{Nothing}}, typeof(LK.findHome), GD, LD,
                String, Vector{String}, String
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{String}}, typeof(LK.findHome), GD, LD,
                String, Vector{String}, String
            },
            false
        ),
        (LK.initPaths, Tuple{GD, LD, Vector{String}, String}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{Nothing}}, typeof(LK.initPaths), GD, LD,
                Vector{String}, String
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:plhome,), Tuple{String}}, typeof(LK.initPaths), GD, LD,
                Vector{String}, String
            },
            false
        )
    )
end

const _MANIFEST_INIT12_FREE = (
    (LK.Getenv, Tuple{String}, false),
    (LK.Getenv, Tuple{String, Int}, false),
    (LK.okToExec, Tuple{String}, false),
    (LK.Which, Tuple{String}, false),
    (LK.findExecutable, Tuple{Union{Nothing, String}}, false),
    (LK.findExecutable, Tuple{String}, false),
    (LK.initEnviron, Tuple{}, false),
    (LK.clean_tmp_dir, Tuple{}, false),
    (LK.abi_version, Tuple{Int, Int}, false),
    (LK.abi_version, Tuple{}, false)
)

# INIT16 — the generator and `cleanupOs` of pl-os.c (src/os/pl-os.jl); the canonical-directory table is LEFTROWS7's.
_manifest_init16(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.cleanupOs, Tuple{LD}, false),
        (LK._PL_Random, Tuple{LD}, false)
    )
end

const _MANIFEST_INIT16_FREE = (
    (LK.setRandom, Tuple{UInt32}, false),
    (LK.setRandom, Tuple{Nothing}, false)
)

# INIT17 — the terminal functions of pl-os.c (src/os/pl-os.jl).
_manifest_init17(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.ResetTty, Tuple{LD, LK.IOSTREAM}, false),
        (LK.SetTtyState, Tuple{GD, LD, LK.TtyGlobals, Int, LK.Termios}, false),
        (LK.PushTty, Tuple{GD, LD, LK.IOSTREAM, LK.ttybuf, Int}, false),
        (LK.PopTty, Tuple{GD, LD, LK.IOSTREAM, LK.ttybuf, Bool}, false)
    )
end

const _MANIFEST_INIT17_FREE = (
    (LK.GetTtyState, Tuple{Int, Base.RefValue{LK.Termios}}, false),
    (LK.adopt_ctty, Tuple{}, false),
    (LK.dup_cloexec, Tuple{Int}, false),
    (LK.save_ctty, Tuple{NTuple{3, Int}}, false),
    (LK.close_ctty, Tuple{Vector{LK.ctty_state}}, false),
    (LK.restore_ctty, Tuple{Vector{LK.ctty_state}}, false)
)

# INIT3 (third round) — `setTraditional!` and `openResourceDB` of pl-init.c (src/pl-init.jl).
_manifest_init3c(T) = begin
    GD = LK.PL_global_data{T}
    LD = LK.PL_local_data{T}
    (
        (LK.setTraditional!, Tuple{GD}, false),
        (LK.openResourceDB, Tuple{GD, LD, String, Bool}, false),
        (
            LK.openResourceDB,
            Tuple{GD, LD, String, Bool, typeof(LK.zip_open_archive)},
            false
        )
    )
end

# SETUP1 — `initPrologLocalData!`, `alert_handler` and `freePrologLocalData!` of pl-setup.c (src/pl-setup.jl).
_manifest_setup1(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.initPrologLocalData!, Tuple{LD}, false),
        (LK.alert_handler, Tuple{Vector{LK.sig_handler{T}}, Int}, false),
        (LK.freePrologLocalData!, Tuple{LD}, false)
    )
end

# SMALL1 — `$check_stacks/1` (src/pl-gc.jl), `globalIndirectFromCode` (src/pl-alloc.jl), `set_system_IO/3` and its helpers (src/os/pl-file.jl).
_manifest_small1(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.pl_dcheck_stacks1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_set_system_IO3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK._set_system_IO, Tuple{LD, Int, Int, Int, typeof(LK._c_dup2)}, false),
        (
            LK._set_system_fds,
            Tuple{
                LD, LK.IOSTREAM, LK.IOSTREAM, LK.IOSTREAM, Int, Int, Int,
                typeof(LK._c_dup2)
            },
            false
        ),
        (LK.sys_io_stream, Tuple{LD, LK.IOSTREAM, Bool, Int}, false),
        (LK._sys_fileno, Tuple{LD, LK.IOSTREAM}, false),
        (LK._is_Soutput, Tuple{LD, LK.IOSTREAM}, false),
        (LK._is_Serror, Tuple{LD, LK.IOSTREAM}, false)
    )
end

# INIT18 — the signal mask and `set_sighandler` of pl-setup.c (src/pl-setup.jl): no term in any signature.
const _MANIFEST_INIT18_FREE = (
    (LK.set_sighandler, Tuple{Int, Ptr{Cvoid}}, false),
    (LK.allSignalMask, Tuple{Base.RefValue{LK.SigSet}}, false),
    (LK.listBlocked, Tuple{IOBuffer}, false),
    (LK.blockSignals, Tuple{Nothing}, false),
    (LK.blockSignals, Tuple{Base.RefValue{LK.SigSet}}, false),
    (LK.unblockSignals, Tuple{Nothing}, false),
    (LK.unblockSignals, Tuple{Base.RefValue{LK.SigSet}}, false),
    (LK.unblockSignal, Tuple{Int}, false),
    (LK.blockSignal, Tuple{Int}, false),
    (LK.resetSignalMask, Tuple{}, false)
)

# the same, on strings and the options structs: one entry each
const _MANIFEST_LB7_FREE = (
    (LK.optcmp, Tuple{String, String}, false),
    (LK.is_longopt, Tuple{String, String}, false),
    (LK.skip_wsep, Tuple{String}, false),
    (LK.is_bool_opt, Tuple{String, String}, false),
    (LK.on_error_style, Tuple{String}, false),
    (LK.is_early_define, Tuple{String}, false),
    (LK.find_define, Tuple{String, Vector{String}}, false),
    # SURGE-S3: the class-A helpers of pl-init.c
    (LK.find_longopt, Tuple{String, Vector{String}}, false),
    (LK.is_boot_session, Tuple{Vector{String}}, false),
    (LK.remove_trailing_whitespace, Tuple{String}, false),
    (LK.match_abi_version, Tuple{String, String}, false),
    (LK.is_hash_bang_file, Tuple{String}, false),
    (LK.is_hash_bang_file, Tuple{String, LK.PL_local_data{LK.DefaultTerm}}, false),
    (LK.getVarFromStream, Tuple{LK.IOSTREAM}, false),
    # INIT2: the class-A helpers of pl-init.c on strings and the records
    (LK._init_ctime, Tuple{}, false),                               # INIT2b
    (LK.register_halt, Tuple{Vector{LK.OnHalt}, Ptr{Cvoid}, Ptr{Cvoid}}, false),    # INIT3
    (LK.findHomeFromEnvironment, Tuple{}, false),
    (LK.findHomeFromFramework, Tuple{}, false),
    (LK.initDefaultOptions!, Tuple{LK.pl_options_t}, false),
    # (its keyword method: the build's `systemDefaults` as keywords, setupProlog and the tail of PL_initialise! call it with none)
    (
        Core.kwcall,
        Tuple{NamedTuple{(), Tuple{}}, typeof(LK.initDefaultOptions!), LK.pl_options_t},
        false
    ),
    # the `@kwdef` constructors of the two records (`pl_options_t()`, `pl_cmdline_t()` in setupProlog): the keyword method each macro defines
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.pl_options_t}}, false),
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.pl_cmdline_t}}, false),
    (LK.usage_text, Tuple{}, false),
    (LK.opt_append, Tuple{Vector{String}, String}, false),             # CLBINIT
    (LK.opt_append, Tuple{Vector{String}, SubString{String}}, false),   # CLBINIT
    (LK.cleanupOptListP, Tuple{Vector{String}}, false),                # CLBINIT
    (LK.check_home, Tuple{String, String}, false),
    (LK.setStringP, Tuple{Union{Nothing, String}, Union{Nothing, String}}, false),
    # always-throwing (infer Union{}): the Julia errors that stand for upstream's process end; the gate step decides the JET exemption
    (LK.sysError, Tuple{String}, false),
    (LK.PL_system_error, Tuple{String}, false),
    (LK.PL_api_error, Tuple{String}, false),
    (LK.fatalError, Tuple{String}, false),
    (LK.process_ended, Tuple{String}, false),                          # S13FATAL3
    (LK.fatalError_noreturn, Tuple{Nothing, String}, false),           # S13FATAL3
    (LK._winit_argv, Tuple{Vector{Vector{Int32}}}, false),
    (LK.defaultSystemInitFile, Tuple{String}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_init)}, false)
)

# MISC3 — the small ports with no payload type in their signature (pl-dict.c kv_code and cmp_kv_pos, ...): one entry each
const _MANIFEST_MISC3_FREE = (
    (LK.kv_code, Tuple{UInt64, Int, Int}, false),
)

# TAIL3: the pl-ext.c extensions chain (src/pl-ext.jl). Allocating by nature: they copy strings and tables.
# pl-bf.c's wrapper with its two defaults (`alloc_wrapper`): the concrete types the hook rows are written over.
const _BF_W = LK.MpAllocWrapper{typeof(LK.default_realloc), typeof(LK.default_free)}
const _BF_CTX = typeof(LK.MpAllocWrapper().bf_context)
_manifest_call_hook(h, args...) = h(args...)
const _MANIFEST_TAIL3_FREE = (
    (LK.dupStr, Tuple{String}, false),
    (LK.dupStr, Tuple{Nothing}, false),
    (LK.dupExtensions, Tuple{Vector{LK.PL_extension}}, false),
    (
        LK.rememberExtensions,
        Tuple{LK.ExtensionChain, String, Vector{LK.PL_extension}},
        false
    ),
    (
        LK.rememberExtensions,
        Tuple{LK.ExtensionChain, Nothing, Vector{LK.PL_extension}},
        false
    ),
    (LK.cleanupExtensions, Tuple{LK.ExtensionChain}, false),
    # pl-bf.c (src/pl-bf.jl); default_realloc/default_free are MISC3's rows
    (_BF_CTX, Tuple{}, false),
    (LK.MpAllocWrapper, Tuple{}, false),
    (
        LK.MpAllocWrapper,
        Tuple{typeof(LK.default_realloc), typeof(LK.default_free)},
        false
    ),
    (LK.BfReallocHook{_BF_W}, Tuple{_BF_W}, false),
    (LK.BfFreeHook{_BF_W}, Tuple{_BF_W}, false),
    (
        LK.bf_context_init!,
        Tuple{
            _BF_CTX, LK.BfReallocHook{_BF_W}, LK.BfFreeHook{_BF_W},
            Ptr{Cvoid}
        },
        false
    ),
    (
        _manifest_call_hook,
        Tuple{LK.BfReallocHook{_BF_W}, Ptr{Cvoid}, Ptr{Cvoid}, Int},
        false
    ),
    (_manifest_call_hook, Tuple{LK.BfFreeHook{_BF_W}, Ptr{Cvoid}, Ptr{Cvoid}, Int}, false),
    (LK.my_bf_realloc, Tuple{_BF_W, Ptr{Cvoid}, Ptr{Cvoid}, Int}, false),
    (LK.my_bf_free, Tuple{_BF_W, Ptr{Cvoid}, Ptr{Cvoid}, Int}, false),
    (LK.initBF, Tuple{_BF_W}, false),
    (LK.bf_not_implemented, Tuple{IOBuffer, String}, false),
    (LK.bf_not_implemented, Tuple{String}, false)
)

# MAINGAP1 — pl-main.c `main` (src/pl-main.jl) over term type T; the term-type-free entries of src/pl-main.jl and the thread-specific
# key of the atom generator (pl-atom.c atom_generator_create_key, src/pl-atom.jl)
_manifest_maingap1(T) = (
    (LK.main, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Vector{String}}, false),
    (LK._main_ended, Tuple{LK.PL_global_data{T}}, false)
)
const _MANIFEST_MAINGAP1_FREE = (
    (LK.force_malloc_dependency, Tuple{}, false),
    (LK.__asan_default_options, Tuple{}, false)
)

# PLAT20 — pl-main.c's Windows names (src/pl-main-win.jl): the state of the console part and the `PHANDLER_ROUTINE` callable. The functions
# that take the seam `w` (a NamedTuple of callables) are DISPATCH_EXEMPT rows (the callable's type is the caller's; the logic is tested in
# test_plat20.jl), as src/pl-nt.jl's are.
const _MANIFEST_PLAT20_FREE = (
    (LK.console_ctrl_state, Tuple{}, false),
    (LK.console_ctrl_state, Tuple{UInt32}, false),
    (LK.console_ctrl_handler, Tuple{NamedTuple{(), Tuple{}}, LK.console_ctrl_state}, false)
)

# LB4 b1: the template database (src/gd_template.jl) and the boot-image readers (src/boot_image.jl), over term type T.
# `copy_global_data` is @generated from the fields of PL_global_data, so it is analysed per T. `gd_template`'s build
# argument is any callable: the registry's default since LB4 b2 is the closure `() -> boot_global_data(T)` (a `#…`
# method, which the coverage walk leaves out, owned_methods), and the entries with the singleton type
# `Type{PL_global_data{T}}` keep that signature analysed (as a build it would recurse since b2: PL_global_data{T}() is
# the template's copy). LB4 b2 adds the boot's builders at the end: setupProlog, boot_global_data, _qlf_pl_write!.
_manifest_gd_template(::Type{T}) where {T} = (
    (LK.copy_global_data, Tuple{LK.PL_global_data{T}}, false),
    (Base.deepcopy_internal, Tuple{LK.PL_thread_info{T}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
    (Base.deepcopy_internal, Tuple{LK.thread_state{T}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
    (Base.deepcopy_internal, Tuple{LK.module_t{T}, IdDict{Any, Any}}, false),   # S13SUPERS; allow-any: deepcopy's own stack-dict type
    (LK._is_collector, Tuple{LK.thread_state{T}, LK.PL_thread_info{T}}, false),
    (LK._stand_in_collector!, Tuple{LK.thread_state{T}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
    (LK._drop_collector!, Tuple{LK.thread_state{T}, Vector{LK.PL_thread_info{T}}}, false),
    (LK._collector_left_out!, Tuple{LK.PL_global_data{T}, LK.PL_global_data{T}}, false),
    (LK._copy_stream_free, Tuple{IdDict{LK.IOSTREAM, T}}, false),
    (LK.gd_template, Tuple{Type{T}}, false),
    (LK.gd_template, Tuple{Type{T}, Type{LK.PL_global_data{T}}}, false),
    (LK.gd_template_built, Tuple{Type{T}}, false),
    (LK.PL_global_data_from_template, Tuple{Type{T}}, false),
    (LK.PL_global_data_from_template, Tuple{Type{T}, Type{LK.PL_global_data{T}}}, false),
    (LK.boot_image_predicates, Tuple{LK.PL_global_data{T}}, false),
    (LK.boot_image_source_files, Tuple{LK.PL_global_data{T}}, false),
    (LK._predicate_number_of_clauses, Tuple{LK.PL_global_data{T}, LK.Definition{T}}, false),
    # LB4 b2: the unbooted database (src/pl-global.jl, pl-setup.c setupProlog), the boot over it (src/pl-qlf.jl,
    # pl-qlf.c compileFileList) and addClauseWic's pl_write(term) (pl-qlf.c:3220-3238)
    (LK.setupProlog, Tuple{Type{T}}, false),
    (LK.boot_global_data, Tuple{Type{T}}, false),
    # S13TRAD2: the database of `--traditional`, its syntax after the boot, and the list constants of a database
    (LK.setupProlog, Tuple{Type{T}, Bool}, false),
    (LK.boot_global_data, Tuple{Type{T}, Bool}, false),
    (LK.traditional_global_data, Tuple{Type{T}}, false),
    (LK._traditional_syntax!, Tuple{LK.PL_global_data{T}}, false),
    (LK._is_nil, Tuple{LK.PL_global_data{T}, T}, false),
    (LK._is_pair, Tuple{LK.PL_global_data{T}, T}, false),
    (LK._qlf_pl_write!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._qlf_keep_term!, Tuple{LK.PL_local_data{T}, Int}, false),
    # LB4 b2 first boot (G9): H11's reader and compileFile's leftover (loader_boot.md H11, pl-qlf.c:4726-4741)
    (LK.boot_stacks, Tuple{LK.PL_local_data{T}}, false),
    # the boot ld's standard streams cleared from the template's stream table (pl-file.c initIO, freeStream)
    (LK.drop_boot_std_streams!, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}}, false),
    # the boot files' imports into user, moved to system as the state's loader makes them (pl-qlf.c loadImport)
    (LK.replay_boot_imports!, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}}, false),
    # the message queues of the boot's loads (boot/init.pl '$mt_start_load'), forgotten in the template
    (LK.drop_boot_queues!, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}}, false),
    # the boot session's autoImport links reset in the template (ruling R-A; pl-qlf.c saveXRProc, XR_PRED)
    (LK.drop_boot_autoimports!, Tuple{LK.PL_global_data{T}}, false),
    # LB4 b2 first boot (G9): meta_declaration's ReadingSource branch (pl-srcfile.c setMetapredicateSource)
    (
        LK.setMetapredicateSource,
        Tuple{
            LK.PL_global_data{T},
            LK.PL_local_data{T},
            LK.SourceFile{T},
            LK.Procedure{T},
            Vector{LK.arg_info}
        },
        false
    ),
    # LB4 b2 first boot (G9): the built-in atoms' symbols at database setup (pl-atom.c registerBuiltinAtoms' a->name)
    (LK.registerBuiltinAtomSymbols!, Tuple{LK.atoms_t, LK.atom_symbols{T}}, false)
)

# G1-3a (src/pl-gcmark.jl, pl-gc.c's mark phase: the cell bits, mark_variable, the term-reference roots). Listed once: the
# word-level helpers and the constructors name no term type. Not held allocation-free: the roots open frames, `error` builds
# messages, and the AllocCheck gate for the mark phase is G1-3's own decision (the handoff).
_manifest_g1gc3a(::Type{T}) where {T} = (
    (LK.gc_mark_counts, Tuple{}, false),
    (LK.vm_state, Tuple{}, false),
    (LK.mark_state, Tuple{LK.vm_state}, false),
    (LK.is_marked, Tuple{UInt64}, false),
    (LK.is_first, Tuple{UInt64}, false),
    (LK.set_marked, Tuple{UInt64}, false),
    (LK.clear_marked, Tuple{UInt64}, false),
    (LK.set_first, Tuple{UInt64}, false),
    (LK.clear_first, Tuple{UInt64}, false),
    (LK.gc_get_value, Tuple{UInt64}, false),
    (LK.gc_set_value, Tuple{UInt64, UInt64}, false),
    (LK._gc_get, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._gc_set!, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK._gc_ptr, Tuple{Int, UInt64}, false),
    (LK._gc_unptr, Tuple{UInt64}, false),
    (LK._gc_is_global_ref, Tuple{UInt64}, false),
    (LK._gc_fli_slot, Tuple{LK.fliFrame, Int}, false),
    (LK.domark, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int}, false),
    (LK.gc_new_term_ref!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.mark_variable, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int}, false),
    (LK.mark_local_variable, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int}, false),
    (LK.mark_arguments, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int}, false),
    (
        LK.mark_new_arguments,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.vm_state},
        false
    ),
    (LK.mark_trie_gen, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int}, false),
    (LK.mark_term_refs, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts}, false),
    (LK.mark_foreign_frame, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int, Int}, false),
    (LK.save_grefs, Tuple{LK.PL_local_data{T}}, false),
    (LK.restore_grefs, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.gvars_to_term_refs, Tuple{LK.PL_local_data{T}}, false),
    (LK.term_refs_to_gvars, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.argument_stack_to_term_refs, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (LK.term_refs_to_argument_stack, Tuple{LK.PL_local_data{T}, LK.vm_state, Int}, false),
    (LK.count_need_protection_attvars, Tuple{LK.PL_local_data{T}}, false),
    (LK.link_attvars, Tuple{LK.PL_local_data{T}}, false),
    (LK.restore_attvars, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.gc_clear_marks!, Tuple{LK.PL_local_data{T}}, false),
    (LK.mark_base_cells, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts}, false)
)

# ALLOCGAP2 (pl-alloc.c: `outOfCore`, the `allocHeap` family and the `tmp_*` regions). Raw-pointer functions that name no term type; listed
# once. No must-not-allocate claim: nothing was measured (`false`); `outOfCore` builds its message string.
const _MANIFEST_ALLOCGAP2_FREE = (
    (LK.outOfCore, Tuple{}, false),
    (LK.allocHeap, Tuple{Int}, false),
    (LK.allocHeapOrHalt, Tuple{Int}, false),
    (LK.freeHeap, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.tmp_malloc_size, Tuple{Ptr{Cvoid}}, false),
    (LK.tmp_malloc, Tuple{Int}, false),
    (LK.tmp_realloc, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.tmp_free, Tuple{Ptr{Cvoid}}, false),
    (LK._tmp_pgsize, Tuple{}, false),
    (LK._tmp_roundpgsize, Tuple{Int}, false),
    (LK.stack_malloc, Tuple{Threads.Atomic{Int}, Int}, false),
    (LK.stack_realloc, Tuple{Threads.Atomic{Int}, Ptr{Cvoid}, Int}, false),
    (LK.stack_free, Tuple{Threads.Atomic{Int}, Ptr{Cvoid}}, false)
)

# ALLOCGAP1 (pl-alloc.c: `globalIndirectFromCode`; the C-heap family of the foreign API). The literal's word may build a value-table entry
# and its box, so the clause-operand reader is not held allocation-free. The family names no term type: listed once below.
_manifest_allocgap1(::Type{T}) where {T} = (
    (
    LK.globalIndirectFromCode,
    Tuple{LK.PL_local_data{T}, Vector{LK.code}, Vector{T}, Int},
    false
),
)
const _MANIFEST_ALLOCGAP1_FREE = (
    (LK.PL_malloc, Tuple{Int}, false),
    (LK.PL_malloc_atomic, Tuple{Int}, false),
    (LK.PL_malloc_uncollectable, Tuple{Int}, false),
    (LK.PL_malloc_atomic_uncollectable, Tuple{Int}, false),
    (LK.PL_malloc_unmanaged, Tuple{Int}, false),
    (LK.PL_malloc_atomic_unmanaged, Tuple{Int}, false),
    (LK.PL_realloc, Tuple{Ptr{Cvoid}, Int}, false),
    (LK.PL_free, Tuple{Ptr{Cvoid}}, false)
)

# CONT1 (pl-cont.c, pl-gc.c's liveness walker, pl-fli.c): the continuation builders and readers that name a term type (the
# walker's own entries, which name none, are listed once in the tuple below). `is_last_call` only reads the code, so it is held
# allocation-free (as `_slot_from_cell!`); every other function here builds a term, a frame or a message and is not.
_manifest_cont(::Type{T}) where {T} = (
    (LK.findReset, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int}, false),
    (LK.env_functor, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._cont_functor, Tuple{LK.PL_local_data{T}, Symbol, Int}, false),
    (LK._cont_predicate_name, Tuple{LK.PL_global_data{T}, LK.Definition{T}}, false),
    (
        LK.put_environment,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int, Int, Bool},
        false
    ),
    (
        LK.env3_predicate,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.Definition{T}},
        false
    ),
    (LK.is_last_call, Tuple{LK.PL_global_data{T}, LK.Code{T}}, false),
    (
        LK.put_continuation,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int, Int, LK.Code{T}, Bool},
        false
    ),
    (LK.shift, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Bool}, false),
    (
        LK.push_continuation,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int, LK.Code{T}},
        false
    ),
    (
        LK.mark_active_environment,
        Tuple{LK.PL_local_data{T}, BitVector, Int, Vector{LK.code}, Int},
        false
    ),
    (LK.PL_cons_functor_v, Tuple{LK.PL_local_data{T}, Int, LK.word, Int}, false),
    (LK.PL_cons_list_v, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false)
)

# G1-GC piece 1 (pl-gc.c: the statistics, the scheduler, blockGC; the kernel's own stack checker, src/pl-gc.jl): every method of
# the piece on one term type. The pure bit and index arithmetic is held allocation-free; everything that builds a report, a
# term or a frame is not. `considerGarbageCollect` takes a Union{Nothing, Symbol}: one entry per member (AllocCheck wants a
# concrete signature), as its default-argument method.
# (the entries that name no term type: listed once, not once per type)
const _MANIFEST_G1GC1_FREE = (
    (LK.stack_report, Tuple{}, false),
    (LK.StackInvariantError, Tuple{Vector{String}}, false),
    (Base.showerror, Tuple{IOBuffer, LK.StackInvariantError}, false),
    (LK._viol!, Tuple{LK.stack_report, String, String}, false),
    (LK._hexw, Tuple{UInt64}, false),
    (LK.gc_stat, Tuple{}, false),
    (LK.gc_totals, Tuple{}, false),
    (LK.gc_stats, Tuple{}, false),
    (LK.pl_gc_status_t, Tuple{}, false),
    (LK.pl_shift_status_t, Tuple{}, false),
    (LK.gc_stack_policy, Tuple{Bool}, false),
    (LK.gc_stack_policy, Tuple{Bool, Int}, false),
    # wakeup_state.outofstack is a one-byte code (G1 alloc fix): the two converters of saveWakeup/restoreWakeup
    (LK._stack_code, Tuple{Union{Nothing, Symbol}}, false),
    (LK._stack_name, Tuple{UInt8}, false),
    (LK.ld_gc, Tuple{}, false),
    (LK.STAT_NEXT_INDEX, Tuple{Int}, true),
    (LK.STAT_PREV_INDEX, Tuple{Int}, true),
    (LK.gc_percentage, Tuple{LK.gc_stat}, true),
    (LK.last_gc_stats, Tuple{LK.gc_stats}, true),
    (LK.gc_avg, Tuple{LK.gc_stats}, true),
    (LK.gc_stat_aggregate!, Tuple{LK.gc_stats}, false)
)

_manifest_g1gc1(::Type{T}) where {T} = begin
    LD = LK.PL_local_data{T}
    SR = LK.stack_report
    (
        # the checker
        (LK._functor_arity_checked, Tuple{LD, UInt64}, false),
        (LK._check_global_word!, Tuple{SR, LD, Int, UInt64, Bool}, false),
        (LK._check_global_cells!, Tuple{SR, LD, Bool}, false),
        (LK._check_ref_chains!, Tuple{SR, LD}, false),
        (LK._check_vbox!, Tuple{SR, LD}, false),
        (LK._check_side_values!, Tuple{SR, LD}, false),                                     # S13STACKW
        (LK._check_trail!, Tuple{SR, LD}, false),
        (LK._check_attvar_chain!, Tuple{SR, LD}, false),
        (LK._check_local_records!, Tuple{SR, LD}, false),
        (LK._check_stacks, Tuple{LD, Bool}, false),
        (LK.stack_violations, Tuple{LD}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:allow_marks,), Tuple{Bool}},
                typeof(LK.stack_violations),
                LD
            },
            false
        ),
        (LK.check_stacks!, Tuple{LD}, false),
        (
            Core.kwcall,
            Tuple{NamedTuple{(:allow_marks,), Tuple{Bool}}, typeof(LK.check_stacks!), LD},
            false
        ),
        (LK.PL_check_stacks, Tuple{LD}, false),
        # the virtual signals and the ring arithmetic
        (LK.raiseSignal, Tuple{LD, Int}, true),
        (LK.PL_raise, Tuple{LD, Int}, true),
        (LK.pendingGcSignal, Tuple{LD, Int}, true),
        (LK.pendingSignal, Tuple{LD, Int}, true),
        (LK.clearGcSignal!, Tuple{LD, Int}, true),
        # the statistics of a collection
        (LK.gc_stat_start!, Tuple{LD, LK.gc_stats, UInt64}, false),
        (LK.gc_stat_end!, Tuple{LD, LK.gc_stats}, false),
        (LK.unify_gc_reason, Tuple{LD, Int, LK.gc_stat}, false),
        (LK.unify_gc_stats, Tuple{LD, Int, Vector{LK.gc_stat}, Int}, false),
        (LK.pl_dgc_statistics5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        # the scheduler and the block counters
        (LK.considerGarbageCollect, Tuple{LD}, false),
        (LK.considerGarbageCollect, Tuple{LD, Nothing}, false),
        (LK.considerGarbageCollect, Tuple{LD, Symbol}, false),
        (LK.call_tune_gc_hook, Tuple{LD}, false),
        (LK.blockGC, Tuple{LD, Int}, true),
        (LK.unblockGC, Tuple{LD, Int}, true)
    )
end

# G1-GC piece G1-2 (the safe-point audit, docs/g1gc_safe_points.md): the global-space check with its `flags`/`site` form, the hook and the
# collector's placeholders (src/pl-alloc.jl, src/pl-gc.jl) and copyRecordToGlobal's `flags` method (src/pl-rec.jl). The shorter forms
# (default arguments) keep the entries above; these name the full methods the default-argument wrappers forward to.
_manifest_g1gc2(::Type{T}) where {T} = (
    (LK.ensureGlobalSpace, Tuple{LK.PL_local_data{T}, Int, Int, Symbol}, false),
    # (`considerGarbageCollect`'s entries are G1-1's, `_manifest_g1gc1`: the scheduler is the one method)
    (LK.garbageCollect, Tuple{LK.PL_local_data{T}, Int}, false),
    # the keyword-argument method (`vmi_state_of`), through `Core.kwcall`
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:vmi_state_of,), Tuple{Nothing}},
            typeof(LK.garbageCollect),
            LK.PL_local_data{T},
            Int
        },
        false
    ),
    # the three-argument default-argument wrapper (`flags` given, `site` defaulted)
    (LK.ensureGlobalSpace, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.considerGC, Tuple{LK.PL_local_data{T}, Int, Int, Symbol}, false),
    (LK.copyRecordToGlobal, Tuple{LK.PL_local_data{T}, Int, LK.record{T}, Int}, false)
)

# G1-4: the trail half of the collector (src/pl-gctrail.jl); every entry AllocCheck-false (they build vectors)
_manifest_g1gc4(::Type{T}) where {T} = (
    (LK.gc_trail_state, Tuple{}, false),
    (LK.gc_trail_begin!, Tuple{LK.PL_local_data{T}}, false),
    (LK.gc_trail_end!, Tuple{LK.PL_local_data{T}, LK.gc_trail_state}, false),
    (LK.gc_trail_tagged_isval, Tuple{UInt64}, false),
    (LK.gc_trail_tagged_pos, Tuple{UInt64}, false),
    (LK.gc_trail_tag_entry, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.gc_trail_untag_entry, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.tag_trail, Tuple{LK.PL_local_data{T}, LK.gc_trail_state}, false),
    (LK.untag_trail, Tuple{LK.PL_local_data{T}, LK.gc_trail_state}, false),
    (LK.gc_trail_sweep_entries, Tuple{LK.PL_local_data{T}, LK.gc_trail_state}, false),
    (LK.gc_trail_no_chain, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.compact_trail, Tuple{LK.PL_local_data{T}, LK.gc_trail_state}, false),
    (
        LK.compact_trail,
        Tuple{LK.PL_local_data{T}, LK.gc_trail_state, typeof(LK.gc_trail_no_chain)},
        false
    ),
    (LK.is_dead_attvar, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.clean_attvar_chain, Tuple{LK.PL_local_data{T}}, false)
)

# G1-5 (src/pl-gcsweep.jl, pl-gc.c's sweep phase: the relocation chains, the hole fillers, the sweep of the trail and the stacks).
# Held to no allocation bound: the sweep writes through the stacks and builds error messages.
_manifest_g1gc5(::Type{T}) where {T} = (
    (LK.gc_sweep_counts, Tuple{}, false),
    (LK.makePtr, Tuple{Int, UInt64}, false),
    # the cell addressing of the chains (src/pl-gcsweep.jl `_gcs_*`)
    (LK._gcs_mfield, Tuple{Bool, Int, Int}, false),
    (LK._gcs_is_mfield, Tuple{Int}, false),
    (LK._gcs_mf_get, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._gcs_mf_set!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._gcs_get, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._gcs_set!, Tuple{LK.PL_local_data{T}, Int, UInt64}, false),
    (LK._gcs_stg, Tuple{Int}, false),
    (LK._gcs_unptr, Tuple{UInt64}, false),
    (LK._gcs_chainable, Tuple{UInt64}, false),
    (LK._gcs_h_get, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._gcs_h_set!, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (
        LK._gcs_sweep_marked_slot,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int},
        false
    ),
    (LK.offset_word, Tuple{UInt64}, false),
    (LK.offset_cell, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.gc_box_index, Tuple{LK.PL_local_data{T}, Int}, false),
    (
        LK.update_relocation_chain,
        Tuple{LK.PL_local_data{T}, LK.gc_sweep_counts, Int, Int},
        false
    ),
    (
        LK.into_relocation_chain,
        Tuple{LK.PL_local_data{T}, LK.gc_sweep_counts, Int, UInt64},
        false
    ),
    (
        LK.alien_into_relocation_chain,
        Tuple{LK.PL_local_data{T}, LK.gc_sweep_counts, Int, UInt64},
        false
    ),
    (LK.make_gc_hole, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.is_downward_ref, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.is_upward_ref, Tuple{LK.PL_local_data{T}, Int}, false),
    (
        LK.sweep_global_mark,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int},
        false
    ),
    (
        LK.sweep_mark,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Bool, Int},
        false
    ),
    (
        LK.sweep_frozen_bar,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int},
        false
    ),
    (
        LK.sweep_foreign,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts},
        false
    ),
    (
        LK.sweep_trail,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts},
        false
    ),
    (
        LK.sweep_frame,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int, Int},
        false
    ),
    (
        LK.sweep_environments,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int, Int},
        false
    ),
    (
        LK.sweep_choicepoints,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, Int},
        false
    ),
    (
        LK.sweep_new_arguments,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, LK.vm_state},
        false
    ),
    (
        LK.sweep_stacks,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, LK.vm_state},
        false
    ),
    # the keyword-argument method (`vmi_state_of`), reached through `Core.kwcall` as the `stack_violations` entry above
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:vmi_state_of,), Tuple{Nothing}},
            typeof(LK.sweep_stacks),
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.gc_sweep_counts,
            LK.vm_state
        },
        false
    )
)

# THR: the `free_symbol` hook of the queue table (src/pl-incl.jl struct; call method in src/pl-thread.jl) is a callable
# struct: as `gc_trail_chain` below, a manifest entry cannot name an instance, so the call method is analysed through this named function, and its
# coverage is a DISPATCH_EXEMPT row (the instance, `which`).
# (`_manifest_call_hook` is defined above `_MANIFEST_TAIL3_FREE`, the first rows that use it.)
# G1-6a/6b: the compaction of the collector (src/pl-gccompact.jl); every entry AllocCheck-false (they build vectors and error messages).
# `gc_trail_chain` is a callable struct: its call method is reached through an INSTANCE, and `compact_trail` with it is its own specialisation.
# A manifest entry's first element is a `Function` or a `Type` (`ManifestEntry`), never an instance: the call method is analysed
# through this named function, which takes the instance as its first argument (the same call, the same argument types), and the
# coverage of the method itself is a DISPATCH_EXEMPT row below (`which` on the instance, as `manifest_uncovered` does for an entry).
_manifest_call_gc_trail_chain(c::LK.gc_trail_chain, args...) = c(args...)
_manifest_g1gc6a(::Type{T}) where {T} = (
    (LK.gc_trail_chain, Tuple{LK.gc_sweep_counts}, false),
    (
        _manifest_call_gc_trail_chain,
        Tuple{LK.gc_trail_chain, LK.PL_local_data{T}, Int, Int},
        false
    ),
    (
        LK.compact_trail,
        Tuple{LK.PL_local_data{T}, LK.gc_trail_state, LK.gc_trail_chain},
        false
    ),
    (LK.gc_top_query, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.gc_choice_indices, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (
        LK.gc_alien_trailtops,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, LK.vm_state},
        false
    ),
    (LK.gc_check_trail_chains, Tuple{LK.PL_local_data{T}, LK.gc_sweep_counts}, false),
    (
        LK.gc_trail_phase,
        Tuple{
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.gc_sweep_counts,
            LK.gc_trail_state,
            LK.vm_state
        },
        false
    ),
    (LK.gc_tombstone_boxes!, Tuple{LK.PL_local_data{T}}, false),
    (LK.gc_truncate_vtable!, Tuple{LK.PL_local_data{T}}, false),
    (
        LK.downskip_combine_garbage,
        Tuple{LK.PL_local_data{T}, LK.gc_sweep_counts, Int, Int},
        false
    ),
    (
        LK.compact_global,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts},
        false
    ),
    (LK.unsweep_mark, Tuple{LK.PL_local_data{T}, Bool, Int}, false),
    (LK.unsweep_foreign, Tuple{LK.PL_local_data{T}}, false),
    (LK.unsweep_choicepoints, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.unsweep_environments, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.unsweep_stacks, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (LK.gc_vword_referrers, Tuple{LK.PL_local_data{T}}, false),
    (
        LK.collect_phase,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_sweep_counts, LK.vm_state},
        false
    ),
    # the keyword-argument method (`vmi_state_of`, `saved_bar_at`), through `Core.kwcall`
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:vmi_state_of, :saved_bar_at), Tuple{Nothing, Int}},
            typeof(LK.collect_phase),
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.gc_sweep_counts,
            LK.vm_state
        },
        false
    )
)

# G1-6c: the driver of the collector (src/pl-gcdriver.jl); every entry AllocCheck-false (they build vectors, vm_state and error messages).
# `garbageCollect` is NOT listed here: `_manifest_g1gc2` holds its `Tuple{LD, Int}` entry (the keyword method forwards to it); the callback
# form of `gc_get_vmi_state` has a dynamic argument type and is left to the `Nothing` form.
_manifest_g1gc6c(::Type{T}) where {T} = (
    (LK.gc_get_vmi_state, Tuple{LK.PL_local_data{T}, Int, Nothing}, false),
    (LK.gc_restore_vmi_state, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (LK.gcEnsureSpace, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (LK.clear_unused_stack, Tuple{LK.PL_local_data{T}}, false),
    (LK.tight, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK.shiftTightStacks!, Tuple{LK.PL_local_data{T}}, false)
)

# MARK1: the no-op markers of pl-gc.c (src/pl-gcdriver.jl, end of file) and S13AGM1's atom marks; reference type only, AllocCheck-false as `clear_unused_stack`.
_manifest_mark1(::Type{T}) where {T} = (
    (LK.recordMark, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.print_addr, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.print_val, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.do_check_relocation, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.do_relocated_cell, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.printNotRelocated, Tuple{LK.PL_local_data{T}}, false),
    (LK.cmp_address, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.check_marked, Tuple{LK.PL_local_data{T}, String}, false),
    (LK.startOfVMI, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.alloc_start_map, Tuple{LK.PL_local_data{T}}, false),
    (LK.set_start, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.is_start, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.scan_global, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_mark, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_environments, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.check_choicepoints, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_foreign, Tuple{LK.PL_local_data{T}}, false),
    (LK.check_trail, Tuple{LK.PL_local_data{T}}, false),
    (LK.check_new_arguments, Tuple{LK.PL_local_data{T}, LK.vm_state}, false),
    (LK.PrintStackParms, Tuple{LK.PL_local_data{T}, Symbol, UInt64, Int}, false),
    (LK.needsRelocation, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.markLocal, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.processLocal, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.push_marked, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.popall_marked, Tuple{LK.PL_local_data{T}}, false),
    (LK.include_spare_stack, Tuple{LK.PL_local_data{T}, Symbol, Int}, false),
    (LK.reenable_spare_stack, Tuple{LK.PL_local_data{T}, Symbol, LK.boolex_t}, false),
    (LK.enterGC, Tuple{LK.PL_local_data{T}}, false),
    (LK.leaveGC, Tuple{LK.PL_local_data{T}}, false),
    (
        LK._garbageCollect_entered!,
        Tuple{
            LK.PL_local_data{T}, LK.vm_state, Int, LK.Definition{T},
            typeof(LK.get_vmi_state)
        },
        false
    ),                                                                                      # S13ENTERGC
    (LK._shift_stacks!, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK._realloc_local!, Tuple{LK.PL_local_data{T}, Int}, false),                             # S13DIVGC2
    (LK._stackBase, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._min_free, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._def_spare, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._spare_gap, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._roomStackP, Tuple{LK.PL_local_data{T}, Symbol}, false),
    (LK._enableSpareStack!, Tuple{LK.PL_local_data{T}, Symbol, Bool}, false),
    (LK._hasGlobalSpace, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._hasTrailSpace, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.f_ensureStackSpace, Tuple{LK.PL_local_data{T}, Int, Int, Int, Symbol}, false),
    (LK.ensureStackSpace_ex, Tuple{LK.PL_local_data{T}, Int, Int, Int, Symbol}, false),
    (LK._resize_local_entered!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK._scan_word, Tuple{Vector{UInt64}, Int}, true),                                      # S13STACKW
    (LK.markAtomsOnGlobalStack, Tuple{LK.PL_local_data{T}}, false),
    (LK.markAtomsOnLocalStack, Tuple{LK.PL_local_data{T}}, false),
    (LK.markAtomsOnStacks, Tuple{LK.PL_local_data{T}}, false),
    (LK.markAtomsOnReadTerms, Tuple{LK.PL_local_data{T}}, false),                              # S13AGM6
    (LK.update_wpointer, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_gpointer, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_lgpointer, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_mark, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_local_pointer, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_lg_pointer, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_arguments, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_trie_gen, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_environments, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_choicepoints, Tuple{LK.PL_local_data{T}, Int, Int, Int, Int}, false),
    (LK.update_new_arguments, Tuple{LK.PL_local_data{T}, LK.vm_state, Int}, false),
    (LK.update_argument, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_trail, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_global, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.update_foreign, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.update_gvars, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.update_stacks, Tuple{LK.PL_local_data{T}, LK.vm_state, Int, Int, Int}, false)
)

# PRIMS1: names of pl-prims.c (src/pl-prims.jl): the stack-setup no-op, the debug emptiness test, the functor-cell aliases of the
# walks and the text-buffer append (the walk functions are listed under PRO2 above); reference type only. AllocCheck-true only where nothing can allocate.
_manifest_prims1(::Type{T}) where {T} = (
    (
    LK.append_text_to_buffer,
    Tuple{Vector{UInt8}, LK.PL_chars_t, Base.RefValue{LK.IOENC}},
    false
),
)

# MISC1: pl-debug.c (src/pl-debug.jl: the topics, their switching) and pl-pro.c's data checkers (src/pl-pro.jl); every entry AllocCheck-false
# (they build strings, bit vectors and messages, or are the no-ops of a release build).
_manifest_misc1(::Type{T}) where {T} = (
    (LK.get_next_debug_topic, Tuple{String, Nothing}, false),
    (LK.get_next_debug_topic, Tuple{String, Int}, false),
    (LK.debug_high_code, Tuple{}, false),
    (LK.prolog_debug_topic, Tuple{LK.PL_global_data{T}, String, Bool}, false),
    (
        LK.prolog_debug_topic_name,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, UInt32},
        false
    ),
    (
        LK.prolog_debug_from_string,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, String, Int},
        false
    ),
    (LK.PL_prolog_debug, Tuple{LK.PL_global_data{T}, String}, false),
    (LK.PL_prolog_nodebug, Tuple{LK.PL_global_data{T}, String}, false),
    (LK.prolog_debug, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.cleanupDebug, Tuple{LK.PL_global_data{T}}, false),
    (LK.printk, Tuple{LK.PL_local_data{T}, LK.chk_data, String}, false),
    (LK.unmark_data, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_data, Tuple{LK.PL_local_data{T}, Int, LK.chk_data}, false),
    (LK.checkDataEx, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.checkData, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_check_data, Tuple{LK.PL_local_data{T}, Int}, false)
)

# G1-GC G1-2b: the VM-state provider the safe points pass to the driver (src/pl-gcdriver.jl); every entry AllocCheck-false (it builds a vm_state).
_manifest_g1gc2b(::Type{T}) where {T} = (
    (LK.get_vmi_state, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.setStartOfVMI, Tuple{LK.PL_local_data{T}, LK.vm_state, Vector{LK.code}}, false),
    (
        LK.gc_walk_start_of_vmi!,
        Tuple{LK.PL_global_data{T}, LK.vm_state, Vector{LK.code}, Int},
        false
    )
)

# G1-GC G1-A: the frame clearing and the body-mode lTop of pl-gc.c (src/pl-gcdriver.jl); setLTopInBody builds a vm_state (AllocCheck-false), the clearing loop writes slots only (not held allocation-free: the frame record is read through an abstract field).
_manifest_g1gca(::Type{T}) where {T} = (
    (LK.clearLocalVariablesFrame, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.setLTopInBody, Tuple{LK.PL_local_data{T}}, false)
)

# G1-C: the VM's safe-point test (src/pl-alloc.jl), the collector's two signal handlers and their dispatch (src/pl-setup.jl), the signal test
# (src/pl-inline.jl) and the exception points' collector calls (src/pl-wam.jl). The handlers, the dispatch and exceptionUnwindGC run the
# collector or the tune hook (AllocCheck-false); the tests and `_outofstack_gc` read fields only. `makeMoreStackSpace` and
# `resumeAfterException` keep their older groups' entries.
_manifest_g1c(::Type{T}) where {T} = (
    (LK.hasStackSpace, Tuple{LK.PL_local_data{T}, Int}, true),
    (LK.is_signalled, Tuple{LK.PL_local_data{T}}, true),
    (LK.gc_handler, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.gc_tune_handler, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.dispatch_signal, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (
        LK._run_signal_handler,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int, Int},
        false
    ),
    (
        LK.PL_error,
        Tuple{LK.PL_local_data{T}, String, Int, String, LK.PL_error_code, Int, String},
        false
    ),
    (LK.handleSignals, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_handle_signals, Tuple{LK.PL_local_data{T}}, false),
    (LK.pl_signal_handler!, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int}, false),
    (LK.resetSignals!, Tuple{LK.PL_local_data{T}}, false),
    (LK.no_local_ld, Tuple{}, true),
    (LK.initPrologStacks!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.get_module_setup, Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, Int}, false),
    (LK._outofstack_gc, Tuple{LK.PL_local_data{T}, Symbol}, true),
    (LK.exceptionUnwindGC, Tuple{LK.PL_local_data{T}}, false)
)

# G1-B (src/pl-fli.jl PushPtr!/PopPtr!/PushVal!/PopVal!; the `flags` forms of bind_attvar_const, bindConst, PL_unify_functor, PL_unify_compound):
# the 3-argument forms are the older groups' entries (the default forwards to the 4/5-argument method).
_manifest_g1gcb(::Type{T}) where {T} = (
    (LK.PushPtr!, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PopPtr!, Tuple{LK.PL_local_data{T}}, false),
    (LK.PushVal!, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.PopVal!, Tuple{LK.PL_local_data{T}}, false),
    (LK.bind_attvar_const, Tuple{LK.PL_local_data{T}, Int, UInt64, Int}, false),
    (LK.bindConst, Tuple{LK.PL_local_data{T}, Int, UInt64, Int}, false),
    (LK.PL_unify_compound, Tuple{LK.PL_local_data{T}, Int, UInt64, Int}, false),
    (LK.PL_unify_functor, Tuple{LK.PL_local_data{T}, Int, T, Int, Int}, false),
    # the four dict helpers' retry loops: `gc` (the predicate's first pass) and `DictOverflow` (upstream's GLOBAL_OVERFLOW)
    (LK._dict_overflow, Tuple{LK.PL_local_data{T}, Int, Bool}, false),
    (LK.put_dict, Tuple{LK.PL_local_data{T}, UInt64, Int, Int, Bool}, false),
    (LK.select_dict, Tuple{LK.PL_local_data{T}, UInt64, UInt64, Bool}, false),
    (LK.del_dict, Tuple{LK.PL_local_data{T}, UInt64, UInt64, Bool}, false),
    (LK.copy_keys_dict, Tuple{LK.PL_local_data{T}, UInt64, Bool}, false)
)

# G1-3b (src/pl-gcwalk.jl, pl-gc.c's mark phase: the collector's walk, early reset, the choicepoint/environment/query drivers).
# Not held allocation-free: the drivers build error messages and the callback `vmi_state_of` is dynamic.
# FLI7: pl-fli.c functions without a marker on main, over each term type (src/pl-fli.jl): the atoms of C strings, the unsigned
# and checked integer unifications, `PL_warning`. Each is the C function's own work; none is allocation-free (a term is built).
_manifest_fli7(::Type{T}) where {T} = (
    (LK._PL_put_atomic, Tuple{LK.PL_local_data{T}, Int, T}, false),
    (LK.put_xpce_ref_arg, Tuple{LK.PL_local_data{T}, Tuple{Int, Union{Int, T}}}, false),
    (LK._PL_unregister_keys, Tuple{LK.PL_local_data{T}, Int, Vector{UInt64}}, false),
    (
        LK.PL_unify_blob,
        Tuple{LK.PL_local_data{T}, Int, Vector{UInt8}, Int, LK.PL_blob_t}, false
    ),
    (
        LK.PL_put_blob,
        Tuple{LK.PL_local_data{T}, Int, Vector{UInt8}, Int, LK.PL_blob_t}, false
    ),
    (LK.PL_predicate_info, Tuple{LK.PL_global_data{T}, LK.Procedure{T}}, false),
    (
        LK.bindExtensions,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, String,
            Tuple{LK.PL_extension{typeof(LK.pl_get_flag2_va)}}, Int
        },
        false
    )
)

# FLI8: pl-fli.c's PUT family and the string unifications (src/pl-fli.jl), over each term type. Each is the C function's own work;
# none is allocation-free (a string, an atom or a list is built).
_manifest_fli8(::Type{T}) where {T} = (
    (LK.PL_put_pointer, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.PL_unify_pointer, Tuple{LK.PL_local_data{T}, Int, Int}, false)
)

# FLI9: pl-fli.c's GET family (src/pl-fli.jl), over each term type. Each is the C function's own work; PL_get_nchars and
# PL_get_text_as_atom build a text, an atom or a byte vector, so none of them is allocation-free.
_manifest_fli9(::Type{T}) where {T} = (
    (LK.PL_get_uint64, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_get_compound_name_arity_sz, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_get_compound_name_arity, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_get_module, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.PL_get_arg_sz, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false),
    (LK.PL_get_arg, Tuple{LK.PL_local_data{T}, Int, Int, Int}, false)
)

# FLI10: pl-fli.c's multi-value readers, the atom text readers, the functor readers and PL_term_type (src/pl-fli.jl), over each term type. They build vectors, texts
# and tuples, so none of them is allocation-free. PL_get_list_slice takes a callable: a singleton function type, as a caller's is.
_manifest_fli10_slice_cb(elem, n) = true
_manifest_fli10(::Type{T}) where {T} = (
    (LK._arg_value, Tuple{LK.PL_local_data{T}, Int, UInt32}, false),
    (LK.PL_get_arg_values, Tuple{LK.PL_local_data{T}, Int, Int, Int, UInt32}, false),
    (
        LK.PL_get_list_slice,
        Tuple{
            LK.PL_local_data{T}, Int, Int, Int, typeof(_manifest_fli10_slice_cb), UInt32
        },
        false
    )
)

# FLI11: pl-fli.c's module and predicate lookups (src/pl-fli.jl), over each term type. A lookup may enter a table, so none is
# allocation-free.
_manifest_fli11(::Type{T}) where {T} = (
    (LK.PL_context, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_new_module, Tuple{LK.PL_local_data{T}, T}, false),
    (LK.PL_pred, Tuple{LK.PL_local_data{T}, LK.word, LK.module_t{T}}, false),
    (LK.PL_pred, Tuple{LK.PL_local_data{T}, LK.word, Nothing}, false),
    (LK.PL_predicate, Tuple{LK.PL_local_data{T}, String, Int, String}, false),
    (LK.PL_predicate, Tuple{LK.PL_local_data{T}, String, Int, Nothing}, false)
)

# FLIGAP1: pl-fli.c's API checks, unwind and initialise hooks, extension registration and init (src/pl-fli.jl), over each term type.
# The checks and the hook calls build error texts or call a function unknown at compile time: none is marked allocation-free.
_manifest_fligap1(::Type{T}) where {T} = (
    (LK.in_foreign_argv, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.in_query_arguments, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_term_t, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_user_term_t, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.check_functor_t, Tuple{LK.PL_local_data{T}, Tuple{T, Int}}, false),
    (LK.check_atom_t, Tuple{LK.PL_local_data{T}, T}, false),
    (LK.check_dict_key, Tuple{LK.PL_local_data{T}, T}, false),
    (LK.PL_abort_hook, Tuple{LK.PL_local_data{T}, Function}, false),
    (LK.cleanAbortHooks, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_abort_unhook, Tuple{LK.PL_local_data{T}, Function}, false),
    (LK.resetForeign, Tuple{LK.PL_local_data{T}}, false),
    (LK.PL_initialise_hook, Tuple{LK.PL_global_data{T}, Function}, false),
    (LK.initialiseForeign, Tuple{LK.PL_global_data{T}, Vector{String}}, false),
    (LK.cleanupInitialiseHooks, Tuple{LK.PL_global_data{T}}, false),
    (
        LK.PL_register_extensions_in_module,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, String,
            Tuple{LK.PL_extension{typeof(LK.pl_get_flag2_va)}}, Int
        },
        false
    ),
    (
        LK.PL_register_extensions,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T},
            Tuple{LK.PL_extension{typeof(LK.pl_get_flag2_va)}}, Int
        },
        false
    ),
    (
        LK.PL_load_extensions,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T},
            Tuple{LK.PL_extension{typeof(LK.pl_get_flag2_va)}}, Int
        },
        false
    ),
    (
        LK.register_foreignv,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, String, String, Int, Int, UInt8,
            Nothing
        },
        false
    ),
    (
        LK.PL_register_foreign_in_module,
        Tuple{
            LK.PL_global_data{T}, LK.PL_local_data{T}, String, String, Int, Int, UInt8,
            Nothing
        },
        false
    ),
    (
        LK.PL_register_foreign,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, String, Int, Int, UInt8, Nothing},
        false
    ),
    # FLIGAP2: PL_free_blob and the dispatch hook with its poll (pl-fli.c)
    (LK.PL_free_blob, Tuple{LK.PL_local_data{T}, UInt64}, false),
    (LK.PL_dispatch_hook, Tuple{LK.PL_global_data{T}, Ptr{Cvoid}}, false),
    (LK.input_on_stream, Tuple{LK.PL_local_data{T}, LK.IOSTREAM}, false),
    (
        LK.PL_dispatch,
        Tuple{LK.PL_global_data{T}, LK.PL_local_data{T}, LK.IOSTREAM, Int},
        false
    )
)

_manifest_g1gc3b(::Type{T}) where {T} = (
    (LK.gc_walk_state, Tuple{Int, Int, Int, Int}, false),
    (
        LK.mark_frame_var_gc,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_walk_state, LK.code},
        false
    ),
    (LK.clear_frame_var_gc, Tuple{LK.PL_local_data{T}, LK.gc_walk_state, LK.code}, false),
    (
        LK.mark_argp_gc,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.gc_walk_state},
        false
    ),
    (
        LK.walk_and_mark_gc,
        Tuple{
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.gc_walk_state,
            Vector{LK.code},
            Int,
            LK.code
        },
        false
    ),
    (
        LK.mergeTrailedAssignments,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int, Int, Int},
        false
    ),
    (
        LK.early_reset_vars,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.mark, Int, Int},
        false
    ),
    (LK.gc_slots_in_frame, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK._gc_is_trie_gen, Tuple{LK.localFrame{T}}, false),
    (
        LK.mark_alt_clauses,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, Int, LK.ClauseRef{T}},
        false
    ),
    (
        LK.early_reset_choicepoint,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.mark_state, Int},
        false
    ),
    (
        LK.mark_environments,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.mark_state, Int, Int},
        false
    ),
    (
        LK.mark_choicepoints,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.mark_state, Int},
        false
    ),
    (
        LK.mark_query_stacks,
        Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.mark_state, Int, Int, Int},
        false
    ),
    (LK.mark_stacks, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.vm_state}, false),
    (LK.mark_phase, Tuple{LK.PL_local_data{T}, LK.gc_mark_counts, LK.vm_state}, false),
    # the `vmi_state_of=` keyword methods (the collector's callers pass `nothing` or `get_vmi_state`; the CI of c3ea5903 named both as NOT CHECKED for dispatch)
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:vmi_state_of,), Tuple{Nothing}},
            typeof(LK.mark_stacks),
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.vm_state
        },
        false
    ),
    (
        Core.kwcall,
        Tuple{
            NamedTuple{(:vmi_state_of,), Tuple{Nothing}},
            typeof(LK.mark_phase),
            LK.PL_local_data{T},
            LK.gc_mark_counts,
            LK.vm_state
        },
        false
    ),
    (LK.unmark_environments, Tuple{LK.PL_local_data{T}, Int, UInt32}, false),
    (LK.unmark_choicepoints, Tuple{LK.PL_local_data{T}, Int, UInt32}, false),
    (LK.unmark_stacks, Tuple{LK.PL_local_data{T}, Int, Int, UInt32}, false),
    # term_hash/2: the hash of an atom or a ground value (the text and the payload are per type)
    (LK._atom_hash, Tuple{T}, false),
    (LK._atom_payload, Tuple{T}, false),
    (LK._gnd_data, Tuple{T, Bool}, false),
    (LK._sym_text_murmur, Tuple{T, UInt32}, false),
    (LK._gnd_big_data, Tuple{T, LK.NumKind}, false),
    (LK._userpred, Tuple{T}, true)   # pl-proc.c resetProcedure's `userpred` (the name's first byte, in place)
)

# WAM2 — pl-setup.c rows below; print_unhandled_exception is WAMGAP1's copy, PL_can_yield a row of the thread stack's query block.
_manifest_wam2(::Type{T}) where {T} = begin
    LD = LK.PL_local_data{T}
    (
        # (print_unhandled_exception: one copy, WAMGAP1's, its row is above)
        # pl-setup.c: PL_sigaction, pl_sigaction_t, emptyStack, gcPolicy (src/pl-setup.jl)
        (LK.pl_sigaction_t{T}, Tuple{}, false),
        (
            LK.PL_sigaction,
            Tuple{
                Vector{LK.sig_handler{T}}, Int, LK.pl_sigaction_t{T},
                LK.pl_sigaction_t{T}
            },
            false
        ),
        # (emptyStack takes no term type: its row is once, after the three _manifest_wam2 calls)
        (LK.gcPolicy, Tuple{LD, LK.gc_stack_policy, Int}, false),
        (LK._init_stack_params!, Tuple{LD, LK.gc_stack_policy}, false),
        # pl-trace.c: enlargeMinFreeStacks, pl_spy, pl_nospy (src/pl-trace.jl)
        (LK.enlargeMinFreeStacks, Tuple{LD, Int, Int, Int}, false),
        (LK.enlargeMinFreeStacks, Tuple{LD, Int, Int, Int, LD}, false),
        (LK.pl_spy, Tuple{LD, Int}, false),
        (LK.pl_nospy, Tuple{LD, Int}, false)
    )
end

# PLAT2/PLAT4 — the MS-Windows platform layer of pl-nt.c (src/pl-nt.jl). The methods that take no Win32 callable are checked here,
# the ones on a `NamedTuple` of callables or a `Function` are DISPATCH_EXEMPT rows below (the callable's type is the caller's).
_manifest_plat2(T) = begin
    LD = LK.PL_local_data{T}
    (
        (LK.get_showCmd, Tuple{LD, Int}, false),
        (LK.PL_shell_failed_error, Tuple{LD, String, Int}, false),
        (LK._shell_failed_text, Tuple{LD, String, String}, false)
    )
end

const _MANIFEST_PLAT2_FREE = (
    (LK.WinErrorLang, Tuple{}, false),
    (LK.DlState, Tuple{}, false),
    (LK.SystemDefaults, Tuple{}, false),
    (LK.StartupInfoW, Tuple{}, false),
    (LK.utf8towcs_buffer, Tuple{String}, false),
    (LK._addWcharBuffer!, Tuple{Vector{UInt16}, Int}, false),
    (LK._utf16_code_points, Tuple{Vector{UInt16}, Int}, false),
    (LK.strip_win_prefix, Tuple{Vector{UInt16}}, false),
    (LK._wcsncmp_eq, Tuple{Vector{UInt16}, String}, false),
    (LK.is_windows_abs_path, Tuple{Vector{UInt16}}, false),
    (LK.langid_num, Tuple{Vector{UInt16}}, false),
    (LK.PL_dlerror, Tuple{LK.DlState}, false)
)

# TAIL4: the single-name leftovers (src/pl-termwalk.jl, pl-prof.jl, pl-tabling.jl, pl-variant.jl, pl-rec.jl, pl-funct.jl), over term type T.
_manifest_tail4(::Type{T}) where {T} = (
    (LK.ac_clearTermAgenda, Tuple{LK.ac_term_agenda{T}}, false),
    (LK.prof_clear_environments, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.prof_clear_choicepoints, Tuple{LK.PL_local_data{T}, Int}, false),
    (LK.prof_clear_stacks, Tuple{LK.PL_local_data{T}, Int, Int}, false),
    (LK.sdg_init, Tuple{LK.PL_local_data{T}, LK.sdg_statics}, false),
    (LK.markAtomsRecord, Tuple{LK.PL_local_data{T}, LK.record{T}}, false),
    (LK.markAtomsRecord, Tuple{LK.PL_global_data{T}, LK.record{T}}, false),
    (LK.markAtomsRecord, Tuple{LK.PL_local_data{T}, LK.record{T}, typeof(identity)}, false)
)
# the rows that name no term type
const _MANIFEST_TAIL4_FREE = (
    (LK.FUNCTOR, Tuple{Int, Int}, true),
    (LK.sdg_statics, Tuple{}, false),
    (LK.add_node_buffer, Tuple{Vector{LK.vt_node}, LK.vt_node}, false)
)

# S13TEX3 — packages/ltx2htm: tex_types.jl, tex_read.jl, tex_write.jl (psfile.jl: _manifest_ltx2htm)
function _manifest_ltx2htm_tex(::Type{T}) where {T}
    LD = LK.PL_local_data{T}
    IN, PP, TK = LK.input, LK.ppcontext, LK.tex_token
    return (
        (LK._tex, Tuple{LD}, false),
        (LK._tex_openInputFile, Tuple{LD, String}, false),
        (LK._tex_openInputString, Tuple{LD, String}, false),
        (LK._tex_closeInput, Tuple{LD, IN}, false),
        (LK._tex_texfile, Tuple{LD}, false),
        (LK._tex_texline, Tuple{LD}, false),
        (LK._tex_lookupCommand, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_newCommand, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_lookupEnvironment, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_newEnvironment, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_error, Tuple{LD, Int, String, Int}, false),
        (LK._tex_warn, Tuple{LD, Int, String, Int}, false),
        (LK._tex_lookupFunction, Tuple{LD, String}, false),
        (
            LK._tex_parseArgSpec,
            Tuple{LD, String, Int, Vector{UInt8}, Int, Vector{LK.cmd_arg}},
            false
        ),
        (LK._tex_parseFuncSpec, Tuple{LD, Vector{UInt8}, Int}, false),
        (LK._tex_parseEnvSpec, Tuple{LD, String, Int, Vector{UInt8}, Int}, false),
        (LK._tex_parseCommandSpec, Tuple{LD, String, Int, Vector{UInt8}}, false),
        (LK._tex_parseCmdSpecs, Tuple{LD, String}, false),
        (LK._tex_getCommand, Tuple{LD, IN, Int}, false),
        (LK.pl_tex_command_property3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_read_commands1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_declare1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (
            LK.pl_tex_environment_function2_va,
            Tuple{LD, LK.term_t, Int, LK.control_t{T}},
            false
        ),
        (LK.pl_tex_command_function2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK._tex_put_token, Tuple{LD, TK, PP}, false),
        (LK._tex_get_string, Tuple{LD, LK.term_t, UInt32}, false),
        (LK._tex_token_command, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_token_environment, Tuple{LD, Vector{UInt8}}, false),
        (LK._tex_token_with_arguments!, Tuple{LD, TK, LK.term_t, Bool, Bool}, false),
        (LK._tex_token_arguments, Tuple{LD, LK.term_t, Int}, false),
        (LK.pl_put_tex_token1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_emit_spaces2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_debug2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_tell1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_tex_told0_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK._tex_html_text, Tuple{LD, LK.term_t, LK.term_t}, false),
        (LK.pl_put_html_token1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false)
    )
end

# S13SSL11 — packages/ssl/ssl4pl_install.jl
function _manifest_ssl4pl_install(::Type{T}) where {T}
    LD = LK.PL_local_data{T}
    GD = LK.PL_global_data{T}
    return (
        (LK.pl_ssl_context4_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_copy_context2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_negotiate5_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_add_certificate_key3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_set_options2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_property2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_debug1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_session2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_peer_certificate2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_ssl_peer_certificate_chain2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_load_crl2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_load_certificate2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_write_certificate3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_verify_certificate3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_load_private_key3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_load_public_key2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_system_root_certificates1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_certificate_field2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_verify_certificate_issuer2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_same_certificate2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_ssl4pl, Tuple{GD, LD, LK.module_t{T}}, false)
    )
end

# S13JANUS10 — library(janus) (packages/swipy). `_swipl_guard` and `_swipl_with_engine` have no row: their first
# argument is a closure of an `@cfunction` entry, which has no name; the entries' rows reach them.
function _manifest_janus(::Type{T}) where {T}
    GD, LD = LK.PL_global_data{T}, LK.PL_local_data{T}
    MOD = LK.module_t{T}
    return (
        # S13JANUS — packages/swipy/janus.jl
        (LK.py_debug, Tuple{LD, Int}, false),
        (LK.release_python_object, Tuple{LD, LK.word}, false),
        (LK.compare_python_object, Tuple{LD, LK.word, LK.word}, false),
        (LK.write_python_object, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.unify_py_obj, Tuple{LD, Int, LK.PyObjectPtr}, false),
        (LK.get_py_obj, Tuple{LK.py_api_t, LD, Int, Bool}, false),
        (LK.get_py_name, Tuple{LK.py_api_t, LD, Int, UInt32}, false),
        (LK.propagate_sys_exit, Tuple{LD, Int}, false),
        (LK.propagate_keyboard_interrupt, Tuple{LD}, false),
        (LK.check_error, Tuple{LK.py_api_t, LD, LK.PyObjectPtr}, false),
        # S13JANUS — packages/swipy/janus_from_prolog.jl
        (LK.py_add_to_dict, Tuple{LD, Int, Int, Tuple{LK.py_api_t, LK.PyObjectPtr}}, false),
        (
            LK.add_prolog_key_value_to_dict,
            Tuple{LK.py_api_t, LD, LK.PyObjectPtr, Int, Int, Int},
            false
        ),
        (LK.py_empty_dict, Tuple{LK.py_api_t, LD, Base.RefValue{LK.PyObjectPtr}}, false),
        (
            LK.py_from_prolog_curl,
            Tuple{LK.py_api_t, LD, Int, Base.RefValue{LK.PyObjectPtr}},
            false
        ),
        (
            LK.py_from_prolog_at1,
            Tuple{LK.py_api_t, LD, Int, Base.RefValue{LK.PyObjectPtr}},
            false
        ),
        (
            LK.py_fraction_from_rational,
            Tuple{LK.py_api_t, LD, Int, Base.RefValue{LK.PyObjectPtr}},
            false
        ),
        (
            LK.py_from_prolog,
            Tuple{LK.py_api_t, LD, Int, Base.RefValue{LK.PyObjectPtr}},
            false
        ),
        # S13JANUS — packages/swipy/janus_unify.jl
        (LK._unify_import_attr, Tuple{LK.py_api_t, LD, String, String}, false),
        (LK.PyEnum_Check, Tuple{LK.py_api_t, LD, LK.PyObjectPtr}, false),
        (LK.py_unify_enum, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr}, false),
        (LK.func_Fraction, Tuple{LK.py_api_t, LD}, false),
        (LK.py_unify_fraction, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr}, false),
        (LK.py_unify_long, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr}, false),
        (LK.py_unify_unicode, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        (LK.py_unify_tuple, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        (LK.py_unify_sequence, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        (LK.py_unify_iter, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        (LK.py_unify_set, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        (
            LK.py_unify_portable_dict,
            Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16},
            false
        ),
        (LK.py_unify_dict, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16, Int}, false),
        (LK.py_unify_constant, Tuple{LD, Int, T}, false),
        (LK.py_unify, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr, UInt16}, false),
        # S13JANUS — packages/swipy/janus_call.jl
        (LK._janus_call_api, Tuple{LK.py_api_t, LD}, false),
        (LK.py_eval, Tuple{LK.py_api_t, LD, LK.PyObjectPtr, Int}, false),
        (LK.unchain, Tuple{LK.py_api_t, LD, Int, Base.RefValue{LK.PyObjectPtr}}, false),
        (LK.get_conversion_options, Tuple{LD, Int, Base.RefValue{UInt16}}, false),
        (LK.py_call3, Tuple{LD, Int, Int, Int}, false),
        (LK.py_call2, Tuple{LD, Int, Int}, false),
        (LK.py_call1, Tuple{LD, Int}, false),
        (LK.py_setattr, Tuple{LD, Int, Int, Int}, false),
        # S13JANUS — packages/swipy/mod_swipl.jl
        (LK.is_unwind_exception, Tuple{LD, Int}, false),
        (LK.is_halt_exception, Tuple{LD, Int}, false),
        (LK.Py_SetPrologError, Tuple{LK.mod_swipl_api_t, LD, Int}, false),
        (LK.unify_input, Tuple{LK.mod_swipl_api_t, LD, Int, Int, LK.PyObjectPtr}, false),
        (
            LK.swipl_call,
            Tuple{LK.mod_swipl_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (LK.py_obj_to_atom, Tuple{LK.mod_swipl_api_t, LD, LK.PyObjectPtr, String}, false),
        (
            LK.swipl_apply_once,
            Tuple{LK.mod_swipl_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_cmd,
            Tuple{LK.mod_swipl_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        # S13JANUS — packages/swipy/mod_swipl_module.jl
        (
            LK.swipl_open_query,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_next_solution,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_close_query,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_attach_engine,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_erase,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (
            LK.swipl_initialize,
            Tuple{LK.mod_swipl_module_api_t, LD, LK.PyObjectPtr, LK.PyObjectPtr},
            false
        ),
        (LK._swipl_initialize_janus, Tuple{LK.mod_swipl_module_api_t, GD, LD}, false),
        (LK.mod_swipl_module_inittab, Tuple{LK.mod_swipl_module_api_t, LD}, false),
        (LK.py_find_library, Tuple{LD, Tuple{String}}, false),
        (LK.install_janus_library, Tuple{GD, LD, MOD}, false),
        # S13JANUS — packages/swipy/janus_init.jl
        (LK._py_atom_text, Tuple{LD, T}, false),
        (LK.py_register_module, Tuple{LK.py_api_t, LD, Int, Int, UInt32}, false),
        (LK.get_py_module, Tuple{LK.py_api_t, LD, Int}, false),
        (LK.py_update_module_cache, Tuple{LD, Int}, false),
        (LK.py_import, Tuple{LD, Int, Int}, false),
        (LK.get_py_initial_target, Tuple{LK.py_api_t, LD, Int, Bool}, false),
        (LK.builtin_function, Tuple{LK.py_api_t, LD, LK.PyObjectPtr, T}, false),
        (LK.py_scope, Tuple{LK.py_api_t, LD, T}, false),
        (LK.py_record, Tuple{LK.py_api_t, LD, Int}, false),
        (LK.py_unify_record, Tuple{LK.py_api_t, LD, Int, LK.PyObjectPtr}, false),
        (LK.py_free_record, Tuple{LK.py_api_t, LD, LK.PyObjectPtr}, false),
        (LK.py_is_record, Tuple{LK.py_api_t, LD, LK.PyObjectPtr}, false),
        (LK.py_thread_exitted, Tuple{GD, LD, Nothing}, false),
        (LK.py_init, Tuple{LD}, false),
        (LK._py_wchars, Tuple{LD, Int}, false),
        (LK.py_initialize_, Tuple{LD, Int, Int, Int}, false),
        (LK.py_gil_ensure, Tuple{LD}, false),
        # S13JANUS — packages/swipy/janus_run.jl
        (LK._py_iter_context, Tuple{LK.control_t{T}}, false),
        (LK.py_iter3, Tuple{LD, Int, Int, Int, LK.control_t{T}}, false),
        (LK.py_iter2, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.py_with_gil, Tuple{LD, Int}, false),
        (LK.py_gil_owner, Tuple{LD, Int}, false),
        (LK.py_run, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.py_str, Tuple{LD, Int, Int}, false),
        (LK.py_free, Tuple{LD, Int}, false),
        (LK.py_is_object, Tuple{LD, Int}, false),
        (LK.pl_py_initialize__va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_finalize_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_import__va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_call1_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_call2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_call3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_iter2_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_iter3_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_setattr_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_run_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_free_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_is_object_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_with_gil_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_gil_owner_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_str_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_debug_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.pl_py_update_module_cache_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_janus, Tuple{GD, LD, MOD}, false)
    )
end

# The functions of the s16 stack (idg tail), merged on the S13 lineage: the entries that name a term type, then those that
# name none (listed once). Struct constructors are not listed (`owned_methods` leaves them out).
function _manifest_s16(::Type{T}) where {T}
    GD, LD = LK.PL_global_data{T}, LK.PL_local_data{T}
    return (
        (LK.add_option, Tuple{LD, Int, LK.word, T}, false),               # pl-files.c
        (LK.unallocProcedureSymbol, Tuple{GD, Tuple{UInt64, Int}, LK.Procedure{T}}, false),
        (
            LK.unallocProcedureSymbol,
            Tuple{GD, Tuple{UInt64, Int}, LK.Procedure{T}, LD},
            false
        ),
        (
            LK.copyOperatorSymbol,
            Tuple{LK.atoms_t, LK.atom_symbols{T}, T, LK._operator{T}},
            false
        ),
        (
            LK.freeOperatorSymbol,
            Tuple{LK.atoms_t, LK.atom_symbols{T}, T, LK._operator{T}},
            false
        ),
        (LK.agc_handler, Tuple{LD, Int, Bool}, false),
        (LK.freeStacks!, Tuple{LD}, false),
        (LK.push_var, Tuple{T, LK.sha1_state}, false),                    # pl-termhash.c
        (LK.push_attvar, Tuple{T, LK.sha1_state}, false),
        # the `write` and `save` slots of the clause, record, undo and closure blobs
        (LK.write_clause_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_clause_ref, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.write_record_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.write_undo_ref, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.save_undo_ref, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.save_closure, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.write_closure, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        # rows that name the term type: they stood in the type-free tuple below, where `T` is not defined
        (LK.Sopen_iri_or_file, Tuple{LD, String, String}, false),         # pl-stream.c
        (LK.PL_mb_text, Tuple{LD, LK.PL_chars_t, UInt32}, false),         # pl-text.c
        (LK.walk_and_mark, Tuple{GD, LK.walk_state, Vector{LK.code}, Int, LK.code}, false)
    )
end

const _MANIFEST_S16_FREE = (
    (LK.default_realloc, Tuple{Ptr{Cvoid}, Int, Int}, false),             # pl-bf.c
    (LK.default_free, Tuple{Ptr{Cvoid}, Int}, false),
    (
        LK._strncasecmp0,
        Tuple{Base.CodeUnits{UInt8, String}, Base.CodeUnits{UInt8, String}, Int},
        false
    ),  # pl-debug.c
    (LK._strtol10, Tuple{String}, false),
    (LK.unallocList, Tuple{Vector{Int}}, false),                          # pl-modul.c
    (LK.initAltSignalStack, Tuple{LK.alt_signal_stack}, false),           # pl-setup.c
    (LK._string_addUTF8Buffer, Tuple{Vector{UInt8}, Int}, false),         # pl-string.c
    (LK.dummy_handler, Tuple{LK.exit_wait_state, Int}, false),            # pl-thread.c
    (LK.gettid, Tuple{}, false)
)

# S13MROW: rows for the methods the S13JET5 run reported as having none. The callables below
# are concrete stand-ins for the callback arguments of the methods that take one.
_manifest_s13mrow_code()::Nothing = nothing
_manifest_s13mrow_make(atrie)::Bool = true
_manifest_s13mrow_iri(path::String, mname::Symbol)::Nothing = nothing

function _manifest_s13mrow(::Type{T}) where {T}
    GD, LD = LK.PL_global_data{T}, LK.PL_local_data{T}
    return (
        # S13R5F3: the generic functions the coverage check named
        (LK.get_raw_form_data, Tuple{LD}, false),
        (
            LK.memfile_permission_error,
            Tuple{LD, String, Int, String, Int, String, String},
            false
        ),
        (LK.memfile_domain_error, Tuple{LD, String, Int, Int, String}, false),
        (LK.alreadyOpen, Tuple{LD, Int, String}, false),
        (LK.get_size_mf, Tuple{LD, LK.clib_memfile, LK.IOENC}, false),
        (LK.can_modify_memory_file, Tuple{LD, Int, LK.clib_memfile}, false),
        (LK.get_offset, Tuple{LD, Int, LK.clib_memfile, LK.IOENC}, false),
        (LK.memory_file_to_text, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.get_size_or_var, Tuple{LD, Int}, false),
        (LK.nbio_fcntl, Tuple{LD, LK.plsocket, Cint, Cint}, false),
        (LK.nbio_setopt_nonblock, Tuple{LD, LK.plsocket}, false),
        (LK.nbio_setopt_device, Tuple{LD, LK.plsocket, Vector{UInt8}}, false),
        (
            LK.nbio_recvfrom,
            Tuple{LD, LK.plsocket, Vector{UInt8}, Vector{UInt8}, Base.RefValue{UInt32}},
            false
        ),
        (LK.nbio_sendto, Tuple{LD, LK.plsocket, Vector{UInt8}, Vector{UInt8}}, false),
        (LK.nbio_get_ip6, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.nbio_get_ip, Tuple{LD, Int32, Int, Vector{UInt8}}, false),
        (LK.nbio_unify_ip6, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.nbio_unify_addr, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.get_representation, Tuple{LD, Int}, false),
        (LK.get_as, Tuple{LD, Int}, false),
        (LK.af_unix_address, Tuple{LD, Int, Int}, false),
        (LK.af_unix_connect, Tuple{LD, LK.plsocket, Int}, false),
        (LK.af_unix_bind, Tuple{LD, LK.plsocket, Int}, false),
        (LK._unify_addrinfo_list, Tuple{LD, Int, Ptr{LK.addrinfo}}, false),
        (LK.globalBlob, Tuple{LD, Int}, false),
        (LK.cleanup_bags, Tuple{LD}, false),
        (LK.markAtomsAnswers, Tuple{LD, LK.record{T}}, false),
        (LK.markAtomsFindall, Tuple{LD}, false),
        (LK.fetchop, Tuple{GD, Vector{LK.code}, Int}, false),
        (LK.fix_firstvars, Tuple{GD, LK.Code{T}, LK.Code{T}}, false),
        (LK._value_blob!, Tuple{LD, T}, false),
        (LK._value_cells, Tuple{T}, false),
        (LK.considerClauseGC!, Tuple{GD, LD}, false),
        (LK.initOSSignals!, Tuple{GD, LD}, false),
        (LK.closeOSSignals!, Tuple{GD}, false),
        (LK.freePrologThread!, Tuple{GD, LD, Bool}, false),
        (LK.create_indirect, Tuple{LK.indirect_table{T}, Int, T}, false),
        (LK.gsize_indirect, Tuple{LK.indirect_table{T}, LK.word}, false),
        (LK.discardChoicesAfter, Tuple{LD, Int, LK.finished, Int}, false),
        (LK.dbg_discardChoicesAfter, Tuple{LD, Int, LK.finished, Int}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:addr2line,), Tuple{typeof(LK._cstack_no_addr2line)}},
                typeof(LK.bstore_print_backtrace_named),
                LD,
                LK.btrace,
                String
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:epilog,), Tuple{Bool}},
                typeof(LK.main),
                GD,
                LD,
                Vector{String}
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:gai,), Tuple{Bool}},
                typeof(LK.nbio_error),
                LD,
                Int
            },
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:herrno,), Tuple{Bool}},
                typeof(LK.nbio_error),
                LD,
                Int
            },
            false
        ),
        (Base.deepcopy_internal, Tuple{LK.clib_schedule{T}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
        (Base.deepcopy_internal, Tuple{LK.trie_table{LK.trie{T}}, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
        # src/pl-setup.jl: the delivery of operating-system signals
        (LK._os_signals_raise!, Tuple{GD, LD, LK.os_signals_t, Bool}, false),
        (LK._os_signals_wait, Tuple{GD, LD, LK.os_signals_t}, false),
        (LK.os_signals_turn!, Tuple{LD, Bool}, false),
        # src/pl-fli.jl, src/pl-alloc.jl
        (LK._record_atom_symbol!, Tuple{LD, UInt64, LK.PL_chars_t}, false),
        (LK._string_code_points, Tuple{T}, false),
        (
            LK.COMPLETE_WORKLIST,
            Tuple{typeof(_manifest_s13mrow_code), LD, LK.trie{T}},
            false
        ),
        (LK._trace_gc_line, Tuple{LD, LK.gc_stat}, false),
        (LK._fli_get_uint64_ex, Tuple{LD, Int}, false),
        (LK._locale_word_serial, Tuple{LD, LK.word}, false),
        (LK._memfile_of_bytes, Tuple{GD, Vector{UInt8}}, false),
        (LK.PL_action, Tuple{GD, LD, Int, Int}, false),
        (LK.pl_gethostname1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_getpriority3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.PL_get_trace_context, Tuple{LD, Int}, false),
        (LK.pl_host_address3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:os_signals,), Tuple{Bool}},
                typeof(LK.PL_initialise!),
                GD,
                LD,
                Vector{String}
            },
            false
        ),
        (LK.pl_insert_memory_file_3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_atom_to_memory_file_2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_delete_memory_file_3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_free_memory_file_1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.pl_memory_file_line_position_4_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_memory_file_substring_5_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.pl_memory_file_to_atom_2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_memory_file_to_atom_3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.pl_memory_file_to_codes_2_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_memory_file_to_codes_3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_memory_file_to_string_2_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            LK.pl_memory_file_to_string_3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (LK.pl_new_memory_file_1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_open_memory_file_3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_open_memory_file_4_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (
            LK.PL_register_foreign_in_module,
            Tuple{GD, LD, String, String, Int, Int, UInt8},
            false
        ),
        (LK.PL_register_foreign, Tuple{GD, LD, String, Int, Int, UInt8}, false),
        (LK.pl_setpriority3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.PL_set_trace_action, Tuple{LD, Int}, false),
        (LK.pl_size_memory_file_2_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.pl_size_memory_file_3_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.PL_unify_term, Tuple{GD, LD, Int, Int, Int}, false),
        (
            LK.pl_utf8_position_memory_file_3_va,
            Tuple{LD, Int, Int, LK.foreign_context{T}},
            false
        ),
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:addr2line,), Tuple{typeof(LK._cstack_no_addr2line)}},
                typeof(LK.print_trace),
                LD,
                LK.btrace,
                Int
            },
            false
        ),
        (LK.put_socket_domain, Tuple{LD, Int, Cint}, false),
        (LK.put_socket_type, Tuple{LD, Int, Cint}, false),
        (LK.replacedBreak, Tuple{GD, Vector{LK.code}, Int}, false),
        (LK.replacedBreakUnlocked, Tuple{GD, Vector{LK.code}, Int}, false),
        (LK.reserve_indirect, Tuple{LK.indirect_table{T}, T}, false),
        (LK.ResetTty, Tuple{LD, LK.IOSTREAM, LK.IOSTREAM}, false),
        (LK.ResetTty, Tuple{LD, LK.IOSTREAM, LK.IOSTREAM, LK.IOSTREAM}, false),
        (LK.reset_variant_node, Tuple{LD, LK.trie{T}, Int}, false),
        (LK.reset_variant_tables, Tuple{LD}, false),
        (LK.resortDictsInClause, Tuple{LD, LK.Clause{T}}, false),
        (LK.resortDictsInCodes, Tuple{LD, LK.Code{T}, LK.Code{T}}, false),
        (
            LK.setSupervisor!,
            Tuple{GD, LK.Definition{T}, Vector{LK.code}, Vector{LK.ClauseRef{T}}},
            false
        ),
        (LK.setTimeEventAbs, Tuple{LK.clib_event{T}, Float64}, false),
        (LK.setTimeEvent, Tuple{LK.clib_event{T}, Float64}, false),
        (LK.stepPC, Tuple{GD, LK.Code{T}}, false),
        (LK.stepPC_unlocked, Tuple{GD, LK.Code{T}}, false),
        (LK.udp_receive4_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.udp_send4_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.udp_socket1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.unify_address, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.unify_text, Tuple{LD, Int, Int, LK.PL_chars_t, Int}, false),
        (LK.unix_domain_socket1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.tcp_debug1_va, Tuple{LD, Int, Int, LK.foreign_context{T}}, false),
        (LK.unquoted_atom, Tuple{T, Int}, false),
        (LK.vwarning, Tuple{GD, LD, String}, false),
        (LK.with_new_idg, Tuple{typeof(_manifest_s13mrow_make), LD, LK.trie{T}}, false),
        (LK.writeBlob, Tuple{UInt64, LK.write_options{T}}, false),
        (LK.write_wchars, Tuple{Vector{Char}, Int, Int, Int, LK.write_options{T}}, false)
    )
end

const _MANIFEST_S13MROW_FREE = (
    (LK.ACQUIRE_DTOA_LOCK, Tuple{Int}, true),
    (LK.Balloc, Tuple{Int}, false),
    (LK.Bcopy, Tuple{LK.Bigint, LK.Bigint}, true),
    (LK.Bfree, Tuple{LK.Bigint}, true),
    (LK._c_bytes, Tuple{Ptr{UInt8}}, false),
    (LK._c_close, Tuple{Int}, false),
    (LK._c_dup2, Tuple{Int, Int}, false),
    (LK._c_fcntl, Tuple{Int, Cint, Int}, false),
    (LK._c_getsid, Tuple{Int}, false),
    (LK._c_ioctl, Tuple{Int, Culong, Int}, false),
    (LK._c_isatty, Tuple{Int}, false),
    (LK._c_open, Tuple{String, Cint}, false),
    (LK._c_random, Tuple{}, true),
    (LK._c_setsid, Tuple{}, true),
    (
        LK._c_sigaction,
        Tuple{Int, Base.RefValue{LK.SigAction}, Base.RefValue{LK.SigAction}},
        false
    ),
    (LK._c_sigaddset, Tuple{Base.RefValue{LK.SigSet}, Int}, false),
    (LK._c_sigdelset, Tuple{Base.RefValue{LK.SigSet}, Int}, false),
    (LK._c_sigemptyset, Tuple{Base.RefValue{LK.SigSet}}, true),
    (LK._c_sigfillset, Tuple{Base.RefValue{LK.SigSet}}, true),
    (LK._c_sigismember, Tuple{Base.RefValue{LK.SigSet}, Int}, false),
    (
        LK._c_sigprocmask,
        Tuple{Cint, Base.RefValue{LK.SigSet}, Base.RefValue{LK.SigSet}},
        false
    ),
    (LK._cstack_a2l_eof, Tuple{IOBuffer}, false),
    (LK._c_tcgetattr, Tuple{Int, Base.RefValue{LK.Termios}}, false),
    (LK._c_tcgetsid, Tuple{Int}, false),
    (LK._c_tcsetattr, Tuple{Int, Base.RefValue{LK.Termios}}, false),
    (LK._c_ttyname_r, Tuple{Int, Vector{UInt8}}, false),
    (LK._dtoa_double, Tuple{UInt32, UInt32}, true),
    (LK._fli_chars_text, Tuple{Int, Int, Vector{UInt8}}, false),
    (LK._fmt_c_printf_float, Tuple{Float64, Int, Int, Bool}, false),
    (LK._fn_string, Tuple{String}, false),
    (LK.FREE_DTOA_LOCK, Tuple{Int}, true),
    (LK._mf_skip_utf8_out, Tuple{LK.clib_memfile, Int, Int}, true),
    (LK._new_clib_memfile, Tuple{}, false),
    (LK.release_memfile, Tuple{LK.clib_memfile}, false),
    (LK._os_handle_close!, Tuple{LK.os_signals_t, Int}, false),
    (LK._os_mask_sync!, Tuple{LK.os_signals_t}, false),
    (LK._os_sigmask, Tuple{Int, Int}, false),
    (LK._os_signal_cb, Tuple{Ptr{Cvoid}, Cint}, false),
    (LK._os_signal_size, Tuple{}, false),
    (LK._os_signal_sync!, Tuple{LK.sig_handler, Int}, false),
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.PlldState{IO}}}, false),
    (LK.pool_alloc, Tuple{LK.bs_pool, Int, Int}, true),
    (LK.pool_create, Tuple{LK.bs_pool}, false),
    (LK.pow5mult, Tuple{LK.Bigint, Int}, false),
    (LK.PutOpenToken, Tuple{Int, LK.IOSTREAM, Int, Int}, false),
    (LK.PutToken, Tuple{String, LK.IOSTREAM, Int, Int}, false),
    (LK.quorem, Tuple{LK.Bigint, LK.Bigint}, false),
    (LK.rshift, Tuple{LK.Bigint, Int}, false),
    (LK.rv_alloc, Tuple{Int}, false),
    (LK.set_sighandler, Tuple{LK.os_signals_t, Int, Int}, false),
    (
        LK.Sfilter_control,
        Tuple{LK.hash_context{LK.md5_state_t}, Int, Base.RefValue{Int}},
        false
    ),
    (LK.sizeof_sockaddr_domain, Tuple{Cint}, true),
    (LK.sizeof_supervisor, Tuple{LK.PL_code_data, Vector{LK.code}}, false),
    (LK.Sopen_iri_or_file, Tuple{String, String, typeof(_manifest_s13mrow_iri)}, false),
    (LK.var_name_ptr, Tuple{Int}, false),
    (LK.write_memfile, Tuple{LK.clib_memfile, Vector{UInt8}, Int, Int}, false)
)

# Rows of the per-type tables above whose argument types name no term type: listed once here, a per-type table would repeat them.
const _MANIFEST_ONCE_FREE = (
    # S13TTL (packages/semweb/turtle_types.jl, turtle.jl)
    (Base.Enums._enum_hash, Tuple{LK.ttl_resource_type, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ttl_object_type, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ttl_error_mode, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ttl_format, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ttl_recover_mode, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.ttl_number_type, UInt64}, false),
    (LK.ttl_wcs, Tuple{String}, false),
    (LK.ttl_wcslen, Tuple{Vector{UInt32}}, false),
    (LK.ttl_wcsdup, Tuple{Vector{UInt32}}, false),
    (LK.ttl_addBuf, Tuple{Vector{UInt32}, Int}, false),
    (LK.ttl_char_type, Tuple{Int}, false),
    (LK.ttl_is_ws, Tuple{Int}, false),
    (LK.ttl_is_eol, Tuple{Int}, false),
    (LK.ttl_is_digit, Tuple{Int}, false),
    (LK.ttl_is_scheme_char, Tuple{Int}, false),
    (LK.ttl_is_lang_char, Tuple{Int, Int}, false),
    (LK.ttl_is_local_escape, Tuple{Int}, false),
    (LK.ttl_is_iri_char, Tuple{Int}, false),
    (LK.ttl_hexd, Tuple{Int}, false),
    (LK.ttl_init_hash_map, Tuple{LK.ttl_hash_map, Int}, false),
    (LK.ttl_clear_hash_table, Tuple{LK.ttl_hash_map}, false),
    (LK.ttl_wcs_hash, Tuple{Vector{UInt32}}, false),
    (LK.ttl_lookup_hash_map, Tuple{LK.ttl_hash_map, Vector{UInt32}}, false),
    (LK.ttl_add_hash_map, Tuple{LK.ttl_hash_map, LK.ttl_hash_cell}, false),
    (
        LK.ttl_add_string_hash_map,
        Tuple{LK.ttl_hash_map, Vector{UInt32}, Vector{UInt32}},
        false
    ),
    (LK.ttl_EOP, Tuple{UInt32}, false),
    (LK.ttl_cpAfterPath, Tuple{Vector{UInt32}, Int, Int}, false),
    (LK.ttl_url_skip_to_path, Tuple{Vector{UInt32}}, false),
    (LK.ttl_canonicaliseResourcePath, Tuple{Vector{UInt32}}, false),
    (LK._ttl_wcs, Tuple{Vector{UInt32}}, false),
    (LK.ttl_wcis_pn_chars_u, Tuple{Int}, false),
    (LK.ttl_wcis_pn_chars, Tuple{Int}, false),
    (LK.ttl_starts_plx, Tuple{Int}, false),
    (LK.ttl_pn_local_start, Tuple{Int}, false),
    (LK.ttl_my_wcscasecmp, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.ttl_parser_number, Tuple{Vector{UInt8}}, false),
    (LK.ttl_skip_plx, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.ttl_is_pn_local, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.ttl_wskip_plx, Tuple{Vector{UInt32}, Int, Int}, false),
    (LK.ttl_wis_pn_local, Tuple{Vector{UInt32}, Int, Int}, false),
    (LK.ttl_put_uesc, Tuple{LK.IOSTREAM, Int}, false),
    (LK.ttl_write_long_q, Tuple{LK.IOSTREAM}, false),
    (LK.ttl_wr_is_local_escape, Tuple{Int}, false),
    (LK.ttl_write_pn_local_text, Tuple{LK.IOSTREAM, Vector{UInt32}}, false),
    (
        LK.ttl_write_pn_local_text,
        Tuple{LK.IOSTREAM, SubArray{UInt8, 1, Vector{UInt8}, Tuple{UnitRange{Int}}, true}},
        false
    ),
    # S13RDF1 (packages/semweb/turtle_chars.jl, ntriples.jl)
    (LK.wcis_pn_chars_base, Tuple{Int}, true),
    (LK.wcis_pn_chars_extra, Tuple{Int}, true),
    (LK.nt_is_ws, Tuple{Int}, true),
    (LK.nt_is_eol, Tuple{Int}, true),
    (LK.nt_is_lang_char1, Tuple{Int}, true),
    (LK.nt_is_lang_char, Tuple{Int}, true),
    (LK.nt_hexd, Tuple{Int}, true),
    (LK.wcis_pn_chars_u, Tuple{Int}, true),
    (LK.wcis_pn_chars_du, Tuple{Int}, true),
    (LK.wcis_pn_chars, Tuple{Int}, true),
    (LK.nt_addBuf, Tuple{Vector{UInt32}, Int}, false),
    (LK.nt_skip_ws, Tuple{LK.IOSTREAM, Int}, false),
    (LK.skip_comment_line, Tuple{LK.IOSTREAM}, false),
    (LK.acquire_undo_blob, Tuple{Nothing, UInt64}, false),
    (LK.acquire_undo_blob, Tuple{UInt64}, false),
    (LK.nextStackSizeAbove, Tuple{Int}, true),
    (LK._request_bytes, Tuple{Int}, true),
    (LK.unlock_set, Tuple{ReentrantLock}, false),
    (LK.unlock_set, Tuple{Nothing}, false),
    (LK.dep_free_queue, Tuple{LK.PL_local_data{LK.DefaultTerm}, Vector{Int}}, false),
    (LK.Pause, Tuple{Nothing, Float64}, false),
    (LK._c_cfmakeraw, Tuple{Base.RefValue{LK.Termios}}, false),
    (LK.ERR_get_error, Tuple{}, true),
    (LK.ERR_error_string_n, Tuple{Culong}, false),
    (LK.ssl_error_components, Tuple{Vector{UInt8}}, false),
    (LK.ssl_set_debug, Tuple{Int}, true),
    (LK.ssl_set_debug, Tuple{Int, Base.RefValue{Int}}, true),
    (LK.ssl_deb, Tuple{Int, String}, false),
    # src/pl-bag.jl, src/pl-thread.jl, src/pl-string.jl, src/pl-alloc.jl, src/pl-write.jl, src/pl-allocpool.jl, src/os/dtoa.jl
    (LK._pool_roundup, Tuple{Int, Int}, false),
    (LK._pool_tmp_nalloc, Tuple{Int}, false),
    (LK._procps_read, Tuple{Int, Vector{UInt8}}, false),
    (LK._string_backSkipUTF8, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK._tmp_mmapped_ptr, Tuple{Ptr{Cvoid}}, false),
    (LK.needSpace, Tuple{Int, LK.IOSTREAM, Int, Int}, false),
    (LK.new_alloc_pool, Tuple{String, Int, Nothing}, false),
    (LK.new_alloc_pool, Tuple{String, Int, ReentrantLock}, false),
    (LK.nrv_alloc, Tuple{Base.CodeUnits{UInt8, String}, Int}, false),
    # S13R5F3: the functions without a term type the coverage check named
    (LK.hexdig_init, Tuple{}, false),
    (LK.listBlocked, Tuple{}, false),
    (LK.md5_word, Tuple{Vector{UInt8}, Int, Int, Int}, false),
    (LK.empty_memory_file, Tuple{LK.clib_memfile}, false),
    (LK.clean_memory_file, Tuple{LK.clib_memfile}, false),
    (LK.destroy_memory_file, Tuple{LK.clib_memfile}, false),
    (LK.memfile_nextsize, Tuple{Int}, false),
    (LK.ensure_gap_size, Tuple{LK.clib_memfile, Int}, false),
    (LK.move_gap_to, Tuple{LK.clib_memfile, Int}, false),
    (LK.atom_to_encoding, Tuple{String}, false),
    (LK.memfile_utf8_skip_char, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.nbio_setopt_dispatch, Tuple{LK.plsocket, Bool}, false),
    (LK.hi0bits, Tuple{UInt32}, false),
    (LK.lo0bits, Tuple{UInt32}, false),
    (LK.lshift, Tuple{LK.Bigint, Int}, false),
    (LK.htinit, Tuple{Vector{UInt8}, Base.CodeUnits{UInt8, String}, Int}, false),
    (LK.any_on, Tuple{LK.Bigint, Int}, false),
    (LK.increment, Tuple{LK.Bigint}, false),
    (LK.dshift, Tuple{LK.Bigint, Int}, false),
    (LK.gethex, Tuple{Vector{UInt8}, Int, Int, Int}, false),
    (LK._gethex_digit, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK._word0, Tuple{Float64}, false),
    (LK._word1, Tuple{Float64}, false),
    (LK.multadd, Tuple{LK.Bigint, Int, Int}, false),
    (LK.i2b, Tuple{Int}, false),
    (LK.mult, Tuple{LK.Bigint, LK.Bigint}, false),
    (LK.cmp_Bigint, Tuple{LK.Bigint, LK.Bigint}, false),
    (LK.diff_Bigint, Tuple{LK.Bigint, LK.Bigint}, false),
    (LK.d2b, Tuple{Float64}, false),
    (LK.freedtoa, Tuple{Vector{UInt8}}, false),
    (LK.dtoa, Tuple{Float64, Int, Int}, false),
    (LK.s2b, Tuple{Vector{UInt8}, Int, Int, Int, UInt32, Int}, false),
    (LK.ulp, Tuple{Float64}, true),
    (LK.b2d, Tuple{LK.Bigint}, false),
    (LK.ratio, Tuple{LK.Bigint, LK.Bigint}, false),
    (LK.match_dtoa, Tuple{Vector{UInt8}, Int, String}, false),
    (LK.hexnan, Tuple{Vector{UInt8}, Float64, Int}, false),
    (LK.sulp, Tuple{Float64, LK.BCinfo}, false),
    (LK.bigcomp, Tuple{Float64, Vector{UInt8}, Int, LK.BCinfo}, false),
    (LK.strtod, Tuple{Vector{UInt8}, Int}, false),
    (LK._tmp_size_ptr, Tuple{Ptr{Cvoid}}, false),
    (LK.init_mem_pool, Tuple{LK.mem_pool}, false),
    (LK.alloc_mem_pool, Tuple{LK.mem_pool, Int}, false),
    (LK.clear_mem_pool, Tuple{LK.mem_pool}, false),
    (LK.alloc_record, Tuple{LK.mem_pool, Int}, false),
    (LK.free_graph, Tuple{LK.bs_graph}, false),
    (LK.free_automaton, Tuple{LK.bs_automaton}, false),
    (LK._va_int, Tuple{Int}, false),
    (LK._va_pointer, Tuple{UInt}, false),
    (LK._va_float, Tuple{Float64}, false),
    (LK._va_chars, Tuple{Base.CodeUnits{UInt8, String}}, false),
    (LK._va_wchars, Tuple{Vector{UInt32}}, false),
    (LK.copySuperVisorCode!, Tuple{Vector{LK.code}, Vector{LK.code}}, false),
    (LK.mpz_get_str_ex, Tuple{Int, BigInt}, false),
    (LK.atomType, Tuple{String, LK.IOSTREAM, Int, Int}, false),
    (LK.atomType, Tuple{String, LK.IOSTREAM, Int, Int, Bool}, false),
    (LK.unquoted_text, Tuple{String, LK.IOSTREAM, Int, Bool}, false),
    (LK.atomType, Tuple{String, Int}, false),
    (LK._cgi_isdigit, Tuple{UInt8}, false),
    (LK._fold_byte, Tuple{UInt8}, false),
    (LK._wide_at, Tuple{Vector{UInt16}, Int}, false),
    (Base.deepcopy_internal, Tuple{LK.trie_stripes, IdDict{Any, Any}}, false)   # allow-any: deepcopy's own stack-dict type
)

# S13JPL7 — packages/jpl/jpl_func2.jl
function _manifest_jpl_func2(T)
    VA = Tuple{LK.PL_local_data{T}, LK.term_t, Int, LK.control_t{T}}
    return (
        (LK.jni_func_3_plc, VA, false),
        (LK.jni_func_4_plc, VA, false)
    )
end

# S13JPL7 — packages/jpl/jpl_init.jl
function _manifest_jpl_init(T)
    LD, ST, P = LK.PL_local_data{T}, LK.jpl_statics, Ptr{Cvoid}
    return (
        (LK.jpl_num_initial_default_args, Tuple{}, false),
        (LK._jpl_find_class_global, Tuple{P, String}, false),
        (LK._jpl_throw_new, Tuple{ST, P, String}, false),
        (LK.jpl_do_jpl_init, Tuple{ST, P}, false),
        (LK._jpl_do_jpl_init_body, Tuple{ST, P}, false),
        (LK.jpl_post_pvm_init, Tuple{ST, LD, P, Int, Vector{String}}, false),
        (LK._jpl_post_pvm_init_body, Tuple{ST, LD, P, Int, Vector{String}}, false),
        (LK.jpl_test_pvm_init, Tuple{ST, LD, P}, false),
        (LK.jpl_do_pvm_init, Tuple{ST, LD, P}, false),
        (LK._jpl_do_pvm_init_body, Tuple{ST, LD, P, Vector{String}}, false),
        (LK.jpl_ensure_jpl_init_1, Tuple{ST, P}, false),
        (LK.jpl_ensure_pvm_init_1, Tuple{ST, LD, P}, false),
        (LK.jpl_ensure_jpl_init, Tuple{ST, P}, false),
        (LK.jpl_ensure_pvm_init, Tuple{ST, LD, P}, false)
    )
end

# S13JPL1 — packages/jpl/jpl.jl, jpl_types.jl
function _manifest_jpl(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.jpl_statics, Tuple{}, false),
        (LK.utf16_put_jchar, Tuple{Vector{UInt16}, Int}, false),
        (LK.jni_function, Tuple{Ptr{Cvoid}, Int}, true),
        (LK.jni_env, Tuple{LK.jpl_statics}, false),
        (LK.jpl_c_lib_version, Tuple{}, false),
        (LK.jpl_c_lib_version_1_plc, VA, false),
        (LK.jpl_c_lib_version_4_plc, VA, false),
        # S13JPL3 — packages/jpl/jpl_refs.jl
        (LK._iref_of_bytes, Tuple{Vector{UInt8}}, false),
        (LK.write_jref_handle, Tuple{LD, LK.IOSTREAM, LK.word, Int}, false),
        (LK.release_jref_handle, Tuple{LD, LK.word}, false),
        (LK.save_jref, Tuple{LD, LK.word, LK.IOSTREAM}, false),
        (LK.load_jref, Tuple{LD, LK.IOSTREAM}, false),
        (LK.jni_tag_to_iref, Tuple{LK.jpl_statics, LD, T}, false),
        (LK.jni_free_iref, Tuple{LK.jpl_statics, LD, Ptr{Cvoid}, Int}, false),
        (LK.jni_String_to_atom, Tuple{LK.jpl_statics, LD, Ptr{Cvoid}, Ptr{Cvoid}}, false),
        (LK._NewString, Tuple{Ptr{Cvoid}, Vector{UInt16}}, false),
        (LK.jni_new_string, Tuple{LK.jpl_statics, Ptr{Cvoid}, Vector{UInt8}, Int}, false),
        (LK.jni_new_wstring, Tuple{LK.jpl_statics, Ptr{Cvoid}, Vector{UInt32}, Int}, false),
        (LK.jni_atom_to_String, Tuple{LK.jpl_statics, LD, Ptr{Cvoid}, T}, false),
        (LK.jni_string_to_String, Tuple{LK.jpl_statics, LD, Ptr{Cvoid}, Int}, false),
        (LK.jni_tag_to_iref_plc, VA, false),
        (LK.jni_hr_info_plc, VA, false),
        (LK.jni_hr_table_slot, Tuple{LD, Int, Union{Nothing, LK.Hr_Entry}}, false),
        (LK.jni_hr_table_plc, VA, false),
        (LK.jni_hr_create, Tuple{LK.jpl_statics, Int}, false),
        (LK.jni_hr_create_default, Tuple{LK.jpl_statics}, false),
        (LK.jni_hr_free_chain_entries, Tuple{Union{Nothing, LK.Hr_Entry}}, false),
        (LK.jni_hr_free_table_chains, Tuple{LK.Hr_Table}, false),
        (LK.jni_hr_free_table, Tuple{LK.Hr_Table}, false),
        (LK.HASH_INDEX, Tuple{LK.Hr_Table, Int32}, false),
        (LK.jni_hr_rehash, Tuple{LK.jpl_statics}, false),
        (LK.jni_hr_hash, Tuple{LK.jpl_statics, Ptr{Cvoid}, Ptr{Cvoid}}, false),
        (LK.jni_hr_add_unlocked, Tuple{LK.jpl_statics, Ptr{Cvoid}, Ptr{Cvoid}}, false),
        (LK.jni_hr_del_unlocked, Tuple{LK.jpl_statics, Ptr{Cvoid}, Int}, false),
        (LK.jni_hr_add, Tuple{LK.jpl_statics, Ptr{Cvoid}, Ptr{Cvoid}}, false),
        (LK.jni_hr_del, Tuple{LK.jpl_statics, Ptr{Cvoid}, Int}, false)
    )
end

# S13JPL2 — packages/jpl/jpl_convert.jl
function _manifest_jpl_convert(T)
    LD, J, P = LK.PL_local_data{T}, LK.jpl_statics, Ptr{Cvoid}
    return (
        (LK.jni_term_to_jboolean, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jchar, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jbyte, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jshort, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jint, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jlong, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jfloat, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jdouble, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jsize, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_non_neg_jsize, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jfieldID, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jmethodID, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_charP, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_pointer, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jboolean_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jbyte_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jchar_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jshort_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jint_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jlong_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jfloat_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_jdouble_buf, Tuple{J, LD, Int}, false),
        (LK.jni_term_to_ref, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_jobject, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_jclass, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_non_array_jclass, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_object_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_boolean_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_byte_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_char_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_short_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_int_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_long_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_float_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_double_jarray, Tuple{J, LD, Int, P}, false),
        (LK.jni_term_to_jbuf, Tuple{J, LD, Int, T}, false),
        (LK.jni_jboolean_to_term, Tuple{J, LD, UInt8, Int}, false),
        (LK.jni_jchar_to_term, Tuple{J, LD, UInt16, Int}, false),
        (LK.jni_jbyte_to_term, Tuple{J, LD, Int8, Int}, false),
        (LK.jni_jshort_to_term, Tuple{J, LD, Int16, Int}, false),
        (LK.jni_jint_to_term, Tuple{J, LD, Int32, Int}, false),
        (LK.jni_jlong_to_term, Tuple{J, LD, Int64, Int}, false),
        (LK.jni_jfloat_to_term, Tuple{J, LD, Float32, Int}, false),
        (LK.jni_jdouble_to_term, Tuple{J, LD, Float64, Int}, false),
        (LK.jni_jfieldID_to_term, Tuple{J, LD, P, Int}, false),
        (LK.jni_jmethodID_to_term, Tuple{J, LD, P, Int}, false),
        (LK.jni_unify_iref, Tuple{J, LD, Int, Int}, false),
        (LK.jni_jobject_to_term, Tuple{J, LD, P, Int, P}, false),
        (LK.jni_object_to_iref, Tuple{J, P, P}, false),
        (LK.jni_tidy_iref_type_cache, Tuple{J, LD, Int}, false)
    )
end

# S13JPL4 — packages/jpl/jpl_buffers.jl
function _manifest_jpl_buffers(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK._jni_init_class, Tuple{Ptr{Cvoid}, String}, false),
        (LK._jni_init_method, Tuple{Ptr{Cvoid}, Int, Ptr{Cvoid}, String, String}, false),
        (LK.jni_init, Tuple{LK.jpl_statics}, false),
        (LK.jni_new_java_exception, Tuple{LK.jpl_statics, LD, Int, T}, false),
        (LK.jni_new_jpl_error, Tuple{LK.jpl_statics, LD, String, Int}, false),
        (LK.jni_check_exception, Tuple{LK.jpl_statics, LD, Ptr{Cvoid}}, false),
        (LK._jni_store, Tuple{Ptr{Cvoid}, Union{Nothing, Int32}}, true),
        (LK.jni_byte_buf_length_to_codes_plc, VA, false),
        (LK.jni_param_put_plc, VA, false),
        (LK.jni_alloc_buffer_plc, VA, false),
        (LK.jni_free_buffer_plc, VA, false),
        (LK.jni_fetch_buffer_value_plc, VA, false),
        (LK.jni_stash_buffer_value_plc, VA, false)
    )
end

# S13SWEEP — packages/sweep/sweep.jl
function _manifest_sweep(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    E, V = LK.emacs_env_t, LK.emacs_value
    return (
        (LK.sweep_env_push, Tuple{}, false),
        (LK.sweep_env_pop, Tuple{}, false),
        (LK.ethrow, Tuple{E, String}, false),
        (LK.estring_to_cstring, Tuple{E, V}, false),
        (LK.estring_to_pstring, Tuple{LD, E, V, Int}, false),
        (LK.econs, Tuple{E, V, V}, false),
        (LK.ecar, Tuple{E, V}, false),
        (LK.ecdr, Tuple{E, V}, false),
        (LK.enil, Tuple{E}, false),
        (LK.et, Tuple{E}, false),
        (LK.term_to_value_variable, Tuple{E}, false),
        (LK.term_to_value_dict, Tuple{E}, false),
        (LK.term_to_value_blob, Tuple{E}, false),
        (LK.sweep_is_initialized, Tuple{E}, false),
        (LK.sweep_cleanup, Tuple{E}, false),
        (LK.term_to_value_list, Tuple{LD, E, Int}, false),
        (LK.term_to_value_integer, Tuple{LD, E, Int}, false),
        (LK.term_to_value_float, Tuple{LD, E, Int}, false),
        (LK.term_to_value_string, Tuple{LD, E, Int}, false),
        (LK.term_to_value_atom, Tuple{LD, E, Int}, false),
        (LK.term_to_value_compound, Tuple{LD, E, Int}, false),
        (LK.term_to_value, Tuple{LD, E, Int}, false),
        (LK.value_to_term_string, Tuple{LD, E, V, Int}, false),
        (LK.value_to_term_integer, Tuple{LD, E, V, Int}, false),
        (LK.value_to_term_float, Tuple{LD, E, V, Int}, false),
        (LK.value_to_term_list, Tuple{LD, E, V, Int}, false),
        (LK.value_to_term, Tuple{LD, E, V, Int}, false),
        (LK.sweep_close_query, Tuple{LD, E}, false),
        (LK.sweep_cut_query, Tuple{LD, E}, false),
        (LK.sweep_next_solution, Tuple{LD, E}, false),
        (LK.sweep_open_query, Tuple{LD, E, Int, Ptr{V}}, false),
        (LK.sweep_open_channel, Tuple{E, Int, Ptr{V}}, false),
        (LK.sweep_initialize, Tuple{E, Int, Ptr{V}}, false),
        (LK.sweep_fd_open, VA, false),
        (LK.sweep_funcall0, VA, false),
        (LK.sweep_funcall1, VA, false),
        (LK.provide, Tuple{E, String}, false),
        (LK.sweep_emacs_module_init, Tuple{Ptr{Cvoid}}, false),
        (LK._sweep_initialize_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_is_initialized_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_open_query_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_next_solution_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_cut_query_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_close_query_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_cleanup_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false),
        (LK._sweep_open_channel_entry, Tuple{E, Int, Ptr{V}, Ptr{Cvoid}}, false)
    )
end

# S13JPL4 — packages/jpl/jpl_jvm.jl
function _manifest_jpl_jvm(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.jpl_libjvm_candidates, Tuple{Union{Nothing, String}}, false),
        (LK.jpl_load_libjvm, Tuple{Vector{String}}, false),
        (LK.jpl_no_libjvm, Tuple{LD}, false),
        (LK.jni_get_created_jvm_count, Tuple{}, false),
        (LK.fix_thread_stack, Tuple{Vector{String}}, false),
        (LK.jni_create_jvm_c, Tuple{LK.jpl_statics, Union{Nothing, String}}, false),
        (LK.jni_get_created_jvm_count_plc, VA, false),
        (LK.jni_create_jvm, Tuple{LK.jpl_statics, Union{Nothing, String}}, false),
        (LK.jni_create_default_jvm, Tuple{LK.jpl_statics, LD}, false),
        (LK.jni_ensure_jvm, Tuple{LK.jpl_statics, LD}, false),
        (LK.jni_ensure_jvm, Tuple{LK.jpl_statics}, false),
        (LK.jni_ensure_jvm_plc, VA, false),
        (LK.jni_void_0_plc, VA, false),
        (LK.jni_void_1_plc, VA, false),
        (LK.jni_void_2_plc, VA, false)
    )
end

# S13JPL6 — packages/jpl/jpl_void.jl
function _manifest_jpl_void(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.jni_void_3_plc, VA, false),
        (LK.jni_void_4_plc, VA, false)
    )
end

# S13JPL6 — packages/jpl/jpl_func.jl
function _manifest_jpl_func(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.jni_func_0_plc, VA, false),
        (LK.jni_func_1_plc, VA, false),
        (LK.jni_func_2_plc, VA, false)
    )
end

# S13JPL9 — packages/jpl/jpl_natives.jl
function _manifest_jpl_natives(T)
    LD, JPL = LK.PL_local_data{T}, LK.jpl_statics
    E, O = Ptr{Cvoid}, Ptr{Cvoid}
    H = Tuple{JPL, E, O}
    return (
        (LK.getLongValue, H, false),
        (LK.getUIntPtrValue, H, false),
        (LK.getTermValue, H, false),
        (LK.getAtomValue, H, false),
        (LK.getFunctorValue, H, false),
        (LK.getQIDValue, H, false),
        (LK.getFIDValue, H, false),
        (LK.getPointerValue, H, false),
        (LK.setPointerValue, Tuple{JPL, E, O, Int}, false),
        (LK.setIntValue, Tuple{JPL, E, O, Int}, false),
        (LK.setLongValue, Tuple{JPL, E, O, Int64}, false),
        (LK.setUIntPtrValue, Tuple{JPL, E, O, Int}, false),
        (LK.setDoubleValue, Tuple{JPL, E, O, Float64}, false),
        (LK.setStringValue, Tuple{JPL, E, O, O}, false),
        (LK.setObjectValue, Tuple{JPL, E, O, O}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1default_1init_1args, H, false),
        (LK.Java_org_jpl7_fli_Prolog_set_1default_1init_1args, Tuple{JPL, E, O, O}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1actual_1init_1args, H, false),
        (LK.Java_org_jpl7_fli_Prolog_initialise, H, false),
        (LK.Java_org_jpl7_fli_Prolog_halt, Tuple{JPL, LD, E, O, Int32}, false),
        (LK._jpl_get_default_init_args_entry, Tuple{E, O}, false),
        (LK._jpl_set_default_init_args_entry, Tuple{E, O, O}, false),
        (LK._jpl_get_actual_init_args_entry, Tuple{E, O}, false),
        (LK._jpl_initialise_entry, Tuple{E, O}, false),
        (LK._jpl_halt_entry, Tuple{E, O, Int32}, false),
        (LK._jpl_raise, Tuple{LD, E, String}, false),
        (LK.jpl_native_methods, Tuple{}, false),
        (LK.jpl_register_natives, Tuple{JPL, LD, E}, false)
    )
end

# S13JPL10 — packages/jpl/jpl_fli.jl
function _manifest_jpl_fli(T)
    P = Ptr{Cvoid}
    return (
        (LK._jpl_handle, Tuple{LK.PL_local_data{T}}, false),
        (LK._jpl_object, Tuple{Int}, false),
        (LK._jpl_AllocObject, Tuple{P, P}, false),
        (LK._jpl_NewStringUTF, Tuple{P, String}, false),
        (LK._jpl_GetStringUTFChars, Tuple{P, P}, false),
        (LK._jpl_word, Tuple{Int}, false),
        (LK.java_thread_done, Tuple{LK.PL_local_data{T}, IOBuffer}, false),
        (LK.jpl_key_destructor, Tuple{LK.jpl_key_value, IOBuffer}, false),
        (LK.jpl_key_value, Tuple{LK.PL_local_data{T}}, false),
        (LK.Java_org_jpl7_fli_Prolog_action_1abort, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_atom_1chars, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_attach_1engine, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_create_1engine, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_destroy_1engine, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_close_1query, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_compare, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_cons_1functor_1v, Tuple{P, P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_copy_1term_1ref, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_current_1query, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_current_1engine, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_current_1engine_1is_1pool, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_exception, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1arg, Tuple{P, P, Int32, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1atom_1chars, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1jref_1object, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1c_1lib_1version, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1float, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1integer, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1integer_1big, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1rational, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1name_1arity, Tuple{P, P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_get_1string_1chars, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_new_1atom, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_new_1functor, Tuple{P, P, P, Int32}, false),
        (LK.Java_org_jpl7_fli_Prolog_new_1module, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_new_1term_1ref, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_new_1term_1refs, Tuple{P, P, Int32}, false),
        (LK.Java_org_jpl7_fli_Prolog_next_1solution, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_open_1query, Tuple{P, P, P, Int32, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_predicate, Tuple{P, P, P, Int32, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1float, Tuple{P, P, P, Float64}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1integer, Tuple{P, P, P, Int64}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1integer_1big, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1rational, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1nil, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1atom_1chars, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1term, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1jref, Tuple{P, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_put_1variable, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_term_1type, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_unregister_1atom, Tuple{P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_open_1foreign_1frame, Tuple{P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_discard_1foreign_1frame, Tuple{P, P, P}, false)
    )
end

# S13TEX2B — packages/ltx2htm/tex_build.jl
function _manifest_tex_build(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    FA = Tuple{LD, LK.term_t, Int, CTX}
    FUNC = typeof(LK._tex_build_list)
    return (
        (LK._tex_functor, Tuple{LD, String, Int}, false),
        (LK._tex_pl_context, Tuple{LD, LK.term_t}, false),
        (LK._tex_tex2pl_from_string, Tuple{LD, String, LK.term_t}, false),
        (LK.pl_tex_atom_to_tokens2_va, FA, false),
        (
            LK._tex_build_arguments,
            Tuple{
                LD, LK.term_t, Int, Vector{LK.cmd_arg}, Vector{Union{Nothing, String}}
            },
            false
        ),
        (LK._tex_popStack, Tuple{LD, LK.pl_context}, false),
        (LK._tex_build_list, Tuple{LD, LK.tex_token, LK.pl_context}, false),
        (
            LK._tex_cmd_prolog,
            Tuple{LD, LK.tex_command, LK.input, FUNC, LK.pl_context},
            false
        ),
        (LK.pl_tex_tokens2_va, FA, false)
    )
end

# S13TEX4 — packages/ltx2htm: the parser (tex_parse.jl) and install_tex (tex_install.jl)
function _manifest_tex_parse(::Type{T}) where {T}
    GD, LD = LK.PL_global_data{T}, LK.PL_local_data{T}
    IN, CMD, EN = LK.input, LK.tex_command, LK.environment
    FUNC, CTX = typeof(LK._tex_build_list), LK.pl_context
    return (
        (LK._tex_getArgument, Tuple{LD, IN, Int, Int}, false),
        (LK._tex_getOptionalArgument, Tuple{LD, IN, Int, Int}, false),
        (LK._tex_getDimension, Tuple{LD, IN, Int, Int}, false),
        (LK._tex_parseCommand, Tuple{LD, IN, Vector{UInt8}, FUNC, CTX}, false),
        (LK._tex_env_verbatim, Tuple{LD, EN, IN, FUNC, CTX}, false),
        (LK._tex_env_normal, Tuple{LD, EN, IN, FUNC, CTX}, false),
        (LK._tex_cmd_normal, Tuple{LD, CMD, IN, FUNC, CTX}, false),
        (LK._tex_cmd_begin, Tuple{LD, CMD, IN, FUNC, CTX}, false),
        (LK._tex_cmd_end, Tuple{LD, CMD, IN, FUNC, CTX}, false),
        (LK._tex_cmd_verb, Tuple{LD, CMD, IN, FUNC, CTX}, false),
        (LK._tex_call_command, Tuple{LD, Int, CMD, IN, FUNC, CTX}, false),
        (LK._tex_call_environment, Tuple{LD, Int, EN, IN, FUNC, CTX}, false),
        (LK._tex_parseMath, Tuple{LD, IN, FUNC, CTX}, false),
        (LK._tex_parseTeX, Tuple{LD, IN, FUNC, CTX}, false),
        (LK._tex_parseTeXFile, Tuple{LD, String, FUNC, CTX}, false),
        (LK.install_tex, Tuple{GD, LD, LK.module_t{T}}, false)
    )
end

# S13PDT — packages/PDT: pdt_console.jl and pdt_console_install.jl
function _manifest_pdt_console(::Type{T}) where {T}
    GD, LD = LK.PL_global_data{T}, LK.PL_local_data{T}
    C, S, IO = LK.pdt_console{T}, LK.pdt_stream{T}, LK.IOSTREAM
    B, F = Vector{UInt8}, LK.IOFUNCTIONS
    return (
        (LK.pdt_org_write, Tuple{C, IO, B, Int, Int, Bool}, false),
        (LK.find_console, Tuple{LD, UInt, UInt}, false),
        (LK.free_console, Tuple{LD, UInt, UInt}, false),
        (LK.pdt_read, Tuple{S, B, Int, Int}, false),
        (LK.pdt_write, Tuple{S, B, Int, Int}, false),
        (LK.pdt_close_in, Tuple{S}, false),
        (LK.pdt_close_out, Tuple{S}, false),
        (LK.pdt_wrap_console, Tuple{LD}, false),
        (LK.pdt_replace_functions, Tuple{IO, C, Bool}, false),
        (LK.pl_pdt_wrap_console0_va, Tuple{LD, Int, Int, LK.control_t{T}}, false),
        (LK.install_pdt_console, Tuple{GD, LD, LK.module_t{T}}, false)
    )
end

# S13WIN0 — packages/windows/plregtry.jl: the methods with no Win32 callable (those with one are DISPATCH_EXEMPT rows below), and the
# buffer readers of src/os/windows/win32.jl
function _manifest_plregtry(::Type{T}) where {T}
    LD = LK.PL_local_data{T}
    return (
        (LK._reg_is, Tuple{LD, T, Symbol}, false),
        (LK.to_key, Tuple{LD, Int}, false),
        (LK.access_code, Tuple{LD, T}, false),
        (LK.get_access, Tuple{LD, Int}, false)
    )
end
const _MANIFEST_WIN32_FREE = (
    (LK._predefined_hkey, Tuple{UInt32}, false),
    (LK._reg_cstr, Tuple{Vector{UInt8}, Int}, false),
    (LK._reg_cstr, Tuple{Vector{UInt8}}, false),
    (LK._hkey_int, Tuple{Ptr{Cvoid}}, false),
    (LK._reg_le, Tuple{Vector{UInt8}, Int}, false),
    (LK._reg_bytes, Tuple{Int, Int}, false),
    (LK._win32_z, Tuple{Vector{UInt8}}, false),
    (LK._win32_z, Tuple{Vector{UInt16}}, false),
    (LK._win32_text, Tuple{Vector{UInt8}, Int}, false),
    (LK._win32_text, Tuple{Vector{UInt16}, Int}, false),
    (LK._win32_w, Tuple{String}, false)
)

# S13JPL11 — packages/jpl/jpl_pool.jl
function _manifest_jpl_pool(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    J, P = LK.jpl_statics, Ptr{Cvoid}
    ENGINE = Union{Nothing, LK.AbstractLocalData}
    return (
        (LK.Java_org_jpl7_fli_Prolog_thread_1self, Tuple{J, P, P}, false),
        (LK.create_pool_engines, Tuple{J}, false),
        (LK._attach_a_pool_engine, Tuple{J}, false),
        (LK.Java_org_jpl7_fli_Prolog_attach_1pool_1engine, Tuple{J, P, P}, false),
        (LK.pool_engine_id, Tuple{J, ENGINE}, false),
        (LK.current_pool_engine_handle, Tuple{J}, false),
        (LK.current_pool_engine, Tuple{J}, false),
        (LK.Java_org_jpl7_fli_Prolog_pool_1engine_1id, Tuple{J, P, P, P}, false),
        (LK.Java_org_jpl7_fli_Prolog_release_1pool_1engine, Tuple{J, P, P}, false),
        (LK.jni_term_to_jref_plc, VA, false),
        (LK.jni_jobject_to_term_byval, Tuple{J, LD, P, P, Int}, false),
        (LK.jni_jref_to_term_plc, VA, false),
        (LK.jni_get_jvm_opts, Tuple{LD, Int, Union{Nothing, Vector{String}}}, false),
        (LK.jni_set_default_jvm_opts_plc, VA, false),
        (LK.jni_get_default_jvm_opts_plc, VA, false),
        (LK.jni_get_actual_jvm_opts_plc, VA, false),
        (LK.jpl_get_syntax, Tuple{J, LD, P}, false)
    )
end

# S13RDF18 — packages/semweb/rdf_db_save.jl
function _manifest_semweb_save(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    W, DB, TR = LK.word, LK.rdf_db, LK.triple
    B, ST = Vector{UInt8}, LK.md5_state_t
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.saved_hash, Tuple{W, UInt32}, false),
        (LK.init_saved_table, Tuple{LK.saved_table}, false),
        (LK.resize_saved, Tuple{LK.saved_table}, false),
        (LK.lookup_saved, Tuple{LK.saved_table, W}, false),
        (LK.add_saved, Tuple{LK.saved_table, W}, false),
        (LK.init_saved, Tuple{LK.rdf_save_context, Int}, false),
        (LK.save_int, Tuple{LK.IOSTREAM, Int64}, false),
        (LK.save_double, Tuple{LK.IOSTREAM, Float64}, false),
        (LK.save_atom, Tuple{LD, LK.IOSTREAM, W, LK.rdf_save_context}, false),
        (
            LK.save_predicate,
            Tuple{LD, LK.IOSTREAM, LK.predicate, LK.rdf_save_context},
            false
        ),
        (LK.save_literal, Tuple{LD, LK.IOSTREAM, LK.literal, LK.rdf_save_context}, false),
        (LK.write_triple, Tuple{LD, LK.IOSTREAM, TR, LK.rdf_save_context}, false),
        (LK.write_source, Tuple{LD, DB, LK.IOSTREAM, W, LK.rdf_save_context}, false),
        (LK.write_md5, Tuple{DB, LK.IOSTREAM, W}, false),
        (LK.save_db, Tuple{LD, DB, LK.rdf_query, LK.IOSTREAM, W, Int}, false),
        (LK.rdf_save_db, VA, false),
        (LK._md5_add, Tuple{ST, B}, false), (LK._rdf_blob, Tuple{LD, W}, false),
        (LK.md5_triple, Tuple{LD, TR, B}, false),
        (LK.sum_digest, Tuple{B, B}, false), (LK.dec_digest, Tuple{B, B}, false),
        (LK.rdf_md5_unify_digest, Tuple{LD, Int, B}, false),
        (LK.rdf_md5, VA, false), (LK.rdf_atom_md5, VA, false),
        (LK.lock_atoms, Tuple{LD, DB, TR}, false),
        (LK.unlock_atoms, Tuple{LD, DB, TR}, false)
    )
end

# S13RDF25 — packages/semweb/rdf_db_info.jl
function _manifest_semweb_rdf_db_info(T)
    LD, DB, CTX = LK.PL_local_data{T}, LK.rdf_db, LK.control_t{T}
    FA = Tuple{LD, LK.term_t, Int, CTX}
    return (
        (LK.unify_statistics, Tuple{LD, DB, LK.term_t, Tuple{Symbol, Int}}, false),
        (LK.rdf_statistics, FA, false),
        (LK.rdf_generation, FA, false),
        (LK.rdf_snapshot, FA, false),
        (LK._rdf_cstring, Tuple{Vector{UInt8}}, false),
        (LK.get_index_name, Tuple{LD, LK.term_t}, false),
        (LK.rdf_set, FA, false),
        (LK.rdf_update_duplicates, FA, false),
        (LK.rdf_warm_indexes, FA, false),
        (LK.pl_empty_prefix_table, FA, false),
        (LK.erase_triples, Tuple{LD, DB}, false),
        (LK.erase_predicates, Tuple{DB}, false),
        (LK.reinit_literal_table, Tuple{DB}, false),
        (LK.reset_db, Tuple{LD, DB}, false),
        (LK.rdf_reset_db, FA, false)
    )
end

# S13RDF23 — packages/semweb/rdf_db_cursor.jl
function _manifest_semweb_rdf_db_cursor(T)
    LD = LK.PL_local_data{T}
    return (
        (LK.search_state, Tuple{}, false),
        (LK._xsd_double_id, Tuple{LD}, false),
        (LK._copy_literal, Tuple{LK.literal}, false),
        (LK.init_cursor_from_literal, Tuple{LD, LK.search_state, LK.literal}, false),
        (LK.init_search_state, Tuple{LD, LK.search_state}, false),
        (LK._init_literal_restart, Tuple{LD, LK.search_state, LK.literal}, false),
        (LK.free_search_state, Tuple{LD, LK.search_state}, false),
        (LK.allow_retry_state, Tuple{LK.search_state}, false),
        (LK.new_answer, Tuple{LD, LK.search_state, LK.triple}, false),
        (LK.is_candidate, Tuple{LD, LK.search_state, LK.triple}, false),
        (
            LK.hash_holds_candidates,
            Tuple{
                LD,
                LK.rdf_db,
                UInt32,
                LK.predicate,
                LK.predicate_cloud{LK.predicate},
                LK.rdf_query
            },
            false
        ),
        (LK.next_sub_property, Tuple{LD, LK.search_state}, false),
        (LK.next_pattern, Tuple{LD, LK.search_state}, false),
        (LK.next_search_state, Tuple{LD, LK.search_state}, false)
    )
end

# S13RDF20 — packages/semweb/rdf_db_search.jl
function _manifest_semweb_rdf_db_search(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    return (
        (LK.broadcast_callback, Tuple{Nothing, Int, LK.word, Int}, false),
        (LK.do_broadcast, Tuple{LD, LK.rdf_db, Int, Int}, false),
        (LK.rdf_monitor, Tuple{LD, Int, Int, CTX}, false),
        (LK.update_triple, Tuple{LD, LK.rdf_db, Int, LK.triple, LK.rdf_query}, false),
        (LK._rdf_update5, Tuple{LD, Int, Int, Int, Int, Int}, false),
        (LK.rdf_update5, Tuple{LD, Int, Int, CTX}, false),
        (LK.rdf_update, Tuple{LD, Int, Int, CTX}, false),
        (LK._rdf_retractall4, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.rdf_retractall4, Tuple{LD, Int, Int, CTX}, false),
        (LK.rdf_retractall3, Tuple{LD, Int, Int, CTX}, false)
    )
end

# S13RDF26 — packages/semweb/rdf_db_collect.jl
function _manifest_semweb_collect(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    DB, TR, G = LK.rdf_db, LK.triple, LK.gen_t
    return (
        (LK.reindex_triple, Tuple{LD, DB, TR}, false),
        (LK.optimizable_triple_hash, Tuple{DB, Int}, false),
        (LK.optimizable_hashes, Tuple{DB}, false),
        (LK.optimize_triple_hash, Tuple{LD, DB, Int, G}, false),
        (LK.optimize_triple_hashes, Tuple{LD, DB, G}, false),
        (LK.is_garbage_triple, Tuple{TR, G, G}, false),
        (LK.gc_hash_chain, Tuple{LD, DB, Int, Int, G, G}, false),
        (LK.gc_hash, Tuple{LD, DB, Int, G, G}, false),
        (LK.gc_hashes, Tuple{LD, DB, G, G}, false),
        (LK.gc_set_busy, Tuple{DB}, false),
        (LK.gc_clear_busy, Tuple{DB}, false),
        (LK.gc_db, Tuple{LD, DB, G, G}, false),
        (LK.suspend_gc, Tuple{DB}, false),
        (LK.resume_gc, Tuple{DB}, false),
        (LK.rdf_gc, Tuple{LD, Int, Int, CTX}, false),
        (LK.rdf_add_gc_time, Tuple{LD, Int, Int, CTX}, false),
        (LK.rdf_gc_info, Tuple{LD, Int, Int, CTX}, false),
        (LK.rdf_create_gc_thread, Tuple{LD, DB}, false)
    )
end

# S13RDF22 — packages/semweb/rdf_db_load.jl
function _manifest_semweb_load(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    W, DB, IO_ = LK.word, LK.rdf_db, LK.IOSTREAM
    C, P, L = LK.ld_context, LK.predicate, LK.literal
    return (
        (LK.load_int, Tuple{IO_}, false),
        (LK.load_double, Tuple{IO_}, false),
        (LK.add_object, Tuple{W, LK.ld_array{W}}, false),
        (LK.add_atom, Tuple{W, C}, false),
        (LK.fetch_atom, Tuple{C, Int}, false),
        (LK.load_atom, Tuple{LD, IO_, C}, false),
        (LK.add_predicate, Tuple{P, C}, false),
        (LK.fetch_predicate, Tuple{C, Int}, false),
        (LK.load_predicate, Tuple{LD, DB, IO_, C}, false),
        (LK.add_literal, Tuple{L, C}, false),
        (LK.fetch_literal, Tuple{C, Int}, false),
        (LK.load_literal, Tuple{LD, DB, IO_, C, Int}, false),
        (LK.load_triple, Tuple{LD, DB, IO_, C}, false),
        (LK.load_magic, Tuple{IO_}, false),
        (LK.load_db, Tuple{LD, DB, IO_, C}, false),
        (LK.prepare_loaded_triples, Tuple{LD, DB, C}, false),
        (LK.destroy_load_context, Tuple{LD, DB, C, Bool}, false),
        (LK.append_graph_to_list, Tuple{LD, W, LK.add_graph_context}, false),
        (LK.rdf_load_db, Tuple{LD, Int, Int, CTX}, false)
    )
end

# S13RDF27 — packages/semweb/rdf_db_install.jl
function _manifest_semweb_rdf_db_install(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.rdf_delete_snapshot, VA, false),
        (LK.get_text_ex, Tuple{LD, Int}, false),
        (LK.match_label, VA, false),
        (LK.lang_matches, VA, false),
        (LK.rdf_compare, VA, false),
        (LK.rdf_is_bnode, VA, false),
        (LK.rdf_version, VA, false),
        (LK.install_rdf_db, Tuple{LK.PL_global_data{T}, LD, LK.module_t{T}}, false)
    )
end

# S13RDF24 — packages/semweb/rdf_db_query.jl
function _manifest_semweb_rdf_db_query(T)
    LD, CTX = LK.PL_local_data{T}, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.cl_state, Tuple{}, false),
        (LK._search_states, Tuple{LK.rdf_db}, false),
        (LK.rdf, Tuple{LD, Int, Int, Int, Int, Int, CTX, Int}, false),
        (LK.rdf3, VA, false),
        (LK.rdf4, VA, false),
        (LK.rdf_has3, VA, false),
        (LK.rdf_has4, VA, false),
        (LK.rdf_estimate_complexity, VA, false),
        (LK.indexedLiteral, Tuple{LK.literal}, false),
        (LK.rdf_current_literal, VA, false)
    )
end

# S13RDF11 — packages/semweb/atom_map.jl
function _manifest_semweb_atom_map(T)
    LD, GD, MOD = LK.PL_local_data{T}, LK.PL_global_data{T}, LK.module_t{T}
    W, D, AT = LK.word, LK.datum, LK.atoms_t
    AM, AS, AH, ND = LK.atom_map, LK.atom_set, LK.atom_chash, LK.node_data
    SL = LK.skiplist{ND, AT, typeof(LK.cmp_node_data), typeof(LK.free_node_data)}
    NDX, PN, CTX = LK.node_data_ex{T}, LK.pn_set, LK.control_t{T}
    VA = Tuple{LD, Int, Int, CTX}
    return (
        (LK.datum_tag, Tuple{D}, false), (LK.isAtomDatum, Tuple{D}, false),
        (LK.isIntDatum, Tuple{D}, false), (LK.atom_from_datum, Tuple{LD, D}, false),
        (LK.integer_from_datum, Tuple{D}, false), (LK.atom_to_datum, Tuple{LD, W}, false),
        (LK.integer_to_datum, Tuple{Int64}, false), (LK.hash_datum, Tuple{D}, false),
        (LK.am_list, Tuple{AM}, false),
        (LK.get_atom_map, Tuple{LD, Int}, false),
        (LK.unify_atom_map, Tuple{LD, Int, Int}, false),
        (LK.get_datum, Tuple{LD, Int}, false),
        (LK._search_key, Tuple{LD, D, W}, false),
        (LK.get_search_datum, Tuple{LD, Int}, false),
        (LK.unify_datum, Tuple{LD, Int, D}, false),
        (LK.lock_datum, Tuple{LD, D}, false), (LK.unlock_datum, Tuple{LD, D}, false),
        (LK.format_datum, Tuple{LD, D}, false),
        (LK.init_atom_set, Tuple{LD, AM, AS, D}, false),
        (LK.in_atom_set, Tuple{AS, D}, false),
        (LK.resize_atom_set, Tuple{AM, AS, Int}, false),
        (LK.insert_atom_hash, Tuple{AH, D}, false),
        (LK.insert_atom_set, Tuple{AM, AS, D}, false),
        (LK.delete_atom_set, Tuple{AM, AS, D}, false),
        (LK.destroy_atom_set, Tuple{LD, AS}, false),
        (LK.finalize_atom_set, Tuple{LD, AS}, false),
        (LK.free_node_data, Tuple{ND, LD}, false),
        (LK.skiplist_destroy, Tuple{SL, LD}, false),
        (LK.am_enter_scan, Tuple{AM}, false), (LK.am_exit_scan, Tuple{LD, AM}, false),
        (LK.am_deferred_finalize, Tuple{AM, ND}, false),
        (LK.cmp_node_data, Tuple{NDX, ND, AT}, false),
        (LK._skip_payload, Tuple{NDX}, false),
        (LK.init_map, Tuple{AM, AT}, false),
        (LK.new_atom_map, Tuple{LD, Int}, false),
        (LK.destroy_atom_map, Tuple{LD, Int}, false),
        (LK.insert_atom_map4, Tuple{LD, Int, Int, Int, Int}, false),
        (LK.insert_atom_map3, Tuple{LD, Int, Int, Int}, false),
        (LK.delete_atom_map2, Tuple{LD, Int, Int}, false),
        (LK.delete_atom_map3, Tuple{LD, Int, Int, Int}, false),
        (LK.cmp_atom_set_size, Tuple{PN, PN}, false),
        (LK.find_atom_map_protected, Tuple{LD, AM, Int, Int}, false),
        (LK.find_atom_map, Tuple{LD, Int, Int, Int}, false),
        (LK.between_keys, Tuple{LD, AM, Int64, Int64, Int, Int}, false),
        (LK.rdf_keys_in_literal_map_proteced, Tuple{LD, AM, Int, Int}, false),
        (LK.rdf_keys_in_literal_map, Tuple{LD, Int, Int, Int}, false),
        (LK.rdf_reset_literal_map, Tuple{LD, Int}, false),
        (LK.rdf_statistics_literal_map, Tuple{LD, Int, Int}, false),
        (LK.pl_rdf_new_literal_map1_va, VA, false),
        (LK.pl_rdf_destroy_literal_map1_va, VA, false),
        (LK.pl_rdf_reset_literal_map1_va, VA, false),
        (LK.pl_rdf_insert_literal_map3_va, VA, false),
        (LK.pl_rdf_insert_literal_map4_va, VA, false),
        (LK.pl_rdf_delete_literal_map3_va, VA, false),
        (LK.pl_rdf_delete_literal_map2_va, VA, false),
        (LK.pl_rdf_find_literal_map3_va, VA, false),
        (LK.pl_rdf_keys_in_literal_map3_va, VA, false),
        (LK.pl_rdf_statistics_literal_map2_va, VA, false),
        (LK.install_atom_map, Tuple{GD, LD, MOD}, false)
    )
end

# S13ODBC4 — library(odbc): statement execution (packages/odbc/odbc_exec.jl)
function _manifest_odbc_exec(T)
    LD = LK.PL_local_data{T}
    ST, CTX = LK.odbc_state{T}, LK.odbc_context{T}
    return (
        (LK.odbc_malloc, Tuple{LD, Int}, false),
        (LK._odbc_new_parameter, Tuple{LD}, false),
        (LK._odbc_name_atom, Tuple{LD, Int, Vector{UInt8}}, false),
        (LK.prepare_result, Tuple{LD, ST, CTX}, false),
        (LK._odbc_statement_id, Tuple{ST, CTX}, false),
        (LK._odbc_context_at, Tuple{LD, ST, LK.control_t{T}}, false),
        (LK.odbc_row, Tuple{LD, ST, CTX, Int}, false),
        (LK.set_column_types, Tuple{LD, CTX, Int}, false),
        (LK.set_statement_options, Tuple{LD, CTX, Int}, false),
        (LK.mark_context_as_executing, Tuple{ST, Int, CTX}, false),
        (LK.get_sqltype_from_atom, Tuple{LD, T}, false),
        (LK.sql_type_name, Tuple{Int16}, false),
        (LK.get_pltype, Tuple{LD, Int}, false),
        (LK.pl_type_name, Tuple{Int16}, false),
        (LK.sql_c_type_name, Tuple{Int16}, false),
        (LK._odbc_redo_or_prune, Tuple{LD, ST, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_query, Tuple{LD, ST, Int, Int, Int, Int, LK.control_t{T}}, false),
        (LK._odbc_dictionary_context, Tuple{LD, ST, LK.odbc_connection{T}, UInt32}, false),
        (LK._odbc_first_row, Tuple{LD, ST, CTX, Int}, false),
        (LK.odbc_tables, Tuple{LD, ST, Int, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_column, Tuple{LD, ST, Int, Int, Int, LK.control_t{T}}, false),
        (LK.odbc_primary_key, Tuple{LD, ST, Int, Int, Int, LK.control_t{T}}, false),
        (LK.odbc_foreign_key, Tuple{LD, ST, Int, Int, Int, Int, LK.control_t{T}}, false),
        (LK.odbc_types, Tuple{LD, ST, Int, Int, Int, LK.control_t{T}}, false),
        (LK.odbc_data_sources, Tuple{LD, ST, Int}, false),
        (LK.unifyStmt, Tuple{LD, ST, Int, CTX}, false),
        (LK.getStmt, Tuple{LD, ST, Int}, false),
        (LK.declare_parameters, Tuple{LD, ST, CTX, Int}, false),
        (LK.odbc_prepare, Tuple{LD, ST, Int, Int, Int, Int, Int}, false),
        (LK.odbc_clone_statement, Tuple{LD, ST, Int, Int}, false),
        (LK.odbc_free_statement, Tuple{LD, ST, Int}, false)
    )
end

# S13ODBC1 — library(odbc): the first part of odbc.c (packages/odbc/odbc.jl)
function _manifest_odbc(T)
    LD = LK.PL_local_data{T}
    ST, CN, CTX = LK.odbc_state{T}, LK.odbc_connection{T}, LK.odbc_context{T}
    FND = LK.odbc_findall{T}
    return (
        (LK.odbc_state{T}, Tuple{}, false),
        (LK.odbc_symbol, Tuple{LD, ST, String}, false),
        (LK.odbc_ison, Tuple{CN, UInt32}, true),
        (LK.odbc_ison, Tuple{CTX, UInt32}, true),
        (LK.odbc_ison, Tuple{FND, UInt32}, true),
        (LK.odbc_set, Tuple{CN, UInt32}, true),
        (LK.odbc_set, Tuple{CTX, UInt32}, true),
        (LK.odbc_clear, Tuple{CN, UInt32}, true),
        (LK.odbc_clear, Tuple{CTX, UInt32}, true),
        (LK._odbc_atom, Tuple{LD, Symbol}, false),
        (LK._odbc_functor, Tuple{LD, Symbol, Int}, false),
        (LK._odbc_cbytes, Tuple{Vector{UInt8}}, false),
        (LK.odbc_report, Tuple{LD, ST, Ptr{Cvoid}, Ptr{Cvoid}, Ptr{Cvoid}, Int16}, false),
        (LK.report_status, Tuple{LD, ST, CTX}, false),
        (LK.odbc_type_error, Tuple{LD, Int, String}, false),
        (LK.odbc_domain_error, Tuple{LD, Int, String}, false),
        (LK.odbc_existence_error, Tuple{LD, Int, String}, false),
        (LK.odbc_resource_error, Tuple{LD, String}, false),
        (LK.odbc_representation_error, Tuple{LD, Int, String}, false),
        (LK.odbc_context_error, Tuple{LD, Int, String, String}, false),
        (LK.odbc_permission_error, Tuple{LD, String, String, Int}, false),
        (LK.get_typed_ex, Tuple{LD, Int, typeof(LK.get_text), String}, false),
        (LK.get_text, Tuple{LD, Int}, false),
        (LK.odbc_get_encoding, Tuple{LD, Int}, false),
        (LK.put_encoding, Tuple{LD, Int, LK.IOENC}, false),
        (LK.enc_to_rep, Tuple{LK.IOENC}, false),
        (LK.PL_get_typed_arg_ex, Tuple{LD, Int, Int, typeof(LK.get_text), String}, false),
        (LK.PL_get_typed_arg, Tuple{LD, Int, Int, typeof(LK.get_text)}, false),
        (LK.list_length, Tuple{LD, Int}, false),
        (LK.get_odbc_version, Tuple{LD, Int}, false),
        (LK.formatted_string, Tuple{LD, CTX, Int}, false),
        (LK.nulldef_spec, Tuple{LD, Int}, false),
        (LK.clone_nulldef, Tuple{LK.odbc_nulldef{T}}, false),
        (LK.free_nulldef, Tuple{LD, LK.odbc_nulldef{T}}, false),
        (LK.put_sql_null, Tuple{LD, Int, LK.odbc_nulldef{T}}, false),
        (LK.is_sql_null, Tuple{LD, Int, LK.odbc_nulldef{T}}, false),
        (LK.find_connection, Tuple{ST, T}, false),
        (LK.find_connection_from_dsn, Tuple{ST, T}, false),
        (LK.alloc_connection, Tuple{LD, ST, T, T}, false),
        (LK.free_connection, Tuple{LD, ST, CN}, false),
        (LK.get_connection, Tuple{LD, ST, Int}, false),
        (LK.unify_connection, Tuple{LD, Int, CN}, false),
        (LK.nth_row_arg, Tuple{LD, LK.odbc_compile_info{T}, Int}, false),
        (LK.compile_arg, Tuple{LD, LK.odbc_compile_info{T}, Int}, false),
        (LK.compile_findall, Tuple{LD, Int, UInt32}, false),
        (LK.clone_findall, Tuple{FND}, false),
        (LK.unregister_code, Tuple{LD, FND, Int}, false),
        (LK.free_findall, Tuple{LD, FND}, false),
        (LK.build_term, Tuple{LD, ST, CTX, Int, Int}, false),
        (LK.put_findall, Tuple{LD, ST, CTX, Int}, false),
        (LK.odbc_set_connection, Tuple{LD, ST, CN, Int}, false),
        (LK.pl_odbc_connect, Tuple{LD, ST, Int, Int, Int}, false),
        (LK.pl_odbc_disconnect, Tuple{LD, ST, Int}, false),
        (LK.add_cid_dsn_pair, Tuple{LD, Int, CN}, false),
        (LK.odbc_current_connections, Tuple{LD, ST, Int, Int, Int}, false),
        (LK.pl_odbc_set_connection, Tuple{LD, ST, Int, Int}, false),
        (LK.odbc_get_connection, Tuple{LD, ST, Int, Int, LK.control_t{T}}, false),
        (LK.odbc_end_transaction, Tuple{LD, ST, Int, Int}, false),
        (LK.new_context, Tuple{LD, ST, CN}, false),
        (LK.unmark_and_close_context, Tuple{LD, ST, CTX}, false),
        (LK.close_context, Tuple{LD, ST, CTX}, false),
        (LK.free_parameters, Tuple{LD, Int, Vector{LK.odbc_parameter{T}}}, false),
        (LK.free_context, Tuple{LD, ST, CTX}, false),
        (LK._odbc_copy_parameter, Tuple{LK.odbc_parameter{T}}, false),
        (LK.clone_context, Tuple{LD, ST, CTX}, false),
        (LK.get_sql_text, Tuple{LD, CTX, Int}, false),
        (LK.max_qualifier_length, Tuple{LD, ST, CN}, false)
    )
end

# S13RDF21 — packages/semweb/rdf_db_admin.jl
function _manifest_semweb_admin(T)
    LD, DB, Q = LK.PL_local_data{T}, LK.rdf_db, LK.rdf_query
    H, P, CTX = LK.term_t, LK.predicate, LK.control_t{T}
    FA = Tuple{LD, H, Int, CTX}
    return (
        (LK.rdf_set_predicate, FA, false),
        (LK._set_predicate_option, Tuple{LD, DB, H, H, Q}, false),
        (LK.unify_predicate_property, Tuple{LD, DB, P, H, Symbol, Q}, false),
        (LK.rdf_current_predicate, FA, false),
        (LK.rdf_predicate_property, FA, false),
        (LK.empty_agenda, Tuple{LD, DB, LK.agenda}, false),
        (LK._agenda_bucket, Tuple{LK.word, Int}, false),
        (LK.hash_agenda, Tuple{DB, LK.agenda, Int}, false),
        (LK.in_agenda, Tuple{LK.agenda, LK.word}, false),
        (LK.append_agenda, Tuple{DB, LK.agenda, LK.word, UInt}, false),
        (LK._copy_pattern, Tuple{LK.triple}, false),
        (LK.can_reach_target, Tuple{LD, DB, LK.agenda, Q}, false),
        (LK.bf_expand, Tuple{LD, DB, LK.agenda, LK.word, UInt, Q}, false),
        (LK.peek_agenda, Tuple{LD, DB, LK.agenda}, false),
        (LK.next_agenda, Tuple{LD, DB, LK.agenda}, false),
        (LK.directly_attached, Tuple{LD, H, H, H}, false),
        (LK.unify_distance, Tuple{LD, H, UInt}, false),
        (LK._end_agenda, Tuple{LD, DB, Int}, false),
        (LK._reachable_first, Tuple{LD, DB, Int, H, H, H, H, H}, false),
        (LK.rdf_reachable, Tuple{LD, H, H, H, H, H, CTX}, false),
        (LK.rdf_reachable3, FA, false),
        (LK.rdf_reachable5, FA, false)
    )
end

# S13LTX — library(latex2html): get_ps_parameters/3 (packages/ltx2htm/psfile.jl)
function _manifest_ltx2htm(T)
    LD = LK.PL_local_data{T}
    return (
        (LK._ps_substr, Tuple{String, String}, false),
        (LK._ps_fgets, Tuple{IOStream}, false),
        (LK._ps_bounding_box, Tuple{String}, false),
        (LK.pl_get_ps_parameters3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.install_ps, Tuple{LK.PL_global_data{T}, LD, LK.module_t{T}}, false)
    )
end

# S13ODBC6 — library(odbc): the registrations (packages/odbc/odbc_install.jl)
function _manifest_odbc_install(T)
    LD = LK.PL_local_data{T}
    return (
        (LK.odbc_current_state, Tuple{LD}, false),
        (LK.install_odbc4pl, Tuple{LK.PL_global_data{T}, LD, LK.module_t{T}}, false),
        (LK.pl_odbc_set_option1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_connect3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_disconnect1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (
            LK.odbc_current_connections3_va,
            Tuple{LD, LK.term_t, Int, LK.control_t{T}},
            false
        ),
        (LK.pl_odbc_set_connection2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_get_connection2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_end_transaction2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_prepare5_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_clone_statement2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_free_statement1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_execute3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_fetch3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_next_result_set1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_close_statement1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_cancel_thread1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_query4_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_tables2_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.pl_odbc_column3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_types3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_data_sources1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_statistics1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_debug1_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_primary_key3_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false),
        (LK.odbc_foreign_key4_va, Tuple{LD, LK.term_t, Int, LK.control_t{T}}, false)
    )
end

# S13ODBC5 — library(odbc): parameters, execution and result rows (packages/odbc/odbc_data.jl)
function _manifest_odbc_data(T)
    LD = LK.PL_local_data{T}
    CTX, PRM = LK.odbc_context{T}, LK.odbc_parameter{T}
    ST = LK.odbc_state{T}
    return (
        (LK._odbc_int_args, Tuple{LD, Int, Val{3}}, false),
        (LK.get_date, Tuple{LD, Int}, false),
        (LK.get_time, Tuple{LD, Int}, false),
        (LK.get_timestamp, Tuple{LD, Int}, false),
        (LK.try_null, Tuple{LD, CTX, PRM, Int, String}, false),
        (LK.plTypeID_convert_flags, Tuple{Int}, false),
        (LK._odbc_0d, Tuple{Int32, Int}, false),
        (LK.get_datetime, Tuple{LD, Int}, false),
        (LK.bind_parameters, Tuple{LD, CTX, Int}, false),
        (LK._bind_parameter, Tuple{LD, CTX, PRM, Int}, false),
        (LK._bind_text_parameter, Tuple{LD, CTX, PRM, Int}, false),
        (LK._odbc_put_data, Tuple{LD, ST, CTX, PRM}, false),
        (LK._odbc_cancel, Tuple{LD, ST, CTX}, false),
        (LK.odbc_execute, Tuple{LD, ST, Int, Int, Int, LK.control_t{T}}, false),
        (LK._odbc_execute_first, Tuple{LD, ST, Int, Int, Int}, false),
        (LK.get_scroll_param, Tuple{LD, Int}, false),
        (LK.odbc_next_result_set, Tuple{LD, ST, Int, LK.control_t{T}}, false),
        (LK.odbc_fetch, Tuple{LD, ST, Int, Int, Int}, false),
        (LK.odbc_close_statement, Tuple{LD, ST, Int}, false),
        (LK.odbc_cancel_thread, Tuple{LD, ST, Int}, false),
        (LK.unify_int_arg, Tuple{LD, Int, Int, Int}, false),
        (LK.odbc_statistics_1, Tuple{LD, ST, Int}, false),
        (LK.odbc_debug, Tuple{LD, ST, Int}, false),
        (LK.pl_odbc_set_option, Tuple{LD, ST, Int}, false),
        (LK.CvtSqlToCType, Tuple{LD, ST, CTX, Int16, Int16}, false),
        (LK._odbc_is_wide_type, Tuple{Int16}, true),
        (LK._odbc_is_binary_type, Tuple{Int16}, true),
        (LK.plTypeID_to_pltype, Tuple{Int}, false),
        (LK.put_chars, Tuple{LD, Int, Int, Int, Int, Vector{UInt8}}, false),
        (LK.put_wchars, Tuple{LD, Int, Int, Int, Vector{UInt16}}, false),
        (LK.pl_put_column, Tuple{LD, ST, CTX, Int, Int}, false),
        (LK._odbc_put_get_data, Tuple{LD, ST, CTX, PRM, Int, Int}, false),
        (
            LK._odbc_get_data,
            Tuple{Ptr{Cvoid}, CTX, UInt16, Int16, Vector{UInt8}, Int, Int,
                Base.RefValue{Int64}},
            false
        ),
        (LK._odbc_bound, Tuple{Type{UInt8}, PRM, Int}, false),
        (LK._odbc_bound, Tuple{Type{UInt16}, PRM, Int}, false),
        (LK._odbc_put_ints, Tuple{LD, Int, Symbol, NTuple{3, Int}}, false),
        (LK._odbc_put_ints, Tuple{LD, Int, Symbol, NTuple{7, Int}}, false),
        (LK._odbc_put_bound, Tuple{LD, CTX, PRM, Int}, false),
        (LK._odbc_put_timestamp, Tuple{LD, Int, Int, LK.SQL_TIMESTAMP_STRUCT}, false),
        (LK.pl_put_row, Tuple{LD, ST, Int, CTX}, false)
    )
end

# S13RDF3 — packages/semweb: the leaf files of rdf_db (murmur, hash, skiplist, unicode_map, atom, xsd, error)
_manifest_rdf_compare(k::Int, p::Int, ::Nothing)::Int = cmp(k, p)
_manifest_rdf_node(::LK.ptr_hash_node, ::Nothing)::Bool = true
function _manifest_semweb(T)
    LD = LK.PL_local_data{T}
    W, TXT, INFO = LK.word, LK.rdf_text, LK.rdf_atom_info
    CMPF = typeof(_manifest_rdf_compare)
    SL, CELL = LK.skiplist{Int, Nothing, CMPF, Nothing}, LK.skipcell{Int}
    LINKS = AtomicMemory{Union{Nothing, CELL}}
    EN, HT = LK.skiplist_enum{Int}, LK.ptr_hash_table
    return (
        (LK.rdf_murmer_hash, Tuple{Vector{UInt8}, Int, UInt32}, false),
        (LK.rdf_murmer_hash, Tuple{Tuple{W}, Int, UInt32}, false),
        (LK.rdf_atom_hash, Tuple{W, UInt32}, false),
        (LK.ptr_hash_key, Tuple{W}, false), (LK.new_ptr_hash, Tuple{Int}, false),
        (LK.destroy_ptr_hash, Tuple{HT}, false), (LK.add_ptr_hash, Tuple{HT, W}, false),
        (LK.for_ptr_hash, Tuple{HT, typeof(_manifest_rdf_node), Nothing}, false),
        (LK._skip_links, Tuple{Type{Int}, Int}, false),
        (LK._skip_get, Tuple{LINKS, Int}, false),
        (LK._skip_set!, Tuple{LINKS, Int, CELL}, false),
        (LK._skip_payload, Tuple{Int}, false),
        (LK.my_rand, Tuple{}, false), (LK.cell_height, Tuple{}, false),
        (LK.skiplist_init, Tuple{Type{Int}, Nothing, CMPF, Nothing}, false),
        (LK.skiplist_destroy, Tuple{SL}, false),
        (LK.new_skipcell, Tuple{SL, Int}, false),
        (LK.skiplist_find, Tuple{SL, Int}, false),
        (LK.skiplist_find_first, Tuple{SL, Int, EN}, false),
        (LK.skiplist_find_first, Tuple{SL, Nothing, EN}, false),
        (LK._skip_lower_bound, Tuple{SL, Int}, false),
        (LK.skiplist_find_next, Tuple{EN}, false),
        (LK.skiplist_find_destroy, Tuple{EN}, false),
        (LK.skiplist_check, Tuple{SL, Nothing}, false),
        (LK.skiplist_check, Tuple{SL, LK.IOSTREAM, typeof(identity)}, false),
        (LK.skiplist_insert, Tuple{SL, Int}, false),
        (LK.skiplist_delete, Tuple{SL, Int}, false),
        (LK.skiplist_erased_payload, Tuple{CELL}, false),
        (LK._read_unicode_map, Tuple{String}, false),
        (LK.sort_point, Tuple{UInt32}, false), (LK.sort_pointA, Tuple{UInt32}, false),
        (LK.rdf_atom_info, Tuple{W}, false), (LK.fetch_atom_text, Tuple{LD, W}, false),
        (LK.rdf_fetch, Tuple{TXT, Int}, false), (LK.fill_atom_info, Tuple{LD, INFO}, false),
        (LK._cmp_points, Tuple{Int, Int, Int}, false),
        (LK.cmpA, Tuple{UInt32, UInt32, Int}, false),
        (LK.cmpW, Tuple{UInt32, UInt32, Int}, false),
        (LK.cmp_atom_info, Tuple{LD, INFO, W}, false),
        (LK.cmp_atoms, Tuple{LD, W, W}, false),
        (LK.string_hashA, Tuple{TXT}, false), (LK.string_hashW, Tuple{TXT}, false),
        (LK.atom_hash_case, Tuple{LD, W}, false),
        (LK.first_atom, Tuple{LD, W, UInt8}, false),
        (LK._rdf_iswalnum, Tuple{UInt32}, false), (LK.nextwordA, Tuple{TXT, Int}, false),
        (LK.cmp_pointA, Tuple{TXT, Int}, false),
        (LK._match_runA, Tuple{TXT, TXT, Int}, false),
        (LK.matchA, Tuple{LD, UInt8, TXT, TXT}, false), (LK._zlen, Tuple{TXT}, false),
        (LK._match_like, Tuple{LD, TXT, Int, TXT, Int}, false),
        (LK.nextword, Tuple{TXT, Int}, false), (LK.cmp_point, Tuple{TXT, Int}, false),
        (LK.match_atoms, Tuple{LD, UInt8, W, W}, false),
        (LK._match_run, Tuple{TXT, TXT, Int}, false),
        (LK.match_text, Tuple{LD, UInt8, TXT, TXT}, false),
        (LK._lang_next_choice, Tuple{Vector{Tuple{Int, Int}}, TXT}, false),
        (LK.atom_lang_matches, Tuple{LD, W, W}, false),
        (LK.is_numeric_type, Tuple{LD, W}, false),
        (LK._is_xsd_url, Tuple{String, Vector{UInt8}}, false),
        (LK.strtod_C, Tuple{TXT}, false),
        (LK._rdf_strcmp, Tuple{TXT, Int, TXT, Int}, false),
        (LK.xsd_compare_numeric, Tuple{Int, TXT, Int, TXT}, false),
        (LK.cmp_xsd_info, Tuple{LD, Int, INFO, Int, W}, false),
        (LK.rdf_permission_error, Tuple{LD, Symbol, Symbol, Symbol, Nothing}, false),
        (LK.rdf_permission_error, Tuple{LD, Symbol, Symbol, Symbol, String}, false),
        (LK.is_literal, Tuple{LD, Int}, false), (LK.prefix_caches, Tuple{}, false),
        (LK.cached_expansion, Tuple{LK.prefix_caches, W, W}, false),
        (LK._clear_prefix_cache, Tuple{LK.prefix_cache}, false),
        (LK._rdf_unregister, Tuple{LD, W}, false),
        (LK.cache_expansion, Tuple{LD, LK.prefix_caches, W, W, W}, false),
        (LK.flush_prefix_cache, Tuple{LD, LK.prefix_caches}, false),
        (LK.get_atom_or_var_ex, Tuple{LD, Int}, false),
        (LK.get_bool_arg_ex, Tuple{LD, Int, Int}, false)
    )
end

# S13LEAF6 — closed leaf files of packages/semweb and packages/sgml (term-free).
const _MANIFEST_S13LEAF6_FREE = (
    (LK.sb_getenc, Tuple{Union{Nothing, String}}, false),
    (LK.sgml_at, Tuple{Vector{UInt32}, Int}, true),
    (LK.xml_basechar, Tuple{Int}, true),
    (LK.xml_ideographic, Tuple{Int}, true),
    (LK.xml_combining_char, Tuple{Int}, true),
    (LK.xml_digit, Tuple{Int}, true),
    (LK.xml_extender, Tuple{Int}, true),
    (LK._sgml_in_ranges, Tuple{typeof(LK._SGML_XML_DIGIT), Int}, true),
    # S13JETPKG2 — packages/sgml/sgml.jl: the two call-backs its client leaves unset
    (
        LK.sgml_on_decl,
        Tuple{LK.sgml_program, LK.dtd_parser{LK.sgml_program}, Vector{UInt32}},
        true
    ),
    (
        LK.sgml_on_xmlns,
        Tuple{
            LK.sgml_program,
            LK.dtd_parser{LK.sgml_program},
            Union{Nothing, LK.dtd_symbol},
            LK.dtd_symbol
        },
        true
    )
)

# S13LEAF5 — utf8 and util (packages/sgml; sgml_at is in the S13LEAF6 rows), crypt_blowfish (packages/ssl), murmur and hash (packages/semweb)
const _MANIFEST_S13LEAF5_FREE = (
    (LK._sgml_byte, Tuple{Vector{UInt8}, Int}, false),
    (LK._sgml_cont, Tuple{Vector{UInt8}, Int}, false),
    (LK._sgml_val, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.sgml__utf8_get_char, Tuple{Vector{UInt8}, Int}, false),
    (LK.sgml_utf8_get_char, Tuple{Vector{UInt8}, Int}, false),
    (LK.sgml_utf8_put_char, Tuple{Vector{UInt8}, Int}, false),
    (LK.sgml_utf8_strlen, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK._sgml_towlower, Tuple{UInt32}, false),
    (LK.istrlen, Tuple{Vector{UInt32}}, false),
    (LK.istrdup, Tuple{Union{Nothing, Vector{UInt32}}}, false),
    (LK.istrndup, Tuple{Vector{UInt32}, Int}, false),
    (LK.istrcpy, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.istrcat, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.istrncpy, Tuple{Vector{UInt32}, Vector{UInt32}, Int}, false),
    (LK.istrcaseeq, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.istreq, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.istrncaseeq, Tuple{Vector{UInt32}, Vector{UInt32}, Int}, false),
    (LK.istrprefix, Tuple{Vector{UInt32}, Vector{UInt32}}, false),
    (LK.istrchr, Tuple{Vector{UInt32}, Int}, false),
    (LK.istrupper, Tuple{Vector{UInt32}}, false),
    (LK.istrlower, Tuple{Vector{UInt32}}, false),
    (LK.istrhash, Tuple{Vector{UInt32}, Int}, false),
    (LK.istrcasehash, Tuple{Vector{UInt32}, Int}, false),
    (LK._sgml_wcs, Tuple{Vector{UInt32}}, false),
    (LK.istrtol, Tuple{Vector{UInt32}}, false),
    (LK.new_icharbuf, Tuple{Int}, false),
    (LK.__add_icharbuf, Tuple{LK.icharbuf, Int}, false),
    (LK.add_icharbuf, Tuple{LK.icharbuf, Int}, false),
    (LK.del_icharbuf, Tuple{LK.icharbuf}, false),
    (LK.terminate_icharbuf, Tuple{LK.icharbuf}, false),
    (LK.empty_icharbuf, Tuple{LK.icharbuf}, false),
    (LK.init_ocharbuf, Tuple{LK.ocharbuf, Int}, false),
    (LK.new_ocharbuf, Tuple{Int}, false),
    (LK.malloc_ocharbuf, Tuple{LK.ocharbuf}, false),
    (LK.fetch_ocharbuf, Tuple{LK.ocharbuf, Int}, false),
    (LK.poke_ocharbuf, Tuple{LK.ocharbuf, Int, Int}, false),
    (LK.add_ocharbuf, Tuple{LK.ocharbuf, Int}, false),
    (LK.del_ocharbuf, Tuple{LK.ocharbuf}, false),
    (LK.terminate_ocharbuf, Tuple{LK.ocharbuf}, false),
    (LK.empty_ocharbuf, Tuple{LK.ocharbuf}, false),
    (LK.str_summary, Tuple{Vector{UInt32}, Int}, false),
    (LK.utf8towcs, Tuple{Vector{UInt8}}, false),
    (LK.sgml_wcstoutf8, Tuple{Vector{UInt32}}, false),
    (LK._sgml_mbs, Tuple{Vector{UInt32}}, false),
    (LK.wfopen, Tuple{Vector{UInt32}, String}, false),
    (LK.wopen, Tuple{Vector{UInt32}, Cint}, false),
    (LK.load_sgml_file_to_charp, Tuple{Vector{UInt32}, Bool}, false)
)

# ORIGINAL: S13LEAF7 — the closed files of packages/utf8proc, table, pcre, bdb, jpl. NOT RUN.
_manifest_s13leaf7(::Type{T}) where {T} = (
    (LK.table_statics{T}, Tuple{}, false),
)
const _MANIFEST_S13LEAF7_FREE = (
    (LK.uniname_iter, Tuple{}, false),
    (LK.re_options_flags, Tuple{}, false),
    (LK.re_cap_how, Tuple{}, false)
)

# ORIGINAL: S13LEAFM2 — the closed files of packages/clib (time_types.jl), ltx2htm (tex_types.jl) and sgml (dtd.jl, charmap.jl, model_h.jl,
# model.jl, xmlns_h.jl, parser_h.jl). NOT RUN.
_manifest_s13leafm2(::Type{T}) where {T} = (
    (LK.clib_schedule{T}, Tuple{}, false),
)
const _MANIFEST_S13LEAFM2_FREE = (
    (LK.IS_SGML_DIALECT, Tuple{Int}, true),
    (LK.IS_HTML_DIALECT, Tuple{Int}, true),
    (LK.IS_HTML5_DIALECT, Tuple{Int}, true),
    (LK.IS_XML_DIALECT, Tuple{Int}, true),
    (LK.dtd, Tuple{}, false),
    (LK.dtd_error, Tuple{}, false),
    (LK.dtd_parser{Nothing}, Tuple{}, false),
    (LK.char_range, Tuple{LK.dtd_charclass, Int, Int, UInt8}, false),
    (LK.new_charclass, Tuple{}, false),
    (LK.new_charfunc, Tuple{}, false),
    (LK.visit, Tuple{LK.dtd_state, LK.sgml_visited}, false),
    (
        LK.do_make_dtd_transition,
        Tuple{LK.dtd_state, LK.dtd_element, LK.sgml_visited},
        false
    ),
    (LK.make_dtd_transition, Tuple{LK.dtd_state, LK.dtd_element}, false),
    (LK.make_dtd_transition, Tuple{LK.dtd_state, LK.cdata_element}, false),
    (LK.find_same_state, Tuple{LK.dtd_state, LK.dtd_state, LK.sgml_visited}, false),
    (LK.same_state, Tuple{LK.dtd_state, LK.dtd_state}, false),
    (
        LK.do_state_allows_for,
        Tuple{LK.dtd_state, Vector{LK.dtd_element_ref}, LK.sgml_visited},
        false
    ),
    (LK.state_allows_for, Tuple{LK.dtd_state, Vector{LK.dtd_element_ref}}, false),
    (
        LK.do_find_omitted_path,
        Tuple{LK.dtd_state, LK.dtd_element, Vector{LK.dtd_element}, LK.sgml_visited},
        false
    ),
    (
        LK.find_omitted_path,
        Tuple{LK.dtd_state, LK.dtd_element, Vector{LK.dtd_element}},
        false
    ),
    (
        LK.find_omitted_path,
        Tuple{LK.dtd_state, LK.cdata_element, Vector{LK.dtd_element}},
        false
    ),
    (LK.new_dtd_state, Tuple{}, false),
    (LK.link, Tuple{LK.dtd_state, LK.dtd_state, LK.dtd_element}, false),
    (LK.link, Tuple{LK.dtd_state, LK.dtd_state, LK.cdata_element}, false),
    (LK.link, Tuple{LK.dtd_state, LK.dtd_state, Nothing}, false),
    (LK.add_model_list, Tuple{LK.dtd_model_list, LK.dtd_model}, false),
    (LK.state_transitions, Tuple{LK.dtd_state}, false),
    (LK.translate_one, Tuple{LK.dtd_model, LK.dtd_state, LK.dtd_state}, false),
    (LK.translate_model, Tuple{LK.dtd_model, LK.dtd_state, LK.dtd_state}, false),
    (LK.make_state_engine, Tuple{LK.dtd_element}, false),
    (LK.free_state_engine, Tuple{LK.dtd_state}, false)
)


const _DISPATCH_MANIFEST_TUPLE = (
    _MANIFEST_ONCE_FREE...,
    _MANIFEST_S13LEAF6_FREE...,
    _MANIFEST_S13LEAF5_FREE...,
    _MANIFEST_S13LEAF7_FREE...,
    _MANIFEST_S13LEAFM2_FREE...,
    _manifest_s13leaf7(_M1)...,
    _manifest_s13leaf7(_M2)...,
    _manifest_s13leaf7(_M3)...,
    _manifest_s13leafm2(_M1)...,
    _manifest_s13leafm2(_M2)...,
    _manifest_s13leafm2(_M3)...,
    # pl-fli.c rows that name no term type: here once, not in a per-type block (a row three times is a duplicate entry)
    (LK._latin1_string, Tuple{Vector{UInt8}, Int}, false),
    (LK.initForeign, Tuple{LK.atoms_t}, false),
    (LK.blob_name_is_null, Tuple{LK.PL_blob_t, Int, Vector{UInt8}}, false),
    _manifest_per_type(_M1)...,
    _manifest_per_type(_M2)...,
    _manifest_per_type(_M3)...,
    _manifest_index(_M2)...,
    _index_entry_points(_M1)...,
    _index_entry_points(_M3)...,
    # JETGW (audit D-0462): `Sread_user` behind `S_read`'s inference barrier, on the term types `_manifest_index` (DefaultTerm
    # only) does not cover; with it `PL_write_prompt`, whose one caller it is (src/os/pl-file.jl)
    (
        LK.Sread_user,
        Tuple{LK.PL_local_data{_M1}, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8}, Int, Int},
        false
    ),
    (
        LK.Sread_user,
        Tuple{LK.PL_local_data{_M3}, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8}, Int, Int},
        false
    ),
    # the run loop behind `PL_next_solution`'s inference barrier: no caller's analysis reaches it, so it is an entry of its own on
    # the two term types `_manifest_index` (DefaultTerm only) does not cover
    (
        LK.PL_next_solution_guarded,
        Tuple{LK.PL_global_data{_M1}, LK.PL_local_data{_M1}, Int, Bool},
        false
    ),
    (
        LK.PL_next_solution_guarded,
        Tuple{LK.PL_global_data{_M3}, LK.PL_local_data{_M3}, Int, Bool},
        false
    ),
    # LB3: the entries of its block (_index_entry_points) that name no term type; there they would be listed once per type
    (LK.cond_true, Tuple{LK.condc}, false),
    (LK.condc, Tuple{}, false),
    (LK.qlfEndPart, Tuple{Nothing}, false),
    # TABINT-STATIC1: the NULL methods of the TB6/TB7 chain walks (the Aqua unbound-parameter split; type-free, so listed once)
    (LK.idg_set_lingering_sizeof, Tuple{Nothing}, false),
    (LK.mdep_empty_queues, Tuple{LK.PL_local_data{LK.DefaultTerm}, Nothing}, false),
    (LK._uint_period, Tuple{Float64}, false),
    # P2b: the entries of its block (_index_entry_points) that name no term type (listed once, not once per type)
    (LK._c_char, Tuple{Int}, false),
    (
        LK._icasechk_search,
        Tuple{LK.PL_chars_t, LK.PL_chars_t, Int, Bool, Bool},
        false
    ),
    # S2a: the stream-layer entries that name no term type (listed once, not once per type)
    (LK.Ssetbuffer, Tuple{LK.IOSTREAM, Union{Nothing, Vector{UInt8}}, Int}, false),
    (LK.Ssetenc, Tuple{LK.IOSTREAM, LK.IOENC}, false),
    (LK.Ssetlocale, Tuple{LK.IOSTREAM, Nothing}, false),
    (LK.Ssetlocale, Tuple{LK.IOSTREAM, LK.PL_locale}, false),
    # P1: the limb count of a big integer (type-independent)
    (LK._limbs64, Tuple{BigInt}, false),
    # GATE-SL2: rows of the stacked lanes that name no term type; they sat inside the per-type blocks (one copy per type, DUPLICATE manifest entry)
    # LEFTROWS13 — pl-qlf.c: the state file's numbers (write side), the public stream API, the GMP header helpers
    (LK.zigzag_encode, Tuple{Int64}, false),
    (LK.qlfPutInt64, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.qlfPutInt32, Tuple{Int32, LK.IOSTREAM}, false),
    (LK.qlfPutDouble, Tuple{Float64, LK.IOSTREAM}, false),
    (LK.PL_qlf_put_int64, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.PL_qlf_put_int32, Tuple{Int32, LK.IOSTREAM}, false),
    (LK.PL_qlf_put_double, Tuple{Float64, LK.IOSTREAM}, false),
    (LK.mp_cpsign, Tuple{Int, Int}, false),
    (LK.mpz_hdr_size, Tuple{Int}, false),
    (LK._qlf_mpz_magnitude, Tuple{Vector{UInt8}}, false),
    (LK.qlf_mpz_load, Tuple{LK.IOSTREAM}, false),
    (LK.qlf_mpq_load, Tuple{LK.IOSTREAM}, false),
    (LK._pin_kernel_index, Tuple{Symbol}, false),
    (LK._pin_kernel_op, Tuple{Int}, false),
    (LK._qlf_tagged_integer, Tuple{Symbol}, false),
    (LK.resolve_rlabel, Tuple{LK.vm_rlabel_state, UInt32, Vector{LK.code}}, false),
    (LK._qlf_string_operand, Tuple{LK.IOSTREAM}, false),
    # QLFB8a — pl-qlf.c: the pin's numbers of the kernel's instructions, the string operand writer
    (LK._pin_number, Tuple{Symbol}, false),
    (LK._kernel_pin_op, Tuple{LK.code}, false),
    (LK._qlf_put_string_operand, Tuple{LK.IOSTREAM, String}, false),
    # QLFB7a — pl-qlf.c: the labels of a clause being saved, the GMP numbers
    (LK.push_wlabel, Tuple{LK.vm_wlabel_state, Int}, false),
    (LK.emit_wlabels, Tuple{LK.vm_wlabel_state, Int, LK.IOSTREAM}, false),
    (LK.put_mpz_size, Tuple{LK.IOSTREAM, BigInt}, false),
    (LK.put_mpz_bits, Tuple{LK.IOSTREAM, BigInt, Int}, false),
    # QLFB — pl-qlf.c: the key of a pointer in the XR table, the hook of that table
    (LK._xr_pointer_key, Tuple{LK.XRNullPointerType}, false),
    (LK._xr_pointer_key, Tuple{LK.PL_blob_t}, false),
    (LK.freeXRSymbol, Tuple{UInt64, UInt64}, false),
    # QLF1B and QLFB read side: the type-free ones (the rows name no term type: listed once, not once per type)
    (LK.hashStreamContent, Tuple{LK.IOSTREAM}, false),
    (LK.fileContentHash, Tuple{String}, false),
    (LK.fileContentHash, Tuple{String, LK.PL_local_data{LK.DefaultTerm}}, false),
    (LK.Qgetc, Tuple{LK.IOSTREAM}, false),
    (LK.zigzag_decode, Tuple{UInt64}, false),
    (LK.qlfGetInt64, Tuple{LK.IOSTREAM}, false),
    (LK.qlfGetInt32, Tuple{LK.IOSTREAM}, false),
    (LK.qlfGetStringW, Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.IOSTREAM}, false),
    (LK.qlfGetUInt32, Tuple{LK.IOSTREAM}, false),
    (LK.qlfGetDouble, Tuple{LK.PL_local_data{LK.DefaultTerm}, LK.IOSTREAM}, false),
    (LK.PL_qlf_get_int64, Tuple{LK.IOSTREAM}, false),
    (LK.PL_qlf_get_int32, Tuple{LK.IOSTREAM}, false),
    (LK.PL_qlf_get_uint32, Tuple{LK.IOSTREAM}, false),
    (LK.PL_qlf_put_uint32, Tuple{UInt32, LK.IOSTREAM}, false),
    (LK.PL_qlf_get_double, Tuple{LK.IOSTREAM}, false),
    # QLF2A — pl-qlf.c class A, the type-free ones: the state file's primitives, the label states, the hook of the identifier map
    (LK.qlfGet4BytesInt, Tuple{LK.IOSTREAM}, false),
    (LK.qlfPut4BytesInt, Tuple{Int32, LK.IOSTREAM}, false),
    (LK.qlfPutUInt32, Tuple{UInt32, LK.IOSTREAM}, false),
    (LK.qlfPutString, Tuple{String, UInt, LK.IOSTREAM}, false),
    (LK.qlfPutString, Tuple{Vector{UInt8}, UInt, LK.IOSTREAM}, false),
    (LK.qlfPutStringW, Tuple{Vector{UInt32}, UInt, LK.IOSTREAM}, false),
    (LK.getMagicString, Tuple{LK.IOSTREAM, Vector{UInt8}, Int}, false),
    (LK.putMagic, Tuple{String, LK.IOSTREAM}, false),
    (LK.putMagic, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK._qlf_cbytes, Tuple{String}, false),
    (LK._qlf_cbytes, Tuple{Vector{UInt8}}, false),
    (LK.freeMapping, Tuple{UInt64, UInt64}, false),
    (LK.freeMapping, Tuple{LK.atoms_t, UInt64, UInt64}, false),
    (LK.init_rlabels, Tuple{LK.vm_rlabel_state}, false),
    (LK.exit_rlabels, Tuple{LK.vm_rlabel_state}, false),
    (LK.push_rlabel, Tuple{LK.vm_rlabel_state, UInt32, Int}, false),
    (LK.init_wlabels, Tuple{LK.vm_wlabel_state}, false),
    (LK.exit_wlabels, Tuple{LK.vm_wlabel_state}, false),
    # LEFTROWS11 — the stream-reference writer
    (LK.write_stream_ref, Tuple{LK.IOSTREAM, LK.stream_ref, Int}, false),
    # zip archive seek (the NULL method), LEFTROWS3 cleanupForeign (its AllocCheck flag stays true), LEFTROWS7 the directory cache keys, LEFTROWS16 getVarFromStream
    (LK.Sseek_zip_entry, Tuple{Nothing, Int64, Int}, false),
    (LK.cleanupForeign, Tuple{}, true),
    (LK.dir_key, Tuple{String, Int}, false),
    (LK._stat_id, Tuple{String}, false),
    # STACK-B: rows of pl-trie.c / pl-tabling.c that name no term type; they sat inside _manifest_tr1/_manifest_tb6 (one copy per type, DUPLICATE manifest entry)
    (LK.unlock_children, Tuple{Nothing}, false),
    (LK.unlock_children, Tuple{ReentrantLock}, false),
    (LK.acquire_key, Tuple{LK.atoms_t, UInt64}, false),
    (LK.release_key, Tuple{LK.atoms_t, UInt64}, false),
    (LK.PL_register_atom, Tuple{LK.atoms_t, UInt64}, false),
    (LK.PL_unregister_atom, Tuple{LK.atoms_t, UInt64}, false),
    (LK.mark_new_key, Tuple{LK.atoms_t, UInt64}, false),
    (LK.chunk_is_full, Tuple{LK.trie_node_chunk}, false),
    (LK.register_chunk_keys, Tuple{LK.atoms_t, LK.trie_node_chunk}, false),
    (LK.release_chunk_keys, Tuple{LK.atoms_t, LK.trie_node_chunk}, false),
    (LK.link_chunk, Tuple{LK.trie_chunk_list, LK.trie_node_chunk}, false),
    (LK.unlink_chunk, Tuple{LK.trie_chunk_list, LK.trie_node_chunk}, false),
    (LK.register_trie_clause_atom, Tuple{UInt64, LK.atoms_t}, false),
    (LK.idg_flag_name, Tuple{Int}, false),
    (LK.pair_hash, Tuple{UInt, UInt}, false),
    _manifest_lb2b(_M1)...,
    _manifest_lb2b(_M2)...,
    _manifest_lb2b(_M3)...,
    _manifest_fli3(_M1)...,
    _manifest_fli3(_M2)...,
    _manifest_fli3(_M3)...,
    _manifest_fli4(_M1)...,
    _manifest_fli4(_M2)...,
    _manifest_fli4(_M3)...,
    _manifest_fli5(_M1)...,
    _manifest_fli5(_M2)...,
    _manifest_fli5(_M3)...,
    _manifest_tr1(_M1)...,
    _manifest_tr1(_M2)...,
    _manifest_tr1(_M3)...,
    _manifest_tr4(_M1)...,
    _manifest_tr4(_M2)...,
    _manifest_tr4(_M3)...,
    _manifest_tb6(_M1)...,
    _manifest_tb6(_M2)...,
    _manifest_tb6(_M3)...,
    _MANIFEST_TB6_FREE...,
    _MANIFEST_SMALLGAP3_FREE...,
    _manifest_tb7(_M1)...,
    _manifest_tb7(_M2)...,
    _manifest_tb7(_M3)...,
    _manifest_tb9(_M1)...,
    _manifest_tb9(_M2)...,
    _manifest_tb9(_M3)...,
    _MANIFEST_TB9_FREE...,
    _manifest_cstack(_M1)...,
    _manifest_cstack(_M2)...,
    _manifest_cstack(_M3)...,
    _manifest_cstack_plain()...,
    _manifest_dde(_M1)...,
    _manifest_dde(_M2)...,
    _manifest_dde(_M3)...,
    _manifest_dde_plain()...,
    _manifest_ntconsole(_M1)...,
    _manifest_ntconsole(_M2)...,
    _manifest_ntconsole(_M3)...,
    _manifest_ntconsole_plain()...,
    _manifest_plat6(_M1)...,
    _manifest_plat6(_M2)...,
    _manifest_plat6(_M3)...,
    _manifest_plat6_plain()...,
    _manifest_table(_M1)...,
    _manifest_table(_M2)...,
    _manifest_table(_M3)...,
    _manifest_table_plain()...,
    _manifest_bisim(_M1)...,
    _manifest_bisim(_M2)...,
    _manifest_bisim(_M3)...,
    _manifest_bisim_plain()...,
    _manifest_coverage(_M1)...,
    _manifest_coverage(_M2)...,
    _manifest_coverage(_M3)...,
    _manifest_coverage_plain()...,
    _manifest_unas1(_M1)...,
    _manifest_unas1(_M2)...,
    _manifest_unas1(_M3)...,
    _manifest_unas1_plain()...,
    _manifest_prof(_M1)...,
    _manifest_prof(_M2)...,
    _manifest_prof(_M3)...,
    _manifest_prof_plain()...,
    _manifest_lb15_plain()...,
    _manifest_zip(_M1)...,
    _manifest_zip(_M2)...,
    _manifest_zip(_M3)...,
    _manifest_zip_plain()...,
    _manifest_filesex(_M1)...,
    _manifest_filesex(_M2)...,
    _manifest_filesex(_M3)...,
    _MANIFEST_PKG_FREE...,
    _manifest_filesex_plain()...,
    _manifest_s13t1(_M1)...,
    _manifest_s13t1(_M2)...,
    _manifest_s13t1(_M3)...,
    _manifest_s13ctime(_M1)...,
    _manifest_s13ctime(_M2)...,
    _manifest_s13ctime(_M3)...,
    _manifest_s13ctime_plain()...,
    _manifest_s13g1b(_M1)...,
    _manifest_s13g1b(_M2)...,
    _manifest_s13g1b(_M3)...,
    _manifest_s13t3b(_M1)...,
    _manifest_s13t3b(_M2)...,
    _manifest_s13t3b(_M3)...,
    _manifest_zlib_plain()...,
    _manifest_minizip(_M1)...,
    _manifest_minizip(_M2)...,
    _manifest_minizip(_M3)...,
    _manifest_semweb(_M2)...,
    _manifest_semweb_atom_map(_M2)...,
    _manifest_semweb_save(_M2)...,
    _manifest_semweb_rdf_db_search(_M2)...,
    _manifest_semweb_admin(_M2)...,
    _manifest_semweb_load(_M2)...,
    _manifest_semweb_rdf_db_cursor(_M2)...,
    _manifest_semweb_rdf_db_info(_M2)...,
    _manifest_semweb_rdf_db_query(_M2)...,
    _manifest_semweb_collect(_M2)...,
    _manifest_semweb_rdf_db_install(_M2)...,
    _manifest_odbc(_M2)...,
    _manifest_odbc_exec(_M2)...,
    _manifest_odbc_data(_M2)...,
    _manifest_odbc_install(_M2)...,
    _manifest_ltx2htm(_M2)...,
    _manifest_tex_build(_M2)...,
    _manifest_jpl(_M2)...,
    _manifest_jpl_convert(_M2)...,
    _manifest_jpl_buffers(_M2)...,
    _manifest_jpl_jvm(_M2)...,
    _manifest_jpl_void(_M2)...,
    _manifest_jpl_func(_M2)...,
    _manifest_jpl_func2(_M2)...,
    _manifest_jpl_init(_M2)...,
    _manifest_jpl_natives(_M2)...,
    _manifest_jpl_fli(_M2)...,
    _manifest_jpl_pool(_M2)...,
    _manifest_sweep(_M2)...,
    _manifest_minizip_plain()...,
    _MANIFEST_LB2B_FREE...,
    _MANIFEST_TR2_FREE...,
    _manifest_tx1(_M1)...,
    _manifest_tx1(_M2)...,
    _manifest_tx1(_M3)...,
    _MANIFEST_TX1_FREE...,
    _MANIFEST_G1GC1_FREE...,
    _manifest_gmpgap1(_M1)...,
    _manifest_gmpgap1(_M2)...,
    _manifest_gmpgap1(_M3)...,
    _manifest_g1gc1(_M1)...,
    _manifest_g1gc1(_M2)...,
    _manifest_g1gc1(_M3)...,
    _manifest_lb7(_M1)...,
    _manifest_lb7(_M2)...,
    _manifest_lb7(_M3)...,
    _MANIFEST_LB7_FREE...,
    _manifest_plat2(_M1)...,
    _manifest_plat2(_M2)...,
    _manifest_plat2(_M3)...,
    _MANIFEST_PLAT2_FREE...,
    _MANIFEST_MISC3_FREE...,
    _manifest_tail4(_M1)...,
    _manifest_tail4(_M2)...,
    _manifest_tail4(_M3)...,
    _MANIFEST_TAIL4_FREE...,
    _MANIFEST_ALLOCGAP2_FREE...,
    _manifest_allocgap1(_M1)...,
    _manifest_allocgap1(_M2)...,
    _manifest_allocgap1(_M3)...,
    _MANIFEST_ALLOCGAP1_FREE...,
    _manifest_init5(_M1)...,
    _manifest_init5(_M2)...,
    _manifest_init5(_M3)...,
    _MANIFEST_INIT5_FREE...,
    _manifest_init7(_M1)...,
    _manifest_init7(_M2)...,
    _manifest_init7(_M3)...,
    _manifest_init12(_M1)...,
    _manifest_init12(_M2)...,
    _manifest_init12(_M3)...,
    _MANIFEST_INIT12_FREE...,
    _manifest_init16(_M1)...,
    _manifest_init16(_M2)...,
    _manifest_init16(_M3)...,
    _MANIFEST_INIT16_FREE...,
    _manifest_init17(_M1)...,
    _manifest_init17(_M2)...,
    _manifest_init17(_M3)...,
    _MANIFEST_INIT17_FREE...,
    _manifest_init3c(_M1)...,
    _manifest_init3c(_M2)...,
    _manifest_init3c(_M3)...,
    _manifest_setup1(_M1)...,
    _manifest_setup1(_M2)...,
    _manifest_setup1(_M3)...,
    _manifest_small1(_M1)...,
    _manifest_small1(_M2)...,
    _manifest_small1(_M3)...,
    _MANIFEST_INIT18_FREE...,
    _MANIFEST_TAIL3_FREE...,
    _manifest_maingap1(_M1)...,
    _manifest_maingap1(_M2)...,
    _manifest_maingap1(_M3)...,
    _MANIFEST_MAINGAP1_FREE...,
    _MANIFEST_PLAT20_FREE...,
    # term-type-independent parts of the index and its head compiler
    (LK._le_byte, Tuple{NTuple{4, UInt64}, Int}, true),
    (LK._le_byte, Tuple{Vector{UInt8}, Int}, true),
    (LK.MurmurHashAligned2, Tuple{NTuple{4, UInt64}, Int, UInt32}, true),
    (LK.MurmurHashAligned2, Tuple{NTuple{1, UInt64}, Int, UInt32}, true),
    (LK.MurmurHashAligned2, Tuple{Vector{UInt8}, Int, UInt32}, true),
    (LK.swap_bytes, Tuple{UInt32}, true),
    (LK._fgets1024, Tuple{IOStream}, false),
    (LK._cstring, Tuple{Vector{UInt8}}, false),
    (LK.cmp_file, Tuple{String, String}, false),
    (LK.sort_r_arg_swap, Tuple{LK.sort_r_data{Int, typeof(+)}, Int, Int}, false),
    (LK.MurmurHashWord, Tuple{UInt64, UInt32}, true),    # LEFTROWS17
    (LK.predicate_signature, Tuple{String, Int, UInt64}, false),    # LEFTROWS17; false: a new String
    (LK._sign_builtins, Tuple{UInt32, Vector{Tuple{String, Int, UInt8}}}, false),   # S13FLIREST; false: predicate_signature
    (LK._foreign_signature, Tuple{}, false),
    (LK.vm_signature, Tuple{}, false),                              # false: an IOBuffer
    # SHA-1 and the incremental MurmurHash (src/pl-termhash.jl)
    (LK.sha1_ctx, Tuple{}, false), (LK.rotl32, Tuple{UInt32, Int}, true),
    (LK.rotr32, Tuple{UInt32, Int}, true), (LK.bswap_32, Tuple{UInt32}, true),
    (LK.bsw_32!, Tuple{Vector{UInt32}, Int}, true),
    (LK.sha1_ch, Tuple{UInt32, UInt32, UInt32}, true),
    (LK.sha1_parity, Tuple{UInt32, UInt32, UInt32}, true),
    (LK.sha1_maj, Tuple{UInt32, UInt32, UInt32}, true),
    (LK.sha1_hf!, Tuple{Vector{UInt32}, Int}, true),
    (LK.sha1_compile!, Tuple{LK.sha1_ctx}, true),
    (LK.sha1_begin!, Tuple{LK.sha1_ctx}, true),
    (LK.sha1_hash!, Tuple{Vector{UInt8}, Int, LK.sha1_ctx}, true),
    (LK._sha1_memcpy!, Tuple{LK.sha1_ctx, Int, Vector{UInt8}, Int, Int}, true),
    (LK.sha1_end!, Tuple{Vector{UInt8}, LK.sha1_ctx}, false),
    (LK.hash_state, Tuple{}, false), (LK.hash_init!, Tuple{LK.hash_state}, true),
    (LK.hash_compile!, Tuple{LK.hash_state, Vector{UInt8}, Int}, true),
    (LK.hash_end, Tuple{LK.hash_state}, true), (LK.sha1_state, Tuple{LK.hash_algo}, false),
    (LK.HASH!, Tuple{LK.sha1_state, Vector{UInt8}, Int}, false),
    (LK._HASH_char!, Tuple{LK.sha1_state, Char}, false),
    (LK._HASH_word!, Tuple{LK.sha1_state, UInt64}, false),
    (LK._HASH_str!, Tuple{LK.sha1_state, String}, false),
    (LK._HASH_bytes!, Tuple{LK.sha1_state, Vector{UInt8}}, false),
    (LK.hash_prefix!, Tuple{LK.sha1_state, String}, false),   # the canonical-form prefix of a cyclic digest
    # term_hash/2 of a cyclic term: the walk on the cells (type-independent helpers)
    (LK.th_cell_next_arg!, Tuple{Vector{LK.th_cell_data}, Base.RefValue{Int}}, false),
    (LK.th_update_cycle!, Tuple{Vector{LK.th_cell_data}, Int, Int}, false),
    (LK._atom_text_bytes, Tuple{String}, false),
    (LK._limbs, Tuple{BigInt}, false), (LK._mpq_words, Tuple{Rational{BigInt}}, false),
    (LK._mpz_words, Tuple{BigInt}, false), (LK._signed_word, Tuple{Int}, false),
    (LK._string_data, Tuple{String}, false),
    (LK._string_hash_bytes, Tuple{String}, false),
    (LK._text_is_latin1, Tuple{String}, false),
    # the streaming text hash (src/pl-termhash.jl): isbits state, no allocation
    (LK._text_murmur, Tuple{Ptr{UInt8}, Int, UInt32}, true),
    (LK._byte_at, Tuple{Ptr{UInt8}, Int, Int}, true),
    (LK._utf8_next, Tuple{Ptr{UInt8}, Int, Int}, true),
    (LK._bytes_murmur, Tuple{Ptr{UInt8}, Int, UInt32}, true),
    (LK._murmur_feed, Tuple{LK._MurmurStream, UInt32}, true),
    (LK._murmur_finish, Tuple{LK._MurmurStream}, true),
    (LK._string_murmur, Tuple{String, UInt32}, false),
    (LK._push_le!, Tuple{Vector{UInt8}, Unsigned, Int}, false),
    (LK._words_bytes, Tuple{Vector{UInt64}}, false),
    (LK._precompile_workload, Tuple{}, false),
    (LK.FLAG64, Tuple{Int}, true), (LK.tagex, Tuple{UInt64}, true),
    (LK.isFunctor, Tuple{UInt64}, true), (LK.MK_ATOM, Tuple{UInt64}, true),
    (LK.MK_FUNCTOR, Tuple{UInt64, UInt64}, true), (LK.codeTable, Tuple{UInt64}, true),
    (LK.initVMIMerge, Tuple{UInt64}, true),
    (LK.functor_operand, Tuple{UInt64, Int, UInt64}, false),
    (LK.functor_operand_word, Tuple{UInt64}, true),
    (LK._smallint_operand, Tuple{UInt64}, true),
    (LK._data_word_operand, Tuple{UInt64, UInt64}, true),
    (LK._func_operand_word, Tuple{UInt64, UInt64}, true),
    (LK._is_gcompound, Tuple{UInt64}, true),
    (LK.functor_literal, Tuple{UInt64}, true), (LK.functor_arity, Tuple{UInt64}, true),
    (LK.atom_operand, Tuple{UInt64, UInt64}, false),
    (LK.atom_literal, Tuple{UInt64}, true), (LK.atom_operand_word, Tuple{UInt64}, true),
    (LK._trie_atom_word, Tuple{UInt64}, true),
    (LK.VAROFFSET, Tuple{Int}, true), (LK.VARNUM, Tuple{UInt64}, true),
    (LK.sizeofClause, Tuple{Int}, true),
    (LK.must_copy_attvar, Tuple{UInt64, Int, Int}, true),   # AV6: no T in its signature — once, not per term type
    (LK._cp_must_copy, Tuple{UInt64}, true),                # PRIMS-B2
    (LK.pushForMark, Tuple{Vector{Int}, Int, Int}, false),  # LEFTROWS9: no T in its signature (pl-copyterm.c)
    (LK.popForMark, Tuple{Vector{Int}}, false),
    (LK.argFrameP, Tuple{Int, Int}, true), (LK.varFrameP, Tuple{Int, Int}, true),
    (LK.refFliP, Tuple{Int, Int}, true), (LK.f_hasSpace, Tuple{Int, Int, Int, Int}, true),
    (LK.NoMark, Tuple{}, true), (LK.isRealMark, Tuple{LK.mark}, true),
    (LK.isFirstVarSet!, Tuple{BitVector, Int}, true),
    (LK.isFirstVar, Tuple{BitVector, Int}, true),
    (LK.MSB, Tuple{Int}, true), (LK.MSB, Tuple{UInt32}, true),
    (LK.MA_NEEDS_TRANSPARENT, Tuple{UInt8}, true),                       # MOD4
    (LK.clean_index_key, Tuple{UInt64}, true), (LK.hashIndex, Tuple{UInt64, UInt32}, true),
    (LK._loc_rank, Tuple{UInt8, UInt64}, true),   # the order's tag rank of a location (L1d-1): no T
    # a value's hashed key kept off the reserved words (the divergence audit, S05; L1d step 4: values only)
    (LK._unreserved, Tuple{UInt64}, true), (LK._gnd_index_key, Tuple{UInt64}, true),
    (LK.join_multi_arg_keys, Tuple{NTuple{4, UInt64}, Int}, true),
    (LK.consider_better_index, Tuple{Float32, UInt32, LK.clause_index_conf}, true),
    (LK.MIN_SPEEDUP, Tuple{LK.clause_index_conf}, true),
    (LK.MAX_VAR_FRAC, Tuple{LK.clause_index_conf}, true),
    (LK.MIN_SPEEDUP_RATIO, Tuple{LK.clause_index_conf}, true),
    (LK.MAX_LOOKAHEAD, Tuple{LK.clause_index_conf}, true),
    (LK.MIN_CLAUSES_FOR_INDEX, Tuple{LK.clause_index_conf}, true),
    (LK.cmp_iarg, Tuple{UInt8, UInt8}, true),
    (LK.canonicalHap, Tuple{NTuple{4, UInt8}}, true),
    (LK.copytpos, Tuple{NTuple{8, UInt8}}, true), (LK.init_assessment_set, Tuple{}, false),
    (LK.alloc_assessment!, Tuple{LK.assessment_set, NTuple{4, UInt8}}, false),
    (LK.free_keys_in_assessment_set!, Tuple{LK.assessment_set}, false),   # SMALL6 (pl-index.c)
    (LK.free_assessment_set!, Tuple{LK.assessment_set}, false),
    (LK.compar_keys, Tuple{LK.key_asm, LK.key_asm}, true),
    (LK.perfect_size, Tuple{LK.hash_assessment}, true),
    (
        LK.assess_remove_duplicates!,
        Tuple{LK.hash_assessment, Int, LK.clause_index_conf},
        false
    ),
    (
        LK.assessAddKey!,
        Tuple{LK.hash_assessment, UInt64, Bool, LK.clause_index_conf},
        false
    ),
    (LK._put_key!, Tuple{LK.hash_assessment, UInt64, Bool}, true),
    (
        LK.best_assessment!,
        Tuple{Vector{LK.hash_assessment}, Int, Int, LK.clause_index_conf},
        false
    ),
    (LK.cp_hints_from_arg_info!, Tuple{LK.hash_hints, Int, LK.arg_info}, true),
    (LK.cp_hints_from_assessment!, Tuple{LK.hash_hints, LK.hash_assessment}, true),
    (LK.cmp_assessment, Tuple{LK.hash_assessment, LK.hash_assessment}, true),
    # payload-specific entry points
    (gnd_term, Tuple{Type{_M1}, Float64}, false),
    (gnd_term, Tuple{Type{_M2}, Int64}, false), (gnd_term, Tuple{Type{_M2}, String}, false),
    (gnd_term, Tuple{Type{_M3}, Vector{Float64}}, false),
    (LK._canonical_gnd, Tuple{Type{Float64}, Float64}, true),
    (LK._canonical_gnd, Tuple{Type{Union{Int64, Rational{Int64}}}, Rational{Int64}}, false),
    (mk_gnd, Tuple{Type{_M1}, Float64}, false),
    (mk_gnd, Tuple{Type{_M2}, Int64}, false), (mk_gnd, Tuple{Type{_M2}, String}, false),
    (mk_gnd, Tuple{Type{_M3}, Vector{Float64}}, false),
    (mk_gnd, Tuple{Type{Term{Union{BigInt, Float64, String}}}, Int64}, false),   # the D-0231 fixture: an integer as its BigInt
    (LK._compare_other, Tuple{Vector{Float64}, _M3}, false),
    (LK._compare_other, Tuple{Int64, _M2}, false),
    (gnd_value_key, Tuple{Float64}, false), (gnd_value_key, Tuple{Int64}, false),
    (gnd_value_key, Tuple{String}, false), (gnd_value_key, Tuple{Vector{Float64}}, false),
    (gnd_value_key, Tuple{BigInt}, false), (gnd_value_key, Tuple{Bool}, false),
    # leaf comparisons and helpers
    (LK._sign, Tuple{Int}, true), (LK._tag_rank, Tuple{Kind}, true),
    (LK._sym_key, Tuple{Symbol}, true),
    (LK._sym_encode_text, Tuple{String}, false),
    (LK._sym_decode_text, Tuple{String}, false),   # NUL-ATOM-1: the NUL escape
    (LK._sym_of_text, Tuple{String}, false),
    (LK._compare_nul_atoms, Tuple{UInt8, UInt8}, true),
    (LK.compareAtoms, Tuple{Symbol, Symbol}, true),
    (LK.compareAtoms, Tuple{Symbol, Bool, Symbol, Bool}, true),
    (LK.compareReservedSymbol, Tuple{Symbol, Symbol}, true),
    (LK._reserved_sym_key, Tuple{Symbol}, true),
    (LK._blob_key, Tuple{UInt64, Int}, true),
    (LK.compareAtomsBlob, Tuple{Int, UInt64, Int, UInt64}, true),
    (LK.compareStrings, Tuple{String, String}, false),
    (LK._nan_value, Tuple{Float64}, true), (LK._nan_value, Tuple{BigFloat}, false),
    (LK.compare_neq_floats, Tuple{Float64, Float64}, true),
    (LK.compare_mixed_float_rational, Tuple{Float64, Int64}, true),
    (LK._cmp_types, Tuple{DataType, DataType}, false),
    (LK._compare_numbers, Tuple{Int64, Float64}, false),
    (LK._compare_numbers, Tuple{Float64, Float64}, false),
    (LK._compare_strings, Tuple{String, String}, false),
    # R1c — the scanner's term-independent parts: UTF-8 (src/os/pl-utf8.jl), the Unicode map
    # (src/pl-umap.jl), the character types (src/os/pl-ctype.jl), digitValue (src/os/pl-string.jl),
    # the streams (src/os/pl-stream.jl), the classifiers, buffers and numbers of src/pl-read.jl;
    # the classifiers are table lookups, allocation-free (`true`)
    (LK.CharTypeA, Tuple{Int64}, true),
    (LK.ISUTF8_CB, Tuple{Int64}, true),
    (LK.ISUTF8_FB2, Tuple{Int64}, true),
    (LK.ISUTF8_FB3, Tuple{Int64}, true),
    (LK.ISUTF8_FB4, Tuple{Int64}, true),
    (LK.ISUTF8_FB5, Tuple{Int64}, true),
    (LK.ISUTF8_FB6, Tuple{Int64}, true),
    (LK.ISUTF8_MB, Tuple{Int64}, true),
    (LK.IS_UTF16_SURROGATE, Tuple{Int64}, true),
    (LK.NaN_value, Tuple{Float64}, false),
    (LK.PL_ctype_flags, Tuple{Int64}, true),
    (LK.PL_is_decimal, Tuple{Int64}, true),
    (LK.PL_is_id_continue, Tuple{Int64}, true),
    (LK.PL_is_id_start, Tuple{Int64}, true),
    (LK.PL_is_layout, Tuple{Int64}, true),
    (LK.PL_is_uppercase, Tuple{Int64}, true),
    (LK.PL_nan, Tuple{}, true),
    (LK.arith_pushForMark, Tuple{Vector{Int}, Int, Bool}, false),  # ARITH2: no T in its signature (pl-arith.c)
    (LK.arith_popForMark, Tuple{Vector{Int}}, false),
    (LK.PL_tolower, Tuple{Int64}, true),
    (LK.PL_totitle, Tuple{Int64}, true),
    (LK.PL_toupper, Tuple{Int64}, true),
    (LK.PL_wcwidth, Tuple{Int64}, true),
    (LK.PlBlankW, Tuple{Int64}, true),
    (LK.PlCatW, Tuple{Int64}, true),
    (LK.PlDecimalW, Tuple{Int64}, true),
    (LK.PlIdContW, Tuple{Int64}, true),
    (LK.PlIdStartW, Tuple{Int64}, true),
    (LK.PlInvalidW, Tuple{Int64}, true),
    (LK.PlPunctW, Tuple{Int64}, true),
    (LK.PlSoloW, Tuple{Int64}, true),
    (LK.PlSymbolW, Tuple{Int64}, true),
    (LK.PlUpperW, Tuple{Int64}, true),
    (LK.S__close, Tuple{LK.IOSTREAM, Int64}, false),
    # S13CIFIX1: the engine as the callers hold it, of no one term type; and the signal block they belong to
    (LK.S__close, Tuple{LK.IOSTREAM, Int64, Union{Nothing, LK.AbstractLocalData}}, false),
    (LK.Sclose, Tuple{LK.IOSTREAM, Union{Nothing, LK.AbstractLocalData}}, false),
    (
        LK.S__erase_exception,
        Tuple{LK.IOSTREAM, Union{Nothing, LK.AbstractLocalData}},
        false
    ),
    (
        LK.S__poll,
        Tuple{Union{Nothing, LK.AbstractLocalData}, LK.Sjulia_io, Int32, Int16, Int64},
        false
    ),
    (
        LK.S__poll,
        Tuple{
            Union{Nothing, LK.AbstractLocalData}, Vector{Union{Nothing, LK.Sjulia_io}},
            Vector{LK._PollFd}, Int64
        },
        false
    ),
    (LK.S__engine, Tuple{LK.IOSTREAM}, false),
    (LK.S__signalled, Tuple{LK.AbstractLocalData}, false),
    (LK.S__handle_signals, Tuple{LK.IOSTREAM}, false),
    (LK.S__uv_holds, Tuple{LK.Sjulia_io, Int16}, false),
    (LK.S__uv_ready, Tuple{Base.PipeEndpoint}, false),
    (LK.S__uv_ready, Tuple{IOStream}, false),
    (LK.S__julia_io, Tuple{LK.IOSTREAM}, false),
    (LK.S__fillbuf, Tuple{LK.IOSTREAM}, false),
    (LK.S__wait, Tuple{LK.IOSTREAM}, false),
    (LK.S__interrupted, Tuple{LK.IOSTREAM}, false),
    (LK.S__may_block, Tuple{LK.Sjulia_io}, false),
    (LK.S__await_fd, Tuple{LK.Sjulia_io, Int32, Int16, LK.IOSTREAM}, false),
    (LK.S__await_uv, Tuple{Base.PipeEndpoint, LK.IOSTREAM}, false),
    (LK.S__flushbuf, Tuple{LK.IOSTREAM}, false),
    (LK.S__flushbufc, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.S__fupdatefilepos_getc, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.S__memfile_nextsize, Tuple{Int64}, true),
    (LK.S__removebuf, Tuple{LK.IOSTREAM}, false),
    (LK.S__setbuf, Tuple{LK.IOSTREAM, Nothing, Int64}, false),
    (LK.S__setbuf, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64}, false),
    (LK.S__seterror, Tuple{LK.IOSTREAM, Int}, false),
    (LK.S__seterror, Tuple{LK.IOSTREAM}, false),
    (LK.S__updatefilepos, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.S__updatefilepos_getc, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.S_close, Tuple{LK.IOSTREAM}, false),
    (LK.S_read, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.S_write, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.Scanrepresent, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.Sclearerr, Tuple{LK.IOSTREAM}, false),
    (LK.Sclose, Tuple{LK.IOSTREAM}, false),
    (LK.Sclose_julia_io, Tuple{LK.Sjulia_io}, false),
    (LK.Sclose_memfile, Tuple{LK.memfile}, false),
    (LK.Sclose_null, Tuple{}, false),
    (LK.Sread_null, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.Swrite_null, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.Sseek_null, Tuple{Int64, Int}, false),
    (LK.Sclose_pipe, Tuple{LK.Sjulia_io}, false),
    (LK.Sclose_tty, Tuple{LK.Sjulia_io}, false),
    (LK.Scontrol_pipe, Tuple{LK.Sjulia_io, Int64, Base.RefValue{Int64}}, false),
    # STREAM2-D (pl-stream.c): the pipe pair's read and write, the file control function, the close hooks, Sgcclose, unallocStream
    (LK.Sread_pipe, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (LK.Swrite_pipe, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (LK.Scontrol_file, Tuple{LK.Sjulia_io, Int64, Base.RefValue{Int64}}, false),
    (LK.Sclosehook, Tuple{typeof(identity)}, false),
    (LK.run_close_hooks, Tuple{LK.IOSTREAM}, false),
    (LK._freeStream_hook, Tuple{LK.IOSTREAM}, false),      # S13AY: pl-file.c's close hook, no LD/GD/T payload type in its signature
    (LK.Sgcclose, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.unallocStream, Tuple{LK.IOSTREAM}, false),
    (LK.unallocStream, Tuple{LK.IOSTREAM, IOBuffer}, false),
    # STREAM2-F (pl-stream.c PRINTF section): Svfprintf and its wrappers, over the typed argument vector `SvaArg`
    (LK.Svfprintf, Tuple{LK.IOSTREAM, Vector{UInt8}, Vector{LK.SvaArg}}, false),
    (LK.Svfprintf, Tuple{LK.IOSTREAM, String, Vector{LK.SvaArg}}, false),
    (LK.Sfprintf, Tuple{LK.IOSTREAM, String, Int64}, false),
    (LK.Sfprintf, Tuple{LK.IOSTREAM, Vector{UInt8}}, false),
    (LK.SfprintfX, Tuple{LK.IOSTREAM, String, Int64}, false),
    (LK.Sprintf, Tuple{LK.IOSTREAM, String, Int64}, false),
    (LK.Svprintf, Tuple{LK.IOSTREAM, String, Vector{LK.SvaArg}}, false),
    (LK.Svsprintf, Tuple{Vector{UInt8}, String, Vector{LK.SvaArg}}, false),
    (LK.Ssprintf, Tuple{Vector{UInt8}, String, Int64}, false),
    (LK.Svsnprintf, Tuple{Vector{UInt8}, Int64, String, Vector{LK.SvaArg}}, false),
    (LK.Ssnprintf, Tuple{Vector{UInt8}, Int64, String, Int64}, false),
    (LK.SsnprintfX, Tuple{Vector{UInt8}, Int64, String, Int64}, false),
    (LK.Svdprintf, Tuple{LK.IOSTREAM, String, Vector{LK.SvaArg}}, false),
    (LK.Sdprintf, Tuple{LK.IOSTREAM, String, Int64}, false),
    (LK.SdprintfX, Tuple{LK.IOSTREAM, String, Int64}, false),
    (LK.Sdprintf_ex, Tuple{LK.IOSTREAM, Nothing, String, Int64, String, Int64}, false),
    (LK.Sdprintf_ex, Tuple{LK.IOSTREAM, String, String, Int64, String, Int64}, false),
    (LK._sva_next, Tuple{Vector{LK.SvaArg}, Int64, Int64}, false),
    (LK._sva_int, Tuple{Vector{LK.SvaArg}, Int64, Int64}, false),
    (LK._sva_double, Tuple{Vector{LK.SvaArg}, Int64, Int64}, false),
    (LK._sva_cstr, Tuple{Vector{LK.SvaArg}, Int64, LK.IOENC}, false),
    (LK.text_next_char, Tuple{Vector{UInt8}, Int64, LK.IOENC}, false),
    (LK.text_next_char, Tuple{Vector{Int32}, Int64, LK.IOENC}, false),
    (LK._svf_text_chars, Tuple{Vector{UInt8}, LK.IOENC}, false),
    (LK._svf_int, Tuple{Int64, Int64, Bool, Int64}, false),
    (LK._svf_float, Tuple{Int64, Bool, Bool, Int64, Float64}, false),
    (LK.Sclose_buffer, Tuple{LK.IOSTREAM}, false),
    (LK.Scontrol_memfile, Tuple{LK.memfile, Int64, Base.RefValue{Int64}}, false),
    (LK.Sclose_string, Tuple{LK.IOSTREAM}, false),
    (LK.Sfeof, Tuple{LK.IOSTREAM}, false),
    (LK.Sferror, Tuple{LK.IOSTREAM}, true),
    (LK._set_errno, Tuple{Cint}, true),
    (LK.Sflush, Tuple{LK.IOSTREAM}, false),
    (LK.Sflush_julia_io, Tuple{LK.Sjulia_io}, false),
    (LK.Sfpasteof, Tuple{LK.IOSTREAM}, true),
    (LK.Sgetc, Tuple{LK.IOSTREAM}, false),
    (LK.Sgetcode, Tuple{LK.IOSTREAM}, false),
    (LK.get_wchar_code, Tuple{LK.IOSTREAM}, false),
    (LK.SkipVarIdCont, Tuple{Vector{UInt8}, Int64}, true),
    (LK.Snew, Tuple{LK.memfile, UInt32, LK.IOFUNCTIONS}, false),
    (LK.Snew, Tuple{LK.Sjulia_io, UInt32, LK.IOFUNCTIONS}, false),
    (LK.Snew, Tuple{Nothing, UInt32, LK.IOFUNCTIONS}, false),
    (LK.Snpgetc, Tuple{LK.IOSTREAM}, false),
    (LK.Sopen_julia_io, Tuple{IOStream, String, Bool}, false),
    (LK.Sopen_julia_io, Tuple{IOBuffer, String, Bool}, false),
    (LK.Sopen_julia_io, Tuple{Base.TTY, String, Bool}, false),
    (LK.Sopen_julia_io, Tuple{Base.PipeEndpoint, String, Bool}, false),
    # BLOCKIO — fread, fwrite, string I/O (pl-stream.c)
    (LK.Sfread, Tuple{Vector{UInt8}, Int64, Int64, LK.IOSTREAM}, false),
    (LK.Sfwrite, Tuple{Vector{UInt8}, Int64, Int64, LK.IOSTREAM}, false),
    (LK.Sfwrite, Tuple{Vector{UInt8}, Int64, Int64, Int64, LK.IOSTREAM}, false),
    (LK.Sfgetc, Tuple{LK.IOSTREAM}, false),
    (LK.Sfgets, Tuple{Vector{UInt8}, Int64, LK.IOSTREAM}, false),
    (LK.Sfputs, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK.Sfputs, Tuple{String, LK.IOSTREAM}, false),
    (LK.Sfree, Tuple{Nothing}, false),
    (LK.Sfree, Tuple{Vector{UInt8}}, false),
    (LK.Sgetttysize, Tuple{LK.IOSTREAM}, false),
    (LK.Sgetw, Tuple{LK.IOSTREAM}, false),
    (LK.Sgets, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK.Sopen_buffer, Tuple{Vector{UInt8}, Int64}, false),
    # SEEK — pending input (pl-stream.c)
    (LK.Sread_pending, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.Spending, Tuple{LK.IOSTREAM}, false),
    # SEEK — the seek layer (pl-stream.c)
    (LK.Sunit_size, Tuple{LK.IOSTREAM}, false),
    (LK.S_has_seek, Tuple{LK.IOSTREAM}, false),
    (LK.S_has_seek_member, Tuple{LK.IOSTREAM}, false),
    (LK.S_has_seek_builtin, Tuple{LK.IOSTREAM}, false),
    (LK.Sseek_julia_io, Tuple{LK.Sjulia_io, Int64, Int64}, false),
    (LK.S_seek64, Tuple{LK.IOSTREAM, Int64, Int64}, false),
    (LK.S__seek_update, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.Sseek64_errno, Tuple{LK.IOSTREAM, Int64, Int64}, false),
    (LK.Sseek64, Tuple{LK.IOSTREAM, Int64, Int64}, false),
    (LK.Sseek, Tuple{LK.IOSTREAM, Int64, Int64}, false),
    (LK.Stell64, Tuple{LK.IOSTREAM}, false),
    (LK.Stell, Tuple{LK.IOSTREAM}, false),
    # R2 S1 — the stream layer's files (pl-stream.c): references, size, BOM, Sopen_file
    (LK.Sreference, Tuple{LK.IOSTREAM}, false),
    (LK.Sunreference, Tuple{LK.IOSTREAM}, false),
    (LK.Sacquire, Tuple{LK.IOSTREAM}, false), (LK.Srelease, Tuple{LK.IOSTREAM}, false),
    (LK.Sshare, Tuple{LK.IOSTREAM}, false),     # makes the stream's mutex
    (LK.Ssize, Tuple{LK.IOSTREAM}, false),
    # STREAMX: the filter streams (pl-stream.c Sset_filter, the open function set); the callbacks' defaults are exempt
    (LK.S__fileno, Tuple{LK.IOSTREAM}, false),
    (LK.Sfileno, Tuple{LK.IOSTREAM}, false),
    (LK.Sset_exception, Tuple{LK.IOSTREAM, Nothing}, false),
    (LK.Sset_filter, Tuple{LK.IOSTREAM, LK.IOSTREAM}, false),
    (LK.Sset_filter, Tuple{LK.IOSTREAM, Nothing}, false),
    (LK.Sread_filter, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.Swrite_filter, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sclose_filter, Tuple{LK.IOSTREAM}, false),
    (LK.Sseek_filter, Tuple{LK.IOSTREAM, Int64, Int}, false),
    (LK.Sseek_slots_filter, Tuple{LK.IOSTREAM}, false),
    (LK.S_control, Tuple{LK.IOSTREAM, Int64, Nothing}, false),
    (LK.S_control, Tuple{LK.IOSTREAM, Int64, Base.RefValue{Int64}}, false),
    (LK.S_control_wrapped, Tuple{LK.IOSTREAM, Int64, Nothing}, false),
    (LK.S_control_wrapped, Tuple{LK.IOSTREAM, Int64, Base.RefValue{Int64}}, false),
    # STREAM1 — pl-stream.c: STRYLOCK, unallocStream, Sclosehook, run_close_hooks, Scleanup
    (LK.STRYLOCK, Tuple{LK.IOSTREAM}, false),
    (LK.Sclosehook, Tuple{typeof(_manifest_sink)}, false),
    (LK.Scleanup, Tuple{}, false),
    (LK.ScheckBOM, Tuple{LK.IOSTREAM}, false), (LK.SwriteBOM, Tuple{LK.IOSTREAM}, false),
    (LK.S__openfd, Tuple{String, Char, Int64}, false),
    (LK.S__iofd, Tuple{IOStream}, false),
    (LK.S__julia_fd, Tuple{LK.Sjulia_io}, false),
    (LK.S__fstat, Tuple{Int64}, false),
    (LK.S_control_builtin, Tuple{LK.IOSTREAM, Int64, Nothing}, false),
    (LK.S_control_builtin, Tuple{LK.IOSTREAM, Int64, Base.RefValue{Int64}}, false),
    (LK.S__io_errno, Tuple{SystemError}, false),
    (LK.S__io_errno, Tuple{Base.IOError}, false),
    (LK.Sopen_file, Tuple{String, String}, false),
    (LK._fcntl_locks_available, Tuple{}, false),
    (LK._fcntl_lock_file, Tuple{IOStream, Bool, Bool}, false),
    (LK.Sfdopen, Tuple{Int64, String}, false),
    (LK.Sopen_pipe, Tuple{String, String}, false),
    (LK.getStream, Tuple{LK.IOSTREAM}, false),
    (LK.getStream, Tuple{Nothing}, false),
    (LK.PL_acquire_stream, Tuple{LK.IOSTREAM}, false),
    (LK.PL_acquire_stream, Tuple{Nothing}, false),
    (LK.stream_ref, Tuple{Int64, Int64}, false),
    (LK._stream_ref_bytes, Tuple{LK.stream_ref}, false),
    # R1e — the write/1 family: the standard streams over the process's IO, option tables
    # MOD2 (c36, D-0245): the process's IO, or the file descriptor when the stream layer cannot hold it (pl-stream.c S__iob0)
    (LK._std_io, Tuple{IOStream, Int64}, false),
    (LK._std_io, Tuple{IOContext{IOStream}, Int64}, false),
    (LK.HAS_OPT_MODE, Tuple{Int64, Int64}, true),
    (LK.PL_option_t, Tuple{Symbol, Int64}, false),
    # MUTEX1 (src/SWI-Prolog.jl, src/pl-mutex.jl): the blob type without hooks, the registration of the mutex type, the text of `%p`
    (LK.PL_blob_t, Tuple{UInt32, String}, false),
    (LK.initMutexRef, Tuple{LK.atoms_t}, false),
    # MUTEX4 (src/pl-thread.jl, src/pl-zip.jl): the registrations of the message_queue, thread and zipper blob types
    (LK.initMessageQueues, Tuple{LK.atoms_t}, false),
    (LK.initZip!, Tuple{LK.atoms_t}, false),
    (LK._mutexref_ptr, Tuple{Int64}, false),
    (LK.Sopen_string, Tuple{Vector{UInt8}, Int64, String}, false),
    (
        LK.Sopenmem,
        Tuple{Base.RefValue{Union{Nothing, Vector{UInt8}}}, Nothing, String},
        false
    ),
    (
        LK.Sopenmem,
        Tuple{Base.RefValue{Union{Nothing, Vector{UInt8}}}, Base.RefValue{Int64}, String},
        false
    ),
    (LK.Speekcode, Tuple{LK.IOSTREAM}, false),
    (LK.Sputc, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.Sputcode, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.Sputs, Tuple{String, LK.IOSTREAM}, false),
    (LK.Sputs, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK.Sputw, Tuple{Int32, LK.IOSTREAM}, false),
    (LK.Sread_julia_io, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (
        LK.Sread_julia_io,
        Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64, LK.IOSTREAM}, false
    ),
    (LK.Sread_memfile, Tuple{LK.memfile, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sread_tty, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sread_tty, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64, LK.IOSTREAM}, false),
    (LK.Sread_string, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sresetesc, Tuple{LK.IOPOS}, true),
    (LK.Sreset, Tuple{LK.IOSTREAM, LK.IOSTREAM, LK.IOSTREAM}, false),
    (LK.Sreset, Tuple{Nothing, Nothing, Nothing}, false),
    (LK.Sseek_memfile, Tuple{LK.memfile, Int64, Int64}, false),
    (LK.Sseek_file, Tuple{LK.Sjulia_io, Int64, Int64}, false),
    (LK.Sset_timeout, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.Ssetttysize, Tuple{LK.IOSTREAM, Int16, Int16}, false),
    (LK.Swrite_buffer, Tuple{Nothing, Vector{UInt8}, Int64, Int64}, false),
    (LK.Swrite_tty, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (LK.Swrite_tty, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64, LK.IOSTREAM}, false),
    (LK.Sseek_memfile64, Tuple{LK.memfile, Int64, Int64}, false),
    # PORT-Q6: pl-stream.c S__lock (the rest of the class A rows are STREAM2's)
    (LK.S__lock, Tuple{LK.IOSTREAM}, false),
    (LK.Slock, Tuple{LK.IOSTREAM}, false),
    (LK.StryLock, Tuple{LK.IOSTREAM}, false),
    (LK.SLOCK, Tuple{LK.IOSTREAM}, false),
    (LK.SUNLOCK, Tuple{LK.IOSTREAM}, false),
    (LK.S__writeout, Tuple{LK.IOSTREAM}, false),
    (LK.Sseterr, Tuple{LK.IOSTREAM, UInt32, Nothing}, false),
    (LK.Sseterr, Tuple{LK.IOSTREAM, UInt32, String}, false),
    (LK.Sungetc, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.Sunlock, Tuple{LK.IOSTREAM}, false),
    (LK.Supdateesc, Tuple{LK.IOPOS, Int64}, true),
    (LK.Supdatepos, Tuple{LK.IOPOS, Int64}, true),
    (LK.Swrite_julia_io, Tuple{LK.Sjulia_io, Vector{UInt8}, Int64, Int64}, false),
    (LK.Swrite_memfile, Tuple{LK.memfile, Vector{UInt8}, Int64, Int64}, false),
    (LK.re_buffer, Tuple{LK.IOSTREAM, Vector{UInt8}, Int, Int}, false),
    (LK.skip_cr, Tuple{LK.IOSTREAM}, false),
    (LK.get_ucs2, Tuple{Vector{UInt8}, Int, Bool}, false),
    (LK.Swrite_string, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, false),
    (LK.UTF8_FBN, Tuple{Int64}, true),
    (LK.UTF8_FBV, Tuple{Int64, Int64}, true),
    (LK.U_CAT_OF, Tuple{UInt8}, true),
    (LK.U_CTYPE_OF, Tuple{UInt8}, true),
    (LK.VALID_CODE_POINT, Tuple{Int64}, true),
    (LK._PL__utf8_code_point, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK._PL__utf8_get_char, Tuple{Vector{UInt8}, Int64}, true),
    (LK._PL__utf8_put_char, Tuple{Vector{UInt8}, Int64}, false),
    (LK._atoi, Tuple{Vector{UInt8}, Int64}, true),
    (LK._byte, Tuple{Vector{UInt8}, Int64}, true),
    (LK._char_type, Tuple{Int64}, true),
    (LK._same_bytes, Tuple{Vector{UInt8}, Int64, Vector{UInt8}, Int64}, false),
    (LK.addUTF8Buffer, Tuple{Vector{UInt8}, Int64}, false),
    # arith-b (arith_funcs_design.md §2): the C library's functions, the constants, the integer powers
    [
        (f, Tuple{Float64}, true) for f in (
            LK._libm_sin, LK._libm_cos, LK._libm_tan, LK._libm_asin, LK._libm_acos,
            LK._libm_atan, LK._libm_exp, LK._libm_log, LK._libm_sqrt
        )
    ]...,
    (LK._libm_atan2, Tuple{Float64, Float64}, true),
    (LK._libm_pow, Tuple{Float64, Float64}, true),
    (LK.ar_pi, Tuple{LK.number}, true), (LK.ar_e, Tuple{LK.number}, true),
    # arith-c (AR1): the hardware rounding mode, the libm calls and the cr_* macros over them
    (LK.fegetround, Tuple{}, true), (LK.fesetround, Tuple{Int}, true),
    (LK.nexttoward, Tuple{Float64, Float64}, true),
    (LK._ldexp_mode, Tuple{Float64, Int}, true),
    [
        (f, Tuple{Float64}, true) for f in (
            LK._c_sin, LK._c_cos, LK._c_tan, LK._c_asin, LK._c_acos, LK._c_atan, LK._c_exp,
            LK._c_log, LK._c_sinh, LK._c_cosh, LK._c_tanh, LK._c_erf, LK._c_log10,
            LK._c_lgamma
        )
    ]...,
    (LK._c_atan2, Tuple{Float64, Float64}, true),
    (LK._c_pow, Tuple{Float64, Float64}, true),
    [
        (LK.CR_FUNC, Tuple{typeof(f), Float64}, true) for f in (
            LK._c_log, LK._c_log10, LK._c_tan, LK._c_asin, LK._c_acos, LK._c_atan,
            LK._c_sinh, LK._c_lgamma
        )
    ]...,
    [
        (LK.CR_FUNC_1, Tuple{typeof(f), Float64}, true) for
        f in (LK._c_sin, LK._c_cos, LK._c_tanh)
    ]...,
    (LK.CpuTime, Tuple{Int}, false),
    # Y1 — the OS layer (src/os/pl-os.jl, src/os/pl-files.jl, src/pl-thread.jl), the text helper, the counters
    (LK._clock_gettime, Tuple{Cint}, false), (LK.WallTime, Tuple{}, false),
    (LK.ThreadCPUTime, Tuple{Int}, false), (LK.getenv3, Tuple{String}, false),
    # THR-QTS — pl-thread.c timespec helpers, in the Float64 fold (src/pl-thread.jl)
    (LK._timespec_split, Tuple{Float64}, false),
    (LK.carry_timespec_nanos, Tuple{Float64}, false),
    (LK.get_current_timespec, Tuple{}, false), (LK.timespec_set_dbl, Tuple{Float64}, false),
    (LK.timespec_diff, Tuple{Float64, Float64}, false),
    (LK.timespec_add, Tuple{Float64, Float64}, false),
    (LK.timespec_sign, Tuple{Float64}, false),
    (LK.timespec_cmp, Tuple{Float64, Float64}, false),
    (LK.timespec_msecs, Tuple{Float64}, false),
    (LK.timespec_add_double, Tuple{Float64, Float64}, false),
    (LK.RemoveFile, Tuple{String}, false),
    (LK.text_string, Tuple{LK.PL_chars_t}, false), (LK.ld_statistics, Tuple{}, false),
    (LK._errno_msg, Tuple{String, Int}, false),
    # TH1-B — the lock table's own functions (src/pl-thread.jl) and the copy of a mutex (src/pl-incl.jl); no term type
    (LK.new_PL_mutexes, Tuple{}, false),
    (LK.new_PL_mutexes, Tuple{LK.atoms_t}, false),                          # S13T3A
    (LK.countingMutexLock, Tuple{LK.counting_mutex}, false),
    (LK.countingMutexUnlock, Tuple{LK.counting_mutex}, false),
    (Base.deepcopy_internal, Tuple{LK.counting_mutex, IdDict{Any, Any}}, false),   # allow-any: deepcopy's own stack-dict type
    # arith-c (arith_funcs_design.md §2): the C library's other functions, maxr/minr, eval, the
    # constants, the bit helpers, and the number layer's cmpReals and mpq_set_double
    [
        (f, Tuple{Float64}, true) for f in (
            LK._libm_sinh, LK._libm_cosh, LK._libm_tanh, LK._libm_asinh, LK._libm_acosh,
            LK._libm_atanh, LK._libm_erf, LK._libm_erfc, LK._libm_log10, LK._libm_lgamma
        )
    ]...,
    [
        (f, Tuple{LK.number, LK.number, LK.number}, false) for f in (LK.ar_maxr, LK.ar_minr)
    ]...,
    (LK.ar_eval, Tuple{LK.number, LK.number}, true),
    [(f, Tuple{LK.number}, true) for f in (LK.ar_epsilon, LK.ar_inf, LK.ar_nan)]...,
    (LK.ratNumber, Tuple{LK.number}, true),
    (LK.lsb64, Tuple{Int64}, true), (LK.my_popcount64, Tuple{Int64}, true),
    (LK.mpq_set_double, Tuple{Float64}, false),
    (LK.cmp_i_i, Tuple{Int64, Int64}, true), (LK.cmp_f_f, Tuple{Float64, Float64}, true),
    (LK.cmp_i_f, Tuple{Int64, Float64}, true),
    (LK.cmp_z_z, Tuple{BigInt, BigInt}, false),
    (LK.cmp_q_q, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.cmp_z_i, Tuple{BigInt, Int64}, false),
    (LK.cmp_q_i, Tuple{Rational{BigInt}, Int64}, false),
    (LK.cmp_z_f, Tuple{BigInt, Float64}, false),
    (LK.cmp_f_q, Tuple{Float64, Rational{BigInt}}, false),
    (LK.cmp_q_z, Tuple{Rational{BigInt}, BigInt}, false),
    (LK.cmpReals, Tuple{LK.number, LK.number}, false),
    (LK._mt_reduce, Tuple{BigInt}, false), (LK._mt_mangle_seed, Tuple{BigInt}, false),
    (LK._mt_recalc_buffer!, Tuple{Vector{UInt32}}, false),
    (LK._mt_randseed!, Tuple{Vector{UInt32}, BigInt}, false),
    (LK._mt_getnext!, Tuple{Vector{UInt32}}, false),
    (LK._mt_randget!, Tuple{Vector{UInt32}, Int}, false),
    (LK._ulong_seed, Tuple{Int64}, false), (LK._is_big_int64, Tuple{LK.number}, false),
    (LK._number_bigint, Tuple{LK.number}, false),
    (LK._mt_set_state!, Tuple{Vector{UInt32}, BigInt}, false),
    (LK._mt_get_state, Tuple{Vector{UInt32}}, false),
    (LK.intNumber, Tuple{LK.number}, true), (LK.ar_even, Tuple{LK.number}, false),
    (LK._mpz_rootrem, Tuple{BigInt, Int}, false),
    (LK.ar_smallint, Tuple{LK.number}, false), (LK.pow64, Tuple{Int64, Int64}, true),
    (LK.mpz_to_int64, Tuple{BigInt}, false), (LK.mpz_to_uint64, Tuple{BigInt}, false),
    (LK.mpz_init_set_si64, Tuple{Int64}, false),
    (LK.mpz_init_set_uint64, Tuple{UInt64}, false),
    (LK.mpz_init_max_uint, Tuple{Int}, false),
    (LK.clearGMPNumber, Tuple{LK.number}, false),
    (LK.ensureWritableNumber, Tuple{LK.number}, false),
    (LK.mpz_root, Tuple{BigInt, UInt64}, false),
    (LK._mpz_limb_cells, Tuple{BigInt}, false),
    (LK._mpz_from_limbs, Tuple{Vector{UInt64}, Int, Int, Bool}, false),
    (LK.globalMPZ, Tuple{BigInt}, false), (LK.globalMPQ, Tuple{Rational{BigInt}}, false),
    (LK.get_mpz_from_stack, Tuple{Vector{UInt64}, Int}, false),
    (LK.get_mpq_from_stack, Tuple{Vector{UInt64}, Int}, false),
    (LK.code_get_indirect, Tuple{Vector{UInt64}, Int}, false),
    (LK.get_mpz_from_code, Tuple{Vector{UInt64}, Int}, false),
    (LK.get_mpq_from_code, Tuple{Vector{UInt64}, Int}, false),
    (LK.murmur_key, Tuple{Vector{UInt64}, Int, Int}, false),
    (LK.bignum_index, Tuple{Vector{UInt64}, Int}, false),
    (LK._bf_expn, Tuple{BigInt}, false),
    (LK.mpz_gcd, Tuple{BigInt, BigInt}, false),
    (LK.mpz_lcm, Tuple{BigInt, BigInt}, false),
    (LK.mpz_pow_ui, Tuple{BigInt, UInt}, false),
    (LK.mpz_ui_pow_ui, Tuple{UInt64, UInt64}, false),
    (LK.mpz_powm, Tuple{BigInt, BigInt, BigInt}, false),
    (LK.mpq_canonicalize, Tuple{BigInt, BigInt}, false),
    (LK.mpq_set_d, Tuple{Float64}, false),
    (LK._mpq_cmp_pair, Tuple{Rational{BigInt}, BigInt, BigInt}, false),
    (LK.mpq_cmp, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.mpq_cmp_ui, Tuple{Rational{BigInt}, UInt64, UInt64}, false),
    (LK.mpq_cmp_si, Tuple{Rational{BigInt}, Int64, UInt64}, false),
    (LK.mpq_cmp_z, Tuple{Rational{BigInt}, BigInt}, false),
    (LK.mpq_addsub, Tuple{Rational{BigInt}, Rational{BigInt}, Bool}, false),
    (LK.mpq_add, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.mpq_sub, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.mpq_mul, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.mpq_div, Tuple{Rational{BigInt}, Rational{BigInt}}, false),
    (LK.bf_is_exp_2, Tuple{BigInt}, false),
    (LK.random_double, Tuple{typeof(LK._mt_getnext!), Vector{UInt32}}, false),
    (LK.mpf_urandomb, Tuple{typeof(LK._mt_getnext!), Vector{UInt32}, UInt}, false),
    (LK.bf_import_dimension, Tuple{Vector{UInt8}}, false),
    (LK.mpz_import, Tuple{Vector{UInt8}, Int, UInt, Int, UInt}, false),
    (LK.mpz_export, Tuple{BigInt, Int, UInt, Int, UInt}, false),
    (LK.mpz_urandom_2exp, Tuple{typeof(LK._mt_getnext!), Vector{UInt32}, UInt}, false),
    (LK.backSkipBlanks, Tuple{Vector{UInt8}, Int64, Int64}, false),
    (LK.backSkipUTF8, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.backskip_utf8, Tuple{Vector{UInt8}, Int64}, true),
    (LK.clearNumber, Tuple{LK.number}, false),
    (LK.decimal_weight, Tuple{Int64}, false),
    (LK.digitValue, Tuple{Int64, Int64}, true),
    (LK.float_tag, Tuple{Vector{UInt8}, Int64, String}, false),
    (LK.get_byte, Tuple{LK.IOSTREAM}, false),
    (LK.get_mode, Tuple{String}, false),
    (LK.get_ucs2, Tuple{LK.IOSTREAM, Bool}, false),
    (LK.get_utf16, Tuple{LK.IOSTREAM, Bool}, false),
    (LK.isAlpha, Tuple{Int64}, true),
    (LK.isAnonVarNameN, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.isBlank, Tuple{Int64}, true),
    (LK.isBlankW, Tuple{Int64}, true),
    (LK.isControl, Tuple{Int64}, true),
    (LK.isDecimal, Tuple{Int64, Int64}, true),
    (LK.isDigit, Tuple{Int64}, true),
    (LK.isDigitW, Tuple{Int64}, true),
    (LK.isGraph, Tuple{Int64}, true),
    (LK.isLetter, Tuple{Int64}, true),
    (LK.isLower, Tuple{Int64}, true),
    (LK.isPunct, Tuple{Int64}, true),
    (LK.isPunctW, Tuple{Int64}, true),
    (LK.isSign, Tuple{Int64}, true),
    (LK.isSolo, Tuple{Int64}, true),
    (LK.isStringStream, Tuple{LK.IOSTREAM}, true),
    (LK.isSymbol, Tuple{Int64}, true),
    (LK.isSymbolW, Tuple{Int64}, true),
    (LK.isUpper, Tuple{Int64}, true),
    (LK.isVarPrefixSymbol, Tuple{Int64}, true),
    (LK.is_bidi_override, Tuple{Int64}, true),
    (LK.is_eol_char, Tuple{Int64}, true),
    (LK.makeLower, Tuple{Int64}, true),
    (LK.make_nan, Tuple{Float64}, true),
    (LK.matchingBracket, Tuple{Int64}, true),
    (LK.pl_cat_is_id_continue, Tuple{LK.u_category}, true),
    (LK.pl_cat_is_id_start, Tuple{LK.u_category}, true),
    (LK.pl_cat_is_solo, Tuple{LK.u_category}, true),
    (LK.pl_pair_lookup, Tuple{Int64}, true),
    # CT1b — the Unicode simple case mapping (src/pl-umap.jl)
    (LK.pl_case_run_of, Tuple{Int64}, true),
    (LK.pl_toupper, Tuple{Int64}, true),
    (LK.pl_tolower, Tuple{Int64}, true),
    (LK.pl_totitle, Tuple{Int64}, true),
    (LK.points_at_decimal, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.prev_code, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.ansi_locale_init, Tuple{}, false),
    (LK.ansi_wcrtomb, Tuple{Int64, Vector{UInt8}, Vector{UInt8}}, false),
    (LK.ansi_mbrtowc, Tuple{UInt8, Vector{UInt8}}, false),
    (LK.get_ansi_code, Tuple{LK.IOSTREAM}, false),
    (LK.put_byte, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.put_code, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.put_usc2, Tuple{Int64, LK.IOSTREAM, Bool}, false),
    (LK.put_utf16, Tuple{Int64, LK.IOSTREAM, Bool}, false),
    (LK.reperror, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.mpz_from_digits, Tuple{Vector{UInt8}, Int64, Bool, LK.number}, false),
    (LK.scan_decimal, Tuple{Vector{UInt8}, Int64, Int64, Bool, LK.number}, false),
    (LK.scan_decimal_mpz, Tuple{Vector{UInt8}, Int64, Int64, Bool, LK.number, Bool}, false),
    (LK.scan_number, Tuple{Vector{UInt8}, Int64, Bool, Int64, LK.number}, false),
    (LK.scan_number_mpz, Tuple{Vector{UInt8}, Int64, Bool, Int64, LK.number}, false),
    (LK.skipSpaces, Tuple{Vector{UInt8}, Int64}, true),
    (LK.skip_decimal_separator, Tuple{Vector{UInt8}, Int64, Int64}, false),
    (LK.skip_decimals, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.skip_digit_separator, Tuple{Vector{UInt8}, Int64, Int64}, false),
    # ENC1: unicode_atoms (the NFC normaliser hook is Julia's; atom_text_has_non_ascii and atom_text_not_in_nfc have rows above)
    (LK._normalize_hook, Tuple{String}, false),
    (LK.special_float, Tuple{Vector{UInt8}, Int64, Int64, LK.number}, false),
    (LK.starts_1dot, Tuple{Vector{UInt8}, Int64}, true),
    (LK.str_number_error, Tuple{LK.strnumstat}, true),
    (LK.toLower, Tuple{Int64}, true),
    (LK.uctypeFlagsW, Tuple{Int64}, true),
    (LK.uctypeRaw, Tuple{Int64}, true),
    (LK.uflagsRaw, Tuple{Int64}, true),
    (LK._map_entry, Tuple{String, Int64}, true),
    (LK.unget_byte, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.update_linepos, Tuple{LK.IOSTREAM, Int64}, false),
    (LK.utf8_backskip_char, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.utf8_code_bytes, Tuple{Int64}, true),
    (LK.utf8_get_char, Tuple{Vector{UInt8}, Int64}, true),
    (LK.utf8_put_char, Tuple{Vector{UInt8}, Int64}, false),
    (LK.utf8_skip_blanks, Tuple{Vector{UInt8}, Int64}, true),
    (LK.utf8_skip_char, Tuple{Vector{UInt8}, Int64}, true),
    (LK.utf8_skip_char_e, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.utf8_strlen, Tuple{Vector{UInt8}, Int64, Int64}, true),
    # LEFTROWS2: pl-utf8.c's last four functions and pl-string.c's (os) byte-string helpers
    (LK._PL__utf8_type, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.utf8_strlen1, Tuple{Vector{UInt8}, Int64}, true),
    (LK.utf8_skip, Tuple{Vector{UInt8}, Int64, Int64}, true),
    (LK.utf8_strncmp, Tuple{Vector{UInt8}, Int64, Vector{UInt8}, Int64, Int64}, true),
    (LK._c_strlen, Tuple{Vector{UInt8}, Int64}, true),
    (LK._c_strlen, Tuple{Vector{UInt8}}, false),   # the default-index method (i = 1)
    (LK._c_streq, Tuple{Vector{UInt8}, Int64, Vector{UInt8}, Int64}, true),
    (LK.store_string, Tuple{Vector{UInt8}}, false),
    (LK.remove_string, Tuple{Vector{UInt8}}, false),
    (LK.strprefix, Tuple{Vector{UInt8}, Vector{UInt8}}, true),
    (LK.strpostfix, Tuple{Vector{UInt8}, Vector{UInt8}}, true),
    (LK.strcasecmp, Tuple{Vector{UInt8}, Vector{UInt8}}, true),
    (LK.strlwr, Tuple{Vector{UInt8}}, true),
    (LK.stripostfix, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.wstolower, Tuple{Vector{Cwchar_t}, Int64}, false),
    (
        LK.mbsnrtowcs,
        Tuple{Nothing, Base.RefValue{Ptr{UInt8}}, Int64, Int64, Vector{UInt8}},
        false
    ),   # REMGAP2
    (LK.int_mbscoll, Tuple{Vector{UInt8}, Vector{UInt8}, Bool}, false),
    (LK.mbscoll, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.mbscasecoll, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.variableHash, Tuple{LK.variable}, false),
    # the enums R1c adds
    (Base.Enums._enum_hash, Tuple{LK.cgi_state, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.mp_state, UInt64}, false),
    # the enums R1c adds
    (Base.Enums._enum_hash, Tuple{LK.av_action, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.gmp_tb, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.cb_kind, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.target_module_type, UInt64}, false),   # MOD3a
    (Base.Enums._enum_hash, Tuple{LK.IOENC, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.IOFUNCTIONS, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.el_tail_encoding, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.Sunicode_atoms_t, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.strnumstat, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.token_type, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.u_category, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.u_ctype, UInt64}, false),
    # R1d — the parser's enums, the classifiers and quoting rules (src/pl-read.jl, pl-write.jl),
    # the text conversion's (src/pl-incl.jl, os/pl-text.jl)
    (Base.Enums._enum_hash, Tuple{LK.pf_kind, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.pf_after, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.reduce_side, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.CVT_status, UInt64}, false),
    (LK.f_is_prolog_var_start, Tuple{Int64}, true),
    (LK.f_is_prolog_atom_start, Tuple{Int64}, true),
    (LK.f_is_prolog_identifier_continue, Tuple{Int64}, true),
    (LK.f_is_prolog_symbol, Tuple{Int64}, true),
    (LK.f_is_prolog_solo, Tuple{Int64}, true),
    (LK.f_is_pattern_syntax, Tuple{Int64}, true),
    (LK.f_paren_close, Tuple{Int64}, true),
    # CT1b — the reader's bracket/quote/decimal classes the class tests use (src/pl-read.jl)
    (LK.f_paren_open, Tuple{Int64}, true),
    (LK.f_quote_close, Tuple{Int64}, true),
    (LK.f_quote_open, Tuple{Int64}, true),
    (LK.f_is_decimal, Tuple{Int64}, true),
    (LK.unicode_separator, Tuple{Int64}, true),
    (LK.f_is_quote, Tuple{Int64}, true),
    (LK.stop_matches_codepoint, Tuple{String, Int64}, true),
    (LK.isAnonVarName, Tuple{Vector{UInt8}}, true),
    (LK.wr_is_symbol, Tuple{Int64, Int64}, true),
    (LK.wr_is_solo, Tuple{Int64, Int64}, true),
    (LK.code_requires_quoted, Tuple{Int64, Nothing, Int64}, false),
    (LK.code_requires_quoted, Tuple{Int64, LK.IOSTREAM, Int64}, false),
    (LK.atomType, Tuple{String}, false),
    (LK.unquoted_text, Tuple{String, Nothing, Int64}, false),
    (LK.unquoted_text, Tuple{String, LK.IOSTREAM, Int64}, false),
    (LK.unquoted_atomW, Tuple{String, Nothing, Int64}, false),
    # R1e — the writer's core: quoting with options, the token layer (src/pl-write.jl)
    (Base.Enums._enum_hash, Tuple{LK.wf_kind, UInt64}, false),
    # V9g-b — the sorts' enums (src/pl-list.jl)
    (Base.Enums._enum_hash, Tuple{LK.sort_order, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.list_sort, UInt64}, false),
    # LB3 — the boot loop's conditional-compilation levels (src/pl-qlf.jl)
    (Base.Enums._enum_hash, Tuple{LK.iftrue, UInt64}, false),
    (LK._signed_char, Tuple{Int64}, true),
    (LK.text_has_combining, Tuple{String}, false),
    (LK.atom_has_combining, Tuple{String}, false),
    (LK._is_ucs_text, Tuple{String}, false),
    (LK.atomType, Tuple{String, Nothing, Int64}, false),
    (LK.atomType, Tuple{String, LK.IOSTREAM, Int64}, false),
    (LK.unquoted_atomW, Tuple{String, LK.IOSTREAM, Int64}, false),
    (LK.atomIsVarName, Tuple{String, Int64}, false),
    (LK.atomIsAnyVarName, Tuple{String}, false),
    (LK.Putc, Tuple{Int64, LK.IOSTREAM}, false),
    (LK.PutString, Tuple{String, LK.IOSTREAM}, false),
    (LK.isquote, Tuple{Int64, Int64}, true),
    (LK.needSpace, Tuple{Int64, LK.IOSTREAM, Int64}, false),
    (LK.PutOpenToken, Tuple{Int64, LK.IOSTREAM, Int64}, false),
    (LK.PutToken, Tuple{String, LK.IOSTREAM, Int64}, false),
    (LK.PutStringN, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK.PutTokenN, Tuple{Vector{UInt8}, LK.IOSTREAM, Int64}, false),
    (LK.PutWStringN, Tuple{Vector{Int32}, Int64, LK.IOSTREAM}, false),
    (LK.wcs_backskip, Tuple{Int64, Int64}, false),
    (LK.Swrite_lss, Tuple{LK.limit_size_stream, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sclose_lss, Tuple{LK.limit_size_stream}, false),
    (LK.Sfilter_write, Tuple{LK.limit_size_stream, Vector{UInt8}, Int64, Int64}, false),
    (LK.Sfilter_close, Tuple{LK.limit_size_stream}, false),
    (LK.PutCloseBrace, Tuple{LK.IOSTREAM}, false),
    (LK.unicode_quoted_escape, Tuple{Int64}, false),
    (LK.putQuoted, Tuple{Int64, Int64, Int64, LK.IOSTREAM}, false),
    (LK.writeAtomText, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, LK.IOENC}, false),
    (LK.writeAtomText, Tuple{LK.IOSTREAM, Vector{Int32}, Int64, LK.IOENC}, false),
    (LK.separate_number, Tuple{LK.IOSTREAM, Bool, String}, false),
    # R1e's floats: pl-write.c format_float and its NaN/Inf texts
    (LK.format_float, Tuple{Float64, Int64, Char}, false),
    (LK.format_special_float, Tuple{Float64}, false),
    (LK._dtoa_mode0, Tuple{Float64}, false),
    (LK.writeNaN, Tuple{Float64}, false), (LK.writeINF, Tuple{Float64}, false),
    (LK.PL_init_text, Tuple{}, false),
    (LK.get_text_status, Tuple{Union{Nothing, LK.PL_chars_t}}, false),
    (LK.PL_text_length, Tuple{LK.PL_chars_t}, false),
    (LK._wchar_at, Tuple{LK.PL_chars_t, Int}, false),
    (LK.text_get_char, Tuple{LK.PL_chars_t, Int}, false),
    (LK.PL_seek_text_from, Tuple{LK.PL_chars_t, Int, Int}, false),
    (LK.PL_seek_text, Tuple{LK.PL_chars_t, Int}, false),
    (LK.utf16_text_length, Tuple{LK.PL_chars_t}, false),
    (LK.wctobuffer, Tuple{Int, Vector{UInt8}, Vector{UInt8}}, false),
    (LK._mb_text_recode, Tuple{LK.PL_chars_t, LK.IOENC}, false),
    (LK._ansi_code_points, Tuple{Vector{UInt8}, Int}, false),
    (LK.PL_seek_text_rev, Tuple{LK.PL_chars_t, Int}, false),
    (LK.PL_cmp_text, Tuple{LK.PL_chars_t, Int, LK.PL_chars_t, Int, Int}, false),
    (LK.can_demote, Tuple{LK.PL_chars_t}, false),
    (LK.PL_text_unit_offset, Tuple{LK.PL_chars_t, Int}, false),               # LEFTROWS20: pl-text.c
    (LK.PL_free_text, Tuple{LK.PL_chars_t}, false),                            # LEFTROWS20
    (LK.PL_concat_text, Tuple{Vector{LK.PL_chars_t}}, false),
    (LK.PL_mb_text, Tuple{LK.PL_chars_t, UInt32}, false),
    (LK._c_text_wide, Tuple{LK.PL_chars_t}, false),                            # S13BUFRING
    (LK._c_text_size, Tuple{LK.PL_chars_t}, false),                            # S13BUFRING
    (LK._mb_text_engine, Tuple{LK.AbstractLocalData, LK.PL_chars_t, UInt32}, false),
    (LK.bufsize_text, Tuple{LK.PL_chars_t, Int}, false),
    (LK.globalSpaceRequirement, Tuple{LK.PL_chars_t}, false),
    (LK.ui64toa, Tuple{UInt64, Vector{UInt8}, Int}, false),
    (LK.i64toa, Tuple{Int64, Vector{UInt8}, Int}, false),
    (LK.flip_shorts!, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.native_byte_order, Tuple{LK.IOENC}, false),
    (LK.utf8tobuffer, Tuple{Int, Vector{UInt8}}, false),
    (LK.addUTF16Buffer_unit, Tuple{Vector{UInt8}, Int, LK.IOENC}, false),
    (LK.addUTF16Buffer, Tuple{Vector{UInt8}, Int, LK.IOENC}, false),
    (LK._text_string, Tuple{LK.PL_chars_t}, false),
    (LK._text_code_points, Tuple{LK.PL_chars_t}, false),
    # generated by `@enum Kind` (Julia 1.13) — found by the coverage gate, not by reading; checked
    # rather than exempted because checking it costs nothing
    (Base.Enums._enum_hash, Tuple{Kind, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{NumKind, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.hash_algo, UInt64}, false),
    (LK.fresh_var_keys!, Tuple{Int}, false),
    (Base.Enums._enum_hash, Tuple{LK.boolex_t, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.occurs_check_t, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.choice_type, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.unify_mode, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.finished, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.PL_error_code, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.stack_overflow_action, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.except_class, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.numtype, UInt64}, false),
    (Base.Enums._enum_hash, Tuple{LK.twf_type, UInt64}, false),
    (LK._holds_payload, Tuple{Type, Type}, false),   # not a dispatch tuple: JET only
    (LK.number, Tuple{}, false),
    # term-type-independent parts of the VM (V4a)
    (LK.StackMagic, Tuple{Int}, true), (LK.initSupervisors, Tuple{}, false),
    (LK._vmi_dispatch_tree, Tuple{Symbol, Vector{Tuple{UInt64, Symbol}}}, false),
    # the registration tables (V5a2, src/pl-ext.jl), each read as `(name, arity, flags)`
    (LK._extension_sigs, Tuple{typeof(LK.foreigns)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_module)}, false),      # MOD1
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_prims)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_atom)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_variant)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_trace)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_index)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_proc)}, false),   # R1f
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_attvar)}, false),   # AV2
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_gvar)}, false),   # G1
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_debug)}, false),  # S13DL
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_files)}, false),  # Y1
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_system)}, false),  # Y1
    # CT1a — setlocale/3: the table, and libc's setlocale through ccall (no term type: outside the per-type block)
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_ctype)}, false),
    # CT1b — char_type/2 and code_type/2 (src/os/pl-ctype-pred.jl; pl-ctype.c): the table, the class tests, the generator (no term type)
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_ctype_pred)}, false),
    (LK.f_is_alnum, Tuple{Int64}, true),
    (LK.f_is_alpha, Tuple{Int64}, true),
    (LK.f_is_blank, Tuple{Int64}, true),
    (LK.f_is_cntrl, Tuple{Int64}, true),
    (LK.f_is_digit, Tuple{Int64}, true),
    (LK.f_is_eol, Tuple{Int64}, true),
    (LK.f_is_graph, Tuple{Int64}, true),
    (LK.f_is_lower, Tuple{Int64}, true),
    (LK.f_is_print, Tuple{Int64}, true),
    (LK.f_is_punct, Tuple{Int64}, true),
    (LK.f_is_space, Tuple{Int64}, true),
    (LK.f_is_sterm, Tuple{Int64}, true),
    (LK.f_is_upper, Tuple{Int64}, true),
    (LK.f_is_ascii, Tuple{Int64}, true),
    (LK.fiscsym, Tuple{Int64}, true),
    (LK.fiscsymf, Tuple{Int64}, true),
    (LK.iseof, Tuple{Int64}, true),
    (LK.isnl, Tuple{Int64}, true),
    (LK.ftoupper, Tuple{Int64}, true),
    (LK.ftolower, Tuple{Int64}, true),
    (LK.fupper, Tuple{Int64}, true),
    (LK.flower, Tuple{Int64}, true),
    (LK.fparen, Tuple{Int64}, true),
    (LK.rparen, Tuple{Int64}, true),
    (LK.fwidth, Tuple{Int64}, true),
    (LK.fdigit, Tuple{Int64}, true),
    (LK.rdigit, Tuple{Int64}, true),
    (LK.ff_decimal, Tuple{Int64}, true),
    (LK.fxdigit, Tuple{Int64}, true),
    (LK.rxdigit, Tuple{Int64}, true),
    (LK.initUnicodeAtoms, Tuple{}, false),                     # CTYPE1; false: the engine type is not known, so its field is read boxed
    (LK._ct_test, Tuple{Int64, Int64}, true),
    (LK._ct_reverse, Tuple{Int64, Int64}, true),
    (LK.advanceGen, Tuple{LK.generator}, false),
    # CT1c — the text half: the case predicates' code-point walk, normalize_space/2's skippers, the locale's encoding
    (LK.ctype_get_chr_from_text, Tuple{Vector{Int64}, Int64}, false),
    (LK.PROF_IS_CPU, Tuple{Int64}, false),
    (LK.PROF_IS_EXACT, Tuple{Int64}, false),
    (LK.skip_separators, Tuple{Vector{Int64}, Int64}, false),
    (LK.copy_non_separators, Tuple{LK.IOSTREAM, Vector{Int64}, Int64}, false),
    (LK.enc_from_locale, Tuple{String}, false),
    (LK.init_locale, Tuple{}, false),
    (LK.initEncoding, Tuple{}, false),                        # CTYPE1
    (LK.initCharTypes, Tuple{}, false),
    (LK._first_encoding, Tuple{}, false),                     # S13DIVSTR9
    (LK.modify_case_latin_1_to_wide, Tuple{Vector{Int64}, Bool}, false),
    (LK._ct_encode, Tuple{LK.generator}, false),
    (LK._ct_decode, Tuple{Int64}, false),
    (LK._libc_setlocale, Tuple{Cint, Union{Nothing, String}}, false),
    # TAI1 — the libtai pieces (src/os/pl-libtai.jl): calendar dates and times, the leap-second table (no term type)
    (LK.caldate_mjd, Tuple{LK.caldate}, false),
    (LK.caldate_frommjd, Tuple{LK.caldate, Int64}, false),
    (LK.caltime_tai, Tuple{LK.caltime, Vector{UInt64}}, false),
    (LK.caltime_utc, Tuple{LK.caltime, UInt64, Vector{UInt64}}, false),
    (LK.leapsecs_read, Tuple{String}, false),
    (LK.leapsecs_init, Tuple{}, false),
    (LK.leapsecs_add, Tuple{Vector{UInt64}, UInt64, Bool}, false),
    (LK.leapsecs_sub, Tuple{Vector{UInt64}, UInt64}, false),
    # TAI1 — pl-tai.jl: the broken-down time, the confined libc calls, the zone (no term type)
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_tai)}, false),
    # CT1 LOCALE — pl-locale.jl: the strings of a locale, libc's localeconv, the retry state (no term type)
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_locale)}, false),
    # S13DQ — pl-term.jl: the table and the C callback of tputs (no term type)
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_term)}, false),
    (LK._tputc_collect, Tuple{Cint}, false),
    (LK.ls_to_wcs, Tuple{Vector{UInt8}, String}, false),
    (LK._read_lconv, Tuple{}, false),
    (LK._c_string_bytes, Tuple{Ptr{UInt8}}, false),
    (LK._locale_ref_bytes, Tuple{Int}, false),
    (LK._grouping_at, Tuple{Vector{Int}, Int}, false),
    (LK._lenc, Tuple{Int, Int, Int, Int}, false),
    (LK._ldec, Tuple{Int}, false),
    (LK._cstr, Tuple{String}, false),
    (LK.cal_ftm, Tuple{LK.ftm, Int, Vector{UInt64}}, false),
    (LK.PL_localtime_r, Tuple{Int, LK.CTm}, false),
    (LK._c_mktime, Tuple{LK.CTm}, false),
    (LK._c_strftime, Tuple{String, LK.CTm}, false),
    (LK._c_asctime_r, Tuple{LK.CTm}, false),
    (LK._c_mbstowcs, Tuple{Vector{UInt8}, Int}, false),
    (LK.do_tzset, Tuple{}, false),
    (LK.tz_offset, Tuple{}, false),
    (LK.tz_name, Tuple{Int}, false),
    (LK.tz_name_as_atom, Tuple{Int}, false),
    (LK._c_int64, Tuple{Float64}, false),
    (LK._c_int32, Tuple{Float64}, false),
    # TAI1 — format_time/3,4: the ISO week arithmetic, the output macros, the libc strftime path (no term type)
    (LK.iso_week_days, Tuple{Int, Int}, false),
    (LK.__isleap, Tuple{Int}, false),
    (LK._out1digit, Tuple{LK.IOSTREAM, Int}, false),
    (LK._out2digits, Tuple{LK.IOSTREAM, Int}, false),
    (LK._out3digits, Tuple{LK.IOSTREAM, Int}, false),
    (LK._out2digits_spc, Tuple{LK.IOSTREAM, Int}, false),
    (LK._out_string, Tuple{LK.IOSTREAM, String}, false),
    (LK.foutstra, Tuple{Vector{UInt8}, LK.IOSTREAM}, false),
    (LK._strftime_out, Tuple{LK.IOSTREAM, Int, LK.ftm, Vector{UInt64}}, false),
    (LK._fmt_cps, Tuple{String}, false),
    (LK._wrap32, Tuple{Int}, false),
    # PLAT5 — os/windows/uxnt.jl (uxnt.c, utf8.c): the pure conversions and the state-only calls (no term type; the Win32-seam ones are DISPATCH_EXEMPT)
    (LK._xos_b, Tuple{Vector{UInt8}, Int}, false),
    (LK._xos_w, Tuple{Vector{UInt16}, Int}, false),
    (LK._xos_u16, Tuple{String}, false),
    (LK._xos_cstrbytes, Tuple{Vector{UInt8}}, false),
    (LK._xos_wcsbytes, Tuple{Vector{UInt16}}, false),
    (LK._xos_towlower, Tuple{Int}, false),
    (LK._xos_wcsicmp, Tuple{Vector{UInt16}, Vector{UInt16}}, false),
    (LK._xos_crt, Tuple{LK.XosState, Tuple{Int, Int}}, false),
    (LK._xos_put_wchar!, Tuple{Vector{UInt16}, Int}, false),
    (LK._xos_get_wchar, Tuple{Vector{UInt16}, Int}, false),
    (LK._xos_fits_utf8, Tuple{Int, Int, Int}, false),
    (LK._xos_cont, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK._xos_val, Tuple{Vector{UInt8}, Int, Int, Int}, false),
    (LK._xos_issep, Tuple{Int}, false),
    (LK._xos_wprefix, Tuple{Vector{UInt16}, String}, false),
    (LK._xos_gfpn_rc, Tuple{Int, Int}, false),
    (LK._xos_utf8_get_char, Tuple{Vector{UInt8}, Int}, false),
    (LK._xos_utf8_put_char, Tuple{Vector{UInt8}, Int}, false),
    (LK._xos_errno, Tuple{LK.XosState}, false),
    (LK.set_posix_error, Tuple{LK.XosState, Int}, false),
    (LK.wcstoutf8, Tuple{LK.XosState, Vector{UInt16}, Int}, false),
    (LK.wcutf8len, Tuple{Vector{UInt16}}, false),
    (LK._xos_utf8towcs, Tuple{LK.XosState, Vector{UInt8}, Int}, false),
    (LK.utf8_wcslen, Tuple{Vector{UInt8}, Int}, false),
    (LK.is_unc_char, Tuple{Int}, false),
    (LK.is_unc_path, Tuple{Vector{UInt8}}, false),
    (LK._xos_win_prefix_length, Tuple{Vector{UInt16}}, false),
    (LK.is_reserved_name, Tuple{Vector{UInt16}}, false),
    (LK.remove_win_prefix, Tuple{Vector{UInt16}}, false),
    (LK._xos_os_filename, Tuple{LK.XosState, Vector{UInt8}, Int}, false),
    (LK._xos_canonical_filenameW, Tuple{LK.XosState, Vector{UInt16}, Int}, false),
    (LK._xos_canonical_filename, Tuple{LK.XosState, Vector{UInt8}, Int}, false),
    (LK._xos_is_absolute_filename, Tuple{Vector{UInt8}}, false),
    (LK.is_dot_component, Tuple{Vector{UInt16}, Int, Int}, false),
    (LK.last_component, Tuple{Vector{UInt16}}, false),
    (LK.wcs_downcase, Tuple{LK.XosState, Vector{UInt16}, Int}, false),
    (LK.dircache_hash, Tuple{Vector{UInt16}}, false),
    (LK.dircache_get, Tuple{LK.XosState, Vector{UInt16}, Int}, false),
    (LK.dircache_put, Tuple{LK.XosState, Vector{UInt16}, Vector{UInt16}}, false),
    (LK.dircache_del, Tuple{LK.XosState, Vector{UInt16}}, false),
    (LK.delete_trailing_slash, Tuple{Vector{UInt16}}, false),
    (LK._xos_limited_os_filename, Tuple{LK.XosState, Vector{UInt8}, Int}, false),
    (LK._xos_set_win_file_access_check, Tuple{LK.XosState, Int}, false),
    (LK._xos_get_win_file_access_check, Tuple{LK.XosState}, false),
    # DWIM1 — the C-string comparison of pl-dwim.c (NUL-terminated byte vectors; no term type: outside the per-type block)
    (LK._dwim_streq, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int}, false),
    (LK._dwim_strlen, Tuple{Vector{UInt8}, Int}, false),
    (LK.oneTypo, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int}, false),
    (LK.twoTransposed, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int}, false),
    (LK.oneInserted, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int}, false),
    (LK.differentSeparated, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.subWord, Tuple{Vector{UInt8}, Int, Vector{UInt8}}, false),
    (LK.subwordsTransposed, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.dwimMatch, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    # TOOLS2 — swipl-ld.c's string, path and quoting helpers (src/swipl-ld.jl; no term type)
    (LK.oserror, Tuple{Int}, false),
    (LK.xfree, Tuple{Vector{UInt8}}, false),
    (LK.file_name_extension, Tuple{String}, false),
    (LK.replaceExtension, Tuple{String, String}, false),
    (LK.shell_quote, Tuple{String, Bool}, false),
    (LK.os_path, Tuple{String}, false),
    (LK.quoted_name, Tuple{String}, false),
    (LK.removeTempFiles, Tuple{Vector{String}, Bool, IOBuffer}, false),
    # LD1 — the driver of swipl-ld.c (src/swipl-ld.jl): the state, the option parser, the command lines and main
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.PlldConfig}}, false),
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.PlldState}}, false),
    (LK._plld_cs, Tuple{Nothing}, false),
    (LK._plld_cs, Tuple{String}, false),
    (LK._plld_clip, Tuple{String, Int}, false),
    (LK._plld_isspace, Tuple{UInt8}, false),
    (LK.removeTempFiles, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.plld_error, Tuple{LK.PlldState{IOBuffer}, Bool, String, String}, false),
    (LK.plld_error, Tuple{LK.PlldState{IOBuffer}, Bool, Nothing, String}, false),
    (LK.exportlibdirs, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.saveExportLib, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.caught_signal, Tuple{LK.PlldState{IOBuffer}, Int}, false),
    (LK._plld_cstr, Tuple{LK.PlldState{IOBuffer}, Union{Nothing, String}}, false),
    (LK.plld_xmalloc, Tuple{LK.PlldState{IOBuffer}, Int}, false),
    (LK.plld_xrealloc, Tuple{LK.PlldState{IOBuffer}, Nothing, Int}, false),
    (LK.plld_xrealloc, Tuple{LK.PlldState{IOBuffer}, Vector{UInt8}, Int}, false),
    (LK.plld_strdup, Tuple{String}, false),
    (LK.plld_strndup, Tuple{String, Int}, false),
    (LK.plld_strndup, Tuple{SubString{String}, Int}, false),
    (LK.appendArgList, Tuple{Vector{String}, String}, false),
    (LK.prependArgList, Tuple{Vector{String}, String}, false),
    (LK.concatArgList, Tuple{Vector{String}, String, Vector{String}}, false),
    (LK.breakargs, Tuple{String}, false),
    (LK.addOptionString, Tuple{LK.PlldState{IOBuffer}, String}, false),
    (LK.appendOptions, Tuple{Vector{String}, String}, false),
    (LK.ensureOption, Tuple{Vector{String}, String}, false),
    (LK.copyArgList, Tuple{Vector{String}}, false),
    (LK.freeArgList, Tuple{Vector{String}}, false),
    (LK.dispatchFile, Tuple{LK.PlldState{IOBuffer}, String}, false),
    (LK.plld_usage, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.parseOptions, Tuple{LK.PlldState{IOBuffer}, Vector{String}}, false),
    (LK.defaultProgram, Tuple{Nothing, String}, false),
    (LK.defaultProgram, Tuple{String, String}, false),
    (LK.defaultPath, Tuple{Nothing, String}, false),
    (LK.defaultPath, Tuple{String, String}, false),
    (LK.tmpPath, Tuple{Nothing, String}, false),
    (LK.tmpPath, Tuple{String, String}, false),
    (LK.setLibDir, Tuple{LK.PlldState{IOBuffer}, String}, false),
    (LK.fillDefaultOptions, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK._plld_scan_variable, Tuple{String}, false),
    (LK._plld_unquote_value, Tuple{String}, false),
    (LK.getPrologOptions, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK._plld_system, Tuple{LK.PlldState{IOBuffer}, String}, false),
    (LK.callprog, Tuple{LK.PlldState{IOBuffer}, String, Vector{String}}, false),
    (
        LK.plld_compileFile,
        Tuple{LK.PlldState{IOBuffer}, String, Vector{String}, String},
        false
    ),
    (LK.compileObjectFiles, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.linkBaseExecutable, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.linkSharedObject, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.put_pl_option, Tuple{String, String}, false),
    (LK.createSavedState, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.copy_fd, Tuple{LK.PlldState{IOBuffer}, Cint, Cint}, false),
    (LK._plld_fd, Tuple{Base.Filesystem.File}, false),
    (LK._plld_open, Tuple{String, Int, Int}, false),
    (LK._plld_remove, Tuple{String}, false),
    (LK.createOutput, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.catchSignals, Tuple{LK.PlldState{IOBuffer}}, false),
    (LK.plld_main, Tuple{LK.PlldState{IOBuffer}, Vector{String}}, false),
    # TOOLS2 — mkvmi.c's string and file helpers (src/mkvmi.jl; C strings as NUL-terminated byte vectors, no term type)
    (LK.add_synopsis!, Tuple{LK.mkvmi_synopsis, Vector{UInt8}, Int, Int}, false),
    (LK.skip_ws, Tuple{Vector{UInt8}, Union{Nothing, Int}}, false),
    (LK.skip_id, Tuple{Vector{UInt8}, Union{Nothing, Int}, Bool}, false),
    (LK.skip_flags, Tuple{Vector{UInt8}, Union{Nothing, Int}}, false),
    (LK.skip_over, Tuple{Vector{UInt8}, Union{Nothing, Int}, UInt8}, false),
    (LK.my_strndup, Tuple{Vector{UInt8}, Int, Int}, false),
    (LK.mystrlwr, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK.mkvmi_cmp_file, Tuple{String, String}, false),
    (LK._strncpy!, Tuple{Vector{UInt8}, Int, Vector{UInt8}, Int, Int}, false),
    (LK._c_tolower, Tuple{UInt8}, false),
    (LK._fopen_r, Tuple{String}, false),
    (LK._fgets, Tuple{IOStream, Int}, false),
    (LK._c_streq, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    # PLAT14 — mkvmi.c's table reader, header writer, update_file and main (src/mkvmi.jl; err and exit_fn are the defaults)
    (
        LK.load_vmis,
        Tuple{LK.mkvmi_state, String, typeof(LK._mkvmi_err), typeof(LK._mkvmi_exit)},
        false
    ),
    (
        LK.mkvmi_update_file,
        Tuple{LK.mkvmi_state, String, String, typeof(LK._mkvmi_err)},
        false
    ),
    (LK.emit_vmi_hdr, Tuple{LK.mkvmi_state, String, typeof(LK._mkvmi_err)}, false),
    (
        LK.mkvmi_main,
        Tuple{Vector{String}, typeof(LK._mkvmi_err), typeof(LK._mkvmi_exit)},
        false
    ),
    (LK.mkvmi_main, Tuple{Vector{String}}, false),
    (LK._cs_text, Tuple{Vector{UInt8}}, false),
    (LK._c_has_prefix, Tuple{Vector{UInt8}, String}, false),
    (LK._c_remove, Tuple{String}, false),
    (LK._c_rename, Tuple{String, String}, false),
    (LK._snprintf_trunc, Tuple{String, Int}, false),
    (LK._mkvmi_err, Tuple{String}, false),
    (LK._mkvmi_exit, Tuple{Int}, false),
    # PLAT14 — defatom.c's update_file and main (src/defatom-main.jl; the comparison is defatom.c's cmp_file here)
    (
        LK.defatom_update_file,
        Tuple{Bool, String, String, typeof(LK.cmp_file), typeof(LK._mkvmi_err)},
        false
    ),
    (
        LK.defatom_main,
        Tuple{Vector{String}, typeof(LK._mkvmi_err), typeof(LK.cmp_file)},
        false
    ),
    (LK.defatom_main, Tuple{Vector{String}}, false),
    (LK._c_isspace, Tuple{UInt8}, false),
    (LK._sscanf_word, Tuple{Vector{UInt8}, Int}, false),
    (LK._sscanf_atom, Tuple{Vector{UInt8}}, false),
    (LK._sscanf_functor, Tuple{Vector{UInt8}}, false),
    (LK._ljust12, Tuple{String}, false),
    # the built-ins' dispatch trees, built when src/pl-ext.jl loads
    (LK._foreign_tree, Tuple{Symbol, Int, Int, typeof(LK._va_leaf)}, false),
    (LK._foreign_tree, Tuple{Symbol, Int, Int, typeof(LK._det_leaf)}, false),
    (LK._va_leaf, Tuple{Int}, false), (LK._det_leaf, Tuple{Int}, false),
    (LK._foreign_tree, Tuple{Symbol, Int, Int, typeof(LK._ndet_leaf)}, false),     # NF4
    (LK._ndet_leaf, Tuple{Int}, false), (LK._frg_ndet, Tuple{Int}, false),
    # the atom table (L1b stage A: src/pl-atom.jl; pl-data.h's indexAtom/atomValue, pl-inline.h's
    # fetchAtomArray, pl-ressymbol.c's initReservedSymbols, pl-fli.c's lookupUCSAtom, pl-text.c)
    (LK.atoms_t, Tuple{}, false),
    (LK._blob_registration, Tuple{LK.atoms_t, LK.PL_blob_t}, false),
    (LK.PL_register_blob_type, Tuple{LK.atoms_t, LK.PL_blob_t}, false),
    (LK.PL_register_blob_type, Tuple{LK.atoms_t, LK.PL_blob_t, UInt64}, false),
    (LK._add_blob_registration, Tuple{LK.atoms_t, LK.PL_blob_t, UInt64}, false),
    (LK.blob_registration, Tuple{LK.PL_blob_t, Int, Int, UInt64}, false),   # ATOM-API
    (LK.PL_find_blob_type, Tuple{LK.atoms_t, String}, false),               # ATOM-API (pl-atom.c:624)
    (LK.add_type_live, Tuple{LK.blob_registration, LK.atom}, false),        # ATOM-API (pl-atom.c:258)
    (LK.global_atom, Tuple{LK.atoms_t, LK.atom}, false),                    # ATOM-API ($complete_atom/3)
    (LK.sub_size, Tuple{LK.blob_registration, Val{:space}, Int}, false),    # CLBATOM, a field of the registration since S13T2B
    (LK.sub_size, Tuple{LK.blob_registration, Val{:unregistered}, Int}, false),    # S13T2B
    (LK.del_type_units, Tuple{LK.blob_registration, LK.atom}, false),       # CLBATOM
    (LK.del_type_live, Tuple{LK.blob_registration, LK.atom}, false),        # LEFTROWS10
    (LK.add_type_units, Tuple{LK.blob_registration, LK.atom}, false),       # LEFTROWS10
    (LK.bump_atom_references, Tuple{LK.atoms_t, LK.atom, UInt32}, false),   # LEFTROWS10
    (LK.register_atom, Tuple{LK.atoms_t, LK.atom}, false),                  # LEFTROWS10
    (LK.PL_blob_gc_released, Tuple{LK.blob_registration, LK.atom}, false),  # CLBATOM
    (LK.considerAGCType, Tuple{LK.atoms_t, LK.blob_registration}, false),   # CLBATOM
    (LK.extendAtom, Tuple{LK.atoms_t, Vector{UInt8}}, false),               # ATOM-API ($complete_atom/3)
    (LK.compareMatch, Tuple{LK.atom, LK.atom}, false),                      # LEFTROWS10
    (LK._strcmp_key, Tuple{LK.atom}, false),                                # LEFTROWS10
    (LK.ATOM_REF_COUNT, Tuple{UInt32}, true),                               # ATOM-API
    (LK.initDBRef!, Tuple{LK.atoms_t}, false),                          # R2 D1 (pl-dbref.c)
    (LK._clref_bytes, Tuple{Int}, false),
    (LK.allocateAtomBlock, Tuple{LK.atoms_t, Int}, false),
    (LK.atom_array, Tuple{}, false),                                        # S13T3C
    (Base.deepcopy_internal, Tuple{LK.atom_array, IdDict{Any, Any}}, false),    # S13T3C; allow-any: deepcopy's own stack-dict type
    (LK.reserveAtom, Tuple{LK.atoms_t}, false),
    (LK.claimAtomSlot, Tuple{LK.atoms_t, Int}, false),                      # LEFTROWS10
    (LK.reserveAtomSlots, Tuple{LK.atoms_t, Int}, false),                   # ATOMGAP1
    (LK.reserveAtomSlots, Tuple{LK.atoms_t, Int, Vector{Int}}, false),      # S13RESATOM
    (LK.atoms_reserved, Tuple{}, false),                                    # S13RESATOM
    (LK.unregister_atom, Tuple{LK.atoms_t, LK.atom}, false),                # ATOMGAP1
    (LK._unregister_oops, Tuple{LK.atom, Bool, Nothing}, false),            # ATOMGAP1, S13DIVATOM1
    (LK.PL_unregister_blob_type, Tuple{LK.atoms_t, LK.PL_blob_t}, false),   # ATOMGAP1
    (LK.same_name, Tuple{LK.atom, Vector{UInt8}, Int, LK.PL_blob_t}, false),
    (LK.lookupBlob, Tuple{LK.atoms_t, Vector{UInt8}, Int, LK.PL_blob_t}, false),
    (LK.lookupBlob, Tuple{LK.atoms_t, Vector{UInt8}, Int, LK.PL_blob_t, Nothing}, false),
    (LK.lookupAtom, Tuple{LK.atoms_t, Vector{UInt8}}, false),
    (LK.lookupAtom, Tuple{LK.atoms_t, Vector{UInt8}, Int}, false),
    (LK.rehashAtoms, Tuple{LK.atoms_t}, false),
    (LK._rehash_atoms_locked, Tuple{LK.atoms_t}, false),                    # S13T3A
    (LK.atom_table, Tuple{Int}, false),                                     # S13T3A
    (LK.atom_table, Tuple{Int, LK.atom_table}, false),                      # S13T3B
    (LK.acquire_atom_table, Tuple{LK.atoms_t, Nothing}, false),             # S13T3B
    (LK.release_atom_table, Tuple{LK.atoms_t, Nothing}, false),             # S13T3B
    (LK.acquire_atom_bucket, Tuple{Nothing, LK.atom_table, Int}, false),    # S13T3B
    (LK.release_atom_bucket, Tuple{Nothing}, false),                        # S13T3B
    (LK._bucket_word, Tuple{LK.atom_table, Int}, false),                    # S13T3B
    (
        LK._call_acquire,
        Tuple{typeof(tuple), Vector{UInt8}, UInt64, LK.atoms_t, Nothing, Bool},
        false
    ),    # S13T3B
    (Base.deepcopy_internal, Tuple{LK.atom_table, IdDict{Any, Any}}, false),    # S13T3A; allow-any: deepcopy's own stack-dict type
    (LK.registerBuiltinAtoms, Tuple{LK.atoms_t}, false),
    (LK.registerBuiltinAtoms, Tuple{LK.atoms_t, Bool}, false),      # S13TRAD2
    (LK.lockAtoms, Tuple{LK.atoms_t}, true),
    (LK.is_volatile_atom, Tuple{LK.atoms_t, UInt64}, true),            # CLAATOM
    (LK.atom_space, Tuple{LK.atoms_t}, false),
    (LK.compare_unavailable, Tuple{LK.atoms_t, UInt64, UInt64}, false),
    (LK.markAtom, Tuple{LK.atoms_t, UInt64}, false),
    (LK.unmarkAtoms, Tuple{LK.atoms_t}, false),
    (LK.maybe_free_atom_tables, Tuple{LK.atoms_t}, true),
    (
        LK.invalidateAtom,
        Tuple{LK.atoms_t, LK.atom, UInt32, Vector{LK.atom}, Nothing, Nothing},
        false
    ),
    (LK._ask_agc_hook, Tuple{LK.atom, typeof(iszero)}, false),      # S13T3A: any `Bool` function of a word
    (LK.destroyAtom, Tuple{LK.atoms_t, LK.atom}, false),
    (LK.destroyAtom, Tuple{LK.atoms_t, LK.atom, Vector{UInt64}}, false),    # S13T3B
    (LK.collectAtoms, Tuple{LK.atoms_t, Vector{LK.atom}, Nothing, Nothing}, false),
    (LK.collectAtoms, Tuple{LK.atoms_t, Vector{LK.atom}, Nothing, Nothing, Nothing}, false),    # S13AGM3
    (LK.is_freed_atom, Tuple{LK.atom}, true),                               # S13AGM4
    (LK.check_freed_atom, Tuple{LK.atom}, false),                           # S13AGM4
    (LK._freed_atom_name, Tuple{LK.atom}, false),                           # S13AGM4
    (LK._freed_atom_error, Tuple{LK.atom}, false),                          # S13AGM4
    (LK.PL_agc_hook, Tuple{LK.atoms_t, Ptr{Cvoid}}, false),
    (LK._agc_may_free, Tuple{LK.atoms_t, UInt64}, false),                  # S13G1A
    (LK.findAtomSelf, Tuple{LK.atoms_t, LK.atom}, false),
    (LK.checkAtoms_src, Tuple{LK.atoms_t, IOBuffer, String, Int}, false),
    (
        LK.checkAtoms_src,
        Tuple{LK.atoms_t, IOBuffer, String, Int, LK.PL_local_data{LK.DefaultTerm}},
        false
    ),
    (LK.resetListAtoms, Tuple{LK.atoms_t}, false),
    (LK.write_unavailable, Tuple{LK.atoms_t, LK.IOSTREAM, UInt64, Int}, false),   # ATOM3 (pl-atom.c)
    (LK._atom_from_utf8, Tuple{LK.atoms_t, Vector{UInt8}}, false),
    (LK.deadBlobType, Tuple{LK.atoms_t, UInt64}, false),
    (LK._atom_word_string, Tuple{LK.atoms_t, UInt64}, false),
    (LK.blob_address, Tuple{Vector{UInt8}, Int}, false),
    (LK.newDeadBlob, Tuple{LK.atoms_t, UInt64, Vector{UInt8}, Int, Bool, Nothing}, false),
    (LK.tracking, Tuple{LK.atom, Vector{UInt8}}, false),
    (LK.AGC_wanted, Tuple{LK.atoms_t}, false),
    (LK.considerAGC, Tuple{LK.atoms_t}, false),
    (LK.dbgAtomName, Tuple{LK.atom, typeof(_manifest_blob_write)}, false),
    (LK.cleanupAtoms, Tuple{LK.atoms_t, Nothing, Nothing}, false),
    (LK.builtin_atom, Tuple{String}, false),
    (LK.do_init_atoms!, Tuple{LK.atoms_t}, false),
    (LK.do_init_atoms!, Tuple{LK.atoms_t, Bool}, false),      # S13TRAD2
    (LK.exitAtoms, Tuple{typeof(identity), Int, Int, Int}, false),            # ATOMB
    (LK.indexAtom, Tuple{UInt64}, true),
    (LK.atomValue, Tuple{LK.atoms_t, UInt64}, true),
    (LK.fetchAtomArray, Tuple{LK.atoms_t, Int}, true),
    (LK.ATOM_IS_FREE, Tuple{UInt32}, true), (LK.ATOM_IS_RESERVED, Tuple{UInt32}, true),
    (LK.ATOM_IS_VALID, Tuple{UInt32}, true),
    (LK.ATOM_IS_MARKED, Tuple{UInt32}, true),
    (LK.initReservedSymbols!, Tuple{LK.atoms_t}, false),
    (LK.initReservedSymbols!, Tuple{LK.atoms_t, Bool}, false),      # S13TRAD2
    (LK._PL_atoms, Tuple{}, false),
    (LK.new_reserved_symbol, Tuple{LK.atoms_t, Int, Vector{UInt8}}, false),
    (LK.textToReservedSymbol, Tuple{LK.atoms_t, LK.PL_chars_t}, false),
    (LK.lookupUCSAtom, Tuple{LK.atoms_t, Vector{UInt32}}, false),
    (LK.lookupUCSAtom, Tuple{LK.atoms_t, Vector{UInt32}, Int}, false),
    (LK.compareUCSAtom, Tuple{LK.atoms_t, UInt64, UInt64}, false),          # FLI7
    (LK.PL_blob_data, Tuple{LK.atoms_t, UInt64}, false),                    # FLI7
    (LK.PL_canonicalise_text, Tuple{LK.PL_chars_t}, false),
    (LK.PL_promote_text, Tuple{LK.PL_chars_t}, false),
    (LK.PL_demote_text, Tuple{LK.PL_chars_t}, false),
    (LK.textToAtom, Tuple{LK.atoms_t, LK.PL_chars_t}, false),
    (LK.is_identifier_text, Tuple{LK.PL_chars_t}, false),               # CLAATOM
    (LK.atom_generator_create_key, Tuple{}, false),                      # pl-atom.c (a pthread key)
    (LK.atom_generator_getspecific, Tuple{LK.atom_generator_key}, false),
    (LK.atom_generator_setspecific!, Tuple{LK.atom_generator_key, Int}, false),
    # the functor table (L1b stage B: src/pl-funct.jl; pl-data.h's indexFunctor/valueFunctor/
    # arityFunctor/isAtomFunctor/nameFunctor, pl-inline.h's fetchFunctorArray, os/pl-table.h's
    # pointerHashValue)
    (LK.functors_t, Tuple{}, false),
    (LK.functors_t, Tuple{LK.atoms_t}, false),    # S13AGCR1
    (LK.FUNCTOR_IS_VALID, Tuple{UInt32}, true),
    (LK.pointerHashValue, Tuple{UInt64, Int}, true),
    (LK.allocateFunctorBlock, Tuple{LK.functors_t, Int}, false),
    (LK.registerFunctor, Tuple{LK.functors_t, LK.functorDef}, false),
    (LK.lookupFunctorDef, Tuple{LK.functors_t, UInt64, Int}, false),
    (LK.rehashFunctors, Tuple{LK.functors_t}, false),
    (LK.isCurrentFunctor, Tuple{LK.functors_t, UInt64, Int}, false),
    (LK.allocFunctorTable, Tuple{LK.functors_t}, false),
    (LK.registerBuiltinFunctors, Tuple{LK.functors_t}, false),
    (LK.builtin_functor, Tuple{String, Int}, false),
    (LK.registerControlFunctors!, Tuple{LK.functors_t}, false),
    (LK.registerArithFunctors!, Tuple{LK.functors_t}, false),
    (LK.initFunctors!, Tuple{LK.functors_t}, false),
    (LK.functor_space, Tuple{LK.functors_t}, false),
    (LK.maybe_free_functor_tables, Tuple{LK.functors_t}, false),    # MISC1
    (LK.cleanupFunctors, Tuple{LK.functors_t}, false),              # MISC1
    (LK.indexFunctor, Tuple{UInt64}, true),
    (LK.valueFunctor, Tuple{LK.functors_t, UInt64}, true),
    (LK._arityFunc_, Tuple{UInt64}, true),
    (LK.arityFunctor, Tuple{LK.functors_t, UInt64}, true),
    (LK.isAtomFunctor, Tuple{LK.functors_t, UInt64}, true),
    (LK.nameFunctor, Tuple{LK.functors_t, UInt64}, true),
    (LK.fetchFunctorArray, Tuple{LK.functors_t, Int}, true),
    # the words of the stacks (L1b stage C1: pl-data.h, pl-inline.h's consPtr/valPtr, pl-gmp.h's
    # size words) — pure bit operations: none allocates
    (LK._slot_word_error, Tuple{UInt64}, false),  # (builds its error: the slot words' bad case)
    (LK._cell_word_error, Tuple{Int, UInt64}, false),         # (… a cell's word of no known kind: AV1)
    (LK.tag, Tuple{UInt64}, true),
    (LK.storage, Tuple{UInt64}, true),
    (LK.valInt, Tuple{UInt64}, true),
    (LK.valUInt, Tuple{UInt64}, true),
    (LK.EXBIT, Tuple{UInt64}, true),
    (LK.isIndirect, Tuple{UInt64}, true),
    (LK.isVar, Tuple{UInt64}, true),
    # the cell agenda of do_unify_cells (L1c-4): the push may grow its stack
    (LK.initCellAgendaLR!, Tuple{LK.cell_agendaLR, Int, Int, Int, Int}, true),
    (LK.clearCellAgendaLR!, Tuple{LK.cell_agendaLR}, true),
    (LK.nextCellAgendaLR!, Tuple{LK.cell_agendaLR}, true),
    (LK.initCellAgendaLR0!, Tuple{LK.cell_agendaLR}, true),      # SMALL4 (pl-termwalk.c initTermAgendaLR0)
    # SMALL4: the LRS agenda (pl-termwalk.c, AC_TERM_WALK_LRS): the push may grow its stack
    (LK.initCellAgendaLRS, Tuple{Int, Int, Int, typeof(identity), Int}, false),
    (
        LK.pushWorkCellAgendaLRS!,
        Tuple{LK.cell_agendaLRS{Int, typeof(identity)}, Int, Int, Int, Int},
        false
    ),
    # =@= on cells' agenda (L1d step 8a): no term type
    (LK.vt_push_args!, Tuple{LK.vt_pairs, Int, Int, Int}, false),
    (LK.vt_next_arg!, Tuple{LK.vt_pairs}, false),
    (LK._vt_loc, Tuple{Int, Int}, true),
    (LK._vt_kind, Tuple{LK.PL_local_data{LK.DefaultTerm}, UInt8, Int}, true),
    (LK.pushWorkCellAgendaLR!, Tuple{LK.cell_agendaLR, Int, Int, Int, Int}, false),
    (LK.initCellAgendaLRD!, Tuple{LK.cell_agendaLRD, Int, Int, Int, Int}, true),       # PRIMS-B2: copy_term's depth agenda
    (LK.initCellAgendaLRD0!, Tuple{LK.cell_agendaLRD}, true),
    (LK.clearCellAgendaLRD!, Tuple{LK.cell_agendaLRD}, true),
    (LK.nextCellAgendaLRD!, Tuple{LK.cell_agendaLRD}, true),
    (LK.pushWorkCellAgendaLRD!, Tuple{LK.cell_agendaLRD, Int, Int, Int, Int}, false),
    # the one-sided cell agenda of the walks (L1d step 5): the push may grow its stack
    (LK.initCellAgenda!, Tuple{LK.cell_agenda, Int, Int}, true),
    # L1f f1a — reading a record's code (src/pl-rec.jl)
    (LK.fetchSizeInt, Tuple{Vector{UInt8}, LK.copy_info}, true),
    (LK.fetchInt64, Tuple{Vector{UInt8}, LK.copy_info}, true),
    (LK.fetchWord, Tuple{Vector{UInt8}, LK.copy_info}, true),
    # REC2 — the byte code's helpers that name no term type (src/pl-rec.jl)
    (LK.addUintBuffer, Tuple{Vector{UInt8}, UInt}, false),
    (LK.init_copy_vars, Tuple{LK.copy_info, Int}, false),
    (LK.free_copy_vars, Tuple{LK.copy_info}, false),
    (LK.fetchFloat, Tuple{Vector{UInt8}, LK.copy_info}, true),
    (LK.fetchExtFloat, Tuple{Vector{UInt8}, LK.copy_info}, true),
    (LK.fetchChars, Tuple{Vector{UInt8}, LK.copy_info, Int, Vector{UInt8}}, false),
    (LK.skipAtom, Tuple{Vector{UInt8}, LK.copy_info}, true),
    (LK.skipSizeInt, Tuple{Vector{UInt8}, LK.copy_info}, true),    # REC1
    (LK.skipLong, Tuple{Vector{UInt8}, LK.copy_info}, true),       # REC1
    (LK.skipMPZOnCharp, Tuple{Vector{UInt8}, Int}, true),          # S13BZ
    (LK.skipMPQOnCharp, Tuple{Vector{UInt8}, Int}, true),          # S13BZ
    # RECB — the byte code's helpers that name no term type (src/pl-rec.jl)
    (LK.addUnalignedBuf, Tuple{Vector{UInt8}, Vector{UInt8}, Int}, false),
    (LK.fetchOpCode, Tuple{Vector{UInt8}, LK.copy_info}, false),
    (LK.is_external, Tuple{Vector{UInt8}, Int}, false),
    (LK.PL_erase_external, Tuple{Vector{UInt8}}, true),
    # RECB4 — the big numbers' byte form (src/pl-gmp.jl)
    (LK._string_cell_bytes, Tuple{String}, false),
    (LK._string_from_cell_bytes, Tuple{Vector{UInt8}}, false),
    (LK.REC_COMPAT, Tuple{Int}, false),
    (LK.add_mpz_size_buffer, Tuple{Vector{UInt8}, Bool, Int}, false),
    (LK._mpz_magnitude_bytes, Tuple{BigInt}, false),
    (LK.add_mpz_bits_buffer, Tuple{Vector{UInt8}, Vector{UInt8}}, false),
    (LK.addMPZToBuffer, Tuple{Vector{UInt8}, BigInt}, false),
    (LK.addMPQToBuffer, Tuple{Vector{UInt8}, Rational{BigInt}}, false),
    (LK.load_mpz_size, Tuple{Vector{UInt8}, Int}, false),
    (LK.load_abs_mpz_size, Tuple{Vector{UInt8}, Int}, false),
    (LK.load_mpz_bits, Tuple{Vector{UInt8}, Int, Int, Bool}, false),
    (LK.loadMPZFromCharp, Tuple{Vector{UInt8}, Int}, false),
    (LK.loadMPQFromCharp, Tuple{Vector{UInt8}, Int}, false),
    (LK.clearCellAgenda!, Tuple{LK.cell_agenda}, true),
    (LK.nextCellAgendaNoDeRef!, Tuple{LK.cell_agenda}, true),
    (LK.pushWorkCellAgenda!, Tuple{LK.cell_agenda, Int, Int}, false),
    (LK.isAtomW, Tuple{UInt64}, true),
    (LK.isRationalW, Tuple{UInt64}, true),
    (LK.isFloatW, Tuple{UInt64}, true),
    (LK.isStringW, Tuple{UInt64}, true),
    (LK.isTermW, Tuple{UInt64}, true),
    (LK.isTaggedIntW, Tuple{UInt64}, true),
    (LK._is_vword, Tuple{UInt64}, true),                            # L1e e1: a value-table word
    (LK._is_side_word, Tuple{UInt64}, true),                        # f3-1: a slot's side value as a value
    (LK._side_word, Tuple{Int}, true),
    (LK.isConst, Tuple{UInt64}, true),
    (LK.isRef, Tuple{UInt64}, true),
    (LK.isAttVar, Tuple{UInt64}, true),
    (LK.needsRef, Tuple{UInt64}, true),
    (LK.wsizeofInd, Tuple{UInt64}, true),
    (LK.padHdr, Tuple{UInt64}, true),
    (LK.mpz_stack_size, Tuple{UInt64}, true),
    (LK.hasTag, Tuple{UInt64, UInt64}, true), (LK.indKind, Tuple{UInt64}, true),         # TAG1 C1: the variant bit (bb4ccf71)
    (LK.isPtrInt, Tuple{UInt64}, true), (LK.consPtrInt, Tuple{Int64}, true),            # 0bf03c7f
    (LK.isMarkedOrIndHdr, Tuple{UInt64}, true), (LK.nonFunctorKey, Tuple{UInt64}, true),
    (LK.valPtr, Tuple{UInt64}, true),
    (LK.unRef, Tuple{UInt64}, true),
    (LK.consInt, Tuple{Int64}, true), (LK.consUInt, Tuple{UInt64}, true),
    (LK.consPtr, Tuple{Int, UInt64}, true), (LK.makeRefG, Tuple{Int}, true),
    (LK.makeRefLok, Tuple{Int}, true), (LK.mkIndHdr, Tuple{Int, UInt64}, true),
    (LK.mkPadHdr, Tuple{Int}, true), (LK.mkBlobHdr, Tuple{Int, Int, UInt64}, true),
    (LK.mpz_size_stack, Tuple{Int32}, true),
    (LK.AtomNotRepresentableError, Tuple{Vector{UInt32}}, false),
    (LK.tagTrailPtr, Tuple{Int}, true), (LK.isTrailVal, Tuple{UInt64}, true),
    (LK.trailValP, Tuple{UInt64}, true), (LK._trail_addr, Tuple{Int, Int}, true),
    (LK._trail_loc_addr, Tuple{Int}, true), (LK._loc_before, Tuple{Int, Int}, true),   # S13LV1
    (LK._trail_loc, Tuple{UInt64}, true),   # S13LV3
    (LK._trail_stack, Tuple{UInt64}, true), (LK._trail_pos, Tuple{UInt64}, true),
    # BOOTPRED — the enum of src/pl-dict.jl (pl-dict.h _PL_dict_status_t)
    (Base.Enums._enum_hash, Tuple{LK._PL_dict_status_t, UInt64}, false),
    # T2: the string predicates (src/pl-string.jl), the term-type-independent helpers and the table
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_strings)}, false),
    (LK._sub_state, Tuple{Int, Int, Int}, true), (LK._sub_state_type, Tuple{Int}, true),
    (LK._sub_state_n1, Tuple{Int}, true), (LK._sub_state_n2, Tuple{Int}, true),
    (LK.text_code_at, Tuple{LK.PL_chars_t, Int}, false),
    (LK.text_chr, Tuple{LK.PL_chars_t, Int}, false),
    (LK.unit_length, Tuple{LK.IOENC}, false), (LK.encoding_name, Tuple{LK.IOENC}, false),
    (LK.IS_UTF16_LEAD, Tuple{Int}, false), (LK.IS_UTF16_TRAIL, Tuple{Int}, false),
    (LK.utf16_decode, Tuple{Int, Int}, false),
    (LK.utf16_encode, Tuple{Int}, false), (LK.utf16_to_text, Tuple{LK.PL_chars_t}, false),
    (LK.backSkipPadding, Tuple{Vector{UInt8}, Int, LK.PL_chars_t}, false),
    # BOOTPRED3: the registration tables of src/pl-error.jl, src/pl-event.jl and src/pl-termhash.jl
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_error)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_event)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_termhash)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_bisim)}, false),
    # TAB1-min: the registration tables of src/pl-tabling.jl and src/pl-wrap.jl, and the term-type-independent helpers
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_tabling)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_wrap)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_alloc)}, false),   # Q10
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_setup)}, false),   # Q10
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_coverage)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_profile)}, false),
    (LK._extension_sigs, Tuple{typeof(LK.PL_predicates_from_zip)}, false),
    (LK.table_props, Tuple{}, false),
    (LK.clear_table_props!, Tuple{LK.table_props}, false),
    # TAB1 TB5: the sort of the taken table values (src/pl-tabling.jl); it names no term type
    (LK.sort_table_values!, Tuple{Vector{UInt64}}, false),
    # TAB1 W2: pl-tabling.c take_table_value, the `trie_empty_take` callback of `empty_variant_table`; it names no term type
    (LK.take_table_value!, Tuple{Vector{UInt64}, UInt64}, false),
    # SEGGAP1: pl-segstack.c and pl-segstack.h (src/pl-segstack.jl), the chunked stack as a model of memory; no function names a term type
    (LK.CHUNK_DATA, Tuple{LK.segchunk}, false),
    (LK.segStackHasData, Tuple{LK.segstack}, false),
    (LK.segStackHasSpace, Tuple{LK.segstack, Int}, false),
    (LK._chunk_nalloc, Tuple{Int}, false),
    (LK.next_chunk_size, Tuple{Int, Int}, true),
    (LK._next_chunk_size, Tuple{LK.segstack}, false),
    (LK._new_chunk!, Tuple{LK.segstack, Int, Bool}, false),
    (LK._seg_chunk_of, Tuple{LK.segstack, Int}, false),
    (LK._seg_write!, Tuple{LK.segstack, Int, Vector{UInt8}, Int}, false),
    (LK.segstack_read, Tuple{LK.segstack, Int, Int}, false),
    (LK.pushSegStack_, Tuple{LK.segstack, Nothing}, false),
    (LK.pushSegStack_, Tuple{LK.segstack, Vector{UInt8}}, false),
    (LK.pushRecordSegStack, Tuple{LK.segstack, Int}, false),
    (LK.popSegStack_, Tuple{LK.segstack, Nothing}, false),
    (LK.popSegStack_, Tuple{LK.segstack, Vector{UInt8}}, false),
    (LK.topOfSegStack, Tuple{LK.segstack}, false),
    (LK.popTopOfSegStack_, Tuple{LK.segstack}, false),
    (LK.scan_chunk, Tuple{LK.segstack, Int, Int, typeof(identity)}, false),
    (LK.scanSegStack, Tuple{LK.segstack, typeof(identity)}, false),
    (LK.free_segstack_chunks, Tuple{Nothing}, false),
    (LK.free_segstack_chunks, Tuple{LK.segchunk}, false),
    (LK.clearSegStack_, Tuple{LK.segstack}, false),
    (LK.initSegStack, Tuple{Int, Int}, false),
    (LK.emptySegStack, Tuple{LK.segstack}, false),
    (LK.popSegStack, Tuple{LK.segstack, Vector{UInt8}}, false),
    (LK.pushSegStack, Tuple{LK.segstack, Vector{UInt8}}, false),
    (LK.clearSegStack, Tuple{LK.segstack}, false),
    (LK.discardSegStack, Tuple{LK.segstack}, false),
    (LK.topsOfSegStack, Tuple{LK.segstack, Int}, false),
    (LK.quickPopTopOfSegStack, Tuple{LK.segstack}, false),
    (LK.popTopOfSegStack, Tuple{LK.segstack}, false),
    # TAB1 TB0: pl-allocpool.c (src/pl-allocpool.jl) and the sentinel tests of pl-tabling.c (src/pl-tabling.jl); they name no term type
    (LK.new_alloc_pool, Tuple{String, Int}, false),
    (LK.free_alloc_pool, Tuple{LK.alloc_pool}, false),
    (LK.free_to_pool, Tuple{LK.alloc_pool, Int}, false),
    (LK.pool_add!, Tuple{LK.alloc_pool, Int}, false),
    (LK.pool_charge!, Tuple{LK.alloc_pool, Int}, false),
    (LK.free_to_pool, Tuple{Nothing, Int}, false),
    # ALLOC1: pl-alloc.c leaf functions that name no term type (src/pl-alloc.jl)
    (LK.PL_linger, Tuple{Int}, false),
    (LK.heapUsed, Tuple{}, true),
    (LK.initAlloc, Tuple{}, true),
    (LK.initTCMalloc, Tuple{}, true),
    # ALLOC1 (size arithmetic of the mapped regions): pl-alloc.c pgsize, roundpgsize, tmp_nalloc, tmp_nrealloc, stack_nalloc, stack_nrealloc
    (LK.pgsize, Tuple{}, true),
    (LK.roundpgsize, Tuple{Int}, true),
    (LK.tmp_nalloc, Tuple{Int}, true),
    # AllocCheck takes concrete argument types only: one row per member of the `Union`
    (LK.tmp_nrealloc, Tuple{Nothing, Int}, true),
    (LK.tmp_nrealloc, Tuple{Bool, Int}, true),
    (LK.stack_nalloc, Tuple{Int}, true),
    (LK.stack_nrealloc, Tuple{Nothing, Int}, true),
    (LK.stack_nrealloc, Tuple{Bool, Int}, true),
    # BUF1 (pl-buffer.c, pl-buffer.h inlines, pl-segstack.c next_chunk_size): the buffer, the string stack, the discardable buffer
    (LK.newBuffer, Tuple{Int}, false),
    (LK.newNullBuffer, Tuple{Int}, false),
    (LK.isStaticBuffer, Tuple{LK.Buffer}, true),
    (LK.isNullBuffer, Tuple{LK.Buffer}, true),
    (LK.initBuffer!, Tuple{LK.Buffer}, false),
    (LK.discardBuffer!, Tuple{LK.Buffer}, false),
    (LK.emptyBuffer!, Tuple{LK.Buffer, Int}, false),
    (LK.growBuffer!, Tuple{LK.Buffer, Int}, false),
    (LK.addMultipleBuffer!, Tuple{LK.Buffer, Vector{UInt8}}, false),
    (LK.newStringBuffer, Tuple{}, false),
    (LK.newStringStack, Tuple{}, false),
    (LK._string_stack_entry, Tuple{LK.string_stack, Int}, false),
    (LK.newFliBuffers, Tuple{}, false),
    (LK.discardStringStack, Tuple{LK.string_stack}, false),
    (LK.allocNewStringBuffer, Tuple{LK.string_stack}, false),
    (LK.allocStringBuffer, Tuple{LK.string_stack}, false),
    (LK.currentBuffer, Tuple{LK.string_stack}, false),
    (LK.popStringBuffer, Tuple{LK.string_stack}, false),
    (LK.unfindBuffer, Tuple{LK.fli_buffers, LK.Buffer, Int}, false),
    (LK.PL_mark_string_buffers, Tuple{LK.fli_buffers}, true),
    (LK.PL_release_string_buffers_from_mark, Tuple{LK.fli_buffers, Int}, false),
    (LK.release_string_buffers_from_frame, Tuple{LK.fli_buffers, Int}, false),
    (LK.sindex_next, Tuple{LK.sindex_table, Int}, false),   # TAB1 TB2: names no term type
    (LK.WL_IS_SPECIAL, Tuple{Int}, true),
    (LK.WL_IS_WORKLIST, Tuple{Int}, true),
    (LK.DL_IS_DELAY_LIST, Tuple{Int}, true),
    # TAB1 TB4: the delay infos and delay sets of pl-tabling.c (src/pl-tabling.jl); the answer is (serial, node id), `answer_ref` its key
    (LK.DL_IS_DELAY_LIST, Tuple{Nothing}, true),            # a Union signature is no dispatch tuple (AllocCheck: Base.isdispatchtuple(sig)):
    (LK.DL_IS_DELAY_LIST, Tuple{LK.delay_info}, true),      # one entry per member, as ISDEADCI above
    (LK.answer_ref, Tuple{Int, Int}, true),
    (LK.answer_ref_trie, Tuple{Int}, true),
    (LK.answer_ref_node, Tuple{Int}, true),
    (LK.REC_DELAY, Tuple{Int}, true),
    (LK.UNREC_DELAY, Tuple{Int}, true),
    (LK.IS_REC_DELAY, Tuple{Int}, true),
    (LK.delete_answer, Tuple{Vector{LK.delay}, Int, Int}, false),
    (LK.create_delay_set, Tuple{Union{Nothing, LK.delay_info}}, false),
    (LK.add_to_delay_set, Tuple{LK.delay_info, LK.delay_set, Int, Int}, false),
    (LK.equal_delay, Tuple{LK.delay, LK.delay}, false),
    (LK.equal_delay_set, Tuple{Vector{LK.delay}, LK.delay_set, LK.delay_set}, false),
    (LK.simplify_delay_set, Tuple{LK.delay_info, LK.delay_set}, false),
    (LK.word_to_answer, Tuple{LK.word}, false),
    (LK.delay_sets, Tuple{LK.delay_info}, false),
    (LK.get_delay_set, Tuple{LK.delay_info, LK.delay_set}, false),
    (LK.answer_delay_sets, Tuple{LK.delay_info}, false),
    (LK._closure_bytes, Tuple{Int}, false),
    (LK.initWrap!, Tuple{LK.atoms_t}, false),
    (LK.isCallWrapper, Tuple{LK.code}, false),
    (LK.skipWrapperPrefix, Tuple{Nothing, Vector{LK.code}}, false),
    (LK.skipWrapperPrefix, Tuple{Nothing, Vector{LK.code}, Int}, false),
    (LK.unregisterWrappedSupervisor, Tuple{Nothing, Vector{LK.code}}, false),
    # TR1 A2a: the trie functions that take blocks, nodes and integers (src/pl-trie.jl); no term type
    # TR1: the agenda of pl-termwalk.c with the pop count of the trie lookup (src/pl-termwalk.jl); allocation-free is not claimed
    (LK.initCellAgenda_P, Tuple{Int, Int}, false),
    (LK.clearCellAgenda_P!, Tuple{LK.cell_agenda_P}, false),
    (LK.nextCellAgenda_P!, Tuple{LK.cell_agenda_P}, false),
    (LK.pushWorkCellAgenda_P!, Tuple{LK.cell_agenda_P, Int, Int}, false),
    (LK.pushWorkCellAgenda_P0!, Tuple{LK.cell_agenda_P, Int, Int}, false),
    (LK.initTries!, Tuple{LK.atoms_t}, false),
    (LK._trie_bytes, Tuple{Int}, false),
    (LK.RESERVED_TRIE_VAL, Tuple{Int}, false),
    (LK.TRIE_KEY_POP, Tuple{Int}, false),
    (LK.IS_TRIE_KEY_POP, Tuple{UInt64}, false),
    (LK.trie_has_children, Tuple{LK.trie_node}, false),
    (LK.is_single_child, Tuple{Int}, false),
    (LK.single_child, Tuple{Int}, false),
    (LK.single_child_code, Tuple{Int}, false),
    (LK.children_block_id, Tuple{Int}, false),
    (LK.block_code, Tuple{Int}, false),
    (LK.child_hash, Tuple{UInt64, Int}, false),
    (LK.block_size, Tuple{Int, Int}, false),
    (LK.sizeof_block, Tuple{LK.trie_children_block}, false),
    (LK.block_index, Tuple{LK.trie_children_block}, false),
    (LK.trie_arena{LK.trie_node}, Tuple{}, false),                 # S13TRIECAS: the type of `trie.nodes`
    (Base.size, Tuple{LK.trie_arena{LK.trie_node}}, false),
    (Base.IndexStyle, Tuple{Type{LK.trie_arena{LK.trie_node}}}, false),
    (Base.getindex, Tuple{LK.trie_arena{LK.trie_node}, Int}, false),
    (Base.setindex!, Tuple{LK.trie_arena{LK.trie_node}, LK.trie_node, Int}, false),
    (Base.push!, Tuple{LK.trie_arena{LK.trie_node}, LK.trie_node}, false),
    (Base.resize!, Tuple{LK.trie_arena{LK.trie_node}, Int}, false),
    (Base.empty!, Tuple{LK.trie_arena{LK.trie_node}}, false),
    (LK.MEMORY_ACQUIRE, Tuple{}, true),
    (LK.MEMORY_RELEASE, Tuple{}, true),
    (LK.block_find, Tuple{LK.trie_children_block, UInt64}, false),
    (LK.init_child_iter, Tuple{Int}, false),
    (LK.update_var_mask, Tuple{LK.trie_children_block, UInt64}, false),
    (LK.index_entry, Tuple{LK.trie_children_block, Int}, false),
    (LK.block_append, Tuple{LK.trie_children_block, UInt64, Int}, false),
    (LK.block_copy, Tuple{LK.trie_children_block, LK.trie_children_block, Bool}, false),
    (LK.is_indirect_word, Tuple{UInt64}, false),                   # TR1 A2b
    (LK.isRecord, Tuple{UInt64}, false),                            # TR1 B1
    (LK.consTagged, Tuple{Int, UInt64}, false),                     # TR3 (pl-data.h consTagged; the node and attvar keys)
    (LK.consTagged, Tuple{UInt64, UInt64}, false),
    (LK.valTagged, Tuple{UInt64}, false),
    # the template database and the boot-image readers (LB4 b1)
    _manifest_gd_template(_M1)...,
    _manifest_gd_template(_M2)...,
    _manifest_gd_template(_M3)...,
    # the two stream-table copies that name no term type (listed once, not once per type: a duplicate fails the dispatch claims)
    (LK._copy_stream_free, Tuple{LK.module_blocks{Union{Nothing, LK.IOSTREAM}}}, false),   # S13REGL
    (LK._copy_stream_free, Tuple{Vector{Union{Nothing, LK.IOSTREAM}}}, false),
    (LK._copy_stream_free, Tuple{Dict{UInt64, LK.IOSTREAM}}, false),
    (LK._copy_stream_free, Tuple{LK.LDTable}, false),
    (LK.reset_gd_templates!, Tuple{}, false),
    # TOP1b: the terminal mode a stream records (pl-os.c Sttymode, Sset_ttymode); no term type
    (LK.Sttymode, Tuple{LK.IOSTREAM}, true),
    (LK.Sset_ttymode, Tuple{LK.IOSTREAM, Int}, false),
    # TOP1b E: the wrapped stream's record and its functions (pl-file.c wrappedIO, Sread_user, closeWrappedIO); no term type
    (LK.wrappedIO, Tuple{LK.LDTable, Int, Bool, UInt32}, false),
    (LK.unregisterLocalData!, Tuple{LK.LDTable, Int}, false),
    (
        LK.Sread_user,
        Tuple{Nothing, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8}, Int, Int},
        false
    ),
    (LK.closeWrappedIO, Tuple{LK.IOSTREAM, LK.wrappedIO}, false),
    (LK.Swrite_stderr, Tuple{LK.IOSTREAM, Vector{UInt8}, Int, Int}, false),    # TOP1b F
    (LK.S_read_wrapped, Tuple{LK.IOSTREAM, Vector{UInt8}, Int, Int}, false),
    (LK.S_close_wrapped, Tuple{LK.IOSTREAM}, false),
    # TOP1b: PL_dispatch's no-hook form (pl-fli.c)
    (LK.PL_dispatch, Tuple{LK.IOSTREAM, Int}, true),
    (LK._argv_traditional, Tuple{Vector{String}}, false),              # S13TRAD2
    # compileFile's leftover check (src/pl-qlf.jl) names no term type: listed once, not once per type (LB4 b2 G9)
    (LK.compileFile_leaves, Tuple{NTuple{4, Int}, Int}, false),
    (
        LK.gd_template_registry,
        Tuple{
            ReentrantLock,
            Dict{DataType, LK.PL_global_data},
            Dict{DataType, LK.PL_global_data}
        },
        false
    ),
    (
        LK.BootImagePredicate,
        Tuple{
            String,
            String,
            Int,
            Bool,
            Bool,
            Bool,
            Bool,
            Bool,
            Bool,
            Bool,
            Bool,
            Bool,
            Union{Nothing, Int}
        },
        false
    ),
    (
        LK.BootImageSourceFile,
        Tuple{
            Int,
            String,
            Symbol,
            Float64,
            Int,
            Int,
            Bool,
            Bool,
            Union{Nothing, Float64},
            Bool,
            Vector{String}
        },
        false
    ),
    # CONT1: the walker's entries that name no term type (listed once, not once per type); the four leaves only
    # read the code and write bits of a BitVector, so they are held allocation-free
    (LK.walk_state, Tuple{Int, BitVector, BitVector}, false),     # the struct's constructor
    (LK.mark_frame_var, Tuple{LK.walk_state, LK.code}, true),
    (LK.clear_frame_var, Tuple{LK.walk_state, LK.code}, true),
    (LK.clear_choice_mark, Tuple{LK.walk_state, LK.code}, true),
    (LK.mark_choice_mark, Tuple{LK.walk_state, LK.code}, true),
    # G1-3b: the mark phase's walk and drivers (src/pl-gcwalk.jl)
    _manifest_g1gc3b(_M2)...,
    # G1-6a/6b: the compaction of the collector (src/pl-gccompact.jl)
    _manifest_g1gc6a(_M2)...,
    # THR (src/pl-thread.jl, src/pl-mutex.jl): the keyword constructor of the thread attributes, the blob payloads of queues and mutexes, the state codes of message_queue_property/2 and mutex_property/2, and the call methods of the two table hooks (AllocCheck-false)
    (Core.kwcall, Tuple{NamedTuple{(), Tuple{}}, Type{LK.PL_thread_attr}}, false),
    (LK._mqref_bytes, Tuple{Int}, false), (LK._mutexref_bytes, Tuple{Int}, false),
    (LK._qpenc, Tuple{Int, Int, Int, Int}, false), (LK._qpdec, Tuple{Int}, false),
    (LK._tpenc, Tuple{Int, Int, Int, Int}, false), (LK._tpdec, Tuple{Int}, false),
    (
        LK.unalloc_mutex_symbol,
        Tuple{LK.module_blocks{Union{Nothing, LK.AbstractUserMutex}}, UInt64},
        false
    ),
    (_manifest_call_hook, Tuple{LK.QueueFreeHook{_M1}, UInt64, UInt64}, false),
    (_manifest_call_hook, Tuple{LK.QueueFreeHook{_M2}, UInt64, UInt64}, false),
    (_manifest_call_hook, Tuple{LK.QueueFreeHook{_M3}, UInt64, UInt64}, false),
    (LK._mpenc, Tuple{Int, Int, Int, Int}, false), (LK._mpdec, Tuple{Int}, false),
    (_manifest_call_hook, Tuple{LK.MutexFreeHook{_M1}, UInt64, UInt64}, false),
    (_manifest_call_hook, Tuple{LK.MutexFreeHook{_M2}, UInt64, UInt64}, false),
    (_manifest_call_hook, Tuple{LK.MutexFreeHook{_M3}, UInt64, UInt64}, false),
    # CONT1: the continuations' run side (src/pl-cont.jl, src/pl-gc.jl, src/pl-fli.jl)
    _manifest_cont(_M2)...,
    # G1-3a: the mark phase (src/pl-gcmark.jl)
    _manifest_g1gc3a(_M2)...,
    # G1-4: the trail half of the collector (src/pl-gctrail.jl)
    _manifest_g1gc4(_M2)...,
    # G1-5: the sweep phase (src/pl-gcsweep.jl)
    _manifest_g1gc5(_M2)...,
    # G1-GC G1-6c: the driver of the collector (src/pl-gcdriver.jl); reference type only, as the sibling groups (3a, 3b, 4, 5, 6a)
    _manifest_g1gc6c(_M2)...,
    # VMIPLAN3: the pl-vmi.c names without code (src/pl-vmi.jl)
    # MARK1: the no-op names of pl-gc.c (src/pl-gcdriver.jl, end of file); reference type only
    _manifest_mark1(_M2)...,
    # PRIMS1: eight names of pl-prims.c (src/pl-prims.jl); reference type only
    _manifest_prims1(_M2)...,
    # MISC1: pl-debug.c's topics and pl-pro.c's data checkers; reference type only
    _manifest_misc1(_M2)...,
    # G1-GC G1-2b: the VM-state provider (src/pl-gcdriver.jl); reference type only
    _manifest_g1gc2b(_M2)...,
    # SURGE-S8: pl-termset.c (src/pl-termset.jl), term-type independent: the AA tree of term references
    (LK.TermNode, Tuple{}, false),
    (LK.TermNodeChunk, Tuple{Nothing}, false),
    (LK.term_set, Tuple{}, false),
    (LK.keyval, Tuple{Int64}, true),
    (LK.alloc_node, Tuple{LK.term_set, Int64}, false),
    (LK.skew, Tuple{Union{Nothing, LK.TermNode}}, false),
    (LK.termset_split, Tuple{Union{Nothing, LK.TermNode}}, false),
    (LK.insert_node, Tuple{LK.term_set, Union{Nothing, LK.TermNode}, Int64}, false),
    (LK.contains_node, Tuple{Union{Nothing, LK.TermNode}, Int64}, false),
    (LK.new_term_set, Tuple{LK.term_set}, false),
    (LK.term_set_destroy, Tuple{LK.term_set}, false),
    (LK.term_set_insert, Tuple{LK.term_set, Int64}, false),
    (LK.term_set_contains, Tuple{LK.term_set, Int64}, false),
    (LK.init_agenda, Tuple{LK.vt_pairs}, false),
    # G1-GC G1-A: clearLocalVariablesFrame, setLTopInBody (src/pl-gcdriver.jl); reference type only
    _manifest_g1gca(_M2)...,
    # PLAT8 — wrap-gcc.c's main and its process-call helpers (src/wrap-gcc.jl; file names and wait statuses, no term type)
    (LK.wrapgcc_main, Tuple{Vector{String}}, false),
    (
        LK.wrapgcc_main,
        Tuple{
            Vector{String},
            typeof(LK._wrapgcc_spawn_wait),
            typeof(LK._wrapgcc_rename),
            typeof(LK._wrapgcc_kill_self),
            typeof(LK._wrapgcc_err)
        },
        false
    ),
    (LK._wrapgcc_spawn_wait, Tuple{Vector{String}}, false),
    (LK._wrapgcc_rename, Tuple{String, String}, false),
    (LK._wrapgcc_kill_self, Tuple{Int}, false),
    (LK._wrapgcc_err, Tuple{String}, false),
    (LK._wait_wifexited, Tuple{Int}, false),
    (LK._wait_wexitstatus, Tuple{Int}, false),
    (LK._wait_wifsignaled, Tuple{Int}, false),
    (LK._wait_wtermsig, Tuple{Int}, false),
    # G1-C: the safe-point test, the signal handlers, the exception points' collector calls; reference type only
    _manifest_g1c(_M2)...,
    # G1-B: the temporary-handle twins and the flagged forms, over each term type
    _manifest_g1gcb(_M1)...,
    _manifest_g1gcb(_M2)...,
    _manifest_g1gcb(_M3)...,
    # G1-GC G1-2: the safe-point hook and the flagged global-space check, over each term type
    _manifest_g1gc2(_M1)...,
    _manifest_g1gc2(_M2)...,
    _manifest_g1gc2(_M3)...,
    # WAM2: print_unhandled_exception (src/pl-wam.jl)
    _manifest_wam2(_M1)...,
    _manifest_wam2(_M2)...,
    _manifest_wam2(_M3)...,
    (LK.emptyStack, Tuple{LK.gc_stack_policy}, false),  # pl-setup.c emptyStack: no term type in its signature
    # FLI7: the pl-fli.c functions the other lanes have no marker for, over each term type
    _manifest_fli7(_M1)...,
    _manifest_fli7(_M2)...,
    _manifest_fli7(_M3)...,
    # FLI8: the PUT family and the string unifications of pl-fli.c, over each term type
    _manifest_fli8(_M1)...,
    _manifest_fli8(_M2)...,
    _manifest_fli8(_M3)...,
    # FLI9: the GET family of pl-fli.c, over each term type
    _manifest_fli9(_M1)...,
    _manifest_fli9(_M2)...,
    _manifest_fli9(_M3)...,
    # FLI10: the multi-value readers and the atom text reader of pl-fli.c, over each term type
    _manifest_fli10(_M1)...,
    _manifest_fli10(_M2)...,
    _manifest_fli10(_M3)...,
    # FLI11: the module and predicate lookups of pl-fli.c, over each term type
    _manifest_fli11(_M1)...,
    _manifest_fli11(_M2)...,
    _manifest_fli11(_M3)...,
    # FLIGAP1: the API checks, hooks, extension registration and init of pl-fli.c, over each term type
    _manifest_fligap1(_M1)...,
    _manifest_fligap1(_M2)...,
    _manifest_fligap1(_M3)...,
    _manifest_s16(_M1)...,
    _manifest_s16(_M2)...,
    _manifest_s16(_M3)...,
    # S13SSL11: the registration of the static extension ssl4pl, over each term type
    _manifest_ssl4pl_install(_M1)...,
    _manifest_ssl4pl_install(_M2)...,
    _manifest_ssl4pl_install(_M3)...,
    _manifest_ltx2htm_tex(_M1)...,
    _manifest_ltx2htm_tex(_M2)...,
    _manifest_ltx2htm_tex(_M3)...,
    _manifest_tex_parse(_M1)...,
    _manifest_tex_parse(_M2)...,
    _manifest_tex_parse(_M3)...,
    # S13PDT: packages/PDT, over each term type
    _manifest_pdt_console(_M1)...,
    _manifest_pdt_console(_M2)...,
    _manifest_pdt_console(_M3)...,
    # S13WIN0: packages/windows, over each term type
    _manifest_plregtry(_M1)...,
    _manifest_plregtry(_M2)...,
    _manifest_plregtry(_M3)...,
    _MANIFEST_WIN32_FREE...,
    (LK.uninstall_ssl4pl, Tuple{}, false),   # S13SSL11
    (LK.uninstall_crypto4pl, Tuple{}, false),
    (LK.configure_system_cacert_filename, Tuple{NTuple{5, String}}, false),
    _MANIFEST_S16_FREE...,
    _manifest_janus(_M1)...,
    _manifest_janus(_M2)...,
    _manifest_janus(_M3)...,
    _manifest_s13mrow(_M1)...,
    _manifest_s13mrow(_M2)...,
    _manifest_s13mrow(_M3)...,
    _MANIFEST_S13MROW_FREE...
)

"""
One entry of the manifest, `(f, argument types, must_not_allocate)`, as ONE concrete type.

The entries are written as tuples, and a tuple of them has a different element type per entry:
every loop and every closure over it made Julia infer that whole tuple type again. MEASURED
2026-10-11, 1,663 entries, a fresh process: ~10 s for each closure (30 in the call-path test
alone) and ~120 s for the duplicate check — 410 of the gate's 783 s, none of it analysis; a warm
daemon paid it again on every preflight, each run's closures being new. A `Vector` of one struct
type costs nothing to walk. An entry destructures and indexes as its tuple did, so the gate's code
(test/static_analysis_body.jl, `manifest_uncovered`) reads either.
"""
struct ManifestEntry
    f::Union{Function, Type}
    tt::Type
    noalloc::Bool
end
Base.iterate(e::ManifestEntry, i::Int=1) = i > 3 ? nothing : (getfield(e, i), i + 1)
Base.getindex(e::ManifestEntry, i::Int) = getfield(e, i)

"""
The entries of the tuple `t`, in order. `t` is read with `getfield` and is not specialised on, so
nothing here is inferred over its type either; an entry of another shape is a `TypeError`.
"""
function _manifest_entries(@nospecialize(t::Tuple))::Vector{ManifestEntry}
    v = ManifestEntry[]
    for i in 1:nfields(t)
        e = getfield(t, i)::Tuple{Union{Function, Type}, Type, Bool}
        push!(v, ManifestEntry(e[1], e[2], e[3]))
    end
    return v
end

const DISPATCH_MANIFEST = _manifest_entries(_DISPATCH_MANIFEST_TUPLE)

# JET DEDUP (2026-10-18, tooling 2): an entry whose analysis ANOTHER entry's analysis already contains may be named here and is
# then not analysed a second time by the JET loop (it stays in the manifest). EMPTY since the run loop is called through an
# inference barrier (`PL_next_solution`, src/pl-wam.jl): `query_answers`' analysis no longer reaches it, so the run loop is
# analysed as an entry of its own on each of the three term types.
"Manifest entries JET analyses through a caller entry: `(f, tt) => (caller, caller_tt)`."
const JET_ANALYSED_THROUGH = Dict{Tuple{Any, Any}, Tuple{Any, Any}}()

# THE ONE RUNTIME DISPATCH THE JET GATE ALLOWS (audit D-0433, Shivaji 2026-11-06; R2 TOP1b E; the only loosening approved,
# a new runtime dispatch anywhere else goes through the same question to Shivaji). `S_read` calls `Sread_user` on the
# registered local data of the stream's engine: a `Union{Nothing, AbstractLocalData}`, because an IOSTREAM is not
# parametrised by the term type (the engine's `T` is known only at the entry). Upstream does exactly this at run time,
# with the callee unknown at compile time: pl-file.c:5987-5997 `Sread_user(void *handle, ...)` calls
# `(*wio->wrapped_functions->read)(wio->wrapped_handle, buf, size)`, an INDIRECT CALL PER BUFFER FILL, same as upstream.
# The entry names the function that holds the call (`caller`), the function called and its argument types (the `Tuple`
# JET reports for the call), not a module. `nonconcrete_fields` stays empty and `field_type_ok` is unchanged. The family
# below (`JET_DISPATCH_FAMILY`) pins the number of reports of `S_read` at 1 and of its neighbours at 0, so a SECOND
# dispatch in any of them, an identical call included, fails test/static_analysis_body.jl.
"Runtime dispatches the JET gate lets through: the call (`callee`, `argtypes`) in the function `caller`, and why."
const JET_DISPATCH_ALLOWED = [
    (
        caller=LK.S_read,
        callee=LK.Sread_user,
        argtypes=Tuple{
            Union{Nothing, LK.AbstractLocalData}, LK.IOSTREAM, LK.wrappedIO, Vector{UInt8},
            Int, Int
        },
        reason="pl-file.c:5987-5997 Sread_user: an indirect call per buffer fill, same as upstream (audit D-0433)"
    ),
    # STREAMX (pending Shivaji's word, Q2): the filter streams' callbacks are the open set's indirect call, upstream's
    # `(*s->functions->read)(s->handle, ...)` of pl-stream.c (S_read/S_write/S_close and the control calls); each barrier
    # function holds exactly one such call.
    (
        caller=LK.Sread_filter,
        callee=LK.Sfilter_read,
        argtypes=Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int},
        reason="pl-stream.c S__fillbuf: (*s->functions->read)(s->handle, ...), an indirect call per buffer fill of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Swrite_filter,
        callee=LK.Sfilter_write,
        argtypes=Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int},
        reason="pl-stream.c S__flushbuf: (*s->functions->write)(s->handle, ...), an indirect call per buffer flush of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sclose_filter,
        callee=LK.Sfilter_close,
        argtypes=Tuple{LK.AbstractSfilter},
        reason="pl-stream.c S__close: (*s->functions->close)(s->handle), one indirect call per close of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.S_control_wrapped,
        callee=LK.Sfilter_control,
        argtypes=Tuple{LK.AbstractSfilter, Int, Any},
        reason="pl-stream.c Ssetenc, Sflush, S__seterror, Ssize: (*s->functions->control)(s->handle, op, arg), an indirect call per control action of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sseek_filter,
        callee=LK.Sfilter_seek64,
        argtypes=Tuple{LK.AbstractSfilter, Int64, Int},
        reason="pl-stream.c Sseek64, Stell64: (*s->functions->seek64)(s->handle, pos, whence), one indirect call per seek of a filter stream, same as upstream (STREAMX)"
    ),
    (
        caller=LK.Sseek_slots_filter,
        callee=LK.Sfilter_seek_slots,
        argtypes=Tuple{LK.AbstractSfilter},
        reason="pl-stream.c Sseek64, Stell64: the tests of s->functions->seek and ->seek64, a load from the set, same as upstream (STREAMX)"
    )
]

"The stream function family around the allowed dispatch: `(f, argument types, the JET reports of f's analysis)`; every report of `S_read` is the allowed one."
const JET_DISPATCH_FAMILY = [
    (LK.S_read, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, 2),
    (LK.S_write, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, 1),
    (LK.S_close, Tuple{LK.IOSTREAM}, 1),
    (LK.S_read_wrapped, Tuple{LK.IOSTREAM, Vector{UInt8}, Int, Int}, 1),
    (LK.S_close_wrapped, Tuple{LK.IOSTREAM}, 1),
    (LK.S_seek64, Tuple{LK.IOSTREAM, Int64, Int}, 1),
    (LK.Swrite_stderr, Tuple{LK.IOSTREAM, Vector{UInt8}, Int, Int}, 1),
    # STREAMX (pending Shivaji's word, Q2): the barrier functions hold one allowed dispatch each, and the callers reach it:
    # the counts below are what the structure predicts (MEASURE ON THE LANE with `_sa_opt_reports`; `S_read` has its own
    # Sread_user and, through S_read_wrapped, the Sread_filter one; a JET analysis sees the dispatch only while the
    # `Sfilter_*` function has more than its default method, so the lane run decides these numbers).
    (LK.Sread_filter, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, 1),
    (LK.Swrite_filter, Tuple{LK.IOSTREAM, Vector{UInt8}, Int64, Int64}, 1
    ),
    (LK.Sclose_filter, Tuple{LK.IOSTREAM}, 1),
    (LK.S_control, Tuple{LK.IOSTREAM, Int64, Nothing}, 2),              # S13DIVSTR8: by itself and through controlWrappedIO (predicted)
    (LK.S_control_wrapped, Tuple{LK.IOSTREAM, Int64, Nothing}, 1),
    # S13FSEEK: the seek barriers; `S_has_seek` and `S_has_seek_member` reach the slots' one.
    (LK.Sseek_filter, Tuple{LK.IOSTREAM, Int64, Int}, 1),
    (LK.Sseek_slots_filter, Tuple{LK.IOSTREAM}, 1),
    (LK.S_has_seek, Tuple{LK.IOSTREAM}, 1),
    (LK.S_has_seek_member, Tuple{LK.IOSTREAM}, 1)
]

# `is_ground(t)` with an untyped argument is the interface's FALLBACK for implementations without a
# cached bit; `Term` overrides it, so no reference type reaches it. (`Tuple{Int}` names the fallback
# method by a non-term argument type — it is the method `which` selects.) Its body is
# `is_ground_walk`, which IS in the manifest.
# L1c's ALLOCATION EXEMPTIONS — a RATCHET (user, 2026-10-15): the functions whose entries were
# allocation-free before L1c and are marked allocating since, because a compound reaching them goes
# through the transitional term boundary (the cold export or import). Each names the step at which
# it is allocation-free again; the list may only SHRINK (`L1C_ALLOC_EXEMPT_MAX`, measured 25), and
# test/static_analysis_body.jl checks that each listed function is marked allocating. A NEW
# exemption joins this list, with its step — never silently. Each entry carries its KIND (L1d
# batch 1, 2026-10-16): `:cold`, a reader or writer that reaches the term boundary off the VM's
# call path (the cold export or import). (`:boundary`, a frame the call path itself allocated
# under, went with the keyed variables in L1f f3-3.)
"The steps that return an L1c exemption to allocation-free."
const L1C_STEPS = ("L1c-5", "L1d", "L1e", "L1f")
"The kinds of an L1c exemption: off the call path."
const L1C_EXEMPT_KINDS = (:cold,)
"L1c's allocation exemptions: (function, the step at which it is allocation-free again, its kind)."
const L1C_ALLOC_EXEMPT = [
    # the term writes that reach the cold import: until the FLI and the built-ins write cells (L1e)
    (LK._slot_store!, "L1e", :cold), (LK._slot_link!, "L1e", :cold),
    (LK._argp_store!, "L1e", :cold),
    (LK.PL_put_term, "L1e", :cold),
    # the FLI type checks on a compound: words at L1e
    (LK.PL_is_integer, "L1e", :cold), (LK.PL_is_float, "L1e", :cold),
    (LK.PL_is_rational, "L1e", :cold),
    (LK.PL_is_compound, "L1e", :cold), (LK.PL_is_callable, "L1e", :cold),
    (LK.PL_is_string, "L1e", :cold),
    (LK.PL_is_atom, "L1e", :cold), (LK.PL_is_atomic, "L1e", :cold),
    (LK.PL_is_number, "L1e", :cold),
    # (the value tests six of these share with `@TYPE_TEST`, `_isInteger_p` and its like, have no entry: they are new since L1c, and
    # this ratchet lists only what was allocation-free before it, as PL_is_blob; their rows are marked allocating)
    (LK.PL_is_variable, "L1e", :cold),
    # first-argument indexing: on the WORDS since L1c sub-commit 5 (2026-10-16) — no export in the
    # hot path (nreverse/qsort: measured) — but the frame and cell forms still REACH the boundary
    # statically (a slot's side value, a keyed variable's binding: `_loc_term`), which AllocCheck
    # sees; they go with the keyed variables (L1f). Moved L1c-5 → L1f, logged (unattended rule)
    (LK.indexKeyFromArgv, "L1f", :cold),
    (LK.is_satifies_index, "L1f", :cold),
    # a tagged integer's TERM, made where a reader asks for a term (L1d step 4: the integer is its own
    # word, no value-table entry to hand back) — the cold export of a number; the hot readers
    # (unification, compare, the index, arithmetic, the VM's constants) decide on the word
    (LK._value_term, "L1f", :cold)
]
"The ratchet: L1c's exemptions may only fall (measured 25, 2026-10-15; 26 on 2026-10-16: `_cell_var`, the
migration of the eager per-cell variable term to the counted on-demand adapter — logged; 29 on
2026-10-16, L1d batch 1: the three `:boundary` frames the call-path test kept in its own list before); 31 on
2026-10-17, L1d step 4: `_value_term` and `_slot_atom` MAKE a tagged integer's term — measured by the full
static-analysis file, logged); 21 on 2026-10-23, L1f f3-3: `_binding`, `slotValue`, `_cell_var`, `_cell_value`,
`linkValI`, `_argp_raw`, `_argp_deref` and the three `:boundary` frames deleted with the keyed variables; 18
the same day: `deRef`, `nextTermAgenda!` and `_slot_atom` deleted with the term twins; 17 the same day:
`argv_at` deleted with the term path of the index, `argv_term`)."
const L1C_ALLOC_EXEMPT_MAX = 17

# THE SPAN CALLEES (D-0142, 2026-10-24): the functions the run loop's call-path and foreign-path spans
# call WITHOUT inlining that may allocate — the call-site pass (test/static_analysis_body.jl) AllocChecks
# every other callee on its own, since a site in a callee with several callers carries no run-loop frame.
# Each names its kind:
#   `:growth`  — CHECKED: every site lies under a frame of `SPAN_GROWTH_FRAMES` (a stack or vector grows)
#   `:cold`    — off the hot path (not checked): the cold import, an atom's first word in an engine,
#                the first call of an undefined predicate, a cut that runs a cleanup handler
#   `:error`   — the loop takes it only to raise or recover (not checked)
#   `:builtin` — the built-in a foreign call runs (not checked); only from the foreign path's spans
# Triage of the first run: evidence/alloccheck/2026-10-24.md in the audit channel. A NEW entry joins
# this list with its kind and reason — never silently; an entry no span calls any more fails the test.
"The kinds of a span-callee exemption."
const SPAN_CALLEE_KINDS = (:growth, :cold, :error, :builtin)
"The frames a `:growth` callee's sites must lie under."
const SPAN_GROWTH_FRAMES = (:_growend_internal!, :_growGlobalStack!)
"The span callees that may allocate: (function, kind, reason)."
const SPAN_CALLEE_EXEMPT = [
    (Base._growend_internal!, :growth, "a vector push that grows"),
    (LK._growGlobalStack!, :growth, "the global stack grows"),
    (LK._slot_store_var!, :growth, "f3-2: a fresh cell, on the global stack"),
    (
        LK._atom_word!,
        :cold,
        "an atom's first word in an engine (the cache misses, the table is read)"
    ),
    (LK._compound_word!, :cold, "the cold import (counted: ld.cold_imports)"),
    (
        LK._slot_link!,
        :cold,
        "the cold import of a term a slot holds (L1C_ALLOC_EXEMPT, L1e)"
    ),
    (LK._cell_link!, :cold, "the cold import of a term a cell holds (as _slot_link!)"),
    (
        LK._cell_link_lower!,
        :cold,
        "the cold import through _cell_link! (B_ARGVAR, H_VAR write mode)"
    ),
    (
        LK.trapUndefined,
        :cold,
        "V5c: the first call of an undefined predicate, once per predicate (pl-wam.c getProcDefinedDefinition, called from I_LCALL; " *
        "pl-proc.c trapUndefined: autoImport, since AUTOLOAD1 A3 the autoloader's query, the S_UNDEF supervisor); a call of the loop " *
        "since A3 (pl-wam.jl I_LCALL), where `autoImport` was one before"
    ),
    (
        LK.localDefinition,
        :cold,
        "THR-T14 (R12 (a), D-1271): a thread's first call of a thread-local predicate, once per (predicate, thread), via getLocalProcDefinition " *
        "in getProcDefinedDefinition (I_LCALL, depart_alerted); localiseDefinition allocates; the bench decides later"
    ),
    (
        LK.discardChoicesAfter,
        :cold,
        "V9g: a cut that discards a CLEANUP frame runs its handler"
    ),
    (
        LK.run_undo_hooks,
        :cold,
        "TX1e: the scheduled undo goals run (pl-undo.c:224-247 run_undo_hooks, called from `depart_alerted` (the alerted path of I_CALL and I_DEPART; pl-vmi.c VMH depart_alerted) and from `b_failed`, only when ALERT_UNDO is set and a goal is scheduled): " *
        "a foreign frame and a whole query (`PL_open_query`, `PL_next_solution`), whose frame and query vectors grow; since TX1e the procedure is " *
        "`GD->procedures.drun_undo1` (made at the first call, as `_PL_predicate` does; the later calls build no atom)"
    ),
    (
        LK.handleSignals,
        :cold,
        "G1-C (audit D-0971 (1)): the is_signalled arm of I_ENTER and I_FREDO (pl-vmi.c:1947-2055 and :4765-4773 at the pin 18168e62, " *
        "pl-wam.jl), taken only when a signal is pending: handleSignals serves SIG_GC (pl-setup.c gc_handler -> garbageCollect, the whole " *
        "stack collector) and SIG_TUNE_GC (gc_tune_handler -> call_tune_gc_hook -> PL_call_predicate of prolog:tune_gc/3, a whole query), " *
        "upstream's own cold path; it can never be allocation-free, so a @noinline barrier does not help. Precedent: run_undo_hooks (TX1e, " *
        "depart_alerted, only when ALERT_UNDO is set). Proof the arm's own non-signal path stays checked: tools/mutants/ALLOC1.py (an " *
        "allocation planted at the is_signalled test fails this shard); the zero-bytes pins of test_zero_exports.jl (poly_10, nreverse, " *
        "qsort, findall/bagof) are unchanged"
    ),
    (
        LK.raiseInferenceLimitException,
        :error,
        "ENGINE (depart_alerted, pl-vmi.c O_INFERENCE_LIMIT block): reached only when an inference limit is set (ALERT_INFERENCELIMIT) and the count is at it; " *
        "it looks up the limit wrapper's predicates (`lookupProcedure`, symbol atoms), opens a foreign frame and builds and raises `inference_limit_exceeded` " *
        "(pl-prims.c raiseInferenceLimitException) — a raise, off the path of a run without a limit. " *
        "NARROWING of the direct-site check (audit D-0938 (1)(i)): the run loop INLINES this function, so its two `mk_sym` sites " *
        "are sites of `PL_next_solution_guarded` itself, and the callee exemption (the call-site pass) cannot reach the direct " *
        "check; the `cold` frames of the call_path part (static_analysis_body.jl) therefore name `:raiseInferenceLimitException`, " *
        "and ONLY a site under that frame is excused: every other site of `depart_alerted` still counts " *
        "(proof: a mutant that adds an allocation in `depart_alerted` on a line other than the raise call still fails shard 7/9, " *
        "lk-channel evidence/R2/engine_static_mutant_proof.md)"
    ),
    (
        LK.callCleanupHandler,
        :cold,
        "FR_WATCHED frames: `frameFinished` (pl-wam.c:949, called from the `if ( ison(FR, FR_WATCHED) )` blocks of pl-vmi.c at the pin " *
        "18168e62: I_DEPART :2074, I_EXIT :2373, the I_LCALL/I_TCALL/I_EXITQUERY ones) runs it for an FR_CLEANUP frame only; " *
        "FR_WATCHED = FR_CLEANUP|FR_NOTIFY (pl-incl.h:1228). The run loop inlines `frameFinished` (pl-wam.jl), so its callees " *
        "are span callees; the guard is the kernel's as upstream's (`(il_f.flags & FR_WATCHED) != 0` at the same places). " *
        "The handler is a GOAL (`call_term`) and can never be allocation-free. Only the callee is excused: the inlined body of " *
        "`frameFinished` and the guards stay under the direct-site check of this part. Precedent: discardChoicesAfter (V9g, a cut " *
        "that runs a cleanup handler)"
    ),
    (
        LK.PL_call_event_hook_va,
        :cold,
        "FR_WATCHED frames: `frameFinished` raises `frame_finished` for an FR_NOTIFY frame through `callEventHook` " *
        "(pl-wam.c:958, pl-event.h:134-146), which calls `PL_call_event_hook_va` only when the event has a listener " *
        "(`event_list_at` non-empty, upstream's `*listp`); it puts the event's arguments and calls the listeners' goals, so " *
        "it allocates by nature. Guard chain as `callCleanupHandler`'s (FR_WATCHED, FR_NOTIFY, a listener): a run with no " *
        "watched frame never reaches it"
    ),
    (LK.error_foreign_return_code, :error, "a built-in returned a bad value"),
    (LK.outOfStack!, :error, "a stack overflow raises"),
    (LK.resumeAfterException, :error, "an exception unwinds the frames"),
    (LK._fcall_va, :builtin, "V5a2: the built-ins' dispatch tree"),
    (LK._fcall_det, :builtin, "V5a2: the FRG built-ins' dispatch tree"),
    # NF4 left `_fcall_ndet` out: with repeat/0 its only non-deterministic entry the run loop inlined it. PR1 adds
    # `$c_current_predicate`/2 and current_predicate/1 (both PL_FA_NONDETERMINISTIC, state in the pools of the local
    # data), so the tree is a call again and its leaves' built-ins allocate (a state pool grows): the entry is back.
    (
        LK._fcall_ndet,
        :builtin,
        "NF4, PR1: the non-deterministic FRG built-ins' dispatch tree"
    )
]

const DISPATCH_EXEMPT = (
    (
        (LK.Snew, Tuple{LK.AbstractSfilter, UInt32, LK.IOFUNCTIONS}) => "STREAMX: the filter stream's constructor; the record is a package's own subtype of the abstract type (an open set), the abstract argument has no concrete reference type; its body is Snew over `nothing`, which is checked"
    ),
    (
        (LK.Sfilter_read, Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int}) => "STREAMX: the default of a filter's read callback (the record's methods are a package's, an open set); the dispatch to them is Sread_filter, which is checked"
    ),
    (
        (LK.Sfilter_write, Tuple{LK.AbstractSfilter, Vector{UInt8}, Int, Int}) => "STREAMX: the default of a filter's write callback (the record's methods are a package's, an open set); the dispatch to them is Swrite_filter, which is checked"
    ),
    (
        (LK.Sfilter_close, Tuple{LK.AbstractSfilter}) => "STREAMX: the default of a filter's close callback (the record's methods are a package's, an open set); the dispatch to them is Sclose_filter, which is checked"
    ),
    (
        (LK.Sfilter_seek64, Tuple{LK.AbstractSfilter, Int64, Int}) => "STREAMX: the default of a filter's seek callback (the record's methods are a package's, an open set); the dispatch to them is Sseek_filter, on the allowlist"
    ),
    (
        (LK.Sfilter_seek_slots, Tuple{LK.AbstractSfilter}) => "STREAMX: the default of a filter's seek slots (both NULL); the dispatch to the records' methods is Sseek_slots_filter, on the allowlist"
    ),
    (
        (LK.Sfilter_control, Tuple{LK.AbstractSfilter, Int, Any}) => "STREAMX: the default of a filter's control callback (the record's methods are a package's, an open set); the dispatch to them is S_control, which is checked"
    ),
    (
        (is_ground, Tuple{Int}) => "interface fallback; Term overrides it, and its body is_ground_walk is checked"
    ),
    (
        (
            LK.var"@one_cycle",
            Tuple{LineNumberNode, Module, Int, Int, Int, Int, Int, Any, Any, Any}
        ) => "a macro (pl-termhash.c one_cycle): it builds Exprs at load time; its expansion runs in sha1_compile!, which is checked"
    ),
    (
        (LK.var"@five_cycle", Tuple{LineNumberNode, Module, Any, Any, Int}) => "a macro (pl-termhash.c five_cycle): it builds Exprs at load time; its expansion runs in sha1_compile!, which is checked"
    ),
    (
        (LK.var"@mkctype", Tuple{LineNumberNode, Module, Any, Any}) => "a macro (pl-ctype.c mkctype): it builds the Expr of a class test at load time; test/core_text/test_ctype1_swipl.jl compares its expansion with the written-out f_is_* it stands for"
    ),
    (
        (LK.var"@SAVE_REGISTERS", Tuple{LineNumberNode, Module, Any}) => "a macro (pl-wam.c SAVE_REGISTERS): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked, and its work is _save_registers!, which is checked"
    ),
    (
        (LK.var"@LOAD_REGISTERS", Tuple{LineNumberNode, Module, Any}) => "a macro (pl-wam.c LOAD_REGISTERS): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked, and its work is _load_registers!, which is checked"
    ),
    (
        (LK.var"@TYPE_TEST", Tuple{LineNumberNode, Module, Any, Any}) => "a macro (pl-vmi.c TYPE_TEST, its functor and test; VMIB1): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked, and its tests (PL_is_integer … PL_is_callable, f3b-5b) are checked"
    ),
    (
        (LK.var"@FASTCOND_FAILED", Tuple{LineNumberNode, Module}) => "a macro (pl-vmi.c FASTCOND_FAILED): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked"
    ),
    (
        (LK.var"@ENSURE_GLOBAL_SPACE", Tuple{LineNumberNode, Module, Any, Any, Vararg{Any}}) => "a macro (pl-vmi.c ENSURE_GLOBAL_SPACE, L1f f2; G1-C4: n, site, onchange...): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked"
    ),
    (
        (LK.var"@ENSURE_LOCAL_SPACE", Tuple{LineNumberNode, Module, Any}) => "a macro (pl-vmi.c ENSURE_LOCAL_SPACE): it builds Exprs at load time; its expansion runs in PL_next_solution_guarded, which is checked"
    ),
    (
        (LK.var"@vmi_dispatch", Tuple{LineNumberNode, Module, Any, Symbol}) => "a macro (the run loop's dispatch tree): it builds Exprs at load time, with _vmi_dispatch_tree, which is checked; its expansion runs in PL_next_solution_guarded, which is checked"
    ),
    (
        (LK.var"@_fcall_va_body", Tuple{LineNumberNode, Module}) => "a macro (the built-ins' dispatch tree, V5a2): it builds Exprs at load time; its expansion is _fcall_va, which is checked"
    ),
    (
        (LK.var"@_fcall_det_body", Tuple{LineNumberNode, Module}) => "a macro (the FRG built-ins' dispatch tree, V5a2): it builds Exprs at load time; its expansion is _fcall_det, which is checked"
    ),
    (
        (LK.var"@_fcall_ndet_body", Tuple{LineNumberNode, Module}) => "a macro (the non-deterministic FRG built-ins' dispatch tree, NF4): it builds Exprs at load time; its expansion is _fcall_ndet, which is checked"
    ),
    (
        (
            LK.QueueFreeHook{_M2}(
                LK.module_blocks{Union{Nothing, LK.AbstractMessageQueue}}()
            ),
            Tuple{UInt64, UInt64}
        ) => "THR: the call method of the callable struct QueueFreeHook (src/pl-thread.jl); a manifest entry cannot name an instance, so it is analysed through the entry of _manifest_call_hook"
    ),
    (
        (
            LK.MutexFreeHook{_M2}(LK.module_blocks{Union{Nothing, LK.AbstractUserMutex}}()),
            Tuple{UInt64, UInt64}
        ) => "THR: the call method of the callable struct MutexFreeHook (src/pl-mutex.jl); a manifest entry cannot name an instance, so it is analysed through the entry of _manifest_call_hook"
    ),
    (
        (
            LK.BfReallocHook(LK.MpAllocWrapper()),
            Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int}
        ) => "S13FTYP: the call method of the callable struct BfReallocHook (src/pl-bf.jl); a manifest entry cannot name an instance, so it is analysed through the entry of _manifest_call_hook"
    ),
    (
        (
            LK.BfFreeHook(LK.MpAllocWrapper()),
            Tuple{Ptr{Cvoid}, Ptr{Cvoid}, Int}
        ) => "S13FTYP: the call method of the callable struct BfFreeHook (src/pl-bf.jl); a manifest entry cannot name an instance, so it is analysed through the entry of _manifest_call_hook"
    ),
    (
        (
            LK.gc_trail_chain(LK.gc_sweep_counts()),
            Tuple{LK.PL_local_data{_M2}, Int, Int}
        ) => "G1-6a: the call method of the callable struct gc_trail_chain (src/pl-gccompact.jl); a manifest entry cannot name an instance, so it is analysed through the entry of _manifest_call_gc_trail_chain, and through compact_trail's entry with gc_trail_chain"
    ),
    (
        (LK.APIError, Tuple{LK.WinErrorLang, NamedTuple, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.api_exception, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, String, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_subkeys, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_open_key, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_close_key, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_delete_key, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_value_names, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_value, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_set_value, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_delete_value, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_flush, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.pl_reg_create_key, Tuple{LK.PL_local_data{_M2}, LK.WinErrorLang, NamedTuple, Int, Int, Int, Int, Int, Int}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.win_flush_filetypes, Tuple{NamedTuple}) => "S13WIN0: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_s13win_plregtry.jl"
    ),
    (
        (LK.hasConsole, Tuple{Bool, Function, Function}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_input_ready, Tuple{Any, Function, Function, Function}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PlMessage, Tuple{Bool, NamedTuple, String}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.WinErrorNo, Tuple{LK.WinErrorLang, Function, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.WinError, Tuple{LK.WinErrorLang, Function, Function}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.Pause_nt, Tuple{NamedTuple, Float64}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.ftruncate_nt, Tuple{Function, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.CpuTime_nt, Tuple{Function, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.setOSPrologFlags_nt, Tuple{Function, Function}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.findExecutable, Tuple{NamedTuple, Union{Nothing, String}}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.findModulePath, Tuple{NamedTuple, String}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_exec, Tuple{NamedTuple, Vector{UInt16}, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.Swinpseudoconsole_attributes, Tuple{NamedTuple, Any}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.Swinfree_pseudoconsole_attributes, Tuple{NamedTuple, Any}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.inheritable_stream_handle, Tuple{NamedTuple, Any}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.System_nt, Tuple{NamedTuple, String}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PL_win_message_proc, Tuple{Function, Int, Any, Int, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.load_library_search_flags, Tuple{LK.DlState, Function}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PL_dlopen, Tuple{LK.DlState, NamedTuple, String, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PL_dlsym, Tuple{LK.DlState, Function, Function, Any, String}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PL_dlclose, Tuple{Function, Any}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.c99_snprintf, Tuple{Function, Vector{UInt8}, Int, String}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.reg_open_key, Tuple{NamedTuple, String, Bool}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.setStacksFromKey, Tuple{NamedTuple, Any, LK.SystemDefaults}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.getDefaultsFromRegistry, Tuple{NamedTuple, LK.SystemDefaults}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.PL_w32_running_under_wine, Tuple{NamedTuple}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.pl_win_exec, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_shell, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.pl_win_module_file, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_add_dll_directory, Tuple{LK.PL_local_data{_M2}, LK.DlState, NamedTuple, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_remove_dll_directory, Tuple{LK.PL_local_data{_M2}, LK.DlState, NamedTuple, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_process_modules, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.unify_csidl_path, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_folder, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_registry_get_value, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.win_get_user_preferred_ui_languages, Tuple{LK.PL_local_data{_M2}, NamedTuple, Int, Int}) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (LK.existsAndWriteableDir, Tuple{NamedTuple, Vector{UInt16}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_home, Tuple{LK.XosState, NamedTuple}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_os_filenameW, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.resolve_component, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.walk_components, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.dir_case_current, Tuple{NamedTuple, Vector{UInt16}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.resolve_dir, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_long_file_nameW, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_case_canonical_filename, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_long_file_name_toA, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_long_file_name, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_absolute_filename, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.compare_file_identifiers, Tuple{NamedTuple, Vector{UInt16}, Vector{UInt16}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_same_file, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_open, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_fopen, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.exists_file_or_dir, Tuple{NamedTuple, Vector{UInt16}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_access_out, Tuple{NamedTuple, Ref{Ptr{Cvoid}}, Ref{Ptr{Cvoid}}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_access_simple, Tuple{LK.XosState, NamedTuple, Vector{UInt16}, Int, Ref{Ptr{Cvoid}}, Ref{Ptr{Cvoid}}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_access, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_access_dir, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_chmod, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_remove, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_rename, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_file_size, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_get_file_time, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_exists, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.xos_opendir, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.xos_closedir, Tuple{NamedTuple, Union{Nothing, LK.XosDir}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.xos_readdir, Tuple{LK.XosState, NamedTuple, LK.XosDir}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_chdir, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_mkdir, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_rmdir, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_getcwd, Tuple{LK.XosState, NamedTuple, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_getenv, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_setenv, Tuple{LK.XosState, NamedTuple, Vector{UInt8}, Vector{UInt8}, Int}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK._xos_unsetenv, Tuple{LK.XosState, NamedTuple, Vector{UInt8}}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.OPENSSL_Applink, Tuple{LK.ApplinkState, Function, Function, Function, Function}) => "PLAT5: the Win32 or CRT call is an injected callable (a field of the NamedTuple, or a Function argument) whose type is the caller's; the logic is tested in test_plat5.jl"
    ),
    (
        (LK.consoleHandlerRoutine, Tuple{NamedTuple, LK.console_ctrl_state, Int}) => "PLAT20: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat20.jl"
    ),
    (
        (LK.claim_control_c, Tuple{NamedTuple, LK.console_ctrl_state}) => "PLAT20: the Win32 calls are injected callables whose types are the caller's; the logic is tested in test_plat20.jl"
    ),
    (
        (
            LK.wmain,
            Tuple{
                NamedTuple,
                LK.console_ctrl_state,
                LK.PL_global_data{_M2},
                LK.PL_local_data{_M2},
                Vector{Vector{UInt16}}
            }
        ) => "PLAT20: the Win32 calls are injected callables whose types are the caller's; the logic is tested in test_plat20.jl"
    ),
    (
        (
            Core.kwcall,
            Tuple{
                NamedTuple,
                typeof(LK.wmain),
                NamedTuple,
                LK.console_ctrl_state,
                LK.PL_global_data{_M2},
                LK.PL_local_data{_M2},
                Vector{Vector{UInt16}}
            }
        ) => "PLAT20: the keyword form of wmain; the Win32 calls are injected callables whose types are the caller's"
    ),
    (
        (
            LK.console_ctrl_handler(NamedTuple(), LK.console_ctrl_state()),
            Tuple{Int}
        ) => "PLAT20: the call method of the callable struct console_ctrl_handler (src/pl-main-win.jl); a manifest entry cannot name an instance, and the seam's callable type is the caller's"
    ),
    (
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:msys2,), Tuple{Bool}},
                typeof(LK.setOSPrologFlags_nt),
                Function,
                Function
            }
        ) => "PLAT2/PLAT4: the Win32 call is an injected callable whose type is the caller's; the logic is tested in test_plat2.jl"
    ),
    (
        (
            Core.kwcall,
            Tuple{
                NamedTuple{(:epilog,), Tuple{Bool}},
                typeof(LK.wmain),
                NamedTuple,
                LK.console_ctrl_state,
                LK.PL_global_data{_M2},
                LK.PL_local_data{_M2},
                Vector{Vector{UInt16}}
            }
        ) => "PLAT20: the Win32 calls are injected callables whose types are the caller's; the logic is tested in test_plat20.jl"
    )
)
