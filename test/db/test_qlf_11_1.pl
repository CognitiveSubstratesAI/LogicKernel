/*  Part of SWI-Prolog

    Author:        Jan Wielemaker
    E-mail:        J.Wielemaker@vu.nl
    WWW:           www.swi-prolog.org
    Copyright (c)  2011-2025, University of Amsterdam
                              VU University Amsterdam
                              SWI-Prolog Solutions b.v.
    All rights reserved.

    Redistribution and use in source and binary forms, with or without
    modification, are permitted provided that the following conditions
    are met:

    1. Redistributions of source code must retain the above copyright
       notice, this list of conditions and the following disclaimer.

    2. Redistributions in binary form must reproduce the above copyright
       notice, this list of conditions and the following disclaimer in
       the documentation and/or other materials provided with the
       distribution.

    THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
    "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
    LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
    FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE
    COPYRIGHT OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
    INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
    BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
    LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
    CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT
    LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN
    ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
    POSSIBILITY OF SUCH DAMAGE.
*/

% MOVED, not vendored: the rows program_size, dynamic_transaction_flags, module_conflict_output,
% skipped_module_keeps_definition and unsigned_source_mark of swipl-devel tests/save/test_qlf.pl after V11.1.3
% (14f77da11, 5453fa9b5, 0944232a5, b1d539468, f3321f88d), non_bmp_string (d1f31798f) and short_read (abf0a5006). The vendored file is the pin's, byte for byte, and lacks
% them. The text of each row and of its helpers is upstream's.

:- module(test_qlf_11_1,
          [ test_qlf_11_1/0
          ]).
:- use_module(library(plunit)).
:- use_module(library(apply)).
:- use_module(library(lists)).
:- use_module(library(readutil)).

test_qlf_11_1 :-
    call_cleanup(run_tests([ qlf_11_1 ]), delete_private_dir).

:- dynamic
    private_dir_store/1,
    hook_dependency/2.

:- multifile
    prolog:qlf_dependency/2.

prolog:qlf_dependency(File, Dependency) :-
    hook_dependency(File, Dependency).

private_dir(Dir) :-
    private_dir_store(Dir),
    !.
private_dir(Dir) :-
    tmp_directory(test_qlf_11_1, Dir),
    asserta(private_dir_store(Dir)).

delete_private_dir :-
    forall(retract(private_dir_store(Dir)),
           delete_directory_and_contents(Dir)).

write_source(File, Text) :-
    setup_call_cleanup(
        open(File, write, Out),
        format(Out, '~s', [Text]),
        close(Out)).

remove_files(Files) :-
    forall(member(File, Files),
           catch(delete_file(File), _, true)).

compiled_file(Pl, Qlf) :-
    private_dir(Tmp),
    directory_file_path(Tmp, 'test_qlf_staleness.pl', Pl),
    file_name_extension(Base, pl, Pl),
    file_name_extension(Base, qlf, Qlf),
    write_source(Pl, "answer(42).\n"),
    remove_files([Qlf]),
    qcompile(Pl),
    unload_file(Pl).

compiled_with_dependency(Pl, Qlf, Dep) :-
    private_dir(Tmp),
    directory_file_path(Tmp, 'test_qlf_dependency.pl', Dep),
    write_source(Dep, "% what the compiled file copied\n"),
    retractall(hook_dependency(_, _)),
    setup_call_cleanup(
        assertz(hook_dependency(Pl, Dep)),
        compiled_file(Pl, Qlf),
        retractall(hook_dependency(_, _))).

:- begin_tests(qlf_11_1).

test(program_size,
     [ setup((tmp_file(qlf_size, Base),
              file_name_extension(Base, pl, Pl),
              file_name_extension(Base, qlf, Qlf))),
       cleanup((unload_file(Pl), remove_files([Pl,Qlf])))
     ]) :-
    setup_call_cleanup(
        open(Pl, write, Out),
        ( format(Out, ':- module(qlf_size, []).~n', []),
          forall(between(1,128,I), format(Out,'p(~d).~n',[I]))
        ), close(Out)),
    qcompile(Pl),
    module_property(qlf_size, program_size(Compiled)),
    load_files(Pl, [if(true), imports([])]),
    module_property(qlf_size, program_size(Compiled)),
    unload_file(Pl),
    module_property(qlf_size, program_size(Empty)),
    Compiled > Empty,
    load_files(Qlf, [imports([])]),
    module_property(qlf_size, program_size(Compiled)),
    load_files(Qlf, [if(true), imports([])]),
    module_property(qlf_size, program_size(Compiled)),
    unload_file(Pl),
    module_property(qlf_size, program_size(Empty)).

