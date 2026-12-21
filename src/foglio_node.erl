%% =====================================================
%% Avvio e sincronizzazione dei nodi del foglio distribuito
%% =====================================================

-module(foglio_node).
-export([start/0, connect/0]).

%% -----------------------------------------------------------------
%% start/0
%%
%% Avvia il processo foglio_store locale.
%% Ogni nodo mantiene il proprio archivio di celle.
%% -----------------------------------------------------------------
start() ->
    try start_node() of
        ok -> ok;
        {error, Reason} ->
            io:format(standard_error, "Impossibile avviare il nodo: ~p~n", [Reason]),
            init:stop(1)
    catch
        Class:Reason:Stack ->
            io:format(standard_error, "Impossibile avviare il nodo: ~p:~p~n~p~n",
                      [Class, Reason, Stack]),
            init:stop(1)
    end.

start_node() ->
    case foglio:nodes() of
        {ok, Nodes} ->
            case start_store_monitor() of
                ok ->
                    %% Avvia il ciclo di connessione ai nodi mancanti in background
                    spawn(fun() -> connect_loop(Nodes -- [node()], undefined) end),
                    io:format("Nodo ~p pronto.~n", [node()]),
                    ok;
                {error, _} = Error ->
                    Error
            end;
        {error, _} = Error ->
            Error
    end.

%% Soluzione temporanea in attesa di un supervisore OTP.
start_store_monitor() ->
    Parent = self(),
    {Pid, Ref} = spawn_monitor(fun() -> store_monitor(Parent) end),
    receive
        {Pid, Result} ->
            erlang:demonitor(Ref, [flush]),
            Result;
        {'DOWN', Ref, process, Pid, Reason} ->
            {error, {store_monitor, Reason}}
    end.

store_monitor(Parent) ->
    process_flag(trap_exit, true),
    case foglio_store:start_link() of
        {ok, Store} ->
            Parent ! {self(), ok},
            watch_store(Store);
        {error, Reason} ->
            Parent ! {self(), {error, Reason}}
    end.

watch_store(Store) ->
    receive
        {'EXIT', Store, normal} ->
            io:format(standard_error, "Archivio arrestato normalmente.~n", []);
        {'EXIT', Store, Reason} ->
            io:format(standard_error, "Archivio terminato: ~p. Riavvio in corso.~n", [Reason]),
            restart_store()
    end.

restart_store() ->
    timer:sleep(1000),
    case foglio_store:start_link() of
        {ok, Store} ->
            io:format("Archivio riavviato.~n"),
            watch_store(Store);
        {error, Reason} ->
            io:format(standard_error, "Riavvio dell'archivio fallito: ~p. Nuovo tentativo.~n", [Reason]),
            restart_store()
    end.

%% -----------------------------------------------------------------
%% connect_loop/2
%%
%% Ciclo di attesa per la connessione ai nodi mancanti.
%% Nodes: lista dei nodi da controllare
%% PreviousMissing: lista dei nodi mancanti al ciclo precedente
%% -----------------------------------------------------------------
connect_loop(Nodes, PreviousMissing) ->
    Missing = missing_nodes(Nodes),
    case {Missing, PreviousMissing} of
        {Same, Same} -> ok;
        {[], _} -> io:format("Tre nodi pronti. Prova foglio:set(\"A1\", 10).~n");
        {_, _} -> io:format("In attesa dei nodi: ~p~n", [Missing])
    end,
    timer:sleep(1000),
    connect_loop(Nodes, Missing).

%% -----------------------------------------------------------------
%% connect/0
%%
%% Recupera la lista dei nodi del cluster e verifica (usato se -verifica selezionato)
%% che tutti siano raggiungibili.
%% -----------------------------------------------------------------
connect() ->
    {ok, Nodes} = foglio:nodes(),

    %% Esclude il nodo corrente dalla lista dei controlli.
    wait_for_nodes(Nodes -- [node()], 100).

%% -----------------------------------------------------------------
%% wait_for_nodes/2
%%
%% Attende che tutti i nodi del cluster:
%%   1. rispondano al ping
%%   2. abbiano avviato foglio_store
%%
%% Attempts indica il numero massimo di tentativi.
%% -----------------------------------------------------------------
wait_for_nodes(Nodes, Attempts) ->
    Missing = missing_nodes(Nodes),

    case {Missing, Attempts} of

        %% Cluster completamente operativo
        {[], _} ->
            ok;

        %% Timeout
        {_, 0} ->
            io:format(
                standard_error,
                "Nodi non disponibili: ~p~n",
                [Missing]),
            erlang:halt(1);

        %% Ritenta dopo 100 ms
        _ ->
            timer:sleep(100),
            wait_for_nodes(Nodes, Attempts - 1)
    end.

%% -----------------------------------------------------------------
%% missing_nodes/1
%%
%% Restituisce la lista dei nodi che non rispondono al ping
%% o che non hanno avviato foglio_store.
%% -----------------------------------------------------------------
missing_nodes(Nodes) ->
    [N || N <- Nodes,
          net_adm:ping(N) =/= pong orelse
          not is_pid(rpc:call(N, erlang, whereis, [foglio_store], 1000))].