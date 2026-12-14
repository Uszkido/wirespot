# WireSpot platform usage dashboard

The customer dashboard is intentionally organization-scoped. It shows only the
WireSpot installations that have checked in to the signed-in workspace. For
support, licensing, and rollout planning, WireSpot also includes a separate
platform-admin page at `/admin.html` in the web deployment.

## Enable the administrator endpoint

Set `WIRESPOT_PLATFORM_ADMIN_EMAIL` and `WIRESPOT_PLATFORM_ADMIN_PASSWORD` on
the API service for the admin sign-in. Do not reuse a customer password and do
not put either value in the repository. Restrict the API and hosting accounts
to the small group that operates WireSpot.

`WIRESPOT_PLATFORM_ADMIN_TOKENS` remains available for controlled automation,
but the web dashboard uses the email/password login and an eight-hour session.

On Render, open the `wirespot-api` service, choose **Environment**, add the two
admin variables, save, and redeploy. Generate a strong password locally or in a
password manager. Never paste the value into GitHub issues, source files,
screenshots, or the customer dashboard.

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
