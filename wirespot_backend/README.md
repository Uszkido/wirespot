# WireSpot Cloud Backend (`wirespot_backend/`)

This directory contains the lightweight **Dart Frog API Server** for WireSpot.
It provides the mobile/web API contract and an organization-scoped JSON file
store. The store survives process restarts when its path is on persistent disk.
Firestore is still recommended before multi-instance hosting.

`FirestoreSnapshotAdapter` is included as the first migration layer. It is
deliberately kept separate from the synchronous JSON store until it passes
Firestore emulator or staging integration checks; production startup hydration
and write-through persistence must not be enabled by accident.

After staging verification, enable the adapter with `WIRESPOT_FIRESTORE_ENABLED=true`,
`FIREBASE_PROJECT_ID`, and `FIREBASE_SERVICE_ACCOUNT_JSON`. The API hydrates
before serving requests and serializes writes through a single queue; if the
adapter is disabled, the existing JSON snapshot remains the fallback.

### Pre-enrollment signing

The authenticated `POST /api/v1/enrollment/issue` endpoint creates an
organization-scoped, one-time enrollment token and returns a signed payload.
Configure both `WIRESPOT_ENROLLMENT_SIGNING_SECRET` (at least 32 random
characters) and `WIRESPOT_PUBLIC_API_URL` in the backend environment. Tokens
expire after 24 hours, are persisted with the backend store, and cannot be
redeemed twice. The payload is intended for routers prepared before delivery;
it does not bypass RouterOS credentials or enable unsafe public management
ports. A companion or local bootstrap is still required for a factory-reset
router.

The Render Blueprint declares these as unsynced secrets. Generate the signing
secret with a password manager or a cryptographically secure generator and do
not commit it to Git. Server-side signing protects enrollment integrity; it is
not end-to-end encryption. Keep cloud command and backup payloads free of
unnecessary credentials until the device-key exchange is deployed.

---

## Pilot deployment

The current API uses an organization-scoped JSON snapshot. Firebase Hosting serves
the web client, but Firestore is **not** the persistence layer for this backend yet.
Creating a Firestore project alone will not make API data durable. Use the JSON
store only for a single-instance pilot, and provide a persistent volume (or replace
the store with a managed database adapter) before treating the service as production.

---

### Git-based hosting deployment: Render

The repository includes a root-level [`render.yaml`](../render.yaml) Blueprint.
It keeps deployment configuration in Git and builds the existing Docker image
from `wirespot_backend/`.

