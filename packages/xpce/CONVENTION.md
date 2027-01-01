# How packages/xpce is ported (FINAL, step S13XPCE0B)

Upstream: swipl-devel packages/xpce at 5d3ebfc0075c15a9e2c99d131ec15b1c169c2ab8 (11.1.0). Class: "platform/GUI, written, part of the kernel": it is
compiled with the package LogicKernel, and its tests run in CI (S13XJOIN).
Read a file with `git -C ~/dev-zone/swipl-devel/packages/xpce show 5d3ebfc0075c:src/<dir>/<file>`.
The code behind sections 3 to 5 is `packages/xpce/src/h/objects.jl`; a stand-alone trial of it passed on Julia 1.13.5
(21 checks, no method ambiguity: typed reads infer and do not allocate, casts, NULL, number slots, embedded strings, `@pce`, `@assign`).

## 1. Files

* Own submodule `XPCE`, file `packages/xpce/src/XPCE.jl`. Its include list is COMPLETE and in order; a file that does not exist
  yet is skipped. Nobody edits it to add a file. src/LogicKernel.jl includes it, before src/pl-load.jl (its table has the install
  function of `pl2xpce`) and src/pl-ext.jl (its tables have the predicates); every name of the kernel xpce imports is defined above that
  place. Nothing of XPCE is imported into the kernel. `UNDER_KERNEL` says whether the module
  is loaded inside LogicKernel; the files of packages/xpce/swipl are included only then.
* One Julia file per C file, same directory and stem: `src/ker/object.c` -> `packages/xpce/src/ker/object.jl`,
  `src/h/kernel.h` -> `packages/xpce/src/h/kernel.jl`. No file for the header of a C file
  that only has its prototypes (Julia needs none).
* Headers outside h/: the types, macros and constants of ALL headers of one directory go into one file `<dir>/headers.jl`,
  included before the directory's C files. Its first lines are `# ORIGINAL: the headers of src/<dir>` and one
  `# UPSTREAM-PARTS: swipl-devel packages/xpce/src/<dir>/<file>.h @ 5d3ebfc0075c` per header a marker of the file cites, then
  their `# COPYRIGHT:` lines. (So nobody touches SPLIT_PORTS in tools/port_check.jl.)
* First lines of a ported file:

      # UPSTREAM: swipl-devel packages/xpce/src/adt/area.c @ 5d3ebfc0075c
      # CLASS: code
      # COPYRIGHT: Copyright (c)  1985-2002, University of Amsterdam
      # allow-new-artifact: packages/xpce C port (Phase 1)

  The COPYRIGHT lines are copied from that very file, character for character.
* One marker per definition: `# PORT: area.c initialiseArea`, `# PORT: kernel.h area as Area`, `# PORT: type.c foo as foo_type`.
  The line after it (or after its docstring) is the definition. The base name in a marker only has to be one of the files the
  header lines name, so equal base names in two directories are no problem.
* Alternatives of one build are chosen by `Sys.iswindows()` / `Sys.isapple()` in XPCE.jl, their names stay equal: msw/ against
  unx/process and sdl/, `vid_ffmpeg` / `vid_mf` / `vid_avf`, the inline stubs of sdlmenubar.h against sdlmenubar.c. Other `#ifdef`s: write
  the branch CMake takes on Linux with SDL3; Windows and Apple branches stay as `@static if`.
* Test of a file: `packages/xpce/test/test_<stem>.jl` (CI runs each in a process of its own over the compiled package,
  test/xpce_units.jl, on_package.jl; alone it loads XPCE.jl without the kernel). First line `# ORIGINAL: …`, then
  `include(joinpath(@__DIR__, "..", "src", "XPCE.jl"))`. No term type: xpce objects hold no terms.
* The pin line `xpce:` in tools/SWIPL_VERSION, the NOTICE entry and h/ belong to S13XPCE0B.

## 2. Names

