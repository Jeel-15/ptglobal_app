import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/util/json.dart';

/// What is in the cart right now: how many, and which contests. One source for
/// the Explore badge and every "Add to cart" button.
class CartInfo {
  const CartInfo(this.count, this.contestUuids);
  const CartInfo.empty() : this(0, const {});

  factory CartInfo.fromJson(Map<String, dynamic> cart) =>
      CartInfo(asInt(cart['count']) ?? 0, {
        for (final line in asMapList(cart['lines']))
          ?asStr(asMap(line['contest'])['uuid']),
      });

  final int count;
  final Set<String> contestUuids;

  bool has(String? contestUuid) =>
      contestUuid != null && contestUuids.contains(contestUuid);
}

/// Refresh it (`ref.invalidate`) after any change to the cart.
final cartInfoProvider = FutureProvider.autoDispose<CartInfo>(
  (ref) async => ref.watch(isStudentProvider)
      ? CartInfo.fromJson((await ref.watch(apiProvider).get('/cart')).data)
      : const CartInfo.empty(),
  retry: (_, _) => null,
);
