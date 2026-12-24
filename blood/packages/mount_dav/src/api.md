# tdrive.mount_dav public API

Entry point:

- `handle<B: Backend, V: SessionValidator>(mut backend, validator, config, request) -> Response`
  routes one WebDAV request through authorization, path validation, method
  dispatch and protocol headers.

Request/response:

- `Request`, `Response`, `Header`, `Method`, `status_text`, `error_status`.
- Build requests with `Method.parse` and a raw escaped `target`.

Backend contract:

- `Backend` provides `stat`, `list`, `read_range`, `write`, `mkdir`, `delete`,
  `move`, `copy`, `create_lock`, `refresh_lock`, `unlock`, `lookup_lock` and
  `locks`.
- `MemoryBackend` is a deterministic in-memory implementation for tests and
  dry runs.

Path and XML helpers:

- `parse_relative_path`, `strip_capability`, `parse_destination`,
  `percent_encode_path`, `href_for`, `xml_escape`, `sanitize_message`.
- `parse_propfind`, `render_multistatus`, `http_date`,
  `lockdiscovery_document`.

Authorization:

- `AuthConfig`, `parse_authorization`, `authenticate`, `SessionValidator`,
  `StaticSession`. Credentials and tokens are never logged or echoed.
