% ORIGINAL: the rows of test/core_lang/test_zip1_swipl.jl (its predicates are pl-zip.c's: zip_open_stream/3, zip_clone/2, zip_close_/2,
% zip_lock/1, zip_unlock/1, zipper_goto/2, zipper_open_current/3, zip_file_info_/3; the rows tN hand a term that is no zipper, or a bad option
% list, to a predicate: the answers are the pin's for such arguments; the kernel-only rows kw, ki and kn make a zipper with zip_open_stream/3).
% test/core_lang/test_zip1_swipl.pl - ZIP1's rows. Each `tN(R)` is one row; test_zip1_swipl.out holds swipl 10.1.20's answers (`ok`, then
% one line per row: its name and every solution), as the test's driver prints them. An error is caught inside the row and answered as
% err(Formal), a failure as the atom `failed`. A stream (a blob whose address changes from run to run) in an error's culprit is written
% as blob(Type). The rows `kN`, `kwN`, `kiN`, `knN` and `kaN` (kernel-only) have no line in the .out.

err(G, R) :- catch(( G -> R = true ; R = failed ), error(E, _), ( norm(E, E1), R = err(E1) )).

norm(type_error(T, V), type_error(T, V1)) :- !, nb(V, V1).
norm(existence_error(T, V), existence_error(T, V1)) :- !, nb(V, V1).
norm(domain_error(T, V), domain_error(T, V1)) :- !, nb(V, V1).
norm(permission_error(A, T, V), permission_error(A, T, V1)) :- !, nb(V, V1).
norm(E, E).
nb(V, V1) :- ( \+ var(V), blob(V, B), B \== text -> V1 = blob(B) ; V1 = V ).


% the zipper argument first: zip_clone on an atom, a variable, a number, a compound, a string and a stream
t0(R) :- err(zip_clone(foo, _), R).
t1(R) :- err(zip_clone(_, _), R).
t2(R) :- err(zip_clone(1, _), R).
t3(R) :- err(zip_clone(f(x), _), R).
t4(R) :- err(zip_clone("s", _), R).
t5(R) :- err(( current_output(S), zip_clone(S, _) ), R).

% the zipper argument first: zip_close_ on an atom, a variable, a number, a compound, a string and a stream
t6(R) :- err(zip_close_(foo, comment), R).
t7(R) :- err(zip_close_(_, comment), R).
t8(R) :- err(zip_close_(1, comment), R).
t9(R) :- err(zip_close_(f(x), comment), R).
t10(R) :- err(zip_close_("s", comment), R).
t11(R) :- err(( current_output(S), zip_close_(S, comment) ), R).

% the zipper argument first: zip_lock on an atom, a variable, a number, a compound, a string and a stream
t12(R) :- err(zip_lock(foo), R).
t13(R) :- err(zip_lock(_), R).
t14(R) :- err(zip_lock(1), R).
t15(R) :- err(zip_lock(f(x)), R).
t16(R) :- err(zip_lock("s"), R).
t17(R) :- err(( current_output(S), zip_lock(S) ), R).

% the zipper argument first: zip_unlock on an atom, a variable, a number, a compound, a string and a stream
t18(R) :- err(zip_unlock(foo), R).
t19(R) :- err(zip_unlock(_), R).
t20(R) :- err(zip_unlock(1), R).
t21(R) :- err(zip_unlock(f(x)), R).
t22(R) :- err(zip_unlock("s"), R).
t23(R) :- err(( current_output(S), zip_unlock(S) ), R).

% the zipper argument first: zipper_goto on an atom, a variable, a number, a compound, a string and a stream
t24(R) :- err(zipper_goto(foo, first), R).
t25(R) :- err(zipper_goto(_, first), R).
t26(R) :- err(zipper_goto(1, first), R).
t27(R) :- err(zipper_goto(f(x), first), R).
t28(R) :- err(zipper_goto("s", first), R).
t29(R) :- err(( current_output(S), zipper_goto(S, first) ), R).

% the zipper argument first: zip_file_info_ on an atom, a variable, a number, a compound, a string and a stream
t30(R) :- err(zip_file_info_(foo, _, _), R).
t31(R) :- err(zip_file_info_(_, _, _), R).
t32(R) :- err(zip_file_info_(1, _, _), R).
t33(R) :- err(zip_file_info_(f(x), _, _), R).
t34(R) :- err(zip_file_info_("s", _, _), R).
t35(R) :- err(( current_output(S), zip_file_info_(S, _, _) ), R).

% zip_open_stream/3: the options come first, then the stream
t36(R) :- err(zip_open_stream(foo, _, []), R).
t37(R) :- err(zip_open_stream(_, _, []), R).
t38(R) :- err(zip_open_stream(1, _, []), R).
t39(R) :- err(( current_output(S), zip_open_stream(S, _, [close_parent(maybe)]) ), R).
t40(R) :- err(( current_output(S), zip_open_stream(S, _, notalist) ), R).
t41(R) :- err(( current_output(S), zip_open_stream(S, _, _) ), R).
t42(R) :- err(zip_open_stream(foo, _, [close_parent(maybe)]), R).
t43(R) :- err(zip_open_stream(foo, _, notalist), R).
t44(R) :- err(zip_open_stream(foo, _, [close_parent(true)]), R).
t45(R) :- err(zip_open_stream(foo, _, [close_parent(_)]), R).
t46(R) :- err(zip_open_stream(f(x), _, []), R).
t47(R) :- err(zip_open_stream(foo, _, [bar|_]), R).

% zipper_open_current/3: the options (type, encoding, bom, release, reposition), then the zipper
t48(R) :- err(zipper_open_current(foo, _, [type(bar)]), R).
t49(R) :- err(zipper_open_current(foo, _, [encoding(nosuch)]), R).
t50(R) :- err(zipper_open_current(foo, _, [type(binary), encoding(utf8)]), R).
t51(R) :- err(zipper_open_current(foo, _, [type(bar), encoding(utf8)]), R).
t52(R) :- err(zipper_open_current(foo, _, [bom(maybe)]), R).
t53(R) :- err(zipper_open_current(foo, _, [foo(bar)]), R).
t54(R) :- err(zipper_open_current(foo, _, notalist), R).
t55(R) :- err(zipper_open_current(foo, _, _), R).
t56(R) :- err(zipper_open_current(foo, _, []), R).
t57(R) :- err(zipper_open_current(_, _, []), R).
t58(R) :- err(zipper_open_current(foo, _, [type(text), encoding(utf8)]), R).
t59(R) :- err(zipper_open_current(foo, _, [type(text), bom(true)]), R).
t60(R) :- err(zipper_open_current(foo, _, [type(binary), bom(true)]), R).
t61(R) :- err(zipper_open_current(foo, _, [release(maybe)]), R).
t62(R) :- err(zipper_open_current(foo, _, [reposition(maybe)]), R).
t63(R) :- err(zipper_open_current(foo, _, [encoding(1)]), R).
t64(R) :- err(zipper_open_current(foo, _, [type(1)]), R).
t65(R) :- err(zipper_open_current(foo, _, [type(_)]), R).
t66(R) :- err(zipper_open_current(foo, _, [type(text)]), R).
t67(R) :- err(zipper_open_current(foo, _, [encoding(octet)]), R).
t68(R) :- err(zipper_open_current(foo, _, [encoding(text)]), R).
t69(R) :- err(( current_output(S), zipper_open_current(S, _, []) ), R).
t70(R) :- err(zipper_open_current(foo, _, [encoding(utf8)]), R).

% KERNEL-ONLY rows (no row in the .out): '$rc_handle'/1 fails here, the kernel opens no resource database; swipl 10.1.20 (the pin) SUCCEEDS
% with the zipper blob of its boot archive (`'$rc_handle'(H), blob(H, zipper)` is true).
k0(R) :- err('$rc_handle'(_), R).
k1(R) :- ( '$rc_handle'(_) -> R = yes ; R = no ).

% kernel-only (S13Y): zip_open_stream/3 on an OUTPUT stream makes a zipper writer: zipOpen2_64 over the stream writes nothing until the close, so the call
% succeeds, as the pin's (pl-zip.c 585-630: `if ( (z->writer=zipOpen2_64(stream, false, NULL, &zstream_functions)) ) return unify_zipper(A2, z)`; a
% single-shot query of swipl 10.1.20 on the same goal: `current_output(S), zip_open_stream(S, Z, []), blob(Z, zipper)` is true). The kernel's
% answer is `yes` for each row; the rows are kernel-only for the .out holds the output-free rows tN. An input stream is not a row: it is an upstream
% fault at the pin (18168e62), so its answer is not pinned.
kw0(R) :- current_output(S), zip_open_stream(S, Z, []), ( blob(Z, zipper) -> R = yes ; R = no ).
kw1(R) :- current_output(S), zip_open_stream(S, Z, [close_parent(false)]), ( blob(Z, zipper) -> R = yes ; R = no ).
kw2(R) :- current_output(S), zip_open_stream(S, Z, [close_parent(true)]), ( blob(Z, zipper) -> R = yes ; R = no ).
% (kz0, zip_clone/2 on a real zipper, is gone: the body of pl-zip.c 640-672 is written, its rows are kn0-kn3 below, S13AR)
% (kz1, zip_close_/2 on a real zipper, is gone: the body of pl-zip.c is written, its rows are kc0-kc9 below, S13AL)
% (kz2 and kz3, zip_lock/1 and zip_unlock/1 on a real zipper, are gone: the bodies of pl-zip.c are written, their rows are kl0-kl8 below, S13AO)
% (kz4, zipper_goto/2 on a real zipper, is gone: the body of pl-zip.c is written, its rows are kg0-kg19 below, S13AO)
% (kz5, zip_file_info_/3 on a real zipper, is gone: the body of pl-zip.c 1143-1175 is written, its rows are ki0-ki17 below, S13AR)
% (kz6, zipper_open_current/3 on a real zipper, is gone: the body of pl-zip.c is written, its rows are ko0-ko16 below, S13AO)
% kernel-only (S13AM): zipper_open_new_file_in_zip/4 (pl-zip.c 889-945 at the pin, the body is written; kr3-kr6 of S13AA, the refusal rows, are replaced by ke0-ke7).
% Every expected value is swipl 10.1.20's own (queried: the goals are the rows' texts). The order of the C: the options (type errors of the list and of
% each value), the level (1-9) and the method (deflated, store), THEN the zipper, then the name, then the state (ZIP_WRITE_ENTRY), then minizip.
ke0(R) :- err(zipper_open_new_file_in_zip(foo, n, _, []), R).
ke1(R) :- err(zipper_open_new_file_in_zip(_, n, _, []), R).
ke2(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [level(0)]), R).
ke3(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [method(bar)]), R).
ke4(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [level(10)]), R).
ke5(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [level(x)]), R).
ke6(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [time(x)]), R).
ke7(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [zip64(maybe)]), R).
% the OPT_STRING options: a compound is refused as a string (swipl: type_error(string, f(x))); an unbound comment is an instantiation error
ke8(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [extra(f(x))]), R).
ke9(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [comment(_)]), R).
ke10(R) :- err(zipper_open_new_file_in_zip(foo, n, _, notalist), R).
ke11(R) :- err(zipper_open_new_file_in_zip(foo, n, _, [method(1)]), R).
% a real zipper (a writer over a null stream): the name is a string (type_error(string, f(x))), an unbound name an instantiation error
ke12(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zipper_open_new_file_in_zip(Z, f(x), _, []), R), close(S).
ke13(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zipper_open_new_file_in_zip(Z, _, _, []), R), close(S).
% the state: a second entry while the first is open, and a close of the zipper while an entry is open, are permission errors (action new_file, close)
ke14(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []),
    err(zipper_open_new_file_in_zip(Z, 'b.txt', _, []), R), close(E), close(S).
