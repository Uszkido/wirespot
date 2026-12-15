import 'package:flutter_test/flutter_test.dart';
import 'package:wirespot/core/licensing/billing_plan.dart';

void main() {
  test('published store product IDs remain stable and unique', () {
    final ids = BillingPlan.values
        .map((plan) => plan.storeProductId)
        .whereType<String>()
        .toList();

    expect(ids, hasLength(4));
    expect(ids.toSet(), hasLength(ids.length));
    expect(ids, contains('com.vexel.wirespot.pro.monthly'));
    expect(ids, contains('com.vexel.wirespot.lifetime'));
  });
}
