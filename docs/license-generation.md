# WireSpot License Generation Guide

This guide explains how to generate and apply local device-bound WireSpot
licenses for direct APK installs, field testing, early customers, and offline
operators.

## Overview

WireSpot includes:

- 7-day full-access trial.
- Device license ID shown inside Settings.
- Device-bound license generator.
- Local license activation inside the app.

Each generated license is tied to one WireSpot device ID. A key generated for
one phone should not activate another phone.

## When To Use Local Licenses

Use local licenses for:

- direct APK installs outside Play Store
- early field testing
- enterprise/offline customers
- customers who cannot use Google Play Billing
- support demos and controlled pilots

For public Play Store release, use Play Billing or server-side validation as
the production licensing path.

## Operator Activation Flow

1. Open WireSpot.
2. Go to **Settings**.
3. Find **Premium license**.
4. Copy the **Device license ID**.
5. Send the device ID to the license issuer.
6. Enter the returned license key in WireSpot.
7. Tap **Apply license**.
8. Confirm the license status changes to active.

## Generate A License

From the project root:

```powershell
C:\tmp\wirespot_flutter\flutter\bin\dart.bat run tools\license_generator.dart DEVICE_ID
```

Example:

```powershell
C:\tmp\wirespot_flutter\flutter\bin\dart.bat run tools\license_generator.dart 1234567890ABCDEF
```

Example output:

```text
1234567890ABCDEF => VEXEL-1234-913D
```

Use the generated `VEXEL-...` value as the license key in WireSpot Settings.

## Batch Generation

You can pass multiple device IDs:

```powershell
C:\tmp\wirespot_flutter\flutter\bin\dart.bat run tools\license_generator.dart DEVICE_ID_1 DEVICE_ID_2 DEVICE_ID_3
```

The tool prints one license per device ID.

## Rules

- Device IDs must be at least 8 characters.
- Copy the device ID exactly from WireSpot.
- Remove accidental spaces before generating.
- Do not reuse one device license for multiple operators.
- Store issued license records securely.

## Recommended License Record

Keep a private record like this:

```text
Customer:
Business:
Phone:
Email:
Device ID:
License key:
Plan:
Issued date:
Expiry or lifetime:
Notes:
```

## Security Notes

Local licenses are useful for offline/direct distribution, but they are not a
replacement for production billing security. For public paid release, validate
entitlements with Google Play Billing or a Vexel license server.

## Plans and deactivation

WireSpot supports lifetime device licenses plus monthly and yearly subscription
plans. The local generator creates device-bound lifetime keys; monthly and
yearly plans are handled through Google Play or a future server licensing
service.

To remove a local activation, open **Settings → Premium license** and choose
**Deactivate this device**. This clears the activation from the current device;
it does not cancel a Google Play subscription or revoke a server-side license.

Never publish private signing keys, billing secrets, or server license signing
secrets in the GitHub repository.

## Email delivery from GitHub Actions

The **Generate mobile device activation** workflow can email a generated code
to the customer. Add these GitHub Actions repository secrets first:

- `RESEND_API_KEY`: a Resend API key with permission to send mail.
- `VEXEL_LICENSE_FROM_EMAIL`: a verified sender, for example
  `WireSpot <licenses@your-verified-vexel-domain>`. A Gmail address cannot be
  used as an arbitrary sender unless the email provider has verified it.

When running the workflow, fill in **Recipient email**. The code is sent only
after generation succeeds and remains available in the seven-day activation
artifact for the operator. If the recipient field is left empty, the workflow
generates the code without sending email.

For production customer activation, prefer an authenticated Vexel website
endpoint that records the customer, device ID, payment, and issued license.
Keep the signing material and email provider key on the server; never put them
in the Flutter app or browser.