ke15(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []),
    err(zip_close_(Z, c), R), close(E), close(S).
% byte counts of the archive on the stream (local header, the data, the central directory, the end record): stored entry of 2 bytes, two entries
% (one with comment and an empty extra), 100 bytes deflated at level 9, a comment and an extra field and time(0), a number as comment and
% an atom as extra with zip64(true), two entries of one name, and a close of the zipper after the entry is closed (the state is idle again: true)
ke16(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, [method(store)]),
    put_byte(E, 65), put_byte(E, 66), close(E), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke17(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, [method(store)]),
    put_byte(E, 65), close(E),
    zipper_open_new_file_in_zip(Z, 'b.txt', E2, [method(store), comment("hi"), extra("")]), close(E2),
    zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke18(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, [level(9)]),
    forall(between(1, 100, _), put_byte(E, 65)), close(E), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke19(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []),
    ( is_stream(E) -> R0 = stream ; R0 = nostream ), ( stream_property(E, mode(M)) -> true ; M = none ),
    ( stream_property(E, type(Ty)) -> true ; Ty = none ), close(E), close(S), R = r(R0, M, Ty).
ke20(R) :- open_null_stream(S), zip_open_stream(S, Z, []),
    zipper_open_new_file_in_zip(Z, 'a.txt', E, [comment(hello), extra("ab"), time(0)]),
    close(E), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke21(R) :- open_null_stream(S), zip_open_stream(S, Z, []),
    zipper_open_new_file_in_zip(Z, 'a.txt', E, [comment(123), extra(abc), zip64(true)]),
    close(E), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke22(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []), close(E),
    zipper_open_new_file_in_zip(Z, 'a.txt', E2, []), close(E2), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
