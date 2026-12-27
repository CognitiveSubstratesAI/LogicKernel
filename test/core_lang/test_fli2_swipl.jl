# ORIGINAL: white-box rows of FLI2 (src/pl-fli.jl): the gate of the API checks (pl-fli.h `validateAPI`, `valid_term_t`,
# `valid_user_term_t`, `valid_atom_t`, `valid_functor_t`, `valid_dict_key`) and pl-fli.c `_PL_yield_address`, `input_on_stream`
# on an unbooted database — no swipl-devel counterpart for a C call.
# test/core_lang/test_fli2_swipl.jl — what swipl 10.1.20 can answer is asked of it: the Prolog flag `validate_api` the gate reads
# is `true` by default, `false` under `swipl -O`, and a flag `set_prolog_flag/2` edits (run 2026-12-11, one `swipl -g` call each).
# The C calls cannot be made from Prolog, so their expected values are written from pl-fli.h:130-152 (the gate: a macro that
# runs `check_*` only when `validateAPI()` holds), pl-fli.c:4848-4854 (`_PL_yield_address`: the address OR `YIELD_PTR`), pl-fli.c:5686-5700
# (`input_on_stream`: `poll(fds, 1, 0) != 0` on `Sfileno(in)`) and pl-builtin.h:557-569 (`FRG_REDO_MASK` 0x03, `REDO_PTR` 0, `YIELD_PTR` 1).
# A bad handle ends the process through `PL_api_error` upstream; so does the kernel, here behind the halt seam,
# and the rows read the message. The messages themselves are NEXT10's rows (test_fli_next10_swipl.jl): here the
# gate is the subject, so each row asks "does the check run" by its message.
using Test, LogicKernel
const LK = LogicKernel

# TERM TYPES PER CHUNK: ALL — the FLI rides the term layer: src/pl-fli.jl, src/pl-inline.jl
include(joinpath(@__DIR__, "..", "term_under_test.jl"))
include(joinpath(@__DIR__, "..", "fatal_seam.jl"))
const _F2 = lk_term_type(Union{Int64, Float64, String, BigInt, Rational{BigInt}})
_f2a(x::String) = lk_sym(_F2, Symbol(x))

"A fresh engine without a boot and its database, a foreign frame open."
function _f2_engine()
    gd = LK.setupProlog(_F2)
    ld = LK.PL_local_data{_F2}(gd)
    LK.PL_open_foreign_frame(ld)
    return gd, ld
end

# every error these rows ask for is `PL_api_error` (pl-init.c `vsysError("API", …)`): the text after its prefix
"The text of the API error `f` ends the process with (`handle_text`, test/fatal_seam.jl), or `nothing` when it returns."
_f2_err(f, ld) = handle_text(f, ld)

# the three messages of `valid_term_t` (pl-fli.c), for the handle `t`
_f2_range(t) = "invalid term_t $t (out of range)"
_f2_freed(t) = "invalid term_t $t (freed)"
_f2_noframe(t) = "invalid term_t $t (not in any foreign frame)"

"A frame at `base` running the foreign predicate `name/arity` of the system module."
function _f2_frame(gd, ld, name::String, arity::Int, base::Int)
    def = LK.lookupProcedure(_f2a(name), arity, LK.MODULE_system(gd)).definition
    def.flags |= LK.P_FOREIGN
    fr = LK.pushFrame!(ld, base)
    ld.frames[fr].predicate = def
    ld.frames[fr].parent = 0
    return fr
end

const _F2_ON = (ld) -> LK.setPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)
const _F2_OFF = (ld) -> LK.clearPrologFlagMask!(ld, LK.PLFLAG_VALIDATE_API)

@testset "FLI2 validateAPI (pl-fli.h:138)" begin
    gd, ld = _f2_engine()
    # swipl 10.1.20: current_prolog_flag(validate_api, X) is true by default, false under -O, and set_prolog_flag edits it
    _F2_ON(ld)
    @test LK.validateAPI(ld) === true
    _F2_OFF(ld)
    @test LK.validateAPI(ld) === false
    _F2_ON(ld)
    @test LK.validateAPI(ld) === true
    # it reads the bit of validate_api and no other: ISO set with validate_api clear is false, and the reverse
    _F2_OFF(ld)
    LK.setPrologFlagMask!(ld, LK.PLFLAG_ISO)
    @test LK.validateAPI(ld) === false
    _F2_ON(ld)
    LK.clearPrologFlagMask!(ld, LK.PLFLAG_ISO)
    @test LK.validateAPI(ld) === true
    # the flag is the bit the kernel's own flag table binds to `validate_api` (src/os/pl-prologflag.jl): initPrologFlags! sets it
    # from `!cmdline.optimise` (pl-prologflag.c:2695-2698)
    @test LK.PLFLAG_VALIDATE_API == 37
end

