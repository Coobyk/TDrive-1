# tdrive_cli API

Pure router entry points:

- `route(argv: Vec<str>) -> Result<Route, CliError>` validates argv and produces
  either local output or one explicit `RpcCall`.
- `parse(argv: Vec<str>) -> Result<Request, CliError>` is the command-shape
  parser beneath `route`.
- `manifest_json()` is the `commands --json` manifest; `version_json()`,
  `help_text(topic)`, and `usage_text()` cover the offline commands.

Execution:

- `DaemonTransport` is the daemon RPC service:
  `fn call(call: RpcCall) -> Result<RpcReply, tdrive.core.Error>`.
  `DaemonTransport.Unavailable` is the binary default; integration supplies a
  real layer. `DaemonTransport.Fixed` and `DaemonTransport.Raw` are test layers.
- `check_local(route)` applies best-effort download no-clobber and JSON
  single-file `put` checks.
- `execute(route)` renders local output, JSON envelopes, raw `cat` bytes, or
  transport errors.
- `run(argv)` wires the full flow; `main()` reads `std.os.args()` and delegates
  to `run`.

Contracts:

- Success JSON: `{schema_version, ok:true, command, data}` on stdout.
- Error JSON: `{schema_version, ok:false, error:{code, message, retryable, hint?}}`
  on stderr.
- Exit codes: 0 success, 1 operation failure, 2 invalid/unsupported command,
  3 input/authentication, 4 not found, 5 conflict/confirmation, 6 timeout or
  unavailable.
