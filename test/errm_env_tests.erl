-module(errm_env_tests).
-include_lib("eunit/include/eunit.hrl").

-define(ENV_VARS, ["FOO", "BAZ", "SECRET", "EXISTING", "NEWVAR",
                   "GREETING", "PATH", "QUOTED", "SINGLE", "UNQUOTED",
                   "REAL", "EXAMPLE", "SAMPLE"]).


cleanup(TestDir) ->
  _ = file:del_dir_r(TestDir),
  [os:unsetenv(Var) || Var <- ?ENV_VARS],
  ok.


write_file(Dir, Name, Content) ->
  Full = filename:join(Dir, Name),
  file:write_file(Full, Content).

load_all_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=bar\nBAZ=qux\n"),
  write_file(TestDir, ".env.local", "FOO=override\nSECRET=123\n"),
  ok = errm_env:load(TestDir),
  ?assertEqual("override", os:getenv("FOO")),
  ?assertEqual("qux", os:getenv("BAZ")),
  ?assertEqual("123", os:getenv("SECRET")),
  ok.

load_specific_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=bar\n"),
  write_file(TestDir, ".env.production", "FOO=prod\n"),
  ok = errm_env:load(TestDir, #{override => true}),
  ?assertEqual("prod", os:getenv("FOO")),
  ok.

get_single_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=bar\nSECRET=xyz\n"),
  ok = errm_env:load(TestDir),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "bar"} = errm_env:get("FOO"),
  {ok, "xyz"} = errm_env:get("SECRET"),
  {error, not_found} = errm_env:get("NONEXISTENT"),
  ok = file:set_cwd(CurrentDir),
  ok.

get_files_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=bar\n"),
  write_file(TestDir, ".env.local", "FOO=local\n"),
  write_file(TestDir, ".env.production", "FOO=prod\n"),
  ok = errm_env:load(TestDir),
  Prod = case unicode:characters_to_list(filename:join(TestDir, ".env.production")) of
           L when is_list(L) -> L
         end,
  Local = case unicode:characters_to_list(filename:join(TestDir, ".env.local")) of
            L1 when is_list(L1) -> L1
          end,
  Env   = case unicode:characters_to_list(filename:join(TestDir, ".env")) of
            L2 when is_list(L2) -> L2
          end,
  {ok, "prod"} = errm_env:get_files("FOO", [Prod, Local, Env]),
  {ok, "local"} = errm_env:get_files("FOO", [Local, Env]),
  {ok, "bar"} = errm_env:get("FOO", Env),
  ok.

override_test(TestDir) ->
  os:putenv("EXISTING", "old"),
  write_file(TestDir, ".env", "EXISTING=new\nNEWVAR=hello\n"),
  ok = errm_env:load(TestDir, #{override => false}),
  ?assertEqual("old", os:getenv("EXISTING")),
  ?assertEqual("hello", os:getenv("NEWVAR")),
  ok = errm_env:load(TestDir, #{override => true}),
  ?assertEqual("new", os:getenv("EXISTING")),
  ok.

expansion_test(TestDir) ->
  os:putenv("USER", "alice"),
  write_file(TestDir, ".env", "GREETING=Hello ${USER}!\nPATH=/usr/bin:$PATH\n"),
  ok = errm_env:load(TestDir),
  ?assertEqual("Hello alice!", os:getenv("GREETING")),
  ?assertNotEqual(false, os:getenv("PATH")),
  ok.

quotes_test(TestDir) ->
  write_file(TestDir, ".env",
             "QUOTED=\"hello world\"\nSINGLE='foo bar'\nUNQUOTED=simple\n"),
  ok = errm_env:load(TestDir),
  ?assertEqual("hello world", os:getenv("QUOTED")),
  ?assertEqual("foo bar", os:getenv("SINGLE")),
  ?assertEqual("simple", os:getenv("UNQUOTED")),
  ok.

missing_file_test(TestDir) ->
  {ok, []} = file:list_dir(TestDir),
  {error, no_env_files} = errm_env:load(TestDir),
  {error, enoent} = errm_env:load("/nonexistent"),
  Missing = case unicode:characters_to_list(filename:join(TestDir, ".env.missing")) of
              L3 when is_list(L3) -> L3
            end,
  {error, not_found} = errm_env:get("FOO", Missing),
  ok.

skip_examples_test(TestDir) ->
  write_file(TestDir, ".env", "REAL=1\n"),
  write_file(TestDir, ".env.example", "EXAMPLE=2\n"),
  write_file(TestDir, ".env.sample", "SAMPLE=3\n"),
  ok = errm_env:load(TestDir),
  ?assertEqual("1", os:getenv("REAL")),
  ?assertEqual(false, os:getenv("EXAMPLE")),
  ?assertEqual(false, os:getenv("SAMPLE")),
  ok.


env_test_() ->
  TestFuns = [fun load_all_test/1,
              fun load_specific_test/1,
              fun get_single_test/1,
              fun get_files_test/1,
              fun override_test/1,
              fun expansion_test/1,
              fun quotes_test/1,
              fun missing_file_test/1,
              fun skip_examples_test/1],
  [ {setup,
     fun() ->
         {ok, Cwd} = file:get_cwd(),
         Unique = erlang:unique_integer([positive]),
         TestDir = filename:absname(filename:join(Cwd, "test_env_" ++ integer_to_list(Unique))),
         _ = file:del_dir_r(TestDir),
         ok = file:make_dir(TestDir),
         [os:unsetenv(Var) || Var <- ?ENV_VARS],
         TestDir
     end,
     fun cleanup/1,
     fun(TestDir) ->
         [fun() -> TestFun(TestDir) end]
     end}
    || TestFun <- TestFuns ].
