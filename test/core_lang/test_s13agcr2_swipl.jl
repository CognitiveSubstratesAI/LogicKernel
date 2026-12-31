# ORIGINAL: white-box rows of the atom references of holders that Prolog cannot ask one by one; no swipl-devel counterpart.
# test/core_lang/test_s13agcr2_swipl.jl — S13AGT2: pl-fli.c, pl-srcfile.c, pl-modul.c, pl-supervisor.c/pl-wrap.c, pl-dbref.c,
# pl-coverage.c, pl-undo.c and pl-qlf.c. Each row reads an atom's count, calls the holder, reads it again, and releases it
# where the holder has a release. The kernel's engine cache keeps one reference on an atom it has looked up, so every row
# looks its atom up first and compares differences.
# `$map_id/2`: the two references are given back where the writer's state is closed (`destroyXR`, pl-qlf.c), as in the C.
# UNVERIFIED on the kernel: gate decides (nothing was compiled when these rows were written): every answer.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _AG2T = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

_ag2_bytes(s::String) = Vector{UInt8}(codeunits(s))
_ag2_sym(s::String) = lk_sym(_AG2T, Symbol(s))

function _ag2_engine()
    gd = LK.PL_global_data{_AG2T}()
    return gd, LK.PL_local_data{_AG2T}(gd)
end

# the reference count of the atom word `w`
_ag2_count(gd, w) = Int(LK.ATOM_REF_COUNT(@atomic LK.atomValue(gd.atoms, w).references))

@testset "S13AGCR2 pl-fli.c: the put and unify calls give their reference back" begin
    gd, ld = _ag2_engine()
    name = "zzq_s13_fli"
    w = LK._atom_word!(ld, _ag2_sym(name))
    b = _ag2_bytes(name)
    len = length(b)
    t = LK.PL_new_term_refs(ld, 1)
    n0 = _ag2_count(gd, w)
    @testset "$label" for (label, f) in (
        "PL_put_atom_chars" => () -> LK.PL_put_atom_chars(ld, t, b),
        "PL_put_atom_nchars" => () -> LK.PL_put_atom_nchars(ld, t, len, b),
        "PL_put_chars" => () -> LK.PL_put_chars(ld, t, LK.PL_ATOM | LK.REP_UTF8, len, b),
        "PL_unify_atom_chars" => () -> LK.PL_unify_atom_chars(ld, t, b),
        "PL_unify_atom_nchars" => () -> LK.PL_unify_atom_nchars(ld, t, len, b),
        "PL_unify_blob" => () -> LK.PL_unify_blob(ld, t, b, len, LK.text_atom)
    )
        LK.PL_put_variable(ld, t)
        @test f()
        @test _ag2_count(gd, w) == n0
    end
    LK.PL_put_variable(ld, t)
    @test !LK.PL_put_blob(ld, t, b, len, LK.text_atom)          # an old atom
    @test _ag2_count(gd, w) == n0
    # PL_new_blob answers an atom with the caller's reference, as lookupBlob
    LK.PL_new_blob(ld, b, len, LK.text_atom)
    @test _ag2_count(gd, w) == n0 + 1
    # _PL_unregister_keys releases what the caller holds, one per atom key
    LK.PL_register_atom(gd.atoms, w)
    @test _ag2_count(gd, w) == n0 + 2
    LK._PL_unregister_keys(ld, 2, LK.word[w, w])
    @test _ag2_count(gd, w) == n0
end

@testset "S13AGCR2 pl-srcfile.c: a source file holds its name once" begin
    gd, ld = _ag2_engine()
    name = _ag2_sym("/zzq/s13/file.pl")
    w = LK._atom_word!(ld, name)
    n0 = _ag2_count(gd, w)
    @test LK.lookupSourceFile(gd, name, true) !== nothing
    @test _ag2_count(gd, w) == n0 + 1
    @test LK.lookupSourceFile(gd, name, true) !== nothing
    @test _ag2_count(gd, w) == n0 + 1
end

@testset "S13AGCR2 pl-modul.c: a module holds its name; collecting it drops the name" begin
    gd, ld = _ag2_engine()
    name = _ag2_sym("zzq_s13_modname")
    w = LK._atom_word!(ld, name)
    n0 = _ag2_count(gd, w)
    @atomic gd.modules.gc_sync.gc_level = LK.GC_CODE_MODULE     # (11.1.0 77c3148da: only an unpinned module is collected)
    m, ref = LK.lookupModuleRef(gd, ld, name)
    @test ref === m && _ag2_count(gd, w) == n0 + 1              # createModule
    @test LK.lookupModuleRef(gd, ld, name) === (m, m)
    @test _ag2_count(gd, w) == n0 + 1
    LK.releaseModuleRef(m)
    @test LK.collectVolatileModules(gd, ld) == 0 && _ag2_count(gd, w) == n0 + 1
    LK.releaseModuleRef(m)
    @test LK.collectVolatileModules(gd, ld) == 1                # destroyVolatileModule
    @test _ag2_count(gd, w) == n0
