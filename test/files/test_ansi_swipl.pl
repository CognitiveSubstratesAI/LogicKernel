% ORIGINAL: the rows of test/files/test_ansi_swipl.jl (the ENC_ANSI write side of pl-stream.c: put_code and Scanrepresent
% through wcrtomb under the process LC_CTYPE).
% test/files/test_ansi_swipl.pl - ANSI's rows. Each `tN(R)` is one row; test_ansi_swipl.out holds swipl 10.1.20's answers
% (`ok`, then one line per row: its name and every solution), as the test's driver prints them. Every row sets the process
% LC_CTYPE itself (setlocale/3 to C.utf8 or C, both in every glibc since 2.35), so the host's LANG never reaches an answer, and
% restores it. A text-encoded stream is a null stream whose encoding is set to `text` (ENC_ANSI); its byte_count/2 and
% character_count/2 are what wcrtomb wrote. An error is answered as err(Op): the formal's first argument only (the stream blob
% is an address); a failure as the atom `failed`.

% the kernel takes LC_CTYPE from the environment at the first ENC_ANSI use (src/os/pl-stream.jl ansi_locale_init): that use comes
% before the row sets its own locale
warm :- open_null_stream(S), set_stream(S, encoding(text)), put_code(S, 97), close(S).

in_loc(Loc, G) :-
    warm,
    setlocale(ctype, Old, Loc),
    call_cleanup(G, setlocale(ctype, _, Old)).

shut(S) :- catch(close(S), _, true).

% put_code of Code on a text stream (flags: the representation_errors setting, `error` the default): the counts or err(Op)
put(Code, Flag, R) :-
    open_null_stream(S),
    catch(( set_stream(S, encoding(text)), set_stream(S, representation_errors(Flag)), put_code(S, Code),
            byte_count(S, B), character_count(S, C), R = n(B, C) ),
          error(E, _), ( E = io_error(Op, _) -> R = err(Op) ; R = err(E) )),
    shut(S).

puts(Loc, Flag, Codes, R) :- in_loc(Loc, findall(Code-X, ( member(Code, Codes), put(Code, Flag, X) ), R)).

% C.utf8: every code is representable (1, 2, 2, 4 bytes)
t0(R) :- puts('C.utf8', error, [97, 233, 945, 1088, 128512], R).
% C: ASCII only; a code above is an error (the stream flag, so the same stream raises on close)
t1(R) :- puts('C', error, [0, 97, 127, 128, 233, 945], R).
% C with representation_errors(prolog): the escape \xE9\ is written (5 bytes, then the character itself counts)
t2(R) :- puts('C', prolog, [97, 233, 945], R).
t3(R) :- puts('C', xml, [233], R).
t4(R) :- puts('C.utf8', prolog, [233, 945], R).
% a second code on the same stream: the mbstate lives in the stream
t5(R) :-
    in_loc('C.utf8',
        ( open_null_stream(S), set_stream(S, encoding(text)),
          put_code(S, 945), put_code(S, 97), put_code(S, 1088),
          byte_count(S, B), character_count(S, C), shut(S), R = n(B, C) )).
% Scanrepresent: an atom written quoted when the stream cannot represent a character of it (pl-write.c)
wq(Loc, Atom, R) :-
    in_loc(Loc,
        ( open_null_stream(S), set_stream(S, encoding(text)), set_stream(S, representation_errors(prolog)),
          catch(( writeq(S, Atom), byte_count(S, B), R = B ), error(E, _), ( E = io_error(Op, _) -> R = err(Op) ; R = err(E) )),
          shut(S) )).
t6(R) :- atom_codes(A, [104, 233]), wq('C.utf8', A, R).
t7(R) :- atom_codes(A, [104, 233]), wq('C', A, R).
t8(R) :- wq('C', abc, R).
t9(R) :- atom_codes(A, [945, 946]), wq('C.utf8', A, R).
t10(R) :- atom_codes(A, [945, 946]), wq('C', A, R).
% the read side: the bytes are written to a temporary file as binary and read back with encoding(text) (mbrtowc, and mbsnrtowcs
% for read_pending_codes/3)
with_bytes(Loc, Bytes, S, Goal) :-
    in_loc(Loc,
        ( tmp_file(ansi, P),
          open(P, write, W, [type(binary)]), forall(member(B, Bytes), put_byte(W, B)), close(W),
          open(P, read, S, [encoding(text)]),
          call_cleanup(Goal, (shut(S), delete_file(P))) )).
codes(S, Cs) :- get_code(S, C), ( C == -1 -> Cs = [] ; Cs = [C|T], codes(S, T) ).
rd(Loc, Bytes, R) :-
    with_bytes(Loc, Bytes, S, ( codes(S, Cs), byte_count(S, B), character_count(S, N), R = r(Cs, B, N) )).
pend(S, Cs) :-
    read_pending_codes(S, Cs, T), !, ( Cs == [], T == [] -> true ; pend(S, T) ).
rp(Loc, Bytes, R) :-
    with_bytes(Loc, Bytes, S, ( pend(S, Cs), byte_count(S, B), character_count(S, N), R = r(Cs, B, N) )).
t11(R) :- rd('C.utf8', [97, 195, 169, 206, 177, 240, 159, 152, 128, 10], R).
t12(R) :- rd('C.utf8', [97, 255, 98], R).
t13(R) :- rd('C.utf8', [97, 195], R).
t14(R) :- rd('C', [97, 233, 98], R).
t15(R) :- rd('C.utf8', [97, 0, 98], R).
t16(R) :- with_bytes('C.utf8', [206, 177, 98], S, ( peek_code(S, P), get_code(S, C), get_code(S, D), R = r(P, C, D) )).
t17(R) :- rp('C.utf8', [97, 195, 169, 13, 10, 206, 177], R).
% a NUL byte ends what mbsnrtowcs counts: the rest stays buffered and is never handed out
t18(R) :- with_bytes('C.utf8', [97, 0, 98], S,
    ( read_pending_codes(S, A, []), read_pending_codes(S, B, []), byte_count(S, N), R = r(A, B, N) )).
