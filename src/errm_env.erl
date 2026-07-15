-module(errm_env).
-export([load/0, load/1, load/2]).
-export([get/1, get/2, get_files/2]).

% elp:ignore W0020
-include("include/errm_env.hrl").
-export_type([load_option/0]).

-spec load() -> ok | {error, term()}.
load() -> load(".").

-spec load(Dir :: string() | binary()) -> ok | {error, term()}.
load(Dir) -> load(Dir, #{}).

-spec load(Dir :: string() | binary(), Options :: load_option()) -> ok | {error, term()}.
load(Dir, Options) ->
  case file:list_dir(Dir) of
    {ok, Files} ->
      RawFiles = [F || F <- Files, is_list(F), is_env_file(F)],
      EnvFiles = sort_env_files(RawFiles),
      case EnvFiles of
        [] -> {error, no_env_files};
        _ ->
          FullPaths = [filename:join(Dir, F) || F <- EnvFiles],
          load_files(FullPaths, Options)
      end;
    {error, Reason} ->
      {error, Reason}
  end.

sort_env_files(Files) ->
  Sorted = lists:sort(Files),
  case lists:member(".env", Sorted) of
    true  -> [".env" | (Sorted -- [".env"])];
    false -> Sorted
  end.

-spec load_files([file:filename_all()], load_option()) -> ok.
load_files(Files, Options) ->
  Pairs = collect_pairs(Files, []),
  Merged = merge_pairs(Pairs, #{}),
  apply_pairs(Merged, Options),
  ok.

-spec collect_pairs([file:filename_all()], [{string(), string()}]) ->
  [{string(), string()}].
collect_pairs([], Acc) -> Acc;
collect_pairs([File | Rest], Acc) ->
  case file:read_file(File) of
    {ok, Bin} ->
      Pairs = parse_pairs(Bin),
      collect_pairs(Rest, Acc ++ Pairs);
    {error, _Reason} ->
      collect_pairs(Rest, Acc)
  end.

-spec merge_pairs([{string(), string()}], #{string() => string()}) ->
  #{string() => string()}.
merge_pairs([], Acc) -> Acc;
merge_pairs([{K, V} | Rest], Acc) ->
  merge_pairs(Rest, Acc#{K => V}).

-spec apply_pairs(#{string() => string()}, load_option()) -> ok.
apply_pairs(Pairs, Options) ->
  Override = maps:get(override, Options, false),
  apply_pairs_loop(maps:to_list(Pairs), Override).

apply_pairs_loop([], _) -> ok;
apply_pairs_loop([{Key, Value} | Rest], Override) ->
  case Override of
    true ->
      os:putenv(Key, Value);
    false ->
      case os:getenv(Key) of
        false ->
          os:putenv(Key, Value);
        _ -> ok
      end
  end,
  apply_pairs_loop(Rest, Override).

-spec parse_pairs(binary()) -> [{string(), string()}].
parse_pairs(Bin) ->
  Lines = binary:split(Bin, <<"\n">>, [global]),
  parse_pairs_loop(Lines, []).

parse_pairs_loop([], Acc) -> Acc;
parse_pairs_loop([Line | Rest], Acc) ->
  case parse_pair(Line) of
    {ok, Pair} -> parse_pairs_loop(Rest, Acc ++ [Pair]);
    false -> parse_pairs_loop(Rest, Acc)
  end.

parse_pair(<<>>) -> false;
parse_pair(<<"#", _/binary>>) -> false;
parse_pair(Line) ->
  case binary:split(Line, <<"=">>) of
    [Key, Value] ->
      KeyStr = binary_to_list(trim(Key)),
      ValueStr = binary_to_list(expand(trim(Value))),
      {ok, {KeyStr, ValueStr}};
    _ -> false
  end.

-spec get(Key :: string() | binary()) -> {ok, Val :: string()} | {error, term()}.
get(Key) -> 
  get_files(Key, default_files()).

-spec get(Key :: string(), File :: string()) -> {ok, Val :: string()} | {error,
                                                                         term()}.
get(Key, File) when is_list(File) -> get_files(Key, [File]).

-spec get_files(Key :: string() | binary(), Files :: [string() | binary()]) -> {ok, Val :: string()} |
                                                         {error, term()}.
get_files(Key, Files) -> get_from_files(Key, Files).

default_files() ->
  case file:list_dir(".") of
    {ok, All} ->
      Raw = [F || F <- All, is_list(F), is_env_file(F)],
      sort_env_files(Raw);
    {error, _} -> []
  end.

get_from_files(_, []) -> {error, not_found};
get_from_files(Key, [File | Rest]) ->
  case get_single(Key, File) of
    {ok, Val} -> {ok, Val};
    {error, not_found} -> get_from_files(Key, Rest);
    {error, Reason} -> {error, Reason}
  end.

get_single(VarName, File) ->
  case file:read_file(File) of
    {ok, Bin} ->
      case find_var(Bin, VarName) of
        {ok, Value} ->
          os:putenv(VarName, Value),
          {ok, Value};
        {error, Reason} -> {error, Reason}
      end;
    {error, _Reason} ->
      {error, not_found}
  end.

find_var(Bin, VarName) ->
  Lines = binary:split(Bin, <<"\n">>, [global]),
  find_var_in_lines(Lines, VarName).

find_var_in_lines([], _) -> {error, not_found};
find_var_in_lines([Line | Rest], VarName) ->
  case parse_line(Line) of
    {Key, Value} when Key =:= VarName ->
      Expanded = expand(trim(Value)),
      {ok, binary_to_list(Expanded)};
    _ -> find_var_in_lines(Rest, VarName)
  end.

parse_line(<<>>) -> false;
parse_line(<<"#", _/binary>>) -> false;
parse_line(Line) ->
  case binary:split(Line, <<"=">>) of
    [Key, Value] -> {binary_to_list(trim(Key)), trim(Value)};
    _ -> false
  end.

is_env_file(".env") -> true;
is_env_file(".env.example") -> false;
is_env_file(".env.sample") -> false;
is_env_file(".env" ++ _) -> true;
is_env_file(_) -> false.

-spec trim(binary()) -> binary().
trim(Bin) ->
  Str = binary_to_list(Bin),
  Trimmed = string:trim(Str),
  Stripped = strip_quotes(Trimmed),
  list_to_binary(Stripped).

strip_quotes(Str) ->
  case Str of
    [$" | Rest] ->
      case lists:reverse(Rest) of
        [$" | RevTail] -> lists:reverse(RevTail);
        _ -> Str
      end;
    [$' | Rest] ->
      case lists:reverse(Rest) of
        [$' | RevTail] -> lists:reverse(RevTail);
        _ -> Str
      end;
    _ -> Str
  end.

expand(Bin) ->
  expand_loop(Bin, <<>>).

expand_loop(<<>>, Acc) -> Acc;
expand_loop(<<"$", "{", Rest/binary>>, Acc) ->
  case binary:split(Rest, <<"}">>) of
    [Var, Tail] ->
      case os:getenv(binary_to_list(Var)) of
        false -> expand_loop(Tail, <<Acc/binary, "${", Var/binary, "}">>);
        Val   -> expand_loop(Tail, <<Acc/binary, (list_to_binary(Val))/binary>>)
      end;
    _ -> expand_loop(Rest, <<Acc/binary, "${">>)
  end;
expand_loop(<<"$", VarBin/binary>>, Acc) when byte_size(VarBin) > 0 ->
  {Var, Tail} = split_var(VarBin),
  case os:getenv(binary_to_list(Var)) of
    false -> expand_loop(Tail, <<Acc/binary, "$", Var/binary>>);
    Val   -> expand_loop(Tail, <<Acc/binary, (list_to_binary(Val))/binary>>)
  end;
expand_loop(<<C, Rest/binary>>, Acc) ->
  expand_loop(Rest, <<Acc/binary, C>>).

split_var(Bin) ->
  split_var(Bin, <<>>).

split_var(<<C, Rest/binary>>, Acc) when
    C >= $a, C =< $z;
    C >= $A, C =< $Z;
    C >= $0, C =< $9;
    C =:= $_ ->
  split_var(Rest, <<Acc/binary, C>>);
split_var(Rest, Acc) ->
  {Acc, Rest}.
