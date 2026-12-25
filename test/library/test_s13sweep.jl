# ORIGINAL: packages/sweep/sweep.jl (S13SWEEP), driven as Emacs drives `sweep-module`: a fake `emacs_runtime` and
# `emacs_env` made of `@cfunction`s, `sweep_emacs_module_init`, then the functions it `defalias`ed. No swipl-devel test can
# run (sweeprolog-tests.el needs Emacs, which is not installed here). Expected answers: the C of
# packages/sweep/sweep.c @ 4e1c7c975f4d for the conversions; swipl 10.1.20 for the solutions of the predicates
# (`s_t/2` leaves no choice point, `s_mem/2` on [1,2,3] leaves one at each of its three answers).
# NOT RUN when written (edit-only): no verdict.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: REFERENCE — built on the term layer; every type in CI and at milestones
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
const _SWT = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})

#                    ******************************
#                    *         FAKE EMACS         *
#                    ******************************

# An `emacs_value` is the index of a Lisp object in `_fe_heap`; 0 is NULL.
struct FeCons
    car::Ptr{Cvoid}
    cdr::Ptr{Cvoid}
end

const _fe_heap = Any[]
const _fe_symbols = Dict{Symbol, Ptr{Cvoid}}()
const _fe_functions = Dict{Symbol, Tuple{Int, Int, Ptr{Cvoid}}}()    # defalias: min, max, pointer
const _fe_signalled = Any[]
const _fe_provided = Symbol[]

_fe_new(x) = (push!(_fe_heap, x); Ptr{Cvoid}(length(_fe_heap)))
_fe_sym(s::Symbol) = get!(() -> _fe_new(s), _fe_symbols, s)
_fe_obj(v::Ptr{Cvoid}) = v == C_NULL ? :NULL : _fe_heap[Int(v)]

"The Lisp object `v` as Julia data: a proper list is a vector, another cons a `Pair`."
function _fe_value(v::Ptr{Cvoid})
    x = _fe_obj(v)
    x isa FeCons || return x === :nil ? Any[] : x
    car, cdr = _fe_value(x.car), _fe_value(x.cdr)
    # `car` may be a list itself
    return cdr isa Vector ? pushfirst!(cdr, car) : car => cdr
end

_fe_list(vals) = foldr((v, l) -> _fe_new(FeCons(v, l)), vals; init=_fe_sym(:nil))

"The Julia datum `x` as a new Lisp object."
_fe_make(x::Union{Int, Float64, String}) = _fe_new(x)
_fe_make(x::Symbol) = _fe_sym(x)
_fe_make(x::Vector) = _fe_list(map(_fe_make, x))

_fe_intern(env::Ptr{Cvoid}, name::Cstring) = _fe_sym(Symbol(unsafe_string(name)))

function _fe_funcall(env::Ptr{Cvoid}, func::Ptr{Cvoid}, n::Int, args::Ptr{Ptr{Cvoid}})
    a = Ptr{Cvoid}[unsafe_load(args, i) for i in 1:n]
    f = _fe_obj(func)
    f === :cons && return _fe_new(FeCons(a[1], a[2]))
    f === :car && return (_fe_obj(a[1])::FeCons).car
    f === :cdr && return (_fe_obj(a[1])::FeCons).cdr
    f === :list && return _fe_list(a)
    f === :provide && (push!(_fe_provided, _fe_obj(a[1])); return a[1])
    f === :nums && return _fe_make([1, 2])
    f === :wrap && return _fe_list(Ptr{Cvoid}[_fe_new("wrapped"), a[1]])
    if f === :defalias
        _fe_functions[_fe_obj(a[1])] = _fe_obj(a[2])
        return a[1]
    end
    return _fe_sym(:nil)
end

_fe_type_of(env::Ptr{Cvoid}, v::Ptr{Cvoid}) = _fe_sym(
    let x = _fe_obj(v)
        if x isa String
            :string
        elseif x isa Int
            :integer
        elseif x isa FeCons
            :cons
        elseif x isa Float64
            :float
        else
            :symbol
        end
    end)