test(dynamic_transaction_flags,
     [ setup((tmp_file(qlf_flags, Base),
              file_name_extension(Base, pl, Pl),
              file_name_extension(Base, qlf, Qlf))),
       cleanup((unload_file(Pl), remove_files([Pl,Qlf])))
     ]) :-
    write_source(Pl, ":- module(qlf_flags, []).\n\c
                      :- dynamic local/1, shared/1.\n\c
                      :- '$notransact'(shared/1).\n\c
                      local(1).\nshared(1).\n"),
    qcompile(Pl),
    unload_file(Pl),
    load_files(Qlf, [imports([])]),
    snapshot((assertz(qlf_flags:local(2)), assertz(qlf_flags:shared(2)))),
    retract(qlf_flags:shared(2)),
    \+ qlf_flags:local(2).

test(module_conflict_output,
     [ setup((tmp_file(qlf_current, A), file_name_extension(A, pl, Pl),
              tmp_file(qlf_other, B), file_name_extension(B, pl, Other),
              file_name_extension(B, qlf, Qlf))),
       cleanup((unload_file(Pl), unload_file(Other), remove_files([Pl,Other,Qlf])))
     ]) :-
    write_source(Other, ":- module(qlf_conflict, [other/0]).\nother.\n"),
    qcompile(Other, [imports([])]),
    unload_file(Other),
    write_source(Pl, ":- module(qlf_conflict, []).\noriginal.\n"),
    load_files(Pl, [imports([])]),
    current_prolog_flag(debug_on_error, Debug),
    setup_call_cleanup(
        ( set_prolog_flag(debug_on_error, false),
          asserta(user:thread_message_hook(qlf(module_conflict(_,qlf_conflict,_)), error, _), R1),
          asserta(user:thread_message_hook(qlf(missing_export(_,qlf_conflict,other/0)), error, _), R2)
        ),
        with_output_to(string(Out),
                       (write(before), load_files(Qlf, [imports([])]), write(after))),
        (erase(R2), erase(R1), set_prolog_flag(debug_on_error, Debug))),
    Out == "beforeafter",
    qlf_conflict:original.

test(skipped_module_keeps_definition,
     [ setup((tmp_file(qlf_original, A), file_name_extension(A, pl, Pl),
              tmp_file(qlf_skipped, B), file_name_extension(B, pl, Other),
              file_name_extension(B, qlf, Qlf))),
       cleanup((unload_file(Pl), unload_file(Other), remove_files([Pl,Other,Qlf])))
     ]) :-
    write_source(Other, ":- module(qlf_skip, []).\np(other).\n"),
    qcompile(Other),
    unload_file(Other),
    write_source(Pl, ":- module(qlf_skip, []).\np(original).\n"),
    load_files(Pl, [imports([])]),
    qlf_skip:p(original),
    % The ordinary conflict diagnostic may close a string output stream.
    current_output(Out),
    current_prolog_flag(debug_on_error, Debug),
    setup_call_cleanup(
        ( open_null_stream(Null), set_output(Null),
          set_prolog_flag(debug_on_error, false),
          asserta(user:thread_message_hook(_,error,_), Ref)
        ),
        load_files(Qlf, [imports([])]),
        ( erase(Ref), set_prolog_flag(debug_on_error, Debug),
          set_output(Out), close(Null)
        )),
    findall(X, qlf_skip:p(X), [original]).

% Move the last dependency record past the signed 32-bit boundary.
% Use a sparse hole after the end of the part, not a 2 GiB program.
test(unsigned_source_mark,
     [ condition((current_prolog_flag(unix,true), current_prolog_flag(address_bits,64))),
       setup(compiled_with_dependency(Pl, Qlf, Dep)),
       cleanup(remove_files([Pl, Qlf, Dep]))
     ]) :-
    '$qlf_sources'(Qlf, Original),
    read_file_to_codes(Qlf, Bytes, [type(binary)]),
    once(append(Body, [M1,M2,M3,M4,A,B,C,D,0,0,0,2], Bytes)),
    Offset is (A<<24)+(B<<16)+(C<<8)+D,
    length(Prefix, Offset),
    append(Prefix, [0'D|Record], Body),
    setup_call_cleanup(
        open(Qlf, write, Out, [type(binary)]),
        ( maplist(put_byte(Out), Prefix),
          seek(Out, 0x80000000, bof, 0x80000000),
          maplist(put_byte(Out), [0'D|Record]),
          maplist(put_byte(Out), [M1,M2,M3,M4,128,0,0,0,0,0,0,2])
        ),
        close(Out)),
    '$qlf_sources'(Qlf, Original).

% Strings with code points above 0xffff.  These are surrogate pairs if
% wchar_t is 16 bits (Windows).  Use various lengths to get different
% padding and mix with characters that need a single wchar_t.
test(non_bmp_string,
     [ Found == Expected,
       setup((tmp_file(qlf_non_bmp, Base),
              file_name_extension(Base, pl, Pl),
              file_name_extension(Base, qlf, Qlf))),
       cleanup((unload_file(Pl), remove_files([Pl,Qlf])))
     ]) :-
    findall(S, non_bmp_string(S), Strings),
    setup_call_cleanup(
        open(Pl, write, Out, [encoding(utf8)]),
        ( format(Out, ':- module(qlf_non_bmp, []).~n', []),
          forall(member(S, Strings),
                 format(Out, 'h(~q, x).~nb(X) :- X = ~q.~n', [S,S]))
        ),
        close(Out)),
    findall(S-x, member(S, Strings), Heads),
    Expected = Heads/Strings,
    qcompile(Pl, [imports([])]),
    unload_file(Pl),
    load_files(Qlf, [imports([])]),
    findall(H-X, qlf_non_bmp:h(H,X), FoundH),
    findall(B, qlf_non_bmp:b(B), FoundB),
    Found = FoundH/FoundB.

non_bmp_string(S) :-
    between(1, 5, Len),
    length(Codes, Len),
    maplist(=(0x2A88C), Codes),
    member(Extra, [[], [0'a], [0x4e00, 0'a]]),
    append(Codes, Extra, AllCodes),
    string_codes(S, AllCodes).

% A short read must return to the caller, not terminate Prolog. Exercise
% the stream reader directly, independently of the file loader's policy.
test(short_read,
     [ forall(member(Part, [atom, string, terminator])),
       setup((tmp_file(qlf_short, Base),
              file_name_extension(Base, pl, Pl),
              file_name_extension(Base, qlf, Qlf))),
       cleanup((unload_file(Pl), remove_files([Pl,Qlf])))
     ]) :-
    write_source(Pl, ":- module(qlf_short, []).\n\c
                      p(short_read_atom_marker).\n\c
                      q(\"short_read_string_marker\").\n"),
    qcompile(Pl, [imports([])]),
    unload_file(Pl),
    read_file_to_codes(Qlf, Bytes, [type(binary)]),
    (   Part == terminator
    ->  once(append(Prefix, [0'X,_,_,_,_,0,0,0,1], Bytes))
    ;   ( Part == atom -> S = "atom_marker" ; S = "string_marker" ),
        string_codes(S, Match),
        append(Match, _, Tail),
        once(append(Prefix, Tail, Bytes))
    ),
    setup_call_cleanup(open(Qlf, write, Out, [type(binary)]),
                       maplist(put_byte(Out), Prefix), close(Out)),
    setup_call_cleanup(open(Qlf, read, In, [type(binary)]),
                       catch('$qlf_load'(test_qlf:In, _), E, true), close(In)),
    nonvar(E), E = error(qlf_format_error(_,_),_),
    \+ '$source_file_property'(Pl, reloading, true).

:- end_tests(qlf_11_1).
