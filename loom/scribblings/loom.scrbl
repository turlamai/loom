#lang scribble/manual
@title{Loom}
@author{Loom contributors}

Loom is a Racket-first full-stack web framework. This manual describes the development preview; it does not certify production readiness.

@section{Getting started}

Install from a trusted checkout using @tt{raco pkg install --auto --name loom-dev --link /absolute/path/to/loom}. Create a project:

@verbatim|{
raco loom new my-app --fullstack
cd my-app
raco loom migrate
raco loom verify --json
raco loom dev --watch
}|

Visit @url{http://127.0.0.1:8080/tasks/1} and @tt{/openapi.json}. The generated SQLite database is anchored to the migration module, not the servlet working directory. The server listens on loopback by default.

@section{HTTP and components}
@defmodule[loom]
Use @racket[route], @racket[make-app] and @racket[serve] to declare routes, assemble middleware and serve requests. Route parameters are available through @racket[route-param]. Literal routes take precedence over parameterized routes. Duplicate route shapes are rejected.

@defmodule[loom/html]
@racket[element], @racket[define-component] and @racket[page-layout] build constrained HTML trees. Raw X-expressions passed to @racket[html-response] are trusted code, not sanitized user HTML.

@defmodule[loom/http]
Use @racket[request-json], @racket[json-response], @racket[query-values], @racket[request-header-values] and @racket[redirect-local]. Buffered body limits are not transport limits.

@section{Data and persistence}
@defmodule[loom/db]
Use @racket[open-sqlite], @racket[open-postgres], @racket[with-db] and @racket[with-transaction] for explicit connection and transaction ownership.

@defmodule[loom/model]
@racket[define-model] declares fields and basic types. @racket[validate-model] rejects invalid or unknown fields; @racket[model-schema] produces JSON Schema.

@defmodule[loom/repository]
Repositories map explicit models to existing tables. CRUD, bounded filtered queries, counts and parent/child associations are supported. Use explicit primary keys, parameterized queries and application-owned authorization.

@defmodule[loom/migrate]
Numbered migrations run transactionally with database locking on SQLite and PostgreSQL. Existing versions and descriptions are checked. Optional @racket[checked-migration] records a caller-supplied SHA-256 checksum for new versions; legacy entries are not retroactively certified. There is no automatic down migration.

@defmodule[loom/db-pool]
Connection pooling is bounded. Applications must manage connection session state; pooled connections do not automatically reset all settings.

@section{Authentication and API contracts}
@defmodule[loom/auth]
Use @racket[authentication-middleware], @racket[require-authentication], @racket[require-role] and @racket[require-resource]. Resolve current principals on each request. Resource policies remain application responsibilities.

@defmodule[loom/openapi]
@racket[api-operation] declares typed JSON input, output, query fields and alternative error responses. @racket[make-api-app] serves the generated OpenAPI document. Protected operations use @tt{#:access}; protected writes require the integrated session store and principal resolver and a single valid @tt{X-Loom-CSRF} header. Public operations do not receive automatic CSRF protection.

@section{Live applications}
@defmodule[loom/live]
Live components combine an initial state factory, pure renderer and registered event handlers. Instances serialize updates and reject stale versions. Use immutable state and bounded, non-reentrant callbacks.

The live registry, HTTP event and snapshot handlers, notification bus and WebSocket transport provide session-owned interaction, invalidation and recovery. Clients do not automatically replay uncertain mutations. Notifications are not durable and state is process-local. Applications authorize topic subscriptions and configure deployment transport limits.

@section{Agent-native workflow}
@verbatim|{
raco loom inspect --json
raco loom verify --json
raco loom migrate --json
}|
The verification command reads the versioned acceptance contract and runs allowlisted checks. Failed checks return a nonzero exit status. Project code is trusted, not sandboxed. The development watcher restarts a child process on source changes; it is not state-preserving hot reload.

@section{Managed runtime}
@defmodule[loom/runtime]
Use @racket[start-runtime] for an opt-in loopback listener with request admission, request IDs, HTTP metrics, health routes and bounded asynchronous logging. Use @racket[runtime-port] and @racket[runtime-snapshot] to inspect the runtime. @racket[runtime-stop!] performs cooperative shutdown with a shared wait budget and returns false on timeout; retry from outside admitted handlers. It does not guarantee response delivery, own database resources or stop a separately managed WebSocket listener.

@defmodule[loom/live-drain]
An optional live drain coordinates WebSocket admission and restart closure. Pass the same drain to the runtime and WebSocket server. Transport errors and blocked application handlers may delay completion.

@section{Deployment boundaries}
Use TLS, external request limits, secure cookies, credential verification, login rate limits and resource authorization. Session state and live registries are in memory; multi-process coordination is not provided. Cross-platform deployment and load testing remain release gates.

@section{Further reading}
See the @hyperlink["https://github.com/turlamai/loom/tree/main/docs"]{module guides} and @hyperlink["https://github.com/turlamai/loom/tree/main/examples"]{examples} for detailed usage and limitations.