ke23(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []), close(E),
    err(zip_close_(Z, c), R0), close(S), R = R0.
% the entry is left open: the testset reads the zipper (state ZIP_WRITE_ENTRY, flag ZIP_RELEASE_ON_CLOSE)
ke24(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', _, []), R = opened.
% the headers of an archive written to a file (swipl 10.1.20's own answer): three entries with different options, the local headers read back
% (method, general flags, compressed size, name length, extra length) and the central headers (extra length, comment length). Entry a: store, time
% 1700000000; b: level 9 (flag bit 1), extra "xyz" (local extra 3), comment "hello" (central comment 5), time 1800000000; c: level 1, zip64(true) (the
% zip64 extra field is 20 bytes), comment abc. The two DOS times differ (the zone is the machine's: the row says only differ or same).
u16(L, O, V) :- nth0(O, L, A), O1 is O+1, nth0(O1, L, B), V is A + 256*B.
u32(L, O, V) :- u16(L, O, A), O2 is O+2, u16(L, O2, B), V is A + 65536*B.
local_hdr(L, O, h(M,F,Tm,Dt,CS,NL,EL), Next) :- u32(L, O, 0x04034b50), O6 is O+6, u16(L, O6, F), O8 is O+8, u16(L, O8, M),
   O10 is O+10, u16(L, O10, Tm), O12 is O+12, u16(L, O12, Dt), O18 is O+18, u32(L, O18, CS), O26 is O+26, u16(L, O26, NL), O28 is O+28, u16(L, O28, EL),
   Next is O + 30 + NL + EL + CS.
central_hdr(L, O, c(NL,EL,CL), Next) :- u32(L, O, 0x02014b50), O28 is O+28, u16(L, O28, NL), O30 is O+30, u16(L, O30, EL), O32 is O+32, u16(L, O32, CL),
   Next is O + 46 + NL + EL + CL.
ke25(R) :- tmp_file(zip, F), open(F, write, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]),
    zipper_open_new_file_in_zip(Z, 'a.txt', E1, [method(store), time(1700000000)]), put_byte(E1, 65), put_byte(E1, 66), close(E1),
    zipper_open_new_file_in_zip(Z, 'b.txt', E2, [level(9), extra("xyz"), comment("hello"), time(1800000000)]), forall(between(1,50,_), put_byte(E2, 66)), close(E2),
    zipper_open_new_file_in_zip(Z, 'c.txt', E3, [level(1), zip64(true), comment(abc)]), put_byte(E3, 67), close(E3),
    zip_close_(Z, c),
    open(F, read, In, [type(binary)]), read_stream_to_codes(In, L), close(In), delete_file(F),
    local_hdr(L, 0, h(M1,F1,T1,D1,C1,N1,X1), O2), local_hdr(L, O2, h(M2,F2,T2,D2,C2,N2,X2), O3), local_hdr(L, O3, h(M3,F3,_,_,C3,N3,X3), O4),
    central_hdr(L, O4, c(_,Y1,K1), P2), central_hdr(L, P2, c(_,Y2,K2), P3), central_hdr(L, P3, c(_,Y3,K3), _),
    ( T1-D1 \== T2-D2 -> TD = differ ; TD = same ),
    R = r(l(M1,F1,C1,N1,X1,Y1,K1), l(M2,F2,C2,N2,X2,Y2,K2), l(M3,F3,C3,N3,X3,Y3,K3), TD).
% kernel-only (S13AL): zip_close_/2 on a REAL zipper, a writer over a null stream (pl-zip.c 676-698 at the pin: the comment is a variable, an atom or a string,
% checked BEFORE the zipper moves to ZIP_CLOSE; the close writes minizip's end record; a second close is permission_error(close, zipper, Z)). The expected
% values are the C's by reading (swipl was not queried); the comment errors are type_error(string, C) because PL_get_text names `string` when CVT_STRING is set.
kc0(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_close_(Z, comment), close(S), R = closed.
kc1(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_close_(Z, _), close(S), R = closed.
kc2(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_close_(Z, "a string"), close(S), R = closed.
kc3(R) :- open_null_stream(S), zip_open_stream(S, Z, []),
    catch(zip_close_(Z, f(x)), error(type_error(T, V), _), R = te(T, V)), close(S).
kc4(R) :- open_null_stream(S), zip_open_stream(S, Z, []),
    catch(zip_close_(Z, 42), error(type_error(T, V), _), R = te(T, V)), close(S).
kc5(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_close_(Z, c),
    catch(zip_close_(Z, c), error(permission_error(A, T, _), _), R = pe(A, T)), close(S).
% a refused comment leaves the zipper open: the close that follows succeeds
kc6(R) :- open_null_stream(S), zip_open_stream(S, Z, []),
    catch(zip_close_(Z, f(x)), error(type_error(_, _), _), true), zip_close_(Z, c), close(S), R = closed.
% close_parent(true): the close closes the stream; the default and close_parent(false) leave it open.
% kc7 (S13AY): swipl 10.1.20 answers `closed` (is_stream/1 fails on the closed stream). close_zipper closes the parent with the raw Sclose, which
% runs the close hook of pl-file.c (freeStream) that deletes the stream's registration; the kernel registers that hook in initIO (S13AY, audit D-1612).
% Before it the kernel raised existence_error(stream, _) here, and the row reported it as ex(Type).
kc7(R) :- open_null_stream(S), zip_open_stream(S, Z, [close_parent(true)]), zip_close_(Z, c),
    catch(( is_stream(S) -> R = open ; R = closed ), error(existence_error(Ty, _), _), R = ex(Ty)).
kc8(R) :- open_null_stream(S), zip_open_stream(S, Z, [close_parent(false)]), zip_close_(Z, c),
    ( is_stream(S) -> R = open ; R = closed ), ( is_stream(S) -> close(S) ; true ).
% minizip's end record of an archive without entries: 22 bytes reach the stream (zipClose of close_zipper)
kc9(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_close_(Z, c), byte_count(S, B), close(S), R = B.
% kc10 (S13AY, the guard of kc7, both sides): the parent IS a stream before zip_close_/2 and is none after it; swipl 10.1.20 answers r(open, closed)
kc10(R) :- open_null_stream(S), zip_open_stream(S, Z, [close_parent(true)]), ( is_stream(S) -> B = open ; B = closed ),
    zip_close_(Z, c), ( is_stream(S) -> A = open ; A = closed ), R = r(B, A).
% kernel-only (S13AO): zip_lock/1 and zip_unlock/1 on a REAL zipper (pl-zip.c 706-726 at the pin: zlock counts the locks of the calling thread, zunlock
% releases one and raises permission_error(unlock, zipper, Z) when the caller holds none). EVERY expected value is swipl 10.1.20's own (queried: the rows'
% bodies, one by one). zacquire takes the ownership without a lock (an open entry owns the zipper with lock_count 0), so an unlock while an entry is open
% and no lock was taken is the error too; a lock taken before the entry closes survives the close (zdisown keeps the owner while lock_count != 0).
kl0(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_lock(Z), zip_unlock(Z), close(S), R = ok.
kl1(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zip_unlock(Z), R0), close(S), R = R0.
kl2(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_lock(Z), zip_lock(Z), zip_unlock(Z), zip_unlock(Z),
    err(zip_unlock(Z), R0), close(S), R = R0.
kl3(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_lock(Z), zip_unlock(Z), err(zip_unlock(Z), R0), close(S), R = R0.
kl4(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []),
    err(zip_unlock(Z), R0), close(E), close(S), R = R0.
kl5(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []),
    zip_lock(Z), close(E), zip_unlock(Z), err(zip_unlock(Z), R0), close(S), R = R0.
kl6(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_lock(Z), zip_close_(Z, c), zip_unlock(Z), close(S), R = ok.
kl7(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zip_lock(Z), zip_lock(Z), zip_unlock(Z), R = held, close(S).
kl8(R) :- open_null_stream(S), zip_open_stream(S, Z, []), zipper_open_new_file_in_zip(Z, 'a.txt', E, []), zip_lock(Z),
    err(zip_close_(Z, c), R0), close(E), close(S), R = R0.
% kernel-only (S13AO): zipper_goto/2 (pl-zip.c 972-1043 at the pin) on a READER zipper over an input stream that holds an archive of three entries, a.txt
% (stored, 2 bytes), b.txt and c.txt (deflated, 1 byte each), written by the entry streams above. Every expected value is swipl 10.1.20's own (queried).
% The order of the C: get_zipper, then `Not open for reading` (a warning and a failure) for a zipper with no reader, then the state (ZIP_SCAN), then the
% atom (first, next, else domain_error(zipper_goto, A2)), file(Name) (the name as a string, unzLocateFile, an unknown name fails and RELEASES the zipper),
% offset(Pos) (unzSetOffset64; a refused offset releases the zipper and is existence_error(zip_entry, Pos)), else type_error(zipper_goto, A2).
mkzip(F) :- tmp_file(zip, F), open(F, write, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]),
    zipper_open_new_file_in_zip(Z, 'a.txt', E1, [method(store)]), put_byte(E1, 65), put_byte(E1, 66), close(E1),
    zipper_open_new_file_in_zip(Z, 'b.txt', E2, []), put_byte(E2, 66), close(E2),
    zipper_open_new_file_in_zip(Z, 'c.txt', E3, []), put_byte(E3, 67), close(E3),
    zip_close_(Z, c).
rzip(F, In, Z) :- mkzip(F), open(F, read, In, [type(binary)]), zip_open_stream(In, Z, []).
% the offset of the central directory, read from the end record (the last 22 bytes of an archive with no comment)
cdir(F, O) :- open(F, read, In, [type(binary)]), read_stream_to_codes(In, L), close(In), length(L, N), P is N - 22 + 16, u32(L, P, O).
kg0(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zipper_goto(Z, first), R0), close(S), R = R0.
kg1(R) :- rzip(F, In, Z), ( zipper_goto(Z, first) -> A = yes ; A = no ), ( zipper_goto(Z, next) -> B = yes ; B = no ),
    ( zipper_goto(Z, next) -> C = yes ; C = no ), ( zipper_goto(Z, next) -> D = yes ; D = no ), close(In), delete_file(F), R = r(A, B, C, D).
% past the end the zipper is released: a further `next` has no current file and fails; `first` starts again
kg2(R) :- rzip(F, In, Z), zipper_goto(Z, first), zipper_goto(Z, next), zipper_goto(Z, next), \+ zipper_goto(Z, next),
    ( zipper_goto(Z, next) -> A = yes ; A = no ), ( zipper_goto(Z, first) -> B = yes ; B = no ), close(In), delete_file(F), R = r(A, B).
kg3(R) :- rzip(F, In, Z), err(zipper_goto(Z, bar), R0), close(In), delete_file(F), R = R0.
kg4(R) :- rzip(F, In, Z), err(zipper_goto(Z, file('b.txt')), R0), close(In), delete_file(F), R = R0.
kg5(R) :- rzip(F, In, Z), err(zipper_goto(Z, file("c.txt")), R0), close(In), delete_file(F), R = R0.
kg6(R) :- rzip(F, In, Z), err(zipper_goto(Z, file('nosuch.txt')), R0), close(In), delete_file(F), R = R0.
kg7(R) :- rzip(F, In, Z), err(zipper_goto(Z, file(f(x))), R0), close(In), delete_file(F), R = R0.
kg8(R) :- rzip(F, In, Z), err(zipper_goto(Z, file(_)), R0), close(In), delete_file(F), R = R0.
kg9(R) :- rzip(F, In, Z), err(zipper_goto(Z, f(x)), R0), close(In), delete_file(F), R = R0.
kg10(R) :- rzip(F, In, Z), err(zipper_goto(Z, 1), R0), close(In), delete_file(F), R = R0.
kg11(R) :- rzip(F, In, Z), err(zipper_goto(Z, _), R0), close(In), delete_file(F), R = R0.
kg12(R) :- rzip(F, In, Z), err(zipper_goto(Z, offset(0)), R0), close(In), delete_file(F), R = R0.
kg13(R) :- rzip(F, In, Z), err(zipper_goto(Z, offset(foo)), R0), close(In), delete_file(F), R = R0.
kg14(R) :- rzip(F, In, Z), err(zipper_goto(Z, offset(_)), R0), close(In), delete_file(F), R = R0.
% a good offset: the central directory's first entry, the second (51 = 46 + the 5 bytes of the name), then `next` once (the third entry). A `next` after
% an offset(Pos) on the LAST entry is not a row: swipl 10.1.20 ends the process there (its unzSetOffset64 sets num_file to the entry count), the kernel's
% answer is an `error` (the assert(0) of the C), so neither is pinned.
kg15(R) :- rzip(F, In, Z), cdir(F, O), O2 is O + 51, ( zipper_goto(Z, offset(O)) -> A = yes ; A = no ), ( zipper_goto(Z, offset(O2)) -> B = yes ; B = no ),
    ( zipper_goto(Z, next) -> C = yes ; C = no ), close(In), delete_file(F), R = r(A, B, C).
% a refused name: the type error is raised AFTER the zipper moved to ZIP_SCAN; the call that follows is a SCAN to SCAN move
kg16(R) :- rzip(F, In, Z), catch(zipper_goto(Z, file(f(x))), error(_, _), true), ( zipper_goto(Z, first) -> A = yes ; A = no ), close(In), delete_file(F), R = A.
% the state: a closed zipper has no reader (close_zipper dropped it): the warning and a failure
kg17(R) :- rzip(F, In, Z), zip_close_(Z, c), err(zipper_goto(Z, first), R0), close(In), delete_file(F), R = R0.
% an unknown file releases the zipper (zrelease: state ZIP_IDLE), a found one leaves it in ZIP_SCAN; a refused offset releases it too
kg18(R) :- rzip(F, In, Z), \+ zipper_goto(Z, file('nosuch.txt')), err(zipper_goto(Z, first), R0), close(In), delete_file(F), R = R0.
kg19(R) :- rzip(F, In, Z), catch(zipper_goto(Z, offset(0)), error(existence_error(T, V), _), R0 = ex(T, V)), close(In), delete_file(F), R = R0.
% kernel-only (S13AO): zipper_open_current/3 (pl-zip.c 1060-1138 at the pin) on the reader zipper of an archive of five entries written by the entry streams:
% a.txt (stored, AB), bom.txt (deflated, the UTF-8 BOM and AB), big.txt (deflated, 5000 bytes, 65 + I mod 26) and raw.bin (stored, the same 5000 bytes), c.txt (C).
% Every expected value is swipl 10.1.20's own (queried). The order of the C: the options (stream_encoding_options and the type), get_zipper, the reader
% (`Not open for reading`: a warning and a failure), zacquire(ZIP_READ_ENTRY) (only from ZIP_SCAN: a zipper_goto comes first), the stream.
bigl(N, L) :- findall(B, (between(1, N, I), B is 65 + I mod 26), L).
mkzip2(F) :- tmp_file(zip, F), open(F, write, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]),
    zipper_open_new_file_in_zip(Z, 'a.txt', E1, [method(store)]), put_byte(E1, 65), put_byte(E1, 66), close(E1),
    zipper_open_new_file_in_zip(Z, 'bom.txt', E2, []), forall(member(B, [239,187,191,65,66]), put_byte(E2, B)), close(E2),
    bigl(5000, L), zipper_open_new_file_in_zip(Z, 'big.txt', E3, []), forall(member(B, L), put_byte(E3, B)), close(E3),
    zipper_open_new_file_in_zip(Z, 'raw.bin', E4, [method(store)]), forall(member(B, L), put_byte(E4, B)), close(E4),
    zipper_open_new_file_in_zip(Z, 'c.txt', E5, []), put_byte(E5, 67), close(E5),
    zip_close_(Z, c).
rzip2(F, In, Z) :- mkzip2(F), open(F, read, In, [type(binary)]), zip_open_stream(In, Z, []).
cur(Z, Name, Opts, Codes) :- zipper_goto(Z, file(Name)), zipper_open_current(Z, S, Opts), read_stream_to_codes(S, Codes), close(S).
ko0(R) :- rzip2(F, In, Z), cur(Z, 'a.txt', [type(binary)], L), close(In), delete_file(F), atom_codes(R, L).
ko1(R) :- rzip2(F, In, Z), cur(Z, 'c.txt', [type(binary)], L), close(In), delete_file(F), atom_codes(R, L).
ko2(R) :- rzip2(F, In, Z), cur(Z, 'a.txt', [], L), close(In), delete_file(F), atom_codes(R, L).
% the state: an open entry, or no goto before it, is permission_error(open_current, zipper, Z)
ko3(R) :- rzip2(F, In, Z), err(zipper_open_current(Z, _, []), R0), close(In), delete_file(F), R = R0.
ko4(R) :- rzip2(F, In, Z), zipper_goto(Z, first), zipper_open_current(Z, S, []), err(zipper_open_current(Z, _, []), R0), close(S), close(In), delete_file(F), R = R0.
ko5(R) :- rzip2(F, In, Z), cur(Z, 'a.txt', [], _), err(zipper_open_current(Z, _, []), R0), close(In), delete_file(F), R = R0.
% a closed entry releases the zipper: the cycle goes on
ko6(R) :- rzip2(F, In, Z), cur(Z, 'a.txt', [type(binary)], A), cur(Z, 'c.txt', [type(binary)], B), cur(Z, 'a.txt', [type(binary)], C), close(In), delete_file(F), atom_codes(A1, A), atom_codes(B1, B), atom_codes(C1, C), R = r(A1, B1, C1).
% a zipper with no reader (a writer): the warning and a failure
ko7(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zipper_open_current(Z, _, []), R0), close(S), R = R0.
% the BOM: found by default (UTF-8, the codes of AB), kept when bom(false) is given with encoding(utf8) (U+FEFF first), the bytes as they are with type(binary)
ko8(R) :- rzip2(F, In, Z), cur(Z, 'bom.txt', [], L), close(In), delete_file(F), atom_codes(R, L).
ko9(R) :- rzip2(F, In, Z), cur(Z, 'bom.txt', [type(text), encoding(utf8), bom(false)], L), close(In), delete_file(F), atom_codes(R, L).
ko10(R) :- rzip2(F, In, Z), cur(Z, 'bom.txt', [type(binary)], L), close(In), delete_file(F), atom_codes(R, L).
% 5000 bytes, deflated and stored: more than one block of the reader's buffer
ko11(R) :- rzip2(F, In, Z), cur(Z, 'big.txt', [type(binary)], L), bigl(5000, E), close(In), delete_file(F), ( L == E -> R = same ; R = differ ).
ko12(R) :- rzip2(F, In, Z), cur(Z, 'raw.bin', [type(binary)], L), bigl(5000, E), close(In), delete_file(F), ( L == E -> R = same ; R = differ ).
% reposition(true): the same bytes
ko13(R) :- rzip2(F, In, Z), cur(Z, 'big.txt', [type(binary), reposition(true)], L), bigl(5000, E), close(In), delete_file(F), ( L == E -> R = same ; R = differ ).
% the stream: an input stream, binary or text, with the encoding the options give
ko14(R) :- rzip2(F, In, Z), zipper_goto(Z, first), zipper_open_current(Z, S, [type(binary)]),
    ( stream_property(S, mode(M)) -> true ; M = none ), ( stream_property(S, encoding(E)) -> true ; E = none ), close(S), close(In), delete_file(F), R = r(M, E).
ko15(R) :- rzip2(F, In, Z), zipper_goto(Z, first), zipper_open_current(Z, S, [encoding(iso_latin_1)]),
    ( stream_property(S, encoding(E)) -> true ; E = none ), ( stream_property(S, type(Ty)) -> true ; Ty = none ), close(S), close(In), delete_file(F), R = r(E, Ty).
% the zipper is not a zipper / the type is bad (before the zipper is read, as in the rows t48-t70)
ko16(R) :- rzip2(F, In, Z), zipper_goto(Z, first), err(zipper_open_current(Z, _, [type(bar)]), R0), close(In), delete_file(F), R = R0.
% kernel-only (S13AR): zip_file_info_/3 (pl-zip.c 1143-1175 at the pin) on the reader zipper of an archive of three entries written by the entry streams:
% a.txt (stored, AB, time 1700000000, comment "hello", extra "xyz"), b.txt (level 9, 50 bytes of 66, time 1800000000, comment "h\u00e9llo") and c.txt (zip64, one
% byte, the time of the write). Every expected value is swipl 10.1.20's own (queried: the rows' goals). The answer is info(CSize, USize, Extra, Comment, Time,
% Offset) of the CURRENT entry (the first when no zipper_goto came before; the last one after a `next` past the end); the offset is the position of the entry's
% header in the central directory (the rows give it minus the directory's own offset, `cdir/2`); the writer's extra field does not reach the central directory (the
% extra is ''); a zipper with no reader is the warning `Not open for reading` and a failure; the zipper is NOT acquired (no state move). NOT pinned: an extra
% field with no NUL, a comment or an extra field of 1024 bytes or more, a name of PATH_MAX or more.
mkzip3(F) :- tmp_file(zip, F), open(F, write, S, [type(binary)]), zip_open_stream(S, Z, [close_parent(true)]),
    zipper_open_new_file_in_zip(Z, 'a.txt', E1, [method(store), time(1700000000), extra("xyz"), comment("hello")]), put_byte(E1, 65), put_byte(E1, 66), close(E1),
    zipper_open_new_file_in_zip(Z, 'b.txt', E2, [level(9), time(1800000000), comment("h\u00e9llo")]), forall(between(1, 50, _), put_byte(E2, 66)), close(E2),
    zipper_open_new_file_in_zip(Z, 'c.txt', E3, [zip64(true)]), put_byte(E3, 67), close(E3),
    zip_close_(Z, c).
rzip3(F, In, Z) :- mkzip3(F), open(F, read, In, [type(binary)]), zip_open_stream(In, Z, []).
% the info of the current entry as i(Name, CSize, USize, Extra, Comment, Time, OffsetFromTheDirectory); Time is a, b (the two given) or other (a float either way)
fi(F, Z, i(N, C, U, X, Cm, Tm, Od)) :- zip_file_info_(Z, N, info(C, U, X, Cm, T, O)), cdir(F, CD), Od is O - CD,
    ( T =:= 1700000000 -> Tm = a ; T =:= 1800000000 -> Tm = b ; Tm = other ).
% a one-entry archive written byte by byte (stored, DOS date 2020-06-15, time 0; the local header 30+name, the central header 46+name+extra+comment, the end
% record 22): hz(File, NameCodes, ExtraCodes, CommentCodes, DataCodes). The extra field must be well formed (id 2 bytes, size 2 bytes, data).
le(0, _, []) :- !.
le(N, V, [B|T]) :- B is V /\ 255, V1 is V >> 8, N1 is N - 1, le(N1, V1, T).
hz(F, Name, Extra, Comment, Data) :-
    length(Name, NL), length(Extra, XL), length(Comment, CL), length(Data, DL),
    le(2, NL, NLb), le(2, XL, XLb), le(2, CL, CLb), le(4, DL, DLb), CdOff is 30 + NL + DL, CdSize is 46 + NL + XL + CL, le(4, CdOff, CdOffb), le(4, CdSize, CdSizeb),
    append([[0x50, 0x4b, 3, 4, 20, 0, 0, 0, 0, 0, 0, 0, 0xCF, 0x50, 0, 0, 0, 0], DLb, DLb, NLb, [0, 0], Name, Data,
            [0x50, 0x4b, 1, 2, 20, 0, 20, 0, 0, 0, 0, 0, 0, 0, 0xCF, 0x50, 0, 0, 0, 0], DLb, DLb, NLb, XLb, CLb, [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], Name, Extra, Comment,
            [0x50, 0x4b, 5, 6, 0, 0, 0, 0, 1, 0, 1, 0], CdSizeb, CdOffb, [0, 0]], All),
    open(F, write, S, [type(binary)]), forall(member(B, All), put_byte(S, B)), close(S).
rhz(F, Name, Extra, Comment, In, Z) :- tmp_file(zip, F), hz(F, Name, Extra, Comment, [65]), open(F, read, In, [type(binary)]), zip_open_stream(In, Z, []).
ki0(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zip_file_info_(Z, _, _), R0), close(S), R = R0.
ki1(R) :- rzip3(F, In, Z), fi(F, Z, R0), close(In), delete_file(F), R = R0.
ki2(R) :- rzip3(F, In, Z), zipper_goto(Z, first), zipper_goto(Z, next), fi(F, Z, R0), close(In), delete_file(F), R = R0.
ki3(R) :- rzip3(F, In, Z), zipper_goto(Z, first), fi(F, Z, A), zipper_goto(Z, next), fi(F, Z, B), zipper_goto(Z, next), fi(F, Z, C), close(In), delete_file(F), R = l(A, B, C).
% past the end the info is still the last entry's (zipper_goto fails; the zipper is not acquired)
ki4(R) :- rzip3(F, In, Z), zipper_goto(Z, first), zipper_goto(Z, next), zipper_goto(Z, next), \+ zipper_goto(Z, next), fi(F, Z, R0), close(In), delete_file(F), R = R0.
ki5(R) :- rzip3(F, In, Z), zip_close_(Z, c), err(zip_file_info_(Z, _, _), R0), close(In), delete_file(F), R = R0.
% the name: bound and equal, bound and different, a string (a different type)
ki6(R) :- rzip3(F, In, Z), ( zip_file_info_(Z, 'a.txt', _) -> A = yes ; A = no ), ( zip_file_info_(Z, 'b.txt', _) -> B = yes ; B = no ),
    ( zip_file_info_(Z, "a.txt", _) -> C = yes ; C = no ), close(In), delete_file(F), R = r(A, B, C).
% the info term partly bound: the sizes of a.txt (2, 2), the compressed size of c.txt (3: it is not the current entry)
ki7(R) :- rzip3(F, In, Z), ( zip_file_info_(Z, _, info(2, 2, _, _, _, _)) -> A = yes ; A = no ), ( zip_file_info_(Z, _, info(3, _, _, _, _, _)) -> B = yes ; B = no ),
    close(In), delete_file(F), R = r(A, B).
% an entry open: the info is the open entry's; the zipper is still owned, so a second open is permission_error
ki8(R) :- rzip3(F, In, Z), zipper_goto(Z, first), zipper_open_current(Z, S, [type(binary)]), fi(F, Z, I), err(zipper_open_current(Z, _, []), E), close(S), close(In), delete_file(F), R = r(I, E).
% no zacquire: after the info a zipper_open_current with no zipper_goto is still permission_error
ki9(R) :- rzip3(F, In, Z), fi(F, Z, _), err(zipper_open_current(Z, _, []), R0), close(In), delete_file(F), R = R0.
% the types of the six answers: the name and extra atoms, the comment a string, the time a float, the sizes and the offset integers
ki10(R) :- rzip3(F, In, Z), zip_file_info_(Z, N, info(C, U, X, Cm, T, O)), close(In), delete_file(F),
    ( atom(N), atom(X), string(Cm), float(T), integer(C), integer(U), integer(O) -> R = yes ; R = no ).
% a hand-made archive: the extra field is read up to its first NUL, the comment is a string, the name is UTF-8
ki11(R) :- rhz(F, [97, 46, 116, 120, 116], [97, 98, 1, 0, 65], [99, 109], In, Z), zip_file_info_(Z, _, info(_, _, X, Cm, _, _)), close(In), delete_file(F), R = r(X, Cm).
ki12(R) :- rhz(F, [97, 46, 116, 120, 116], [195, 169, 2, 0, 66, 66], [], In, Z), zip_file_info_(Z, _, info(_, _, X, _, _, _)), close(In), delete_file(F), R = X.
ki13(R) :- rhz(F, [195, 164, 46, 116, 120, 116], [], [], In, Z), zip_file_info_(Z, N, _), atom_length(N, L), close(In), delete_file(F), R = r(N, L).
% the DOS date 2020-06-15 00:00:00 is read in the local zone; the offset is the directory's (30 + name + data)
ki14(R) :- rhz(F, [97, 46, 116, 120, 116], [], [], In, Z), zip_file_info_(Z, _, info(_, _, _, _, T, O)), close(In), delete_file(F),
    stamp_date_time(T, D, local), ( D = date(2020, 6, 15, 0, 0, 0.0, _, _, _) -> A = yes ; A = no ), R = r(A, O).
% the sizes of the hand-made entry (one stored byte) and a two-field extra
ki15(R) :- rhz(F, [97, 46, 116, 120, 116], [97, 98, 1, 0, 65], [99, 109], In, Z), zip_file_info_(Z, _, info(C, U, _, _, _, _)), close(In), delete_file(F), R = r(C, U).
% kernel-only (S13AR): zip_clone/2 (pl-zip.c 640-672 at the pin): only a ZIP_MEMORY zipper with a reader is cloned; every zipper a Prolog goal can make (a writer, a reader
% over a stream, a closed one) is permission_error(clone, zipper, Z). The success path has no Prolog goal here (swipl: `'$rc_handle'(H), zip_clone(H, C)`): the
% testset "zip_clone/2 clones a memory zipper" of test_zip1_swipl.jl builds the zipper by hand.
kn0(R) :- open_null_stream(S), zip_open_stream(S, Z, []), err(zip_clone(Z, _), R0), close(S), R = R0.
kn1(R) :- rzip3(F, In, Z), err(zip_clone(Z, _), R0), close(In), delete_file(F), R = R0.
kn2(R) :- rzip3(F, In, Z), zip_close_(Z, c), err(zip_clone(Z, _), R0), close(In), delete_file(F), R = R0.
kn3(R) :- rzip3(F, In, Z), zipper_goto(Z, first), err(zip_clone(Z, _), R0), close(In), delete_file(F), R = R0.
% the info term partly bound, each of the six arguments by itself: a wrong size, extra, comment, time or offset fails the call, the right extra and comment do not
ki16(R) :- rzip3(F, In, Z),
    ( zip_file_info_(Z, _, info(9, _, _, _, _, _)) -> A = yes ; A = no ), ( zip_file_info_(Z, _, info(_, 9, _, _, _, _)) -> B = yes ; B = no ),
    ( zip_file_info_(Z, _, info(_, _, zz, _, _, _)) -> C = yes ; C = no ), ( zip_file_info_(Z, _, info(_, _, _, "zz", _, _)) -> D = yes ; D = no ),
    ( zip_file_info_(Z, _, info(_, _, _, _, 1.0, _)) -> E = yes ; E = no ), ( zip_file_info_(Z, _, info(_, _, _, _, _, 1)) -> G = yes ; G = no ),
    ( zip_file_info_(Z, _, info(_, _, '', "hello", _, _)) -> H = yes ; H = no ), close(In), delete_file(F), R = r(A, B, C, D, E, G, H).
% an extra field that is not well formed (id and size, then data; here three bytes and a comment after them: the size read is past the field): minizip refuses the
% entry, the call fails (swipl 10.1.20 answers failed; the same extra with no comment is read, but its text is no pinned answer)
ki17(R) :- rhz(F, [97, 46, 116, 120, 116], [97, 98, 99], [100, 101], In, Z), err(zip_file_info_(Z, _, _), R0), close(In), delete_file(F), R = R0.

% kernel and swipl (S13AT): '$rc_handle'/1 with a resource database. swipl 10.1.20 opens its boot archive as the database (one entry, `$prolog/state.qlf`); the kernel
% has none until the test sets one up (PL_set_resource_db_mem over an archive of ONE entry, the setup of the testset "'$rc_handle'/1 answers the zipper of the
% resource database" of test_zip1_swipl.jl). The rows ka0-ka11 give the same answer in both (queried in swipl, a fresh process per row). Every row that moves a zipper
% moves a CLONE: the database zipper stays idle. NOT a row: zip_close_/2 of a clone (swipl warns and falls into the debugger at the end of stdin).
ka0(R) :- '$rc_handle'(H), ( blob(H, zipper) -> R = yes ; R = no ).
ka1(R) :- '$rc_handle'(H1), '$rc_handle'(H2), ( H1 == H2 -> R = same ; R = differ ).
ka2(R) :- '$rc_handle'(H), zip_clone(H, C), ( C \== H, blob(C, zipper) -> R = yes ; R = no ).
ka3(R) :- err('$rc_handle'(foo), R).
ka4(R) :- err('$rc_handle'(1), R).
ka5(R) :- '$rc_handle'(H), zip_lock(H), zip_unlock(H), R = locked.
ka6(R) :- '$rc_handle'(H), zip_clone(H, C1), zip_clone(H, C2), ( C1 \== C2 -> R = distinct ; R = same ).
ka7(R) :- '$rc_handle'(H), zip_clone(H, C), zipper_goto(C, first), zip_file_info_(C, _, I), ( I = info(_, _, _, _, _, _) -> R = info6 ; R = other ).
ka8(R) :- '$rc_handle'(H), zip_clone(H, C), err(zipper_goto(C, file('no/such/entry')), R).
ka9(R) :- '$rc_handle'(H), zip_clone(H, C), zipper_goto(C, first), zipper_goto(C, first), R = moved.
ka10(R) :- '$rc_handle'(H), zip_clone(H, C), zipper_goto(C, first), err(zipper_goto(C, next), R).
ka11(R) :- '$rc_handle'(H), zip_clone(H, C), zip_clone(C, D), ( blob(D, zipper), D \== C -> R = yes ; R = no ).
