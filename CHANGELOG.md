# Changelog

## 1.1.30+65 - 2026-12-17

- Published the updated operator and user manuals with cloud-companion setup,
  command recovery, VPN guidance, captive-portal limitations, and update
  recovery instructions.
- Added router-host fallback data to web-queued reboot, CLI, hotspot-user,
  profile, and setup commands so companions can resolve their local router ID.
- Prevented acknowledged commands from replaying and added a short claim lease
  for multiple paired companions.
- Triggered an immediate cloud poll when a companion app returns to the
  foreground.
- Clarified and guarded unsupported direct OpenWrt/Ruijie portal deployment.

## 1.1.22

- Release signed with the recovered WireSpot upload key for in-place updates from 1.1.12.

## 1.1.21

- Detects revoked cloud sessions immediately after a 401 response.
- Clears stale credentials and guides the operator to sign in again.

## 1.1.20

- Fixed the cloud settings card test for the lazy scrolling layout.
- Verified the complete Flutter test suite before the release build.

## 1.1.19

- Production release after Firestore persistence and hosted synchronization verification.
- Includes signed companion enrollment redemption and resilient Render cold-start recovery.

## 1.1.18

- Connected the signed router pre-enrollment API to the cloud client and settings UI.
- Operators can copy a 24-hour, one-time signed enrollment payload for pre-provisioned routers.

## 1.1.17

- Added a connection-path indicator to the phone-only setup wizard.
- Added a preflight RouterOS connection test before backups or mutations begin.
- Setup now clearly reports unreachable LAN, VPN, or companion paths before making changes.

## 1.1.16

- Added optional captive-portal deployment to the phone-only MikroTik setup wizard.
- The portal is backed up and deployed only after the verified router plan succeeds.
- A portal failure restores the complete pre-setup router backup.

## 1.1.15

- Added DHCP, static IP, and PPPoE choices to the phone-only MikroTik setup wizard.
- Added step-by-step WAN commands with verification and backup rollback support.
- Included the optional first hotspot user in the transactional setup plan so failures restore the pre-setup backup.

## 1.1.14

- Added LAN MikroTik discovery directly inside the phone-only setup flow.

## 1.1.13

- Added a cloud connection guide with local API, WireGuard, and companion-device paths plus one-time companion enrollment codes.

## 1.1.12

- Simplified phone-only MikroTik onboarding with named bridge input, multi-port selection, and optional first hotspot user creation.

## 1.1.11

- Fixed GitHub release artifact discovery and Firebase deployment validation.

## 1.1.10

- Published Android, Windows, and Linux releases independently of the optional unsigned iOS job.
- Fixed the hotspot profile dialog analyzer failure that blocked release builds.

## 1.1.9

- Added profile-based hotspot user assignment in the Mikhmon-style user flow.
- Preserved WireGuard configurations, app settings, and active device-license metadata through local backups, cloud backups, and automatic restore after reinstall when the same organization is used. Expired or revoked activations are never restored as valid.

## 1.1.8

- Added phone-only MikroTik setup with verified sequential execution and automatic rollback.
- Added a protected professional RouterOS terminal with connection-path detection and write permission checks.

## 1.1.7

- Fixed combined voucher/member portal forms so RouterOS receives one valid username and password pair.

## 1.1.6

- Added direct MikroTik captive-portal deployment with an automatic router backup.
- Added logo upload, voucher-only/member-login controls, and eight portal design presets.
- Added responsive preview and deployment confirmation in the mobile customizer.

## 1.1.5

- Added responsive portal designs and multi-port MikroTik bridge setup in the mobile wizard.

All notable WireSpot changes should be documented here.

The format follows practical release notes for operators and maintainers.

## 1.1.3+38 - 2026-12-14

Bridge WAN and portal setup release.

### Added

- Guided bridge WAN and portal setup workflow for network operators.
- Additional setup and command handling improvements across the web workspace and backend.

