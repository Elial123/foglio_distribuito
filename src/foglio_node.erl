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
    case foglio_store:start() of

        %% Avvio corretto del gen_server
        {ok, _Pid} ->
            io:format("Nodo ~p pronto.~n", [node()]);

        %% Errore di avvio
        {error, Reason} ->
            io:format(
                standard_error,
                "Impossibile avviare il nodo: ~p~n",
                [Reason]),
            erlang:halt(1)
    end.

%% -----------------------------------------------------------------
%% connect/0
%%
%% Recupera la lista dei nodi del cluster e verifica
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

    Missing =
        [N || N <- Nodes,

               %% nodo non raggiungibile
               net_adm:ping(N) =/= pong

               orelse

               %% foglio_store non registrato sul nodo
               not is_pid(
                    rpc:call(
                        N,
                        erlang,
                        whereis,
                        [foglio_store]))
        ],

    case {Missing, Attempts} of

        %% Cluster completamente operativo
        {[], _} ->
            io:format(
              "Tre nodi pronti. Prova foglio:set(\"A1\", 10).~n");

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
            wait_for_nodes(Missing, Attempts - 1)
    end.