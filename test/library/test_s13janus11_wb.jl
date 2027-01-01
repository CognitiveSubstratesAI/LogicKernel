# ORIGINAL: S13JANUS11 — library(janus) calling Python: conversions, py_call, py_iter, errors and calls back into
# Prolog (test_s13janus11_wb.pl), the records of `Term` objects, the deprecation message and the two GIL tests.
# NOT RUN when written (edit-only). Needs libpython3.12.so.1.0.
# Expected values, per group: the .pl rows from janus.c and janus.pl (see its header); the deprecation text from
# janus.c `py_call3`; the records and the GIL rows from differences 3-5 in janus_init.jl's header, which upstream has not.

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _J11 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

# first: Python starts in this database, which the calls back into Prolog then reach
@testset "janus calls Python [$(nameof(_J11))]" begin
    pk_run_test_file(_J11, "../test/library", "test_s13janus11_wb.pl", :test_s13janus11)
end

function _j11_engine()
    gd = LK.PL_global_data{_J11}()
    gd.halt_exit = false
    return gd, LK.PL_local_data{_J11}(gd)
end

@testset "py_call(Obj:Attr = Value) says once that it is deprecated [$(nameof(_J11))]" begin
    gd, ld = _j11_engine()
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13janus11_wb.pl"))
    @test st === :ok && ball === nothing
    LK.said_deprecated_setattr[] = false
    @test _pk_holds(ld, _J11, lk_sym(_J11, :s13janus11_setattr))
    text = "Deprecated: instead of py_call(Obj:Attr = Value), use py_setattr(Obj,Attr,Value)"
    said = LK.mk_sym(_J11, Symbol(text))
    # terms are compared through the interface: `==` raises on the second term type
    @test count(
        m -> m[1] === :error && LK.compareStandard(m[2], said, true) == 0, ld.messages
    ) == 1
end

@testset "a call back from Python reaches the database that calls Python [$(nameof(_J11))]" begin
    # Python runs since the first testset, in whose database the fact is not
    gd, ld = _j11_engine()
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13janus11_wb.pl"))
    @test st === :ok && ball === nothing
    fact = LK.mk_expr(
        _J11, _J11[lk_sym(_J11, :s13janus11_fact), lk_sym(_J11, :here)]
    )
    @test _pk_holds(ld, _J11, LK.mk_expr(_J11, _J11[lk_sym(_J11, :assertz), fact]))
    @test _pk_holds(ld, _J11, lk_sym(_J11, :s13janus11_callback))
end

@testset "after py_finalize no Python object of the ended interpreter is kept" begin
    saved_delayed, saved_table = copy(LK.janus_statics.delayed),
    copy(LK.janus_statics.py_module_table)
    caches = (
        LK.enum_constructor, LK._func_Fraction_cache, LK._py_hex_cache,
        LK.py_term_constructor_cache, LK.mod_janus_cache, LK.swipl_apply_once_empty
    )
    saved = map(getindex, caches)
    dead = LK.PyObjectPtr(UInt(16))                     # no object: it may only be forgotten
    foreach(c -> c[] = dead, caches)
    push!(LK.janus_statics.delayed, dead)
    LK.janus_statics.py_module_table["s13janus11"] = dead
    LK._py_forget_objects!()
    @test all(c -> c[] == C_NULL, caches)
    @test isempty(LK.janus_statics.delayed)
    @test isempty(LK.janus_statics.py_module_table)
    # Python runs on: give it its objects back
    foreach((c, o) -> c[] = o, caches, saved)
    append!(LK.janus_statics.delayed, saved_delayed)
    merge!(LK.janus_statics.py_module_table, saved_table)
end

@testset "a Term's record lives in its database [$(nameof(_J11))]" begin
    gd, ld = _j11_engine()
    other_gd, other = _j11_engine()
    LK.PL_open_foreign_frame(ld)
    LK.PL_open_foreign_frame(other)
    state = LK.py_gil_ensure(ld)
    @test state !== nothing
    py = LK.janus_statics.api
    t = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, t, LK.mk_sym(_J11, :s13janus11))
    obj = LK.py_record(py, ld, t)
    @test obj != C_NULL
    @test length(gd.janus_records) == 1 && isempty(other_gd.janus_records)
    back = LK.PL_new_term_ref(ld)
    @test LK.py_unify_record(py, ld, back, obj)
    name, arity = LK.PL_get_name_arity(ld, back)
    @test lk_eq(name, LK.mk_sym(_J11, :s13janus11)) && arity == 0
    @test !LK.py_unify_record(py, other, LK.PL_new_term_ref(other), obj)
    number = ccall(
        py.PyObject_GetAttrString, LK.PyObjectPtr, (LK.PyObjectPtr, Cstring), obj, "_record"
    )
    @test LK.py_free_record(py, ld, number) != C_NULL
    @test isempty(gd.janus_records)
    @test !LK.py_unify_record(py, ld, LK.PL_new_term_ref(ld), obj)
    ccall(py.Py_DecRef, Cvoid, (LK.PyObjectPtr,), number)
    ccall(py.Py_DecRef, Cvoid, (LK.PyObjectPtr,), obj)
    LK.py_gil_release(state)