1. Create a free account at [render.com](https://render.com/) and connect GitHub.
2. Choose **New > Blueprint**, select `Uszkido/wirespot`, and choose the `main`
   branch.
3. Render detects `render.yaml`. Review the `wirespot-api` service and click
   **Apply**.
4. Wait for the first build, then copy the generated HTTPS URL, for example
   `https://wirespot-api.onrender.com`.
5. Set that URL as the API Base URL in the WireSpot web or mobile setup screen.

The Blueprint exposes the production settings as unsynced Render environment
variables. Set them in the service dashboard, not in Git: `WIRESPOT_ENV` to
`production`, `WIRESPOT_STORE_PATH` on durable storage, and either a
server-owned `WIRESPOT_OPERATOR_TOKENS` allow-list or the explicit
`WIRESPOT_ENABLE_LOCAL_AUTH=true` pilot switch. The latter keeps the built-in
account registration/login available for a single-instance pilot; use a hosted
identity provider instead before opening a multi-tenant public service.
Leave the environment unset while running a development pilot so the
development login flow remains available.

For a release gate, run the dashboard smoke test with
`WIRESPOT_REQUIRE_PRODUCTION=true`. It will fail rather than silently accepting
the development-token mode or a missing durable-store configuration.

To validate an authenticated hosted sync without putting credentials in Git,
also provide `WIRESPOT_SMOKE_EMAIL` and `WIRESPOT_SMOKE_PASSWORD` when running
`node web_app/smoke-test.mjs`. The check logs in and reads the organization
router inventory. For a dedicated test workspace, set
`WIRESPOT_SMOKE_ROUTER_JSON` to one valid router object to verify a write/read
round-trip as well.
Set `WIRESPOT_SMOKE_TELEMETRY_JSON` to a valid telemetry frame (or a
`{"frames":[...]}` payload) to validate the telemetry write/read path too.

The service is configured with `/health` for health checks and CORS for both
Firebase hosting sites. Render's free web services sleep after inactivity, so
the first request after idle may take longer. The free plan also does not provide
the durable disk required by the JSON snapshot; it is suitable for testing and
small pilots only, not production persistence or guaranteed availability.

For another Git provider, use the same Docker settings: root directory
`wirespot_backend`, Dockerfile `Dockerfile`, context `.`, and port `8080`.

---

## 🌐 Provided Cloud Endpoints

- `GET /health`: Health probe check returning database & backend status.
- `POST /api/v1/auth/pair`: Validate mobile-web device pairing keys (`WS-XXXX-SYNC`).
- `POST /api/v1/auth/login` and `/api/v1/auth/register`: Create a session in
  development or when local pilot authentication is explicitly enabled.
- `POST /api/v1/auth/recover`: Start account recovery (requires a hosted identity provider for delivery in production).
- `GET /api/v1/sync/vouchers` & `POST /api/v1/sync/vouchers`: Sync generated voucher batches across devices.
- `GET /api/v1/routers`: Sync router fleet inventory (MikroTik, Ruijie, OpenWrt, Omada, UniFi, Generic).
- `GET /api/v1/commands/pending`: Return organization-scoped pending cloud commands.
- `POST /api/v1/commands/pending`: Queue a `remote_reboot`, single `router_command`, or organization-scoped `router_script` (1-64 commands) for the mobile agent
  for an online mobile agent; the agent executes it and acknowledges the result.
- `POST /api/v1/commands/<id>/ack`: Record command completion or failure.
- `POST /api/v1/telemetry`: Validate and retain organization-scoped telemetry
  frames (CPU, memory, uptime, and active hotspot users).
- `GET /api/v1/telemetry?limit=120`: Read the most recent real telemetry frames
  for the authenticated organization. The store keeps a bounded history and
  never creates placeholder measurements.
- `POST /api/v1/backup/upload` & `GET /api/v1/backup/latest`: Upload and retrieve the latest backup.
- `GET /api/v1/license/entitlement`: Read the organization's verified entitlement.
- `POST /api/v1/license/entitlement`: Issue an entitlement only when the
  server-only `WIRESPOT_ENTITLEMENT_ADMIN_TOKEN` is configured.

All `/api/v1` data endpoints require `Authorization: Bearer ws_...`. Health
and authentication endpoints are public. For a production deployment, set
`WIRESPOT_ENV=production`, configure `WIRESPOT_STORE_PATH`, and choose one
authentication mode: server-owned `WIRESPOT_OPERATOR_TOKENS` entries in the
form `token|organizationId|role`, or the explicit local pilot switch described
above. In production, organization and role claims from operator tokens are
server-controlled; client-provided role/organization headers are ignored.
Replace local pilot authentication with a hosted identity provider before a
multi-tenant public launch.

Set `WIRESPOT_STORE_PATH` to a persistent disk path (for example
`/var/data/wirespot/store.json` on Render) to retain data across restarts.
Without a persistent volume, the service remains functional but its local
snapshot can be lost during redeployments.

### Hosted release smoke test

The **WireSpot CI** workflow has a manual `workflow_dispatch` job for the
hosted release gate. Add these repository secrets before running it:

- `WIRESPOT_SMOKE_EMAIL` and `WIRESPOT_SMOKE_PASSWORD`: a disposable test
  account in the hosted organization.
- `WIRESPOT_SMOKE_ROUTER_JSON`: an optional router fixture for a write/read
  inventory round-trip.
- `WIRESPOT_SMOKE_TELEMETRY_JSON`: an optional telemetry fixture for a
  write/read telemetry round-trip.

Run the workflow manually from GitHub Actions. The job requires the hosted
health endpoint to report production readiness, then authenticates and checks
the configured round-trips. Never put these values in source files or commit
them to the repository.

---

## 🛠️ Local Testing

Run locally on port 8080:

```bash
cd wirespot_backend
dart pub get
dart pub global activate dart_frog_cli
dart_frog dev
```

Test health check:
```bash
curl http://localhost:8080/health
```