_fe_is_not_nil(env::Ptr{Cvoid}, v::Ptr{Cvoid}) = _fe_obj(v) !== :nil
_fe_eq(env::Ptr{Cvoid}, a::Ptr{Cvoid}, b::Ptr{Cvoid}) = a == b
_fe_extract_integer(env::Ptr{Cvoid}, v::Ptr{Cvoid}) = Int64(_fe_obj(v)::Int)
_fe_make_integer(env::Ptr{Cvoid}, n::Int64) = _fe_new(Int(n))
_fe_extract_float(env::Ptr{Cvoid}, v::Ptr{Cvoid}) = Cdouble(_fe_obj(v)::Float64)
_fe_make_float(env::Ptr{Cvoid}, d::Cdouble) = _fe_new(Float64(d))
_fe_make_string(env::Ptr{Cvoid}, p::Ptr{UInt8}, len::Int) = _fe_new(unsafe_string(p, len))
_fe_open_channel(env::Ptr{Cvoid}, v::Ptr{Cvoid}) = Cint(7)

function _fe_copy_string_contents(
    env::Ptr{Cvoid}, v::Ptr{Cvoid}, buf::Ptr{UInt8}, len::Ptr{Int}
)
    s = _fe_obj(v)
    s isa String || return false
    if buf != C_NULL
        bytes = UInt8[codeunits(s); 0x00]
        unsafe_copyto!(buf, pointer(bytes), length(bytes))
    end
    unsafe_store!(len, ncodeunits(s) + 1)
    return true
end

_fe_signal(env::Ptr{Cvoid}, sym::Ptr{Cvoid}, data::Ptr{Cvoid}) =
    (push!(_fe_signalled, _fe_obj(sym) => _fe_value(data)); nothing)

function _fe_make_function(env::Ptr{Cvoid}, min::Int, max::Int, f::Ptr{Cvoid}, doc::Cstring,
    data::Ptr{Cvoid})
    return _fe_new((min, max, f))
end

const _fe_table = fill(Ptr{Cvoid}(C_NULL), 40)
const _fe_runtime = fill(Ptr{Cvoid}(C_NULL), 3)
_fe_get_environment(runtime::Ptr{Cvoid}) = Ptr{Cvoid}(pointer(_fe_table))

# A `@cfunction` signature names no local variable.
const V = Ptr{Cvoid}

"Fill the two tables (pointers live only in this process), forget the heap."
function _fe_reset!()
    empty!(_fe_heap)
    empty!(_fe_symbols)
    empty!(_fe_functions)
    empty!(_fe_signalled)
    empty!(_fe_provided)
    s = LK.emacs_env_slot
    set(slot, p) = (_fe_table[slot + 1] = p)
    set(s.non_local_exit_signal, @cfunction(_fe_signal, Cvoid, (V, V, V)))
    set(s.make_function, @cfunction(_fe_make_function, V, (V, Int, Int, V, Cstring, V)))
    set(s.funcall, @cfunction(_fe_funcall, V, (V, V, Int, Ptr{V})))
    set(s.intern, @cfunction(_fe_intern, V, (V, Cstring)))
    set(s.type_of, @cfunction(_fe_type_of, V, (V, V)))
    set(s.is_not_nil, @cfunction(_fe_is_not_nil, Bool, (V, V)))
    set(s.eq, @cfunction(_fe_eq, Bool, (V, V, V)))
    set(s.extract_integer, @cfunction(_fe_extract_integer, Int64, (V, V)))
    set(s.make_integer, @cfunction(_fe_make_integer, V, (V, Int64)))
    set(s.extract_float, @cfunction(_fe_extract_float, Cdouble, (V, V)))
    set(s.make_float, @cfunction(_fe_make_float, V, (V, Cdouble)))
    set(s.copy_string_contents,
        @cfunction(_fe_copy_string_contents, Bool, (V, V, Ptr{UInt8}, Ptr{Int})))
    set(s.make_string, @cfunction(_fe_make_string, V, (V, Ptr{UInt8}, Int)))
    set(s.open_channel, @cfunction(_fe_open_channel, Cint, (V, V)))
    _fe_runtime[3] = @cfunction(_fe_get_environment, V, (V,))
    return nothing
end