end

# a Julia pool whose threads are not the caller's: the caller keeps its thread while it holds the GIL
_j11_other_pool() = Threads.threadpool() === :default ? :interactive : :default

@testset "janus GIL: a call from another OS thread than the initialising one [$(nameof(_J11))]" begin
    _, ld = _j11_engine()
    first_state = LK.py_gil_ensure(ld)                  # Python is started, if not yet
    @test first_state !== nothing
    py = LK.janus_statics.api
    LK.py_gil_release(first_state)
    pool = _j11_other_pool()
    @test Threads.nthreads(pool) >= 1
    if Threads.nthreads(pool) >= 1
        task = Threads.@spawn pool begin
            state = LK.py_gil_ensure(ld)
            seen = (
                Threads.threadid(), state.use_gil, ccall(py.PyGILState_Check, Cint, ())
            )
            LK.py_gil_release(state)
            seen
        end
        thread, use_gil, held = fetch(task)
        @test thread != LK.py_os_thread[]
        @test use_gil
        @test held == 1
        again = LK.py_gil_ensure(ld)                    # the initialising thread still can
        @test again !== nothing
        @test ccall(py.PyGILState_Check, Cint, ()) == 1
        LK.py_gil_release(again)
    end
end

# The GIL is held by a thread of Python's own, which sleeps in a C call that does not give it up, not by this task: a wait for
# the GIL that holds off the collector then makes `GC.gc` wait for the whole sleep and the row fails; were this task the
# holder, the wait would never end.
@testset "janus GIL: the garbage collector runs while a task waits for the GIL [$(nameof(_J11))]" begin
    _, ld = _j11_engine()
    pool = _j11_other_pool()
    @test Threads.nthreads(pool) >= 1
    if Threads.nthreads(pool) >= 1
        state = LK.py_gil_ensure(ld)
        @test state !== nothing
        handle = LK.PL_dlopen("libpython3.12.so.1.0", LK.RTLD_NOW | LK.RTLD_GLOBAL)
        run_string = LK.PL_dlsym(handle, "PyRun_SimpleStringFlags")
        @test run_string != C_NULL
        code =
            "import ctypes, threading, time\n" *
            "_s13_usleep = ctypes.PyDLL(None).usleep\n" *
            "def _s13_hold():\n" *
            "    time.sleep(0.5)\n" *                       # without the GIL: else start() returns only when the other sleep is over
            "    _s13_usleep(20000000)\n" *
            "threading.Thread(target=_s13_hold).start()\n"
        @test ccall(run_string, Cint, (Cstring, Ptr{Cvoid}), code, C_NULL) == 0
        LK.py_gil_release(state)
        sleep(1.0)                                      # Python's thread has the GIL and sleeps with it
        started = Channel{Nothing}(1)
        task = Threads.@spawn pool begin
            put!(started, nothing)
            waited = LK.py_gil_ensure(ld)
            LK.py_gil_release(waited)
            true
        end
        take!(started)
        sleep(0.5)                                      # the task reaches PyGILState_Ensure
        @test !istaskdone(task)
        @test (@elapsed GC.gc()) < 10.0
        @test !istaskdone(task)
        @test fetch(task)
    end
end

# mod_swipl.jl difference (4): the C releases the module and predicate name atoms (`PL_unregister_atom`) after the
# call; here the call is left out, so the count of a name atom stays as it
# was set when the atom was made (1). The C's net count for a name it made is 0.
# No upstream test: C code has no Julia exception. A blob whose `write` hook raises one ends each predicate inside the part that holds the GIL.
_j11_no_write(ld, out, aref, flags) = error("s13janrec")
const _J11_BLOB = LK.PL_blob_t(
    LK.PL_BLOB_UNIQUE, "s13janrec", nothing, nothing, _j11_no_write, nothing, nothing,
    nothing
)

