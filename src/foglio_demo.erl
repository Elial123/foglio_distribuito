-module(foglio_demo).
-export([verifica/0]).

verifica() ->
    try
        {ok, Nodes} = foglio:nodes(),
        [A, B, C] = [cell_for(Node) || Node <- Nodes],
        ok = foglio:set(A, 10),
        ok = foglio:set(B, 5),
        ok = foglio:set(C, {add, A, B}),
        {ok, 15} = foglio:get(C),
        ok = foglio:set(A, 20),
        {ok, 25} = foglio:get(C),
        ok = foglio:set(C, {mul, A, B}),
        {ok, 100} = foglio:get(C),
        ok = foglio:set(C, {sub, A, B}),
        {ok, 15} = foglio:get(C),
        ok = foglio:set(A, {add, C, B}),
        {error, {circular_reference, C}} = foglio:get(C),
        Empty = "ZZ999",
        {error, {empty_cell, Empty}} = foglio:get(Empty),
        [_, _, Third] = Nodes,
        Store = rpc:call(Third, erlang, whereis, [foglio_store]),
        true = is_pid(Store),
        true = rpc:call(Third, erlang, exit, [Store, kill]),
        NewStore = wait_for_store(Third, Store, 100),
        true = is_pid(NewStore),
        {error, {empty_cell, C}} = foglio:get(C),
        ok = foglio:set(C, 42),
        {ok, 42} = foglio:get(C),
        true = rpc:call(Third, erlang, exit, [NewStore, kill]),
        _ = wait_for_store(Third, NewStore, 100),
        {error, {empty_cell, C}} = foglio:get(C),
        ok = rpc:call(Third, gen_server, stop, [foglio_store]),
        {error, {node_unavailable, Third, _}} = foglio:get(C),
        io:format("Verifica completata: celle sui tre nodi, formule, aggiornamenti, cicli, riavvio e nodo non disponibile.~n"),
        erlang:halt(0)
    catch
        Class:Reason:Stack ->
            io:format(standard_error, "Verifica fallita: ~p:~p~n~p~n", [Class, Reason, Stack]),
            erlang:halt(1)
    end.

cell_for(Node) ->
    hd([Cell || N <- lists:seq(1, 100),
                Cell <- ["A" ++ integer_to_list(N)],
                foglio:owner(Cell) =:= {ok, Node}]).

wait_for_store(Node, Previous, Attempts) when Attempts > 0 ->
    case rpc:call(Node, erlang, whereis, [foglio_store]) of
        Pid when is_pid(Pid), Pid =/= Previous -> Pid;
        _ ->
            timer:sleep(100),
            wait_for_store(Node, Previous, Attempts - 1)
    end;
wait_for_store(Node, _Previous, 0) ->
    error({store_restart_timeout, Node}).
