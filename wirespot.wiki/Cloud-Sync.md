# ☁️ Cloud Sync

## Mobile app

Open **Settings → Cloud** and save the WireSpot API URL, organization ID, and
session. The mobile app uses a local queue so operations can be retried when
the connection returns.

## Web dashboard

1. Create an account or sign in.
2. Open **Cloud Sync → Cloud Settings**.
3. Enter the deployed backend URL, not the Firebase Firestore REST URL.
4. Save the URL and select **Test**. A healthy server responds from `/health`.
5. Select **Sync Now** to upload vouchers and refresh router inventory.

Protected API requests require `Authorization: Bearer ws_...`. Health and
authentication routes are public.

## Companion command execution

Pair a phone or Windows companion with the same organization and keep it on the
router site's LAN or private VPN. The web dashboard queues RouterOS commands;
the companion claims each pending command, resolves the local router by ID or
host, executes it sequentially, and acknowledges `running`, `completed`, or
`failed`. Completed commands are not replayed. A stale 15-minute lease can be
recovered if a companion crashes. Returning the companion app to the foreground
triggers an immediate poll.

## Current backend scope

The hosted backend supports authentication, router inventory, voucher sync,
telemetry, backups, and pending commands. Production deployments must use the
configured persistent store/Firestore adapter and server-owned authentication
secrets; a healthy `/health` response alone does not prove that a companion is
authenticated or that a router is online.