@testset "FLI2 valid_term_t / valid_user_term_t (pl-fli.h:139-142)" begin
    gd, ld = _f2_engine()
    t = LK.PL_new_term_refs(ld, 1)
    # the gate open: a good handle passes, a bad one raises the message of its own check
    _F2_ON(ld)
    @test LK.valid_term_t(ld, t) === nothing
    @test LK.valid_user_term_t(ld, t) === nothing
    @test _f2_err(() -> LK.valid_term_t(ld, -1), ld) == _f2_range(-1)
    @test _f2_err(() -> LK.valid_user_term_t(ld, -1), ld) == _f2_range(-1)
    p = ld.lTop                                                 # above the frame's last reference: not on the stack
    @test _f2_err(() -> LK.valid_term_t(ld, p), ld) ==
        _f2_range(p)
    @test _f2_err(() -> LK.valid_user_term_t(ld, p), ld) ==
        _f2_range(p)
    saved = ld.slots[t + 1]
    ld.slots[t + 1] = LK.builtin_atom("term_t_free")
    @test _f2_err(() -> LK.valid_term_t(ld, t), ld) == _f2_freed(t)
    @test _f2_err(() -> LK.valid_user_term_t(ld, t), ld) == _f2_freed(t)
    # the gate closed: the same bad handles pass unchecked, no error whatever the handle is
    _F2_OFF(ld)
    for bad in (-1, p, t, ld.lMax + 7)
        @test LK.valid_term_t(ld, bad) === nothing
        @test LK.valid_user_term_t(ld, bad) === nothing
    end
    ld.slots[t + 1] = saved
    # each macro runs ITS check: a foreign predicate's argument is a term_t but no user term_t
    b = ld.lTop
    fr = _f2_frame(gd, ld, "f2_fa", 2, b)
    ld.environment_frame = fr
    a0 = LK.argFrameP(b, 0)
    ld.lTop = LK.argFrameP(b, 2)                                # the frame is on the stack
    _F2_ON(ld)
    @test LK.valid_term_t(ld, a0) === nothing
    @test _f2_err(() -> LK.valid_user_term_t(ld, a0), ld) ==
        _f2_noframe(a0)
    _F2_OFF(ld)
    @test LK.valid_user_term_t(ld, a0) === nothing
    ld.environment_frame = 0
    ld.nframes = 0
end

@testset "FLI2 valid_atom_t / valid_functor_t / valid_dict_key (pl-fli.h:143-150)" begin
    gd, ld = _f2_engine()
    a = LK._atom_word!(ld, _f2a("f2atom"))
    f = LK.lookupFunctorDef(ld.functors, a, 2)
    ti = (UInt64(5) << LK.LMASK_BITS) | LK.TAG_INTEGER | LK.STG_INLINE
    _F2_ON(ld)
    # a good handle passes
    @test LK.valid_atom_t(ld, a) === nothing
    @test LK.valid_functor_t(ld, f) === nothing
    @test LK.valid_dict_key(ld, a) === nothing
    # a bad one raises its own check's message: an atom word is no functor and a functor word no atom
    @test _f2_err(() -> LK.valid_atom_t(ld, f), ld) == "invalid atom_t $(f) (bad tag)"
    @test _f2_err(() -> LK.valid_functor_t(ld, a), ld) == "invalid functor_t $(a) (bad tag)"
    @test _f2_err(() -> LK.valid_atom_t(ld, ti), ld) == "invalid atom_t $(ti) (bad tag)"
    # check_dict_key checks a tagged integer key (and so fails) and lets an atom word through unchecked (pl-fli.c:243-247)
    @test _f2_err(() -> LK.valid_dict_key(ld, ti), ld) == "invalid atom_t $(ti) (bad tag)"
    out = LK.MK_ATOM(UInt64((@atomic ld.atoms.highest) + 1))
    @test _f2_err(() -> LK.valid_atom_t(ld, out), ld) ==
        "invalid atom_t $(out) (out of range)"
    @test LK.valid_dict_key(ld, out) === nothing
    # the gate closed: nothing is checked
    _F2_OFF(ld)
    for w in (f, a, ti, out, UInt64(0))
        @test LK.valid_atom_t(ld, w) === nothing
        @test LK.valid_functor_t(ld, w) === nothing
        @test LK.valid_dict_key(ld, w) === nothing
    end
end

