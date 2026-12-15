import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';

import 'billing_plan.dart';

/// A purchase event that must be verified by the WireSpot backend before the
/// app grants or persists a paid entitlement.
class StorePurchaseEvent {
  const StorePurchaseEvent({required this.purchase, required this.plan});

  final PurchaseDetails purchase;
  final BillingPlan plan;

  String get productId => purchase.productID;
  String? get purchaseToken => purchase.verificationData.serverVerificationData;
}

/// StoreKit/Google Play adapter shared by Android and iOS.
///
/// This class deliberately does not unlock premium access by itself. The
/// purchase token or Apple signed transaction must be sent to the backend,
/// verified with Google/Apple, and only then converted into a server
/// entitlement. That prevents a modified client from self-granting access.
class StoreBillingService {
  StoreBillingService({InAppPurchase? store})
    : _store = store ?? InAppPurchase.instance;

  final InAppPurchase _store;
  final _events = StreamController<StorePurchaseEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  Map<String, ProductDetails> _products = const {};

  Stream<StorePurchaseEvent> get purchaseEvents => _events.stream;
  bool get isListening => _subscription != null;

  Future<bool> isAvailable() => _store.isAvailable();

  Future<List<ProductDetails>> loadProducts() async {
    final ids = BillingPlan.values
        .map((plan) => plan.storeProductId)
        .whereType<String>()
        .toSet();
    if (ids.isEmpty) return const [];
    final response = await _store.queryProductDetails(ids);
    if (response.error != null) {
      throw StateError(response.error!.message);
    }
    _products = {
      for (final product in response.productDetails) product.id: product,
    };
    return response.productDetails;
  }

  void startListening() {
    if (_subscription != null) return;
    _subscription = _store.purchaseStream.listen(_handlePurchases);
  }

  Future<void> buy(BillingPlan plan) async {
    final productId = plan.storeProductId;
    if (productId == null) {
      throw ArgumentError.value(
        plan,
        'plan',
        'This plan is not sold in a store',
      );
    }
    final product = _products[productId];
    if (product == null) {
      await loadProducts();
    }
    final resolved = _products[productId];
    if (resolved == null) {
      throw StateError('Store product $productId is not configured yet.');
    }
    final started = await _store.buyNonConsumable(
      purchaseParam: PurchaseParam(productDetails: resolved),
    );
    if (!started) throw StateError('The store could not start this purchase.');
  }

  Future<void> restorePurchases() => _store.restorePurchases();

  Future<void> completeVerifiedPurchase(PurchaseDetails purchase) async {
    if (purchase.pendingCompletePurchase) {
      await _store.completePurchase(purchase);
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _events.close();
  }

  void _handlePurchases(List<PurchaseDetails> purchases) {
    for (final purchase in purchases) {
      final plan = BillingPlan.values.cast<BillingPlan?>().firstWhere(
        (candidate) => candidate?.storeProductId == purchase.productID,
        orElse: () => null,
      );
      if (plan == null) continue;
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        _events.add(StorePurchaseEvent(purchase: purchase, plan: plan));
      }
    }
  }
}
