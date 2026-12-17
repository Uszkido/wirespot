# WireSpot User Manual

**Current release:** 1.1.30+65

WireSpot is an Android hotspot operations app for business Wi-Fi and voucher
networks. MikroTik RouterOS is the current full live connector. The app now has
a multi-brand foundation for Ruijie/Reyee, OpenWrt, TP-Link Omada, Ubiquiti
UniFi, and generic router integrations.

## Branding And Support

- Product: WireSpot
- Company: Vexel Innovations
- Collaboration partner: TechNova Technologies
- Email: Vexelvision@gmail.com
- Phone: +234(0)7038953065
- Website: https://vexel-innovations.vercel.app/

## 1. First Launch

1. Install the APK on an Android device.
2. Open WireSpot.
3. Create a local PIN.
4. On the login screen, choose **Use device security** to unlock with the
   enrolled fingerprint, face, iris, Touch ID, Face ID, or Windows Hello. If
   the device has no enrolled biometric, use the WireSpot PIN instead.
5. Sign in with the PIN after setup.

The PIN is stored as a salted hash. Router passwords and voucher passwords are stored through the secure storage layer, not plain text database fields.

## 2. Recommended Router Setup

Before using MikroTik RouterOS features:

1. Enable the RouterOS API service on the MikroTik router.
2. Create a dedicated RouterOS user for WireSpot with only the permissions needed for hotspot operations.
3. Use a strong password.
4. Prefer API over WireGuard VPN instead of exposing API ports publicly.
5. Confirm the Android device can reach the router VPN address while WireGuard is connected.

Common RouterOS API ports:

- Plain API: `8728`
- SSL API: `8729`

For Ruijie/Reyee, WireSpot can securely store a Ruijie Cloud access token,
verify the cloud connection, discover devices, and show a normalized read-only
dashboard snapshot. It does not alter Ruijie hotspot or voucher settings.
OpenWrt, Omada, and UniFi also provide read-only dashboard snapshots; generic
routers remain connection-only.

See [Ruijie Cloud Setup](ruijie-cloud-setup.md) for the required credentials
and the safe setup process.

## 3. Add A Router

1. Go to Dashboard.
2. Open Routers.
3. Tap Add.
4. Choose the router brand.
5. Enter router name, host, management port, username, and password. For
   Ruijie/Reyee, enter the Ruijie Cloud host and access token instead.
6. Choose SSL if the router API or controller service supports it.
7. Choose the connection mode:
   - Keep **Require WireGuard VPN** on for remote/private VPN routers.
   - Turn it off for **Local LAN** use when your phone is on the same network as the MikroTik.
8. Save.
9. Use Test Connection to confirm RouterOS API access for MikroTik routers.

## Router Fleet And Groups

WireSpot supports multiple saved routers at the same time. The router with the
check mark is the active router used by default in Dashboard, Hotspot, and
Vouchers. Select **Use this router** from any router menu, or use the Dashboard
switch icon, to change it. The choice is remembered when you reopen the app.

Use **Test all router connections** to test available routers concurrently.
The result identifies every online and unavailable router without making one
router block the others.

When adding or editing a router, choose **Router group / site** to attach it
to a business, branch, hotel, estate, or other location. Create a group from
the same form, then use the **Fleet group** filter on the Routers screen to
view and test only that location.

If Test Connection fails, check the selected connection mode first. VPN routers need WireGuard connected. Local LAN routers need the phone connected to the same network as the MikroTik. Then verify host, port, username, password, and RouterOS API service status.

## 4. Local On-Site Use Without VPN

WireSpot can connect without VPN when the Android device is physically on-site and connected to the same LAN or Wi-Fi as the MikroTik.

For local mode:

1. Add or edit the router.
2. Enter the local router IP, for example `192.168.88.1`.
3. Turn off **Require WireGuard VPN**.
4. Save.
5. Test connection.

Do not use local mode for public internet access. It is intended for same-site management only.

## 4.1 Guided phone-only MikroTik setup

For a new MikroTik that is reachable on the local network, use **Routers >
Guided first-time setup**. The wizard can create a named bridge, select several
hotspot ports, keep the WAN/PPPoE port separate, configure DHCP/static/PPPoE
WAN settings, assign a bridge address and pool, add NAT/firewall rules, create
a hotspot profile, and prepare the first hotspot user.