### Changed

- Increased the Android version code so this release can update v1.1.2 installations.

## 1.1.2+37 - 2026-12-14

Update delivery and platform operations release.

### Added

- In-app Android update download and installation flow.
- Updated administrative web workspace and production sync tooling.

### Changed

- Increased the Android version code so this build can update the previous release.

## 1.1.1+36 - 2026-12-14

Production-readiness and documentation update.

### Added

- Technical operator manual in PDF and editable Markdown form.
- Organization-scoped cloud router merge, role-aware API actions, and live
  telemetry handling that refuses fabricated vendor readings.
- OpenWrt read-only ubus dashboard snapshots for real board, resource, and
  interface telemetry; unsupported mutations continue to fail closed.
- Windows, Linux, and unsigned iOS packaging checks in CI.

### Changed

- Non-MikroTik connectors now fail closed for unsupported commands and
  snapshots instead of presenting simulated data.
- Version metadata and the wiki now point to the current 1.1.1+36 artifact.

## Unreleased

### Added

- Multi-router fleet operations: persistent active-router selection, concurrent
  on-demand connection tests, reachable-router summary, site/business groups,
  and fleet filtering by group.
- Limited Ruijie/Reyee Cloud connector for secure token-based connection
  verification through device discovery, with hotspot and voucher operations
  kept disabled pending verified vendor API contracts.
- Ruijie Cloud operator setup guide covering API credential requirements,
  secure token handling, connection testing, and current limitations.
- Multi-brand router foundation for MikroTik, Ruijie/Reyee, OpenWrt, TP-Link
  Omada, Ubiquiti UniFi, and generic router records.
- Hotspot business setup presets for quick voucher, small business, hotel
  guest Wi-Fi, and RADIUS-managed deployments.
- iOS roadmap documenting the future Flutter iOS target, required native
  platform-channel work, and App Store release path.
- Gallery-based business logo picker for professional co-branding, with selected
  images copied into WireSpot app storage for stable receipt/report reuse.
- Router-aware scheduler execution for active session refresh and expired
  active-session cleanup across enabled MikroTik routers.
- Scheduler voucher cleanup now removes expired, unused local voucher records
  and clears their encrypted stored passwords.
- Settings now includes a premium "Run due tasks now" scheduler action for
  field testing and manual operator execution.
- Scheduler tests covering due-task execution, skipped tasks, session refresh,
  expired session disconnect behavior, and voucher cleanup.

### Changed

- Hotspot and voucher router selectors now follow and update the app-wide
  active router selection.
- README, user manual, operator guide, privacy policy, diagnostics, pitch, and
  GitHub templates now describe WireSpot as a multi-brand hotspot operations
  app while identifying MikroTik RouterOS as the current full live connector.

## 0.1.26+27 - 2026-07-16

WireSpot collaboration branding build.

### Added

- New WireSpot logo mark, full collaboration logo, and brand board assets.
- TechNova Technologies collaboration partner identity across app support,
  Settings, dashboard, README, Play Store guide, and operator docs.
- Shared branding constants for partnership line, tagline, and powered-by text.

### Changed

- App logo widgets now use the new WireSpot mark instead of the older Vexel-only
  logo asset.
- Voucher receipts and printer payloads now identify the product as WireSpot.
- Report exports use the official Vexel Innovations and TechNova Technologies
  collaboration line.

## 0.1.25+26 - 2026-07-16

Remote access mode foundation build.

### Added

- Router remote access modes for Local LAN, WireGuard, MikroTik Back To Home,
  ZeroTier, Public API-SSL, and Custom/Advanced management.
- Router form selector with per-mode guidance, recommended ports, and SSL
  defaults for API-SSL paths.
- Persisted `remote_access_mode` router database column with migration.
- Android Play Store channel and Settings button to open Google Play
  subscription/app management.

### Changed

- Router list now shows the selected remote access method instead of a
  WireGuard-only label.
