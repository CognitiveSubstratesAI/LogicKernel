# ORIGINAL: S13XSYNCR — no swipl-devel counterpart.
# tools/mutants/S13XSYNCR.py — the mutation list of xpce's step from 10.1.20 to 11.1.0 (all but the terminal). Run in CI by
# tools/mutate_ci.py; each `old` occurs EXACTLY once.

T = "packages/xpce/test/test_%s.jl"
SRC = "packages/xpce/src/"
SCROLL = [T % "scrollbar"]
DECORATE = [T % "decorate", T % "window"]
INPUT = [T % "sdlinput"]
STREAM = [T % "sdlstream"]
SOCKET = [T % "socket"]
TEXT = [T % "textimage", T % "editor"]
KEYS = [T % "keybinding"]
BUFFER = [T % "textbuffer"]
MENUBAR = [T % "menubar"]
TARGETS = SCROLL + DECORATE + INPUT + STREAM + SOCKET + TEXT + KEYS + BUFFER + MENUBAR + [
    T % n for n in ("tabstack", "object", "size", "var", "interface", "sdlevent", "sdlframe", "sdlwindow", "sdlcursor", "sdlaudio", "h")
]

MUTANTS = [
    dict(id="XS1 the thumb is as wide as the bar only (KILL: test_scrollbar.jl, the thumb)", file=SRC + "gra/scrollbar.jl", targets=SCROLL,
         old="            min_bubble = 2 * breadth\n", new="            min_bubble = breadth\n"),
    dict(id="XS2 the thumb ends before the end (KILL: test_scrollbar.jl, the thumb)", file=SRC + "gra/scrollbar.jl", targets=SCROLL,
         old="Float64(start) / Float64(len - view)", new="Float64(start) / Float64(len)"),
    dict(id="XS3 the top of the thumb goes to the pointer (KILL: test_scrollbar.jl, the place)", file=SRC + "gra/scrollbar.jl", targets=SCROLL,
         old="bi.bar_start - div(bi.length, 2)) * 1000", new="bi.bar_start) * 1000"),
    dict(id="XS4 a missing bar is a scroll bar (KILL: test_decorate.jl, a wheel)", file=SRC + "win/window.jl", targets=DECORATE,
         old="sb !== nothing && notNil(sb) ?", new="sb !== nothing ?"),
    dict(id="XS5 the watcher thread is not waited for (KILL: test_sdlinput.jl, the watcher thread stops)", file=SRC + "sdl/sdlinput.jl", targets=INPUT,
         old="        SDL_WaitThread(S.watcher_thread, C_NULL)\n", new="        nothing\n"),
    dict(id="XS6 an event of the former object is taken (KILL: test_sdlstream.jl, events)", file=SRC + "sdl/sdlstream.jl", targets=STREAM,
         old="user.data2 != watch_data(watch) && return true", new="false && return true"),
    dict(id="XS7 the side that closes last leaves the socket (KILL: test_sdlstream.jl, closing a socket)", file=SRC + "sdl/sdlstream.jl", targets=STREAM,
         old="                closesock(s.rdfd)\n", new="                nothing\n"),
    dict(id="XS8 the mode of a server socket is the umask's (KILL: test_socket.jl, a server)", file=SRC + "unx/socket.jl", targets=SOCKET,
         old="            if rval == 0\n                path", new="            if rval != 0\n                path"),
    dict(id="XS9 nothing to accept is an error (KILL: test_socket.jl, a server)", file=SRC + "unx/socket.jl", targets=SOCKET,
         old="Libc.errno() == Libc.EAGAIN && return FAIL", new="Libc.errno() == Libc.EAGAIN && nothing"),
    dict(id="XS9b another error than EAGAIN is nothing to accept (KILL: test_socket.jl, a server)", file=SRC + "unx/socket.jl", targets=SOCKET,
         old="Libc.errno() == Libc.EAGAIN && return FAIL", new="Libc.errno() == Libc.EBADF && return FAIL"),
    dict(id="XS9c no error of accept() is told (KILL: test_socket.jl, a server)", file=SRC + "unx/socket.jl", targets=SOCKET,
         old="Libc.errno() == Libc.EAGAIN && return FAIL", new="return FAIL"),
    dict(id="XS10 the last character is the place behind it (KILL: test_textimage.jl, scrolling)", file=SRC + "txt/textimage.jl", targets=TEXT,
         old="return l.var\"end\" > l.start ? l.var\"end\" - 1 : l.start", new="return pos"),
    dict(id="XS11 the index is not clipped to the text (KILL: test_editor.jl, scrolling)", file=SRC + "txt/editor.jl", targets=TEXT,
         old="centerTextImage(e.text_image, normalise_index_editor(e, pos), screenline)", new="centerTextImage(e.text_image, pos, screenline)"),
    dict(id="XS12 every table inserts (KILL: test_keybinding.jl, lookup)", file=SRC + "txt/keybinding.jl", targets=KEYS,
         old="c >= 128 && inserts_printable(kb) &&", new="c >= 128 &&"),
    dict(id="XS13 the anonymous table is kept (KILL: test_keybinding.jl, lookup)", file=SRC + "txt/keybinding.jl", targets=KEYS,
         old="    if notNil(name)\n        @assign kb name name", new="    if true\n        @assign kb name name"),
    dict(id="XS14 a change leaves the line it found (KILL: test_textbuffer.jl, LSP)", file=SRC + "txt/textbuffer.jl", targets=BUFFER,
         old="    if where_ < tb.lsp_sol ", new="    if false "),
    dict(id="XS15 the end of the text is remembered (KILL: test_textbuffer.jl, LSP)", file=SRC + "txt/textbuffer.jl", targets=BUFFER,
         old="    if off < tb.size\n        tb.lsp_line = ln", new="    if true\n        tb.lsp_line = ln"),
    dict(id="XS16 the line comment is not inherited (KILL: test_textbuffer.jl, LSP)", file=SRC + "txt/syntax.jl", targets=BUFFER,
         old="@assign t line_comment def.line_comment", new="@assign t line_comment NIL"),
    dict(id="XS17 the popups keep their bar (KILL: test_menubar.jl, members)", file=SRC + "men/menubar.jl", targets=MENUBAR,
         old="        p.context == mb && @assign p context NIL\n    end\n\n    clearChain", new="        nothing\n    end\n\n    clearChain"),
    dict(id="XS18 the labels stay where they were (KILL: test_tabstack.jl, the labels)", file=SRC + "men/tabstack.jl", targets=[T % "tabstack"],
         old="    sendPCE(ts, NAME_layoutLabels)\nend\n", new="end\n"),
    dict(id="XS19 a number object is no number (KILL: test_object.jl, references)", file=SRC + "ker/object.jl", targets=[T % "object"],
         old="return toInt(PceNumber(value).value)", new="return value"),
    dict(id="XS20 the height goes by the width (KILL: test_size.jl, sizes)", file=SRC + "adt/size.jl", targets=[T % "size"],
         old="    if notDefault(h)\n        @assign s h h", new="    if notDefault(w)\n        @assign s h h"),
    dict(id="XS21 the old value keeps its reference (KILL: test_var.jl, a binding)", file=SRC + "msg/var.jl", targets=[T % "var"],
         old="    isObject(old) && delCodeReference(old)\n", new=""),
    dict(id="XS22 a method handle is read as a term (KILL: test_interface.jl, put_object)", file="packages/xpce/swipl/interface.jl", targets=[T % "interface"],
         old='pceInstanceOf(obj, S_pl2xpce.ClassProlog) &&\n            return PL_put_term(ld', new="return PL_put_term(ld"),
    dict(id="XS23 xpce paints while it is busy (KILL: test_sdlframe.jl, live resize)", file=SRC + "sdl/sdlframe.jl", targets=[T % "sdlframe"],
         old="(GD.XPCE_mt && pceMTOwnsLock())", new="false"),
    dict(id="XS24 a handled event stays (KILL: test_sdlevent.jl, an event is freed)", file=SRC + "sdl/sdlevent.jl", targets=[T % "sdlevent"],
         old="        delCodeReference(ev)\n        freeableObj(ev)\n    end\n\n    return rc", new="        delCodeReference(ev)\n    end\n\n    return rc"),
    dict(id="XS25 a newer flash ends early (KILL: test_sdlevent.jl, the end of a flash)", file=SRC + "sdl/sdlevent.jl", targets=[T % "sdlevent"],
         old="wfr !== nothing && wfr.flash_end_ms <= SDL_GetTicks()", new="wfr !== nothing"),
    dict(id="XS26 the flash has no reference (KILL: test_sdlwindow.jl, flash)", file=SRC + "sdl/sdlwindow.jl", targets=[T % "sdlwindow"],
         old="    addCodeReference(fr)               # released by MY_EVENT_FLASH_END", new="    # released by MY_EVENT_FLASH_END"),
    dict(id="XS27 a destroyed cursor stays in the list (KILL: test_sdlcursor.jl, an animated cursor)", file=SRC + "sdl/sdlcursor.jl", targets=[T % "sdlcursor"],
         old="        unregister_animated_cursor(c)\n", new=""),
    dict(id="XS28 the devices stay open at halt (KILL: test_sdlaudio.jl)", file=SRC + "sdl/sdlaudio.jl", targets=[T % "sdlaudio"],
         old="        a.stopped = true\n        close_device(a)\n        a = a.next\n", new="        a.stopped = true\n        a = a.next\n"),
    dict(id="XS29 any length of a sequence is taken (KILL: test_h.jl)", file=SRC + "txt/utf8.jl", targets=[T % "h"],
         old="(code < utf8_min_code[n + 1] || code > UNICODE_MAX)", new="(code > UNICODE_MAX)"),
    dict(id="XS30 a surrogate is a character (KILL: test_h.jl)", file=SRC + "txt/utf8.jl", targets=[T % "h"],
         old="IS_UTF16_SURROGATE(code) ? Int(UTF8_MALFORMED_REPLACEMENT) : code", new="code"),
]