Before applying the plan, review the generated RouterOS commands. WireSpot
creates a router backup, executes the steps in order, verifies the router after
each step, and rolls back when a supported step fails. A factory-reset router
still needs one initial local connection and valid RouterOS credentials; the
wizard cannot bypass RouterOS security.

## 5. Remote Access Methods

WireSpot supports multiple remote access modes for MikroTik management:

- Local LAN: direct on-site access from the same trusted network.
- WireGuard: private VPN access using a WireGuard tunnel.
- MikroTik Back To Home: MikroTik-assisted WireGuard access for routers behind
  NAT.
- ZeroTier: private overlay network access through ZeroTier.
- Public API-SSL: advanced public endpoint using RouterOS API-SSL and strict
  firewall limits.
- Custom / Advanced: operator-managed routing and firewall path.

Prefer private tunnel modes for remote routers. Use public API-SSL only when
the router is firewalled to trusted source addresses and strong credentials are
used.

Back To Home and ZeroTier must already make the router reachable from the
phone. Save the router using the reachable tunnel or overlay IP address.

## 6. Dashboard

The dashboard shows the selected router's operating snapshot:

- Online users
- Active sessions
- Today's sales
- CPU load
- Memory
- Router identity and health
- Interface summary
- Vexel Innovations support and TechNova collaboration details

If no router is configured, add a router before expecting live metrics.

The dashboard can show locally cached values while a router or cloud path is
offline. A green live indicator requires a recent connector snapshot; it is not
set merely because the API health endpoint responds.

Tap the **Online users** dashboard card to open the active hotspot user view
for the selected router.

## 7. Hotspot Management

Open Hotspot from the dashboard to manage:

- Users
- Profiles
- Active sessions
- Cookies
- IP bindings
- Queues

Available MikroTik operations include creating users, creating profiles,
disconnecting active sessions, deleting users, resetting counters, and removing
hotspot records.

WireSpot can help set up common hotspot operations with business presets:

- Quick voucher hotspot
- Small business hotspot
- Hotel guest Wi-Fi
- RADIUS managed hotspot

For MikroTik, these presets prepare RouterOS hotspot, IP pool, DHCP, and NAT
setup plans. Always review generated setup plans before applying them to a live
router. For Ruijie/Reyee and other brands, presets are planned until the brand
connector is implemented.

## 8. Voucher Management

Open Vouchers to generate hotspot access vouchers.

Supported plans include:

- 1 Hour
- 3 Hours
- 6 Hours
- 12 Hours
- 1 Day
- 3 Days
- 7 Days
- 30 Days
- Unlimited

Voucher generation supports:

- Single voucher
- Batch voucher
- Random usernames
- Random passwords
- QR payload generation
- Receipt preview
- Share action
- Bluetooth print action
- Optional RouterOS provisioning for MikroTik routers
- Voucher history

## 9. Reports

Open Reports to view and export:

- Daily revenue
- Weekly revenue
- Monthly revenue
- Sales count
- Voucher history summaries

Export actions provide share-ready CSV/PDF report output for operator records.

## 10. Settings

Settings contains:

- Theme preference
- Language preference: English, French, and Hausa labels
- Notification preference
- Business name
- Currency preference
- License activation
- Permission readiness
- Professional co-branding
- Voucher encoding
- Printer configuration
- Backup preview
- JSON restore flow
- Sign out

## 11. Printing

WireSpot includes Bluetooth thermal printer support for paired ESC/POS printers using 58mm and 80mm receipts. Receipt text includes:

- Business name
- Voucher username/password
- Price
- Validity/time
- QR payload

To add a printer:

1. Pair the printer in Android Bluetooth settings.
2. Open WireSpot Settings.
3. Tap Add printer.
4. Tap Load paired printers.
5. Select the printer.
6. Choose 58mm or 80mm.
7. Save.

Use paired Bluetooth ESC/POS printers for best results. Test each printer model
before live customer use because some low-cost printers implement ESC/POS
commands differently.

## 12. WireGuard VPN

WireSpot expects secure router management access over private paths such as
WireGuard where possible. MikroTik RouterOS commands are currently protected by
the VPN guard when the selected access mode requires a tunnel.

The app includes:

- WireGuard config parsing
- Tunnel status abstraction
- Connect/disconnect platform channel
- Tunnel log and statistics models
- Auto-reconnect coordinator
- VPN guard before RouterOS API communication

The Android build is wired to the official WireGuard tunnel backend. On first
connect, Android may ask for VPN permission. Approve it, then connect again if
the app reports that permission was required.

