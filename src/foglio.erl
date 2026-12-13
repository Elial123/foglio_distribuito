-module(foglio).
-export([set/2, get/1, owner/1, nodes/0]).

-type cell() :: string().
-type value() :: number() | {add | sub | mul, cell(), cell()}.

-spec set(cell(), value()) -> ok | {error, term()}.
set(Cell, Value) ->
    case {valid_cell(Cell), valid_value(Value)} of
        {true, true} -> call(Cell, {put, Cell, Value});
        {false, _} -> {error, {invalid_cell, Cell}};
        {_, false} -> {error, {invalid_value, Value}}
    end.

-spec get(cell()) -> {ok, number()} | {error, term()}.
get(Cell) ->
    case valid_cell(Cell) of
        true -> evaluate(Cell, []);
        false -> {error, {invalid_cell, Cell}}
    end.

-spec owner(cell()) -> {ok, node()} | {error, term()}.
owner(Cell) ->
    case valid_cell(Cell) of
        false -> {error, {invalid_cell, Cell}};
        true ->
            case ?MODULE:nodes() of
                {ok, Nodes} -> {ok, lists:nth(erlang:phash2(Cell, 3) + 1, Nodes)};
                Error -> Error
            end
    end.

-spec nodes() -> {ok, [node()]} | {error, not_distributed}.
nodes() ->
    case string:split(atom_to_list(node()), "@") of
        ["nonode", "nohost"] -> {error, not_distributed};
        [_Name, Host] ->
            {ok, [list_to_atom(Name ++ "@" ++ Host)
                  || Name <- ["foglio1", "foglio2", "foglio3"]]}
    end.

valid_cell(Cell) when is_list(Cell), length(Cell) =< 16 ->
    lists:all(fun(C) -> is_integer(C) andalso C >= 0 andalso C =< 127 end, Cell)
        andalso re:run(Cell, "\\A[A-Z]+[1-9][0-9]*\\z", [{capture, none}]) =:= match;
valid_cell(_) ->
    false.

valid_value(Value) when is_number(Value) -> true;
valid_value({Op, Left, Right}) when Op =:= add; Op =:= sub; Op =:= mul ->
    valid_cell(Left) andalso valid_cell(Right);
valid_value(_) -> false.

call(Cell, Request) ->
    case owner(Cell) of
        {ok, Node} ->
            try gen_server:call({foglio_store, Node}, Request, 5000) of
                Reply -> Reply
            catch
                exit:Reason -> {error, {node_unavailable, Node, Reason}}
            end;
        Error -> Error
    end.

evaluate(Cell, Visiting) ->
    case lists:member(Cell, Visiting) of
        true -> {error, {circular_reference, Cell}};
        false ->
            case call(Cell, {get, Cell}) of
                {ok, Value} -> evaluate_value(Value, [Cell | Visiting]);
                error -> {error, {empty_cell, Cell}};
                {error, _} = Error -> Error
            end
    end.

evaluate_value(Value, _Visiting) when is_number(Value) ->
    {ok, Value};
evaluate_value({Op, Left, Right}, Visiting) ->
    case evaluate(Left, Visiting) of
        {ok, L} ->
            case evaluate(Right, Visiting) of
                {ok, R} -> {ok, calculate(Op, L, R)};
                Error -> Error
            end;
        Error -> Error
    end.

calculate(add, A, B) -> A + B;
calculate(sub, A, B) -> A - B;
calculate(mul, A, B) -> A * B.
