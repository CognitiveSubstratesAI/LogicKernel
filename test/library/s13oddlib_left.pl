% Rows left out one by one because their answer cannot be compared, each with its reason above it (for the generator).
:- discontiguous lleft/4.
lleft(_, _, _, _) :- fail.
% prints past the current output
lleft(prolog_pretty_print,print_term,2,[v,dict]).
% prints past the current output
lleft(prolog_pretty_print,print_term,2,[list,dict]).
% a random answer
lleft(random,maybe,0,[]).
% a random answer
lleft(random,random,1,[v]).
% a random answer
lleft(random,random,1,[l123]).
% a random answer
lleft(random,random,1,[sorted]).
% a random answer
lleft(random,random,1,[nil]).
% a random answer
lleft(random,random,1,[empty]).
% a random answer
lleft(random,random,1,[atom]).
% a random answer
lleft(random,random,1,[wide]).
% a random answer
lleft(random,random,1,[string]).
% a random answer
lleft(random,random,1,[zero]).
% a random answer
lleft(random,random,1,[minus]).
% a random answer
lleft(random,random,1,[one]).
% a random answer
lleft(random,random,1,[two62]).
% a random answer
lleft(random,random,1,[two64]).
% a random answer
lleft(random,random,1,[ratio]).
% a random answer
lleft(random,random,1,[float]).
% a random answer
lleft(random,random,1,[inf]).
% a random answer
lleft(random,random,1,[nan]).
% a random answer
lleft(random,random,1,[fx]).
% a random answer
lleft(random,random,1,[fa]).
% a random answer
lleft(random,random,1,[list]).
% a random answer
lleft(random,random,1,[tail]).
% a random answer
lleft(random,random,1,[partial]).
% a random answer
lleft(random,random,1,[qual]).
% a random answer
lleft(random,random,1,[cyclic]).
% a random answer
lleft(random,random,1,[closed]).
% a random answer
lleft(random,random,1,[err]).
% a random answer
lleft(random,random,1,[gone]).
% a random answer
lleft(random,random,1,[two]).
% a random answer
lleft(random,random,1,[s]).
% a random answer
lleft(random,random,3,[v,v,v]).
% a random answer
lleft(random,random,3,[l123,v,v]).
% a random answer
lleft(random,random,3,[l123,atom,one]).
% a random answer
lleft(random,random,3,[sorted,v,v]).
% a random answer
lleft(random,random,3,[sorted,atom,one]).
% a random answer
lleft(random,random,3,[v,l123,v]).
% a random answer
lleft(random,random,3,[list,l123,one]).
% a random answer
lleft(random,random,3,[v,sorted,v]).
% a random answer
lleft(random,random,3,[list,sorted,one]).
% a random answer
lleft(random,random,3,[v,v,l123]).
% a random answer
lleft(random,random,3,[list,atom,l123]).
% a random answer
lleft(random,random,3,[v,v,sorted]).
% a random answer
lleft(random,random,3,[list,atom,sorted]).
% a random answer
lleft(random,random,3,[string,fa,string]).
% a random answer
lleft(random,random,3,[string,s,string]).
% a random answer
lleft(random,random,3,[string,string,two62]).
% a random answer
lleft(random,random,3,[string,string,partial]).
% a random answer
lleft(random,random,3,[empty,v,v]).
% a random answer
lleft(random,random,3,[float,v,v]).
% a random answer
lleft(random,random,3,[closed,v,v]).
% a random answer
lleft(random,random,3,[v,string,v]).
% a random answer
lleft(random,random,3,[v,fa,v]).
% a random answer
lleft(random,random,3,[v,s,v]).
% a random answer
lleft(random,random,3,[v,v,two62]).
% a random answer
lleft(random,random,3,[v,v,partial]).
% a random answer
lleft(random,random,3,[empty,atom,atom]).
% a random answer
lleft(random,random,3,[float,atom,atom]).
% a random answer
lleft(random,random,3,[closed,atom,atom]).
% a random answer
lleft(random,random,3,[atom,string,atom]).
% a random answer
lleft(random,random,3,[atom,fa,atom]).
% a random answer
lleft(random,random,3,[atom,s,atom]).
% a random answer
lleft(random,random,3,[atom,atom,two62]).
% a random answer
lleft(random,random,3,[atom,atom,partial]).
% a random answer
lleft(random,random,3,[empty,one,one]).
% a random answer
lleft(random,random,3,[float,one,one]).
% a random answer
lleft(random,random,3,[closed,one,one]).
% a random answer
lleft(random,random,3,[one,string,one]).
% a random answer
lleft(random,random,3,[one,fa,one]).
% a random answer
lleft(random,random,3,[one,s,one]).
% a random answer
lleft(random,random,3,[one,one,two62]).
% a random answer
lleft(random,random_member,2,[v,l123]).
% a random answer
lleft(random,random_member,2,[v,sorted]).
% a random answer
lleft(random,random_member,2,[cyclic,partial]).
% a random answer
lleft(random,random_member,2,[err,partial]).
% a random answer
lleft(random,random_perm2,4,[v,v,v,v]).
% a random answer
lleft(random,random_perm2,4,[l123,v,v,v]).
% a random answer
lleft(random,random_perm2,4,[sorted,v,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,l123,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,sorted,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,l123,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,sorted,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,v,l123]).
% a random answer
lleft(random,random_perm2,4,[v,v,v,sorted]).
% a random answer
lleft(random,random_perm2,4,[float,v,v,v]).
% a random answer
lleft(random,random_perm2,4,[two,v,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,float,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,two,v,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,float,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,two,v]).
% a random answer
lleft(random,random_perm2,4,[v,v,v,float]).
% a random answer
lleft(random,random_perm2,4,[v,v,v,two]).
% a random answer
lleft(random,random_permutation,2,[l123,v]).
% a random answer
lleft(random,random_permutation,2,[sorted,v]).
% a random answer
lleft(random,random_permutation,2,[v,l123]).
% a random answer
lleft(random,random_permutation,2,[v,sorted]).
% a random answer
lleft(random,random_permutation,2,[v,list]).
% a random answer
lleft(random,random_select,3,[v,l123,v]).
% a random answer
lleft(random,random_select,3,[v,sorted,v]).
% a random answer
lleft(random,random_select,3,[v,v,l123]).
% a random answer
lleft(random,random_select,3,[v,v,sorted]).
% a random answer
lleft(random,random_subseq,3,[v,v,v]).
% a random answer
lleft(random,random_subseq,3,[l123,v,v]).
% a random answer
lleft(random,random_subseq,3,[sorted,v,v]).
% a random answer
lleft(random,random_subseq,3,[v,l123,v]).
% a random answer
lleft(random,random_subseq,3,[v,sorted,v]).
% a random answer
lleft(random,random_subseq,3,[v,v,l123]).
% a random answer
lleft(random,random_subseq,3,[v,v,sorted]).
% a random answer
lleft(random,random_subseq,3,[v,list,v]).
% a path of the machine
lleft(backward_compatibility,current_module,2,[v,v]).
% the directory of the run
lleft(url,file_name_to_url,2,[word2,v]).
% an address
lleft(prolog_listing,portray_clause,1,[closed]).
% an address
lleft(prolog_listing,portray_clause,1,[gone]).
% the directory of the run
lleft(uri,uri_file_name,2,[v,word2]).
% a random salt
lleft(crypt,crypt,2,[v,v]).
% a random salt
lleft(crypt,crypt,2,[word,v]).
% a random salt
lleft(crypt,crypt,2,[octets,v]).
% a random salt
lleft(crypt,crypt,2,[s,s]).
% a random salt
lleft(crypt,crypt,2,[err,s]).
% a random salt
lleft(crypt,crypt,2,[two,s]).
% a random salt
lleft(crypt,crypt,2,[nil,v]).
% a random salt
lleft(crypt,crypt,2,[atom,partial]).
% the build date of the C library
lleft(table,table_version,2,[v,v]).
% the build date of the C library
lleft(table,table_version,2,[s,s]).
% the build date of the C library
lleft(table,table_version,2,[zero,cyclic]).
% the build date of the C library
lleft(table,table_version,2,[minus,float]).
% the build date of the C library
lleft(table,table_version,2,[one,atom]).
% the build date of the C library
lleft(table,table_version,2,[one,cyclic]).
% the build date of the C library
lleft(table,table_version,2,[two62,float]).
% the build date of the C library
lleft(table,table_version,2,[two64,wide]).
% the build date of the C library
lleft(table,table_version,2,[two64,closed]).
% the build date of the C library
lleft(table,table_version,2,[ratio,inf]).
% the build date of the C library
lleft(table,table_version,2,[float,wide]).
% the build date of the C library
lleft(table,table_version,2,[float,err]).
% the build date of the C library
lleft(table,table_version,2,[inf,nan]).
% the build date of the C library
lleft(table,table_version,2,[nan,string]).
% the build date of the C library
lleft(table,table_version,2,[nan,err]).
% the build date of the C library
lleft(table,table_version,2,[fx,nan]).
% the build date of the C library
lleft(table,table_version,2,[fa,zero]).
% the build date of the C library
lleft(table,table_version,2,[fa,gone]).
% the build date of the C library
lleft(table,table_version,2,[list,fx]).
% the build date of the C library
lleft(table,table_version,2,[tail,zero]).
% the build date of the C library
lleft(table,table_version,2,[tail,two]).
% the build date of the C library
lleft(table,table_version,2,[partial,fa]).
% the build date of the C library
lleft(table,table_version,2,[qual,minus]).
% the build date of the C library
lleft(table,table_version,2,[qual,two]).
% the build date of the C library
lleft(table,table_version,2,[cyclic,fa]).
% the build date of the C library
lleft(table,table_version,2,[closed,one]).
% the build date of the C library
lleft(table,table_version,2,[closed,s]).
% the build date of the C library
lleft(table,table_version,2,[err,list]).
% the build date of the C library
lleft(table,table_version,2,[gone,one]).
% the build date of the C library
lleft(table,table_version,2,[two,v]).
% the build date of the C library
lleft(table,table_version,2,[two,tail]).
% the build date of the C library
lleft(table,table_version,2,[s,two62]).
% the build date of the C library
lleft(table,table_version,2,[v,tail]).
% the build date of the C library
lleft(table,table_version,2,[nil,two64]).
% the build date of the C library
lleft(table,table_version,2,[empty,nil]).
% the build date of the C library
lleft(table,table_version,2,[empty,partial]).
% the build date of the C library
lleft(table,table_version,2,[atom,two64]).
% the build date of the C library
lleft(table,table_version,2,[wide,empty]).
% the build date of the C library
lleft(table,table_version,2,[wide,qual]).
% the build date of the C library
lleft(table,table_version,2,[string,ratio]).
% two runs of swipl differ
lleft(turtle,rdf_save_canonical_turtle,2,[v,list]).
% a random answer
lleft(random,maybe,1,[ratio]).
% enumerates what is loaded, in an order of its own
lleft(backward_compatibility,export_list,2,[v,v]).
% prints every predicate that is loaded
lleft(prolog_listing,listing,1,[v]).
% the length of a variable's name
lleft(backward_compatibility,write_length,3,[v,v,l123]).
% enumerates a table of predicates in no fixed order
lleft(rdf_db,rdf_predicate_property,2,[s,s]).
% the answer differs between runs of swipl
lleft(rdf_db,rdf_save,1,[v]).
