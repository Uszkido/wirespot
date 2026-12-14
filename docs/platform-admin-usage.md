# WireSpot platform usage dashboard

The customer dashboard is intentionally organization-scoped. It shows only the
WireSpot installations that have checked in to the signed-in workspace. For
support, licensing, and rollout planning, WireSpot also includes a separate
platform-admin page at `/admin.html` in the web deployment.

## Enable the administrator endpoint

Set `WIRESPOT_PLATFORM_ADMIN_TOKENS` on the API service to one or more long,
random tokens separated by commas. Do not reuse a customer session token and do
not put this value in the repository. Restrict the API and hosting accounts to
the small group that operates WireSpot.

On Render, open the `wirespot-api` service, choose **Environment**, add
`WIRESPOT_PLATFORM_ADMIN_TOKENS`, enter a long random value, save, and redeploy.
For example, generate one locally with `openssl rand -base64 48` (or a password
manager), then paste it into Render. Never paste the value into GitHub issues,
source files, screenshots, or the customer dashboard.

The page calls `GET /api/v1/admin/clients` with the token and returns:

- active installations (heartbeat received within five minutes);
- total installations known to the API;
- organization count;
- platform, app version, coarse region when explicitly supplied, and last seen.

The normal client heartbeat never sends GPS coordinates or router credentials.
An installation appears after its operator signs in and completes a cloud sync.
If it stops checking in, it remains in the history as **Inactive** rather than
being deleted, so support can distinguish an uninstall/offline device from a
new installation.

The current backend store is suitable for the single-instance deployment. Set
`WIRESPOT_STORE_PATH` to persistent storage before production use; use a shared
database when scaling the API to multiple instances.