"Call the function `defalias`ed to `name`, as Emacs does; the answer as Julia data."
function _fe_call(name::Symbol, args...)
    min, max, f = _fe_functions[name]
    @assert min <= length(args) && (max < 0 || length(args) <= max)
    argv = Ptr{Cvoid}[_fe_make(a) for a in args]
    r = GC.@preserve _fe_table argv ccall(f, Ptr{Cvoid},
        (Ptr{Cvoid}, Int, Ptr{Ptr{Cvoid}}, Ptr{Cvoid}),
        pointer(_fe_table), length(argv), pointer(argv), C_NULL)
    return r == C_NULL ? :NULL : _fe_value(r)
end

#                    ******************************
#                    *           TESTS            *
#                    ******************************

const _SWT_PL = """
s_t(1, a).
s_t(2, "s").
s_t(3, 12).
s_t(4, 1.5).
s_t(5, []).
s_t(6, [1,b]).
s_t(7, f(a,1,g("x"))).
s_t(8, _).
s_mem([X|_], X).
s_mem([_|T], X) :- s_mem(T, X).
s_id(X, X).
s_rev(got(X), X).
s_throw(_, _) :- throw(oops).
s_call0(_, V) :- sweep_funcall("nums", V).
s_call1(X, V) :- sweep_funcall("wrap", X, V).
s_perm(_, E) :-
    catch(sweep_funcall("nums", _),
          error(permission_error(sweep_funcall, elisp_environment, "nums"), _), E = caught).
s_fd(Fd, ok) :- sweep_fd_open(Fd, S), format(S, "hi", []), close(S).
"""

"A database of term type `T` with the goals above and the three predicates, as the engine `sweep_state` names."
function _swt_with(f, ::Type{T}) where {T}
    mktempdir() do dir
        path = joinpath(dir, "s13sweep.pl")
        write(path, _SWT_PL)
        gd = LK.PL_global_data{T}()
        gd.halt_exit = false
        ld = LK.PL_local_data{T}(gd)
        for (k, e) in enumerate(LK.sweep_extension)
            LK.PL_register_foreign(gd, ld, e.predicate_name, Int(e.arity),
                LK._EXT_SWEEP_FIRST + k, e.flags)
        end
        st, ball = LK.load_file!(gd, ld, path)
        @test st === :ok && ball === nothing
        _fe_reset!()
        @test LK.sweep_emacs_module_init(Ptr{Cvoid}(pointer(_fe_runtime))) == 0
        LK.sweep_state.ld = ld
        LK.sweep_state.sweep_thread_id = LK.PL_thread_self(ld)
        try
            f(ld)
        finally
            LK.sweep_state.ld = nothing
            LK.sweep_state.env_stack = nothing
            LK.sweep_state.sweep_thread_id = -1
        end
    end
    return nothing
end

_swt_open(pred::String, input, rest...) =
    _fe_call(Symbol("sweeprolog-open-query"), "user", "user", pred, input, rest...)
_swt_next() = _fe_call(Symbol("sweeprolog-next-solution"))
_swt_cut() = _fe_call(Symbol("sweeprolog-cut-query"))
_swt_close() = _fe_call(Symbol("sweeprolog-close-query"))

"Open `pred(input, Out)`, take one solution, cut."
function _swt_first(pred::String, input)
    @test _swt_open(pred, input) === :t
    r = _swt_next()
    @test _swt_cut() === :t
    return r
end

const _SWT_NIL = Any[]

@testset "test_s13sweep: sweep_emacs_module_init [$(nameof(_SWT))]" begin
    _swt_with(_SWT) do ld
        @test sort!(collect(keys(_fe_functions))) == Symbol.(
            "sweeprolog-" .* [
                "cleanup", "close-query", "cut-query", "initialize", "initialized-p",
                "next-solution", "open-channel", "open-query"]
        )
        @test _fe_functions[Symbol("sweeprolog-initialize")][1:2] == (1, -2)
        @test _fe_functions[Symbol("sweeprolog-open-query")][1:2] == (4, 5)
        @test _fe_provided == [Symbol("sweep-module")]
        @test _fe_call(Symbol("sweeprolog-open-channel"), :t) === 7
    end
end