If the Android permission dialog does not appear, open Settings > Permission
readiness and request VPN consent from there.

WireSpot stores multiple named VPN profiles and lets you edit, select, import,
export, and delete them. Android and iOS normally allow only one full-device
VPN tunnel to be active at a time; use one tunnel with multiple peers when a
single management path must reach several router sites.

### Back To Home

On supported MikroTik hardware, create the Back To Home invitation or peer in
the MikroTik workflow, accept it on the phone, and add the router using the
private address reachable through that tunnel. Keep RouterOS API/API-SSL
restricted to the Back To Home or WireGuard interface.

## 12.1 Cloud Sync and companion devices

Cloud Sync shares one organization workspace between the mobile app, web
dashboard, and companion devices.

1. Sign in to the hosted dashboard and confirm the organization ID.
2. Open Cloud Sync on the activated phone and sign in or pair with the one-time
   code.
3. To use Windows as a companion, generate a Windows companion code on the
   activated phone and pair the Windows app with the same organization.
4. Keep the companion on the router site's LAN or private WireGuard network.
5. From the web dashboard, apply a router setup or send a permitted command.
6. The cloud queue records the command as pending; the companion claims it,
   executes it locally over RouterOS, and reports running, completed, or failed.
7. Keep the companion running until the queue is clear and verify the router
   identity and result.

Only authenticated, organization-scoped commands are delivered. A short lease
prevents two paired companions from executing the same command at once, and a
stale lease can be recovered after a companion crash. Cloud pairing does not
remove the need for a valid RouterOS account.

If the dashboard shows a queued action but nothing happens, confirm the
companion is paired, the router is saved on that companion with the same private
host address, and Test connection succeeds locally. Returning the app from the
background triggers an immediate sync; otherwise the foreground poll runs
approximately once per minute.

## 13. Licensing

WireSpot includes a 7-day full-access trial. After the trial, the app requires
an active license.

For local device-bound licensing:

1. Open Settings.
2. Copy the Device License ID.
3. Generate a license key with the local generator.
4. Paste the key into WireSpot.
5. Tap Apply license.

Each generated local license is bound to the Device License ID used during
generation.

## 14. Professional Co-branding

Professional users can configure operator-facing business details in Settings:

- Business name
- Business email
- Business phone
- Business website
- Business logo selected from the phone gallery

Receipts and reports can show the operator business identity while keeping
WireSpot identified as powered by Vexel Innovations in collaboration with
TechNova Technologies.

To add a business logo, open Settings > Business branding and logo, tap
Choose logo, select a PNG/JPG from the phone gallery, then save co-branding.
WireSpot copies the selected image into app storage so receipts and reports can
reuse it.

## 15. Safe Operating Practice

- Do not expose RouterOS API ports to the public internet.
- Use WireGuard or another private management network.
- Use dedicated RouterOS credentials for WireSpot.
- Rotate credentials if a device is lost.
- Back up settings and voucher history regularly.
- Test voucher generation on a non-critical router before live deployment.

## 16. Captive portals

The Captive Portal Customizer provides Café, Hotel, School, Retail,
Apartment/Estate, Event, and Community ISP style templates, live responsive
preview, logo upload, voucher/member fields, and HTML package export.

Direct upload through the app is currently available for MikroTik RouterOS.
For OpenWrt, export the package and install it through the configured LuCI/SSH
portal package (such as NoDogSplash or CoovaChilli). For Ruijie/Reyee, export
the package and import it through the Ruijie Cloud controller. The app disables
unsupported direct-upload actions rather than pretending that a vendor upload
succeeded.

## 17. Updates and data recovery

Use **About > Software updates** to check the latest signed release. Android
requires the same package ID, signing key, and a higher version code for an
in-place update. Keep the signed APK source and keystore protected.

VPN profiles, activation state, router settings, and workspace data are stored
locally and included in the app backup flow where supported. Export a JSON
backup before uninstalling. Reinstalling can restore data from that backup, but
Android secure-storage migrations or a lost device may require signing in and
pairing again.

## 18. Web dashboard action status

Router reboot, CLI, hotspot-user, profile, and guided setup actions are queued
for a paired companion when cloud access is configured. Local workspace edits
may be saved immediately and synchronized later. A success toast means the
operation was accepted or queued; it does not mean the router has already
executed it. Confirm completion in Cloud Sync and the command history.
