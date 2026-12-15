enum BillingPlan {
  trial(
    id: 'trial',
    title: '7-day trial',
    description: 'Full access for first-time devices.',
    monthlyPriceGuide: 'Free',
    storeProductId: null,
  ),
  smallMonthly(
    id: 'wirespot_small_monthly',
    title: 'Small monthly',
    description: 'Single-site operators, one primary router, core tools.',
    monthlyPriceGuide: 'NGN 5,000 / month',
    storeProductId: 'com.vexel.wirespot.small.monthly',
  ),
  proMonthly(
    id: 'wirespot_pro_monthly',
    title: 'Pro monthly',
    description: 'Multi-router hotspot operations, VPN, printing, reports.',
    monthlyPriceGuide: 'NGN 10,000 / month',
    storeProductId: 'com.vexel.wirespot.pro.monthly',
  ),
  proYearly(
    id: 'wirespot_pro_yearly',
    title: 'Pro yearly',
    description: 'Best value for serious operators and small ISPs.',
    monthlyPriceGuide: 'NGN 100,000 / year',
    storeProductId: 'com.vexel.wirespot.pro.yearly',
  ),
  lifetimeDevice(
    id: 'wirespot_lifetime_device',
    title: 'Lifetime device',
    description: 'Offline device-bound license for direct installations.',
    monthlyPriceGuide: 'NGN 200,000 one-time',
    storeProductId: 'com.vexel.wirespot.lifetime',
  );

  const BillingPlan({
    required this.id,
    required this.title,
    required this.description,
    required this.monthlyPriceGuide,
    required this.storeProductId,
  });

  final String id;
  final String title;
  final String description;
  final String monthlyPriceGuide;

  /// Product ID shared by the Google Play and App Store product catalogs.
  /// Store product IDs are intentionally stable; never change them after
  /// publishing a product in either store.
  final String? storeProductId;

  static BillingPlan fromId(String? id) {
    return BillingPlan.values.firstWhere(
      (plan) => plan.id == id,
      orElse: () => BillingPlan.trial,
    );
  }
}

enum EntitlementSource {
  trial,
  deviceLicense,
  playBilling,
  serverLicense,
  development,
  none,
}

extension EntitlementSourceLabel on EntitlementSource {
  String get label {
    return switch (this) {
      EntitlementSource.trial => 'Trial',
      EntitlementSource.deviceLicense => 'Device license',
      EntitlementSource.playBilling => 'Google Play',
      EntitlementSource.serverLicense => 'Server license',
      EntitlementSource.development => 'Development',
      EntitlementSource.none => 'None',
    };
  }
}
