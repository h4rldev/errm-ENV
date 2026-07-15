-module(errm_env_tests).
-include_lib("eunit/include/eunit.hrl").

-define(ENV_VARS, ["FOO", "BAZ", "SECRET", "EXISTING", "NEWVAR",
                   "GREETING", "PATH", "QUOTED", "SINGLE", "UNQUOTED",
                   "REAL", "EXAMPLE", "SAMPLE", "JWT_SECRET"]).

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
  Prod = filename:join(TestDir, ".env.production"),
  Local = filename:join(TestDir, ".env.local"),
  Env   = filename:join(TestDir, ".env"),
  Env0 = case Env of
    Env1 when is_list(Env1) -> Env1
  end,

  {ok, "prod"} = errm_env:get_files("FOO", [Prod, Local, Env]),
  {ok, "local"} = errm_env:get_files("FOO", [Local, Env]),
  {ok, "bar"} = errm_env:get("FOO", Env0),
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
  Missing = filename:join(TestDir, ".env.missing"),
  Missing0 = case Missing of
    Missing1 when is_list(Missing1) -> Missing1
  end,

  {error, not_found} = errm_env:get("FOO", Missing0),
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

get_relative_path_test(TestDir) ->
  write_file(TestDir, ".env", "JWT_SECRET=abc123\nCOOKIE_SECRET=xyz\n"),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "abc123"} = errm_env:get("JWT_SECRET", "./.env"),
  {ok, "xyz"} = errm_env:get("COOKIE_SECRET", "./.env"),
  {error, not_found} = errm_env:get("NONEXISTENT", "./.env"),
  ok = file:set_cwd(CurrentDir),
  ok.

get_relative_no_dot_test(TestDir) ->
  write_file(TestDir, "errm.env", "FOO=bar\n"),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "bar"} = errm_env:get("FOO", "errm.env"),
  ok = file:set_cwd(CurrentDir),
  ok.

get_absolute_path_test(TestDir) ->
  Abs = filename:join(TestDir, ".env"),
  Abs0 = case Abs of
    Abs1 when is_list(Abs1) -> Abs1
  end,

  write_file(TestDir, ".env", "SECRET=shh\n"),
  {ok, "shh"} = errm_env:get("SECRET", Abs0),
  ok.

duplicate_keys_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=first\nFOO=second\n"),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "first"} = errm_env:get("FOO", "./.env"),
  ok = file:set_cwd(CurrentDir),
  ok.

spaces_test(TestDir) ->
  write_file(TestDir, ".env", "KEY = value with spaces\n"),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "value with spaces"} = errm_env:get("KEY", "./.env"),
  ok = file:set_cwd(CurrentDir),
  ok.

bom_test(TestDir) ->
  BOM = <<239,187,191>>,  %% UTF-8 BOM
  Content = <<"FOO=bar\n">>,
  file:write_file(filename:join(TestDir, ".env"), <<BOM/binary, Content/binary>>),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {error, not_found} = errm_env:get("FOO", "./.env"),
  ok = file:set_cwd(CurrentDir),
  ok.

crlf_test(TestDir) ->
  write_file(TestDir, ".env", "FOO=bar\r\nBAZ=qux\r\n"),
  {ok, CurrentDir} = file:get_cwd(),
  ok = file:set_cwd(TestDir),
  {ok, "bar"} = errm_env:get("FOO", "./.env"),
  {ok, "qux"} = errm_env:get("BAZ", "./.env"),
  ok = file:set_cwd(CurrentDir),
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
              fun skip_examples_test/1,
              %% New tests:
              fun get_relative_path_test/1,
              fun get_relative_no_dot_test/1,
              fun get_absolute_path_test/1,
              fun duplicate_keys_test/1,
              fun spaces_test/1,
              fun bom_test/1,
              fun crlf_test/1],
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
