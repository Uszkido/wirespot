# Google Play and App Store billing

WireSpot supports one entitlement model with three purchase channels:

- Google Play Billing for the Android store build.
- StoreKit for the iOS App Store build.
- Paystack/Vexel tokens for direct APK, Windows, Linux, and enterprise installs.

The app now contains the shared store adapter in
`lib/core/licensing/store_billing_service.dart`. It queries products, starts a
non-consumable/subscription purchase, restores purchases, and emits purchase
events. It never grants premium access by itself. A backend must verify the
Google purchase token or Apple signed transaction first, then write a server
entitlement.

## Product IDs

Create matching products in Google Play Console and App Store Connect:

| Plan | Product ID | Type |
| --- | --- | --- |
| Small monthly | `com.vexel.wirespot.small.monthly` | Auto-renewing subscription |
| Pro monthly | `com.vexel.wirespot.pro.monthly` | Auto-renewing subscription |
| Pro yearly | `com.vexel.wirespot.pro.yearly` | Auto-renewing subscription |
| Lifetime | `com.vexel.wirespot.lifetime` | Non-consumable one-time purchase |

Keep these IDs unchanged after publishing products.

## Google Play production setup

1. Create the subscriptions and lifetime product in Play Console for package
   `com.wirespot.app`.
2. Create a Google Cloud service account with Play Developer API access.
3. Configure the backend with the service-account credentials and the package
   name.
4. Add a Real-time Developer Notifications (RTDN) topic.
5. On a purchase event, send the purchase token to the backend. Verify it with
   the Play Developer API, acknowledge it, and then grant the entitlement.
6. Process renewals, cancellations, refunds, and voided purchases through RTDN.

Never verify or grant a Play purchase only in the Flutter client.

## Apple production setup

1. Configure the same product IDs in App Store Connect under one subscription
   group plus the lifetime non-consumable product.
2. Finish Apple signing for the `com.wirespot.app` bundle before distribution.
3. Create an App Store Server API key and configure the issuer ID, key ID, and
   private key only on the backend.
4. Configure App Store Server Notifications V2.
5. Verify signed transactions on the backend and grant/update the same server
   entitlement record used by Google Play.
6. Implement restore purchases using StoreKit's current entitlements flow.

The current CI iOS artifact is unsigned and is not ready for App Store review.

## Direct-download activation

The Vexel website may continue to use Paystack or an approved Vexel token for
direct APK, Windows, Linux, and enterprise customers. That server route should
write the same entitlement record, with `source` set to `paystack` or `vexel`.

Do not expose the GitHub activation workflow or a signing secret in the
browser. GitHub Actions remains for release builds and controlled operator
tasks; customer activation must go through an authenticated backend endpoint.

## Release automation

Pushing a `v*` tag runs the WireSpot CI build for Android, Windows, Linux, and
iOS and publishes the artifacts to a GitHub release. Android releases include
both a signed APK for direct downloads and a signed AAB for Google Play. The
Vexel download page reads the latest GitHub release, so new tagged builds are
picked up automatically without another CMS edit.

Store publishing itself still requires the store credentials and signing
configuration described above. Keep those credentials in GitHub/Vercel
secrets and never expose them to the browser.