- RouterOS API VPN guard now treats WireGuard, Back To Home, and ZeroTier as
  private tunnel modes.

## 0.1.24+25 - 2026-07-14

Branding, license, and dashboard support polish build.

### Added

- Business branding and logo settings moved near the top of Settings.
- Operator logo file path preview for co-branded receipts and reports.
- Operator logo path passed through voucher receipt printing with Vexel logo fallback.
- Professional repository governance updates for license, security,
  contributing, code of conduct, support, issue templates, pull request
  template, and CODEOWNERS.

### Changed

- Device-bound local licenses now use shorter `VEXEL-XXXX-XXXX` keys.
- Existing legacy `WS-...` device licenses remain valid.
- Dashboard support panel now uses professional copy actions instead of a cramped table layout.
- README governance links now include the support policy and proprietary
  license notice.

## 0.1.23+24 - 2026-07-14

Professional co-branding and complete documentation build.

### Added

- Professional co-branding settings for operator business name, email, phone,
  and website.
- Co-branded voucher receipt preview, share, and print output.
- Active JSON backup restore flow for settings and printer profiles.
- WireSpot pitch document for product/business presentation.
- Complete operator guide covering setup, licensing, daily operation,
  troubleshooting, and release preparation.
- Unit coverage for co-branded receipt output.

### Changed

- License screen now uses an active license-request copy action instead of
  inactive Play Billing placeholder buttons.
- License generator tool now avoids analyzer `print` warnings.
- Report export cleanup removes unnecessary string interpolation.

## 0.1.22+23 - 2026-07-13

Settings, language, currency, and support polish build.

### Added

- Root app wiring for saved theme and language preferences.
- Hausa language option beside English and French for WireSpot-controlled labels.
- Default currency setting with NGN and common African/global currencies.
- More organized Vexel Innovations support card with copyable contact rows.
- Workstation transfer guide for moving the project to another PC.

### Changed

- License card now makes active licensed access clear even during the trial period.
- Applying a license now shows an immediate refresh confirmation.

## 0.1.21+22 - 2026-07-13

Payment and licensing foundation build.

### Added

- Subscription plan catalog for trial, monthly, yearly, and lifetime device plans.
- Entitlement source tracking for trial, device license, Google Play, server license, and development access.
- Expiring billing entitlement support for future Play Billing and server validation.
- License settings UI with active plan/source details and subscription plan list.
- Payment and licensing strategy documentation with Play Console product IDs.
- Unit coverage for active and expired billing entitlements.

## 0.1.20+21 - 2026-07-13

Play Store release preparation build.

### Added

- Release signing configuration using local `android/key.properties`.
- Safe signing properties template and ProGuard rules placeholder.
- Privacy policy draft for Play Store publication.
- Play Store release guide with AAB build and listing checklist.

## 0.1.19+20 - 2026-07-13

Reports export polish build.

### Changed

- Improved report PDF text layout with branded summary and detailed sales sections.
- Expanded CSV export columns with minor-unit and major-unit amounts.
- Added report sharing through the Android share sheet.
- Expanded report export tests.

## 0.1.18+19 - 2026-07-13

Scheduler execution engine build.

### Added

- In-app scheduler execution service that starts at app boot.
- Due-task interval checks and last-run status recording.
- Daily sales summary and database backup scheduler execution actions.
- Scheduler last-run status display in Settings.
- Scheduler execution service tests.

## 0.1.17+18 - 2026-07-13

Thermal logo raster build.

### Added

- Android ESC/POS raster logo printing from the Vexel logo asset.
- Paper-width-aware logo scaling before voucher receipt text.
- Best-effort logo printing fallback so receipts still print if raster output fails.
- Platform printer test coverage for logo asset handoff.

## 0.1.16+17 - 2026-07-13

Native thermal QR build.

### Added