* A C name stays, unless a rule below changes it. Exact and complete lists, computed over src/:
  * Clash with a Julia type: prefix `Pce`: PceAny PceDict PceFunction PceInt PceMethod PceNumber PceReal PceRegex PceSymbol PceTimer PceTuple
    PceType PceVector, and PceMatrix (gra/device.c). (PceObject and PceString are upstream's own names.)
  * Clash with a Julia function: suffix `PCE`: getPCE (upstream's own #define, as sendPCE and toStringPCE), minPCE, maxPCE, divPCE,
    isqrtPCE, reducePCE, stripPCE, fetchPCE. `assert(x)` is `@pceassert x`. C library calls (stat, open, readdir, mkdir, ...) are
    Julia's own functions or a `@ccall`.
  * `T_…` arrays: ALWAYS `T_<name>_<file stem>`: `T_initialise_area`.
  * Static functions with one name in two files: EVERY one is `<name>_<file stem>`: add_colour alive compute_label end_of_line fill_line
    frame_colorspace frame_menu_bar getIf getManIdClass getManIndicatorClass icon_size label_text nextBucketSize normalise_index open_audio
    start_of_line table_of_cell write_buffer; and update_area of sdl/sdldisplay.c (h/graphics.h has a struct of that name).
  * Macros with one name in two files, same rule: ALLOCSIZE BOUNDS BYTES_PER_DOUBLE Before Before_i Changed InitAreaA InitAreaB OsError Round
    UArg WindowOfEvent istbA swap.
  * Static variables, same rule: context double_byte_order handles, and the four tables var_/send_/get_/rc_resizeGesture with
    resizeGesture_termnames (evt/resizegesture.c, evt/resizetabslice.c).
* A name that is a Julia keyword: a local variable or argument gets a trailing `_` (`end_`); a struct field is declared
  `var"function"::Union{Nothing, SendFunc}` and used as `m.function`.
* `NAME_foo` stays `NAME_foo`: a constant of h/names.jl, which tools/gen_xpce_names.py writes with every NAME_* of the source (2817 at 11.0.4, compared
  with the output of upstream's find_names.c: equal). Nobody edits h/names.jl.

## 3. Values

| C | Julia |
|---|---|
| `Any`; `void *` that is an object | `PceAny` = `Union{Nothing, TaggedNum, instance}`; `nothing` is NULL |
| `Int`, `Num` (typedefs of `Any`) | `PceInt`, `Num`: the same type as `PceAny`, because DEFAULT, NIL and functions are passed in them |
| the number itself | `TaggedNum`: a DOUBLE with its lowest bit set. `toInt(i::Int)`, `valInt(x)`, `toNum(d)`, `valNum(x)`, `isInteger(x)` |
| `int`, `long`, `intptr_t`, `size_t` | `Int` (Julia's); `unsigned` arithmetic that wraps: `UInt32` / `UInt` |
| `double` | `Float64` |
| `float` (a local variable, a field, an array) | `Float32`: C rounds at every store, and `float * float` stays single; `f * 1.5` is a double in C, so write `Float64(f) * 1.5` |
| `status` | `Bool` (`status` is an alias), `SUCCEED`, `FAIL`; `fail` in a function that returns a pointer is `return nothing` |
| `char *` text | `String`; may be NULL: `Union{Nothing, String}` |
| `charA *`, `charW *` into a text | `Vector{charA}` / `Vector{charW}` and an `Int` position |
| `PceString`, `string` | `PceString`, one mutable struct (h/str.jl); `&name->data` is `name.data` |
| `Any *av` with `int ac` | `av::AbstractVector{PceAny}` and `ac::Int`, both kept; `av+1` is `@view av[2:end]` |
| `Any *field`, the address of a slot | the word number, an `Int` from 0 (`slotindex(Area, :x)`) |
| `T *result` (out parameter) | `Ref{T}`, read as `r[]` |
| a C function pointer or a host's handle where an `Any` is wanted | `convert(PceAny, p)` (`pointer_record`, one record per pointer); back: `SeekFunction(x)` |
| a struct that is no class (`struct cell`, `text_line`, ...) | `mutable struct` with C's name; the pointer to it is the object |

* `if ( (x = getFoo(..)) )` is `(x = getFoo(..)) !== nothing`. Pointers are compared with `==` or `EQ(a, b)` (both compare the record);
  `===` only with `nothing`.
* `TRY(g)`, `EXISTS(x)`, `DONE(g)` are `@TRY g`, `@EXISTS x`, `@DONE g` in functions that return `status`; where a pointer is
  returned write `g || return nothing`.
* `NIL DEFAULT CLASSDEFAULT ON OFF ZERO ONE TWO` are constants, `isNil notNil isDefault notDefault isOn isOff` functions.
* Array elements: C's `v->elements[i]` is `v.elements[i + 1]`.
* `Cprintf(fmt, …)`, `errorPce(…)`, `send(o, NAME_x, a, b, EAV)` = `sendPCE(o, NAME_x, a, b)`: C's variable arguments without the EAV.
* `sizeof(struct area)` is `structsize(Area)`, C's number of bytes. Memory of things that are no objects is Julia's: no `alloc`/`unalloc` for
  them, but a C function that only frees stays (it clears the field).

## 4. Objects

* One record for every object, C's `struct instance`: `flags`, `references`, `address`, `slots`, `class`. Reason: C casts between
  structs that share a prefix, and Prolog makes subclasses with more slots at run time.
* A C pointer type is a view of the record: `Area(x)` is `(Area)x`, never a copy, never checked. `instance(p)` / `Instance(p)` takes the
  record out. A cast of a number or of NULL throws: declare such a variable `PceAny` or `Union{Nothing, Area}`.
* Structs are declared as in C, `ABSTRACT_…` by name:

      @ABSTRACT struct ABSTRACT_VARIABLE
          ABSTRACT_BEHAVIOUR
          group::Name
          type::PceType
      end
      # PORT: kernel.h variable as Variable
      @NewClass struct Variable
          ABSTRACT_VARIABLE
      end

  All structs of h/*.h are in h/ (S13XPCE0B). A struct declared in a C file is declared in that file. Word offsets equal C's.
* The declared type of a field decides how its word is read: `PceAny`, a view (`Name`: a NULL word reads as `nothing`, so a field upstream
  tests for NULL needs no other type), a number (`Int`, `UInt`, `Float64`, a fresh object has 0), `Union{Nothing, X}` for any other C pointer or function
  pointer, `PceString` (the struct itself, two words).
* `o.s = v` is C's `o->s = v` and `qassign`. `assign(o, s, v)` is `@assign o s v`: only this one counts references.
* `obj->class` is `obj.class` (a `Class`); `flags`, `references`, `slots` likewise. Macros of flags and references keep their names and values.

## 5. Functions, methods, tables

* EVERY C function is written `@pce function f(gr::Graphical, v::PceAny)::status … end`: argument types and result type as in C, by the
  table above. The macro adds a second method that converts its arguments, so callers write no casts; results, typed locals
  (`a::Area = x`) and field stores convert too. A C name has one number of arguments. `void` is `::Nothing`. Functions with variable
  arguments are written without `@pce`.
* `static inline` and macros with arguments: `@inline` functions; a macro that takes code (`for_chain`, `withArgs`, `ServiceMode`, `DEBUG`) is a
  Julia macro of the same name: `@for_chain ch val begin … end`.
* Function pointers: `SendFunc(f)`, `GetFunc(f)`, called with `callSend(fp, args...)::Bool` and `callGet(fp, args...)::PceAny`.
  A function in any other field, static or table (a call-back of the host, an exit hook): `callField(R, f, args...)`, `R` the result C declares,
  `Nothing` for `void`. Never `x.f(args...)`: `packages/xpce/test/field_calls.jl` lists every such place with its C line, and a test holds it to
  the source, so a new place gets a row there and one in `test_field_calls.jl`.
* Tables are constants with upstream's names and rows:

      const var_area = vardecl[
          IV(NAME_x, "int", IV_GET, NAME_position, "X of area"),
      ]
      const send_area = senddecl[
          SM(NAME_initialise, 4, T_initialise_area, initialiseArea, DEFAULT, "Create from X, Y, W, H"),
      ]
      const area_decls = ClassDecl(var_area, send_area, get_area, rc_area, 4, area_termnames)

  NULL is `nothing`; an empty table (`#define rc_area NULL`) is `nothing`. A row that names a function of a LATER file writes
  `@later fixArea`, which is `(args...) -> fixArea(args...)`.
* Names of h/ that differ from C's: the type of what a `hostHandle` points to is `HostPointer` (`HostObject()` is itf/host.c's function).
* Streams (`Sgetcode`, `IOENC`, `ENC_UTF8`, `EOF`, ...) come from h/stream.jl; loaded without LogicKernel only the types and constants exist.
* `goto` is `@goto`; `switch` is `if`/`elseif` in C's order.
* A function of a later file is called by its C name as is. Do not write a stand-in.
* A type is different: Julia reads the types of fields and of signatures when the file loads. A type that a LATER file declares is `PceAny`
  in a field, and in an argument when no order of the files helps.

## 6. State

* What the h/ headers declare GLOBAL is a field of the one object `GD` (h/state.jl, S13XPCE0B): `ClassArea` is `GD.ClassArea`, `TypeInt` is
  `GD.TypeInt`, `PCE` is `GD.PCE`; `ClassArea == NULL` is `!isdefined(GD, :ClassArea)`. The variables of h/thread.h belong to the task and keep their
  C meaning: `TheThreadData().answer_stack`.
* Changing statics of a C file (also those inside functions) are the fields of `mutable struct <stem>_state` in that file, with
  `const S_<stem> = <stem>_state()` right after it: `S_name.buckets`. No other file and no list is touched.
* `markAnswerStack(mark)` is `mark = markAnswerStack()`; `rewindAnswerStack(mark, obj)` as in C.
* A `WsRef` and the `void *` to a struct of sdl/ are `WsRef` = `Union{Nothing, WsStruct}`: such a struct is declared `mutable struct x <: WsStruct`.
* Upstream's `LOCK()`/`UNLOCK()` stay where they are.

## 7. Before handing back

Header and copyright lines, markers, one test file per C file (a few exact values worked out from the C, with the C line), the four
end checks of brief_common2.txt. Nothing is run by the step. The work packages: evidence/XPCE/packages.md in lk-channel.
