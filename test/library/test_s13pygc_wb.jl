# ORIGINAL: S13PYGC - a C call of library(janus) that waits for another thread must not hold up Julia's garbage
# collector (`@ccall gc_safe = true`). No swipl-devel counterpart: SWI's collector does not stop the other threads.
# Needs libpython3.12.so.1.0. NOT RUN when written.
# Unrepaired, the rows stand still for good, so they run in a Julia of their own that is ended after a time limit.
# Each row makes a collection happen while a thread is inside the call (`Base.gc_num().pause` rises):
#   call    PyObject_CallObject: Python code joins a thread that runs a Prolog goal (swipl agrees the goal succeeds)
#   getattr PyObject_GetAttrString: the same from a property
#   import  PyImport_Import: the same from the body of a module
#   decref  Py_DecRef: the same from `__del__`
#   gil     PyEval_RestoreThread: a Python thread waits for the GIL while its holder runs Julia's collector

using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include("pk_tests_runner.jl")
const _PYGC = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

"Whether this file ends well in a Julia of its own that runs the collection rows only; it is ended after `seconds`."
function _pygc_child(; seconds::Float64=900.0)::Bool
    cmd = addenv(
        `$(Base.julia_cmd()) --startup-file=no --code-coverage=none --project=$(Base.active_project()) $(@__FILE__)`,
        "LK_PYGC_CHILD" => "1",
        "LOGICKERNEL_TERM" => "reference",
        "JULIA_LOAD_PATH" => join(LOAD_PATH, Sys.iswindows() ? ';' : ':')
    )
    p = run(ignorestatus(cmd), devnull, RawFD(1), RawFD(2); wait=false)
    timedwait(() -> process_exited(p), seconds) === :ok && return success(p)
    println("test_s13pygc_wb: the collection rows did not end in $seconds s")
    kill(p, Base.SIGTERM)                   # Julia prints where its threads stand
    timedwait(() -> process_exited(p), 30.0) === :ok || kill(p, Base.SIGKILL)
    return false
end

_pygc_collect()::Cvoid = GC.gc()

"A line of the child, written at once: a child that is ended says how far it came."
_pygc_say(what)::Nothing =
    (println("test_s13pygc_wb: ", what, " at ", time()); flush(stdout))

const _PYGC_PY = raw"""
import ctypes
import sys
import threading
import time

import janus_swi as janus

ready = threading.Event()
deleted = []


def run():
    # a thread of Python that runs a Prolog goal making much garbage; this one waits for it
    box = []

    def work():
        box.append(janus.query_once("s13pygc_garbage")["truth"])

    thread = threading.Thread(target=work)
    thread.start()
    thread.join()
    return box == [True]


class Getter:
    @property
    def attr(self):
        return run()


class Slow:
    def __del__(self):
        deleted.append(run())


def was_deleted():
    return deleted == [True]


def ready_set():
    ready.set()


def gil(address):
    box = []

    def work():
        box.append(janus.query_once("py_call(s13pygc:ready_set())")["truth"])

    thread = threading.Thread(target=work)
    interval = sys.getswitchinterval()
    sys.setswitchinterval(1000)          # no forced switch: the GIL moves only where a thread gives it up
    thread.start()
    ready.wait()
    # this thread has the GIL again; the other one ends its goal and waits for it
    end = time.monotonic() + 3
    while time.monotonic() < end:
        pass
    ctypes.PYFUNCTYPE(None)(address)()   # PYFUNCTYPE keeps the GIL
    sys.setswitchinterval(interval)
    thread.join()
    return box == [True]
"""

const _PYGC_IMPORT_PY = """
import s13pygc
OK = s13pygc.run()
"""

_pygc_pl(dir::String, address::UInt)::String = """
:- use_module(library(janus)).

s13pygc_garbage :-
    length(Codes, 1000000), maplist(=(0'a), Codes), string_codes(S, Codes),
    forall(between(1, 600, _), string_concat(S, S, _)).

t_path :- py_add_lib_dir('$(replace(dir, '\\' => '/'))'), py_call(s13pygc:ready:clear()).
t_call :- py_call(s13pygc:run(), R), R == @(true).
t_getattr :- py_call(s13pygc:'Getter'(), Obj, [py_object(true)]), py_call(Obj:attr, R), R == @(true).
t_import :- py_call(s13pygc_import:'OK', R), R == @(true).
t_decref :- py_call(s13pygc:'Slow'(), Obj, [py_object(true)]), py_free(Obj),
    py_call(s13pygc:was_deleted(), R), R == @(true).
t_gil :- py_call(s13pygc:gil($(address)), R), R == @(true).
"""

if get(ENV, "LK_PYGC_CHILD", "") == "1"
    @testset "S13PYGC: a collection while a thread waits in a call of library(janus)" begin
        mktempdir() do dir
            write(joinpath(dir, "s13pygc.py"), _PYGC_PY)
            write(joinpath(dir, "s13pygc_import.py"), _PYGC_IMPORT_PY)
            path = joinpath(dir, "s13pygc.pl")
            address = @cfunction(_pygc_collect, Cvoid, ())
            write(path, _pygc_pl(dir, UInt(address)))
            gd = LK.PL_global_data{_PYGC}()
            gd.halt_exit = false
            ld = LK.PL_local_data{_PYGC}(gd)
            _pygc_say("loading")
            st, ball = LK.load_file!(gd, ld, path)
            _pygc_say("loaded")
            @test st === :ok && ball === nothing
            @test _pk_holds(ld, _PYGC, lk_sym(_PYGC, :t_path))
            for row in (:t_call, :t_getattr, :t_import, :t_decref, :t_gil)
                _pygc_say("row $row")
                before = Base.gc_num().pause
                @test _pk_holds(ld, _PYGC, lk_sym(_PYGC, row))
                @test Base.gc_num().pause > before          # there was a collection meanwhile
            end
        end
    end
    exit(0)
end

@testset "S13PYGC: the collection rows end in a Julia of their own [$(nameof(_PYGC))]" begin
    @test _pygc_child()
end