end

@testset "S13AGCR2 pl-supervisor.c, pl-wrap.c: a wrapper supervisor's two atoms are released" begin
    gd, ld = _ag2_engine()
    aref = LK._atom_word!(ld, _ag2_sym("zzq_s13_closure"))
    wname = LK._atom_word!(ld, _ag2_sym("zzq_s13_wname"))
    n1, n2 = _ag2_count(gd, aref), _ag2_count(gd, wname)
    LK.PL_register_atom(gd.atoms, aref)                         # what `$c_wrap_predicate` takes
    LK.PL_register_atom(gd.atoms, wname)
    codes = LK.code[LK.S_CALLWRAPPER, LK.code(1), aref, wname]
    LK.freeCodes(codes, gd)
    @test _ag2_count(gd, aref) == n1
    @test _ag2_count(gd, wname) == n2
end

@testset "S13AGCR2 pl-dbref.c: PL_put_clref keeps no reference of its own" begin
    gd, ld = _ag2_engine()
    cl = gd.clauses_top_clause
    w = blob_handle(LK.lookup_clref(gd, cl))
    LK.PL_unregister_atom(gd.atoms, w)
    n0 = _ag2_count(gd, w)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_put_clref(gd, ld, t, cl)
    @test _ag2_count(gd, w) == n0
    @test LK.PL_unify_clref(gd, ld, t, cl)
    @test _ag2_count(gd, w) == n0
end

@testset "S13AGCR2 pl-coverage.c: one reference per coverage record" begin
    gd, ld = _ag2_engine()
    cl = gd.clauses_top_clause
    w = blob_handle(LK.lookup_clref(gd, cl))
    LK.PL_unregister_atom(gd.atoms, w)
    n0 = _ag2_count(gd, w)
    cov = LK.newCoverageData(_AG2T)
    LK.clause_site(gd, cov, cl)
    @test _ag2_count(gd, w) == n0 + 1
    LK.clause_site(gd, cov, cl)
    @test _ag2_count(gd, w) == n0 + 1
    LK.pc_call_site(gd, cov, cl, 1)
    @test _ag2_count(gd, w) == n0 + 2
    LK.pc_call_site(gd, cov, cl, 1)
    @test _ag2_count(gd, w) == n0 + 2
end

@testset "S13AGCR2 pl-undo.c: running the scheduled goals releases them" begin
    gd, ld = _ag2_engine()
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom_chars(ld, t, _ag2_bytes("zzq_s13_undo_goal"))
    w = LK.save_undo(gd, ld, t)
    n0 = _ag2_count(gd, w)
    LK.PL_register_atom(gd.atoms, w)                            # what `push_undo` takes
    push!(ld.undo_scheduled, w)
    @test LK.put_scheduled_undo(gd, ld, t + 1)
    @test _ag2_count(gd, w) == n0
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "S13AGCR2 pl-undo.c push_undo: a scheduled goal's atom takes one reference" begin
    gd, ld = _ag2_engine()
    fid = LK.PL_open_foreign_frame(ld)
    t = LK.PL_new_term_refs(ld, 4)
    LK.PL_put_atom_chars(ld, t, _ag2_bytes("zzq_s13_push_goal"))
    w = LK._atom_word!(ld, _ag2_sym("zzq_s13_push_goal"))
    LK.PL_put_nil(ld, t + 1)
    @test LK.PL_cons_list(ld, t + 2, t, t + 1)                  # [Atom]
    @test LK.PL_cons_list(ld, t + 3, t + 2, t + 1)              # [[Atom]]: its head cell points at [Atom]
    p = LK.valPtr(ld.slots[t + 4]) + 1
    n0 = _ag2_count(gd, w)
    LK.push_undo(ld, p)
    @test length(ld.undo_scheduled) == 1 && ld.undo_scheduled[1] == w
    @test _ag2_count(gd, w) == n0 + 1
    empty!(ld.undo_scheduled)
    LK.PL_unregister_atom(gd.atoms, w)
    LK.PL_close_foreign_frame(ld, fid)
end

@testset "S13AGCR2 pl-fli.c PL_unify_termv: PL_FUNCTOR_CHARS keeps no reference of its own" begin
    gd, ld = _ag2_engine()
    name = "zzq_s13_termv"
    args = (LK.PL_FUNCTOR_CHARS, _ag2_bytes(name), 1, LK.PL_INT, 5)
    t = LK.PL_new_term_refs(ld, 1)
    @test LK.PL_unify_termv(gd, ld, t, args)                    # makes the functor, which holds the name
    w = LK._atom_word!(ld, _ag2_sym(name))
    n0 = _ag2_count(gd, w)
    LK.PL_put_variable(ld, t)
    @test LK.PL_unify_termv(gd, ld, t, args)
    @test _ag2_count(gd, w) == n0
end