@testset "FLI2 _PL_yield_address (pl-fli.c:4848-4854)" begin
    # ForeignYieldPtr(v) is (uintptr_t)v | YIELD_PTR (pl-builtin.h:565,569); the kernel's v is a pool index, shifted FRG_REDO_BITS
    @test LK.YIELD_PTR == 0x01
    @test LK.REDO_PTR == 0x00
    @test LK.FRG_REDO_MASK == 0x03
    @test LK.PL_yield_address(1) === UInt(0x05)                 # 1 << 2 | 1
    @test LK.PL_yield_address(5) === UInt(0x15)                 # 5 << 2 | 1
    @test LK.PL_yield_address(1000) === (UInt(1000) << 2) | UInt(1)
    for i in (1, 2, 3, 4, 77)
        w = LK.PL_yield_address(i)
        @test (w & LK.FRG_REDO_MASK) == LK.YIELD_PTR            # the low bits say "yield"
        @test (w >> LK.FRG_REDO_BITS) == UInt(i)                # the state is the rest
        r = LK.PL_retry_address(i)
        @test (r & LK.FRG_REDO_MASK) == LK.REDO_PTR             # a retry word says "redo pointer": the two differ
        @test w != r
        @test w & ~LK.FRG_REDO_MASK == r                        # and only in the tag
    end
    # no state: the index of a state is never 0 (as `PL_retry_address`'s)
    @test_throws AssertionError LK.PL_yield_address(0)
    @test_throws AssertionError LK.PL_yield_address(-3)
end

"A pipe: `(read_fd, write_fd)`."
function _f2_pipe()
    fds = zeros(Cint, 2)
    ccall(:pipe, Cint, (Ptr{Cint},), fds) == 0 || error("pipe(2) failed")
    return Int(fds[1]), Int(fds[2])
end
_f2_close(fd::Int) = ccall(:close, Cint, (Cint,), fd)
_f2_write(fd::Int, s::String) =
    ccall(:write, Int, (Cint, Ptr{UInt8}, Csize_t), fd, s, sizeof(s))
function _f2_read1(fd::Int)
    b = Ref{UInt8}(0)
    return ccall(:read, Int, (Cint, Ptr{UInt8}, Csize_t), fd, b, 1)
end

@testset "FLI2 input_on_stream's poll (pl-fli.c:5686-5700)" begin
    # `poll(fds, 1, 0) != 0` on a descriptor: an empty pipe has no event (the timeout is 0: no wait), a pipe with a byte has
    # POLLIN, a pipe whose write end is closed has POLLHUP, a closed descriptor POLLNVAL: each is a nonzero count
    r, w = _f2_pipe()
    @test LK._poll_input_ready(r) === false
    @test _f2_write(w, "x") == 1
    @test LK._poll_input_ready(r) === true
    @test _f2_read1(r) == 1
    @test LK._poll_input_ready(r) === false                     # drained again
    @test _f2_write(w, "yz") == 2
    @test _f2_read1(r) == 1
    @test LK._poll_input_ready(r) === true                      # one byte of two left
    @test _f2_read1(r) == 1
    @test LK._poll_input_ready(r) === false
    @test LK._poll_input_ready(w) === false                     # asks for POLLIN only: the write end of a pipe has none
    _f2_close(w)
    @test LK._poll_input_ready(r) === true                      # POLLHUP (peer closed): poll returns 1 (`!= 0`), the byte count is no matter
    _f2_close(r)
    @test LK._poll_input_ready(r) === true                      # a closed descriptor: POLLNVAL
    # a negative descriptor is skipped by poll(2): no event
    @test LK._poll_input_ready(-1) === false
end

@testset "FLI2 input_on_stream (pl-fli.c:5686-5700)" begin
    gd, ld = _f2_engine()
    # a stream the stream layer holds no descriptor for (`Sfileno` < 0 here, FILENO1): -1, which poll(2) skips
    s = LK.Sopen_string(Vector{UInt8}("abc"), 3, "r")
    @test LK._std_fileno(ld, s) == -1
    @test LK.input_on_stream(ld, s) === false
    # Sinput is descriptor 0: the stream answers for what is on fd 0. It is made to be a pipe for the rows (dup2) and restored.
    sin = LK.IOSTREAM()
    sin.flags = LK.SIO_STATIC | LK.SIO_INPUT
    sin.magic = LK.SIO_MAGIC
    sin.fileno = 0
    @test LK._std_fileno(ld, sin) == 0
    r, w = _f2_pipe()
    saved = Int(ccall(:dup, Cint, (Cint,), 0))
    try
        ccall(:dup2, Cint, (Cint, Cint), r, 0) == 0 || error("dup2(2) failed")
        @test LK.input_on_stream(ld, sin) === false             # nothing to read on the pipe
        @test _f2_write(w, "q") == 1
        @test LK.input_on_stream(ld, sin) === true              # a byte is there
        @test LK.input_on_stream(ld, s) === false               # the stream with no descriptor is not descriptor 0
        @test _f2_read1(0) == 1
        @test LK.input_on_stream(ld, sin) === false
        _f2_close(w)
        @test LK.input_on_stream(ld, sin) === true              # the write end closed: POLLHUP (peer closed)
    finally
        if saved >= 0
            ccall(:dup2, Cint, (Cint, Cint), saved, 0)
            _f2_close(saved)
        else
            _f2_close(0)
        end
        _f2_close(r)
    end
end