@testset "test_s13sweep: term_to_value [$(nameof(_SWT))]" begin
    _swt_with(_SWT) do ld
        last(v) = :! => v
        @test _swt_first("s_t", 1) == last(:atom => "a")
        @test _swt_first("s_t", 2) == last("s")
        @test _swt_first("s_t", 3) == last(12)
        @test _swt_first("s_t", 4) == last(1.5)
        @test _swt_first("s_t", 5) == Any[:!]                       # (! . nil) is (!)
        @test _swt_first("s_t", 6) == Any[:!, 1, :atom => "b"]      # (! 1 (atom . "b"))
        @test _swt_first("s_t", 7) == Any[:!, :compound, "f", :atom => "a", 1,
            Any[:compound, "g", "x"]]
        @test _swt_first("s_t", 8) == last(:variable)
    end
end

@testset "test_s13sweep: value_to_term [$(nameof(_SWT))]" begin
    _swt_with(_SWT) do ld
        @test _swt_first("s_id", "héllo") == (:! => "héllo")
        @test _swt_first("s_id", 42) == (:! => 42)
        @test _swt_first("s_id", 2.5) == (:! => 2.5)
        @test _swt_first("s_id", :nil) == Any[:!]
        @test _swt_first("s_id", Any[1, "a", Any[2]]) == Any[:!, 1, "a", Any[2]]
        @test _swt_open("s_id", :t) == _SWT_NIL                      # a symbol other than nil: no query
        @test _swt_next() === :NULL
    end
end

@testset "test_s13sweep: open, next, cut, close [$(nameof(_SWT))]" begin
    _swt_with(_SWT) do ld
        @test _swt_open("s_mem", [1, 2, 3]) === :t
        @test _swt_next() == (:t => 1)
        @test _swt_next() == (:t => 2)
        @test _swt_next() == (:t => 3)
        @test _swt_next() == _SWT_NIL
        @test _swt_close() === :t
        @test LK.sweep_state.env_stack === nothing
        @test isempty(_fe_signalled)

        for finish in (_swt_next, _swt_cut, _swt_close)
            empty!(_fe_signalled)
            @test finish() === :NULL
            @test _fe_signalled == [:error => Any["No current query"]]
        end

        @test _swt_open("s_mem", [1, 2]) === :t
        @test _swt_next() == (:t => 1)
        @test _swt_open("s_mem", [7, 8]) === :t                      # a query inside a query
        @test _swt_next() == (:t => 7)
        @test _swt_cut() === :t
        @test _swt_next() == (:t => 2)
        @test _swt_close() === :t

        @test _swt_open("s_rev", 5, :t) === :t                       # ARG5: the output comes first
        @test _swt_next() == Any[:!, :compound, "got", 5]
        @test _swt_close() === :t

        @test _swt_open("s_throw", 1) === :t
        @test _swt_next() == (:exception => (:atom => "oops"))
        @test _swt_close() === :t
    end
end

@testset "test_s13sweep: sweep_funcall and sweep_fd_open [$(nameof(_SWT))]" begin
    _swt_with(_SWT) do ld
        @test _swt_first("s_call0", 0) == Any[:!, 1, 2]
        @test _swt_first("s_call1", 3) == Any[:!, "wrapped", 3]
        LK.sweep_state.sweep_thread_id = -1
        @test _swt_first("s_perm", 0) == (:! => (:atom => "caught"))
        LK.sweep_state.sweep_thread_id = LK.PL_thread_self(ld)

        mktemp() do path, io
            fd = ccall(:dup, Cint, (Cint,), Base.fd(io))
            @test _swt_first("s_fd", Int(fd)) == (:! => (:atom => "ok"))
            @test read(path, String) == "hi"
        end
    end
end

@testset "test_s13sweep: initialize, initialized-p, cleanup [DefaultTerm]" begin
    _fe_reset!()
    @test LK.sweep_emacs_module_init(Ptr{Cvoid}(pointer(_fe_runtime))) == 0
    initialized() = _fe_call(Symbol("sweeprolog-initialized-p"))
    @test initialized() == _SWT_NIL
    @test _swt_open("atom_length", "ab") === :NULL
    @test _fe_signalled == [:error => Any["Prolog is not initialized"]]
    @test _fe_call(Symbol("sweeprolog-initialize"), "swipl") === :t
    @test initialized() === :t
    @test _swt_open("atom_length", "ab") === :t
    @test _swt_next() == (:! => 2)
    @test _swt_close() === :t
    @test _fe_call(Symbol("sweeprolog-cleanup")) === :t
    @test initialized() == _SWT_NIL
end