@testset "a Julia exception does not leave the GIL taken [$(nameof(_J11))]" begin
    gd, ld = _j11_engine()
    @test LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13janus11_wb.pl"))[1] === :ok
    state = LK.py_gil_ensure(ld)
    @test state !== nothing
    py = LK.janus_statics.api
    LK.py_gil_release(state)
    # whether the GIL is held; it is given back then, so that the next row does not wait for it
    function kept()
        held = ccall(py.PyGILState_Check, Cint, ()) == 1
        held && LK.py_gil_release(state)
        return held
    end
    @test !kept()

    ran = Ref(false)
    fails(st, x) = (ran[]=ccall(py.PyGILState_Check, Cint, ()) == 1; error(x))
    @test_throws ErrorException LK._py_holding_gil(fails, LK.py_gil_ensure(ld), "s13janrec")
    @test ran[]                                     # with the GIL
    @test !kept()

    av = LK.PL_new_term_refs(ld, 4)
    @test LK.PL_unify_blob(ld, av, UInt8[1, 2, 3], 3, _J11_BLOB)
    hash1 = LK.PL_new_functor(ld, lk_sym(_J11, Symbol("#")), 1)
    @test LK.PL_cons_functor(ld, av + 1, hash1, av)     # #(Blob): the text of the blob
    out = LK.PL_new_term_ref(ld)
    @test_throws ErrorException LK.py_str(ld, av + 1, out)
    @test !kept()
    len1 = LK.PL_new_functor(ld, lk_sym(_J11, :len), 1)
    @test LK.PL_cons_functor(ld, av + 2, len1, av + 1)
    @test_throws ErrorException LK.py_call2(ld, av + 2, out)
    @test !kept()
    print1 = LK.PL_new_functor(ld, lk_sym(_J11, :print), 1)
    @test LK.PL_cons_functor(ld, av + 3, print1, av)
    @test_throws ErrorException LK.py_with_gil(ld, av + 3)
    @test !kept()
    # py_setattr(sys, s13janrec, #(Blob)), py_run("0", #(Blob), _, _, []), py_iter(len(#(Blob)), _)
    @test LK.PL_put_atom(ld, av + 3, lk_sym(_J11, :sys))
    name = LK.PL_new_term_ref(ld)
    @test LK.PL_put_atom(ld, name, lk_sym(_J11, :s13janrec))
    @test_throws ErrorException LK.py_setattr(ld, av + 3, name, av + 1)
    @test !kept()
    options = LK.PL_new_term_ref(ld)
    @test LK.PL_put_nil(ld, options)
    @test LK.PL_put_atom(ld, name, lk_sym(_J11, Symbol("0")))
    @test_throws ErrorException LK.py_run(ld, name, av + 1, out, out, options)
    @test !kept()
    iter2 = LK.PL_new_functor(ld, lk_sym(_J11, :py_iter), 2)
    @test LK.PL_cons_functor(ld, av + 3, iter2, av + 2, out)
    qualified = LK.PL_new_functor(ld, lk_sym(_J11, :(:)), 2)
    @test LK.PL_put_atom(ld, name, lk_sym(_J11, :janus))
    @test LK.PL_cons_functor(ld, av + 3, qualified, name, av + 3)
    @test_throws ErrorException LK.PL_call(gd, ld, av + 3, 0)
    @test !kept()
end

# Expected: Python's RecursionError, in either direction, on a stack too small for the 10000 levels Python 3.12 allows, and a next call that works.
# swipl 11.1.0 has the same answer for data deeper than 10000 levels (packages/swipy/test_janus.pl, cyclic_py and cyclic_pl).
@testset "a conversion ends in RecursionError when the stack is low [$(nameof(_J11))]" begin
    gd, ld = _j11_engine()
    st, ball = LK.load_file!(gd, ld, joinpath(@__DIR__, "test_s13janus11_wb.pl"))
    @test st === :ok && ball === nothing
    @test _pk_holds(ld, _J11, lk_sym(_J11, :s13janrec_to_prolog))
    @test _pk_holds(ld, _J11, lk_sym(_J11, :s13janrec_to_python))
end

@testset "the name atoms of swipl.call hold no reference [$(nameof(_J11))]" begin
    _, ld = _j11_engine()
    state = LK.py_gil_ensure(ld)
    @test state !== nothing
    py = LK.mod_swipl_load_api()
    @test py !== nothing
    # without a started Python (the first testset failed) a call into libpython ends the process: the two rows above say it
    if state !== nothing && py !== nothing
        text = "s13odplt_predicate_name"
        obj = GC.@preserve text ccall(
            py.base.PyUnicode_FromString, LK.PyObjectPtr, (Ptr{UInt8},), pointer(text)
        )
        @test obj != C_NULL
        first_atom = LK.py_obj_to_atom(py, ld, obj, "predicate name")
        second_atom = LK.py_obj_to_atom(py, ld, obj, "predicate name")
        @test lk_eq(first_atom, LK.mk_sym(_J11, Symbol(text)))
        @test lk_eq(second_atom, first_atom)
        w = LK._atom_word!(ld, first_atom)
        @test Int(LK.ATOM_REF_COUNT((@atomic LK.atomValue(ld.atoms, w).references))) == 0
        ccall(py.base.Py_DecRef, Cvoid, (LK.PyObjectPtr,), obj)
        LK.py_gil_release(state)
    end
end
