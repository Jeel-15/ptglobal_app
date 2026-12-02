// "Is this contest already in my cart?" comes from the cart answer.
import 'package:flutter_test/flutter_test.dart';
import 'package:ptglobal_app/features/cart/cart_state.dart';

void main() {
  test('knows which contests are in the cart', () {
    final c = CartInfo.fromJson({
      'count': 2,
      'lines': [
        {
          'id': 1,
          'contest': {'uuid': 'a'},
        },
        {
          'id': 2,
          'contest': {'uuid': 'b'},
        },
        {'id': 3, 'contest': {}},
      ],
    });
    expect(c.count, 2);
    expect(c.has('a'), isTrue);
    expect(c.has('z'), isFalse);
    expect(c.has(null), isFalse);
  });

  test('an empty or odd answer is an empty cart', () {
    expect(CartInfo.fromJson({}).count, 0);
    expect(CartInfo.fromJson({'lines': 'x'}).contestUuids, isEmpty);
  });
}