- ESC/POS native QR commands for voucher receipt printing.
- Paper-width-aware QR sizing for 58mm and 80mm printers.
- Text fallback payload below the native QR block.

## 0.1.15+16 - 2026-07-13

Thermal receipt layout build.

### Changed

- Improved 58mm and 80mm thermal receipt text layout.
- Added ESC/POS text alignment, bold, and header sizing commands.
- Wrapped QR payloads and long contact lines for narrow receipt printers.
- Expanded receipt formatter test coverage.

## 0.1.14+15 - 2026-07-13

Ticket template editor build.

### Added

- Editable ticket template layout controls in Settings.
- Saved custom ticket template fields for paper width, logo marker, QR, price, and footer.
- Ticket template serialization coverage.

## 0.1.13+14 - 2026-07-13

WireGuard permission hotfix build.

### Fixed

- Android VPN permission approval now returns to WireSpot and resumes the pending tunnel connection.
- WireGuard auto-reconnect settings are hydrated after the Flutter frame instead of during build.
- WireGuard VPN service now has an explicit label for Android VPN settings.

## 0.1.12+13 - 2026-07-12

WireGuard QR import build.

### Added

- Camera permission declaration for WireGuard QR imports.
- WireGuard QR scanner page backed by `mobile_scanner`.
- Scan QR action on the WireGuard tunnel card.
- Camera readiness guidance on the Permissions screen.

## 0.1.11+12 - 2026-07-12

Android permission readiness build.

### Added

- Permission Readiness screen for VPN consent, Bluetooth printer access, and network permission guidance.
- Direct Android WireGuard VPN permission request method through the platform channel.
- Settings shortcut for permission readiness checks.
- WireGuard page action for granting Android VPN access before connecting.

## 0.1.10+11 - 2026-07-12

Trial licensing and operator access build.

### Added

- 7-day app trial with full-app license gate after expiry.
- Device-bound license ID and license status in Settings.
- Local license generator script and license-generation documentation.
- Dashboard online-users metric now opens Hotspot sessions directly.
- WireGuard page now explains Android VPN consent requirements.
- WireGuard selected-tunnel and auto-reconnect settings foundation.

### Changed

- Dashboard app bar branding is more restrained and professional.

## 0.1.9+10 - 2026-07-12

WireGuard management screen build.

### Added

- WireGuard page for tunnel import, connect, disconnect, status, statistics, and logs.
- WireGuard route linked from Settings.
- Router action shortcut for routers that require WireGuard.

## 0.1.8+9 - 2026-07-12

Hotspot setup analyzer cleanup build.

### Fixed

- Added a mounted guard before opening the hotspot setup review dialog after an async gap.

## 0.1.7+8 - 2026-07-12

Hotspot setup review build.

### Added

- Review step before applying hotspot setup changes.
- Hotspot setup plan model that lists planned RouterOS command groups and attributes.
- Unit coverage for setup plan ordering.

## 0.1.6+7 - 2026-07-12

Advanced hotspot network provisioning build.

### Added

- Optional LAN provisioning controls in the hotspot setup assistant.
- RouterOS IP address, pool, DHCP network, DHCP server, and NAT masquerade command generation.
- Idempotent RouterOS checks before adding network provisioning records.
- Unit coverage for advanced hotspot provisioning attributes.

## 0.1.5+6 - 2026-07-12

Hotspot setup assistant build.

### Added

- Hotspot setup assistant entry point on the Hotspot screen.
- RouterOS hotspot setup input model for server name, interface, server profile, DNS name, hotspot address, pool, login modes, and RADIUS.
- RouterOS hotspot setup service flow that creates/reuses the hotspot server profile and adds or updates the hotspot server.
- Unit coverage for hotspot setup RouterOS attribute mapping.

## 0.1.4+5 - 2026-07-12

Ticket template selection build.

### Added

- Premium-gated ticket template selector in Settings.
- Settings-backed selected receipt template for voucher preview, sharing, and printing.
- Receipt output now includes the selected template name and template footer.

