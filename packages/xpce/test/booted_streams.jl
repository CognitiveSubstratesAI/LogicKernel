# ORIGINAL: what the tests of itf/ share (host, hostdata, asfile, iostream, rc): booted_items.jl, streams of the kernel in memory
# (kernel_streams.jl), and the bytes of wide characters.
include("kernel_streams.jl")
include("booted_items.jl")

"Keeps `o`: a test holds one reference on it."
kept(o) = (X.addRefObj(o); o)
"The value of `f()` and the `errno` it left. Called twice: the first call compiles, which has its own `errno`."
function failing(f)
    f()
    r = f()
    e = Libc.errno()
    return (r, e)
end
"`f()` while @pce catches the error `id`; the value and the error seen."
function caught(f, id)
    pce = X.GD.PCE
    X.catchErrorPce(pce, id)
    r = f()
    X.catchPopPce(pce)
    return (r, pce.last_error)
end

"The bytes of `s` as wide characters."
wide(s) = collect(reinterpret(UInt8, Cwchar_t[Cwchar_t(ch) for ch in s]))
"The text of the first `n` bytes of `buf`, which are wide characters."
narrow(buf, n=length(buf)) = String([Char(ch) for ch in reinterpret(Cwchar_t, buf[1:n])])
const WCHAR = sizeof(Cwchar_t)

"A string object of any characters."
function text(s)
    p = X.PceString()
    X.str_set_utf8(p, s)
    return kept(X.StringObj(X.StringToString(p)))
end
buffer(s) = kept(X.TextBuffer(new(:ClassTextBuffer, text(s))))
chars(o) = String(
    Char[
        Char(X.str_fetch(X.StringObj(o).data, i)) for
        i in 0:(X.StringObj(o).data.s_size - 1)
    ]
)
content(tb) = chars(X.getContentsTextBuffer(tb, X.DEFAULT, X.DEFAULT))

"The object and the place in it that the stream `s` is over (C: `s->handle`)."
over(s) = s.filter[]::X.open_object
# the host answers no question and prints nothing of it
X.GD.TheCallbackFunctions.hostQuery = (what, value) -> false
