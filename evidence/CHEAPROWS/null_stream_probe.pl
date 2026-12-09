n01(P) :- open_null_stream(S), put_char(S,a), put_char(S,b), line_position(S,P), close(S).
n02(R) :- open_null_stream(S), put_char(S,'\n'), put_char(S,x), line_count(S,L), line_position(S,P), R=[L,P], close(S).
n03(R) :- open_null_stream(S), format(S,"ab~ncd",[]), line_count(S,L), line_position(S,P), R=[L,P], close(S).
n04(P) :- open_null_stream(S), seek(S,5,bof,P), close(S).
n05(R) :- open_null_stream(S), catch(seek(S,0,eof,_), error(F,_), R=F), close(S).
n06(P) :- open_null_stream(S), tab(S,4), line_position(S,P), close(S).
n07(R) :- open_null_stream(S), flush_output(S), R=flushed, close(S).
n08(R) :- open_null_stream(S), close(S), catch(put_char(S,a), error(existence_error(R,_),_), true).
n09(R) :- open_null_stream(S), stream_property(S,buffer(B)), stream_property(S,mode(M)), stream_property(S,type(T)), R=[B,M,T], close(S).
n10(R) :- open_null_stream(S), catch(get_char(S,_), error(permission_error(A,B,_),_), R=[A,B]), close(S).
n11(P) :- open_null_stream(S), write(S,'héllo'), line_position(S,P), close(S).
n12(R) :- open_null_stream(S), open_null_stream(T), S \== T, R=distinct, close(S), close(T).
:- forall(member(N,[n01,n02,n03,n04,n05,n06,n07,n08,n09,n10,n11,n12]), (G=..[N,R], (call(G) -> print(G) ; write(N-failed)), nl)), (flush_output -> writeq(f01), nl ; true), halt.
