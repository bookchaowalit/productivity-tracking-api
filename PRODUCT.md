# Tracking cell product contract

## Owner and outcome

**Owner** `bookchaowalit`, accountable for the Tracking cell and its rollout.

Signed-in users of `productivity-tracking-web` maintain lists of books, anime, games and other
media with their own status, progress, ratings and favorites. The Tracking cell owns the data and
business rules formerly hosted in the Next.js tracking route and Prisma tables. The web keeps
NextAuth sign-in and calls the cell server-side as `tracking-web`. Shared catalog items are reused
and each user has a separate tracking row.

## API and data contract

The API is available to the web through gateway route `tracking`. The table lists paths relative to
the cell. Requests through the gateway prepend `/v1/tracking`.

| Operation | Cell path | Behavior |
| --- | --- | --- |
| List | `GET /v1/users/{userId}/tracking` | Filters by category, status, favorites and search. Favorites take precedence over status. A page has at most 100 rows and includes `next_cursor`. The shared tracker count is aggregate |
| Add | `POST /v1/users/{userId}/tracking` | Serializes adds for the same case-insensitive title and category so simultaneous requests can reuse one shared item. Returns `409` when the requesting user already tracks it |
| Update or remove | `PUT` or `DELETE /v1/users/{userId}/tracking/{itemId}` | Updates preserve omitted fields and clear nullable fields on explicit `null`. A missing tracking row for that user returns `404` |
| Privacy export | `GET /v1/users/{userId}/export` | Returns the user's tracking rows, notes and activity as JSON |
| Privacy erasure | `DELETE /v1/users/{userId}` | Removes the user's tracking rows, notes, activity and idempotency records in one transaction. Shared catalog items remain |

The API writes one activity row in the same transaction when a tracking row is added, changed or
removed. A PUT that changes a tracking value records `completed` for a transition to `COMPLETED`,
`rated` for setting a different nonempty rating, or `updated` for other changes. A PUT with no
changed tracking values produces no activity.

The API stores successful tracking `POST`, `PUT` and `DELETE` responses when an `Idempotency-Key`
is supplied. The key is scoped to the user and covers all tracking mutations, so callers must use a
different key for each distinct mutation. Replaying the stored response adds no writes. The web
client currently sends requests without the key. The cell stores notes for import and privacy
operations. The web integration currently exposes list, add, update and remove.

## Trust and operation

- The web derives `{userId}` from its signed-in session. Platform-identity issues its service token
  using `client_credentials` and `private_key_jwt`. The cell verifies RS256, the configured issuer,
  audience `tracking-api`, token lifetime and the route's required scope (`tracking.items:read` or
  `tracking.items:write`). The authenticated service supplies the user ID, which the cell uses to
  scope queries on personal rows.
- Gateway assertions run in `off`, `report` or `enforce` mode. The code defaults to `off` and
  SPEC-003 calls for `enforce` after the report period. Confirm the deployed mode separately. The
  probe paths `/health` and `/readyz` are exempt. `/health` reports process liveness and `/readyz`
  checks database connectivity.
- The documented runtime is the Railway `tracking-api` service with a dedicated Neon database and
  `tracking` schema. The pooled `tracking_api` role serves requests. Schema migrations and the
  legacy Prisma import use a separate migrator connection. The import preserves IDs and reports
  per-user row counts. Migrations run before deploying code that depends on them.
- The API logs a route family, status, timing and request ID. When configured, Sentry reports errors
  with scrubbing for request data and secrets. Token and database configuration values belong in the
  runtime environment.
- Write requests have a 16 KiB body limit.

## Verification and open acceptance

Run `uv sync --extra dev` and `uv run pytest -q --cov` with Python 3.12. The suite uses throwaway
PostgreSQL and locally signed tokens. It covers shared-item reuse, cross-user `404`, pagination,
idempotency, privacy operations, gateway assertion modes, import and migrations.

The AC-03 tests cover a committed progress-only update, one activity row across an idempotent replay,
no activity for a PUT without changes, and rollback when the activity write fails. AC-04 requires
owner confirmation of gateway `enforce` in the deployment. The API provides the privacy routes for
AC-06. Web integration of those routes remains open.

The AC-01 tests check sequential reuse and two simultaneous first adds by different users, with both
matching and differently capitalized titles. The API serializes the item lookup and creation with a
transaction-scoped PostgreSQL lock. Any reconciliation of pre-existing duplicate catalog rows needs
its own migration and evidence.

[Approved SPEC-003](https://github.com/bookchaowalit-website/productivity-tracking-web/blob/a9bd18651fedf223925ae24072a3dc93f5f40c7c/specs/003-tracking-cell/spec.md) · [Current flow and gaps](docs/diagrams/01-business-process.md) · [Operations](README.md) · [API tests](tests/test_tracking.py) · [Gateway tests](tests/test_gateway_assertion.py) · [Operations tests](tests/test_ops.py)