### Fixed

- QR preview visibility now follows the selected template instead of requiring a voucher password.

## 0.1.3+4 - 2026-07-12

Premium and advanced hotspot foundation build.

### Added

- Local premium entitlement service and dev license keys for Play Store billing preparation.
- Premium gate foundation for batch vouchers and advanced voucher generation.
- Voucher encoding settings for username/password mode, PIN-only mode, numeric/alphanumeric generation, prefix, and length ranges.
- Advanced voucher generation controls for NGN price, data limit, profile, quantity, prefix, username length, and password length.
- Ticket template domain model for 58mm, 80mm, and QR compact ticket layouts.
- Scheduler settings foundation for active-session refresh, expired-user cleanup, voucher cleanup, daily sales summary, and database backup.
- Advanced hotspot profile inputs for upload/download speed, shared users, session timeout, idle timeout, keepalive timeout, price, and data limit metadata.
- Advanced hotspot user inputs for username/password, username-only, PIN-only, NGN price notes, time limit, profile, and data limit.

## 0.1.2+3 - 2026-07-11

Phone-tested navigation and layout fix build.

### Fixed

- Dashboard section buttons now push pages so Android back/swipe returns to the dashboard instead of exiting the app.
- Dashboard active-user count now reads hotspot active sessions and falls back to authorized hotspot hosts.
- Dashboard app bar uses a compact section menu to avoid right-side overflow on narrow phones.
- Report summary cards and settings printer dialog controls now have safer constraints for phone screens and larger text.
- Router add/edit save and cancel return to the previous page when possible.

## 0.1.1+2 - 2026-07-11

Step 15 hardening build.

### Added

- Real Android Bluetooth paired-printer listing through the printer platform channel.
- ESC/POS text receipt printing over Bluetooth RFCOMM/SPP for paired thermal printers.
- Android Bluetooth runtime permission handling.
- Settings dialog support for loading and selecting paired Bluetooth printers.
- Android VPN permission launch when WireGuard connect is requested.
- Official WireGuard Android tunnel dependency wiring through `com.wireguard.android:tunnel`.
- Android WireGuard `GoBackend` connect, disconnect, status, log, and statistics integration.

### Changed

- Printer platform errors now return operator-readable messages to Flutter.
- WireGuard Android layer now reports permission needs more clearly before backend connection.

### Still In Progress

- Official WireGuard tunnel backend is wired in. Final validation requires a real Android device, a valid WireGuard config, and first-time Gradle dependency resolution.

## 0.1.0+1 - 2026-07-11

Initial active development build.

### Added

- Flutter Android project scaffold.
- Vexel Innovations branding and logo.
- Local PIN setup and login flow.
- Dashboard shell with router health panels.
- Router management with secure credential storage.
- RouterOS API client implemented from scratch.
- WireGuard service abstraction and Android platform-channel foundation.
- Local LAN router mode with per-router `Require WireGuard VPN` toggle.
- Hotspot users, profiles, sessions, cookies, IP bindings, and queues management foundation.
- Voucher generation, QR payload, receipt template, history, print/share foundations.
- Reports, revenue summaries, export foundations, settings, backup preview.
- Android debug APK build flow.
- User manual and technical diagnostics documentation.

### Verified

- `flutter analyze` passes.
- Android debug APK builds with:

```powershell
C:\tmp\wirespot_flutter\flutter\bin\flutter.bat --no-version-check build apk --debug --target-platform android-arm64
```

### Known Limitations

- Real-device WireGuard tunnel validation and reconnect hardening are still production-hardening tasks.
- Vendor-specific ESC/POS handling needs completion for printers that do not support standard SPP text mode.
- Export actions are foundations and need polished file output flows.
- Full RouterOS hotspot server setup wizard is planned for a later step.
## 1.1.4

- Show available WireSpot updates from the dashboard with a direct path to the installer.