# a memory stream to write the state into
function _ag2_writer()
    bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
    sizep = Ref(0)
    return LK.Sopenmem(bufp, sizep, "w")
end

@testset "S13AGCR2 pl-qlf.c savedXRConstant: a new entry registers its atom" begin
    gd, ld = _ag2_engine()
    w = LK._atom_word!(ld, _ag2_sym("zzq_s13_xr"))
    n0 = _ag2_count(gd, w)
    st = LK.wic_state{_AG2T}()
    st.wicFd = _ag2_writer()
    LK.initXR(st)
    @test !LK.savedXRConstant(ld, st, w)
    @test _ag2_count(gd, w) == n0 + 1
    @test LK.savedXRConstant(ld, st, w)
    @test _ag2_count(gd, w) == n0 + 1
    LK.Sclose(st.wicFd)
end

# 11.1.0: the operand itself takes none (pl-qlf.c loadPredicate, CA1_DATA), the finished clause one for each operand (register_clause_symbols)
@testset "S13AGCR2 pl-qlf.c the loader: the clause registers its atom operands" begin
    gd, ld = _ag2_engine()
    name = "zzq_s13_operand"
    bytes = mktempdir() do d
        bufp = Ref{Union{Nothing, Vector{UInt8}}}(nothing)
        sizep = Ref(0)
        w = LK.Sopenmem(bufp, sizep, "w")
        LK.Sputc(LK.XR_ATOM, w)
        LK.qlfPutString(name, LK.STR_NOLEN, w)
        for _ in 1:2                                            # then twice by reference
            LK.Sputc(LK.XR_REF, w)
            LK.qlfPutUInt32(UInt32(1), w)
        end
        LK.Sclose(w)
        bufp[][1:sizep[]]
    end
    mktempdir() do d
        path = joinpath(d, "x.qlf")
        write(path, bytes)
        st = LK.wic_state{_AG2T}()
        st.wicFd, _ = LK.Sopen_file(path, "rbr")
        st.saved_version = 72
        st.wicFile = "x.qlf"
        st.load_state = LK.qlf_state{_AG2T}("", "", false, nothing, nothing)
        LK.pushXrIdTable(st)
        b = LK.qlf_clause_code(LK.MODULE_user(gd), false)
        op = UInt32(findfirst(==(:B_ATOM), LK._PIN_VMI_NAMES) - 1)
        LK._qlf_instruction!(ld, st, b, op)
        w = LK._atom_word!(ld, _ag2_sym(name))
        n1 = _ag2_count(gd, w)
        LK._qlf_instruction!(ld, st, b, op)
        LK._qlf_instruction!(ld, st, b, op)
        @test _ag2_count(gd, w) == n1
        def = LK.lookupProcedure(_ag2_sym("zzq_s13_pred"), 0, LK.MODULE_user(gd)).definition
        cl = LK.Clause{_AG2T}(
            def, LK.gen_t(0), LK.gen_t(0), LK.clsize_t(0), LK.clsize_t(0), UInt32(0),
            b.codes, b.literals, b.procedures, UInt32(0), UInt32(0), UInt32(0),
            LK.clsize_t(0)
        )
        LK.register_clause_symbols(gd, cl, false, ld)
        @test _ag2_count(gd, w) == n1 + 3
        LK.Sclose(st.wicFd)
    end
end

@testset "S13AGCR2 pl-qlf.c \$map_id/2: the mapping registers both atoms, `destroyXR` releases them" begin
    gd, ld = _ag2_engine()
    a, b = _ag2_sym("zzq_s13_from"), _ag2_sym("zzq_s13_to")
    wa, wb = LK._atom_word!(ld, a), LK._atom_word!(ld, b)
    st = LK.wic_state{_AG2T}()
    st.wicFd = _ag2_writer()
    LK.initXR(st)
    ld.qlf_write_state = st
    ld.GD = gd
    t = LK.PL_new_term_refs(ld, 2)
    LK.PL_put_atom(ld, t, a)
    LK.PL_put_atom(ld, t + 1, b)
    na, nb = _ag2_count(gd, wa), _ag2_count(gd, wb)
    ctx = LK.foreign_context{_AG2T}(LK.FRG_FIRST_CALL, UInt(0), nothing)
    @test LK.pl_map_id2_va(ld, t, 2, ctx) == LK.FTRUE
    @test (_ag2_count(gd, wa), _ag2_count(gd, wb)) == (na + 1, nb + 1)
    @test LK.pl_map_id2_va(ld, t, 2, ctx) == LK.FTRUE            # mapped already
    @test (_ag2_count(gd, wa), _ag2_count(gd, wb)) == (na + 1, nb + 1)
    LK.destroyXR(ld, st)                                         # pl-qlf.c: destroyHTable(idMap) runs freeMapping
    @test (_ag2_count(gd, wa), _ag2_count(gd, wb)) == (na, nb)
    ld.qlf_write_state = nothing
    LK.Sclose(st.wicFd)
end
