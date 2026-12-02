import '../../core/util/json.dart';

class CartLine {
  const CartLine({
    required this.id,
    this.contestUuid,
    this.contestName = 'Contest',
    this.contestType,
    this.priceLabel,
    this.message,
    this.ok = true,
    this.categories = const [],
    this.categoryId,
  });

  factory CartLine.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['contest']);
    return CartLine(
      id: asInt(j['id']) ?? 0,
      contestUuid: asStr(c['uuid']),
      contestName: asStr(c['name']) ?? 'Contest',
      contestType: asStr(c['type']),
      priceLabel: asStr(j['price_label']),
      message: asStr(j['message']),
      ok: j['status'] == 'ok',
      categories: [
        for (final x in asMapList(j['categories']))
          (asInt(x['id']) ?? 0, asStr(x['name']) ?? ''),
      ],
      categoryId: asInt(j['category_id']),
    );
  }

  final int id;
  final String? contestUuid;
  final String contestName;
  final String? contestType;
  final String? priceLabel;

  /// Why this line cannot be paid yet (closed, already joined...).
  final String? message;
  final bool ok;

  /// (id, name) of the categories to pick from.
  final List<(int, String)> categories;
  final int? categoryId;
}

class PaymentMethod {
  const PaymentMethod(this.code, this.label);
  final String code;
  final String label;
}

/// The cart answer: lines, totals and what checkout needs.
class Cart {
  const Cart({
    this.lines = const [],
    this.subtotal,
    this.gst,
    this.total,
    this.ready = false,
    this.reason,
    this.payable = false,
    this.gateways = const [],
    this.defaultGateway,
    this.sandbox = false,
    this.billing = const {},
  });

  factory Cart.fromJson(Map<String, dynamic> j) {
    final totals = asMap(j['totals']);
    final checkout = asMap(j['checkout']);
    final payment = asMap(j['payment']);
    final billing = asMap(j['billing']);
    return Cart(
      lines: [for (final l in asMapList(j['lines'])) CartLine.fromJson(l)],
      subtotal: asStr(totals['subtotal_label']),
      gst: asStr(totals['gst_label']),
      total: asStr(totals['total_label']),
      ready: asBool(checkout['ready']),
      reason: asStr(checkout['reason']),
      payable: asBool(checkout['payable']),
      gateways: [
        for (final g in asMapList(payment['gateways']))
          PaymentMethod(asStr(g['code']) ?? '', asStr(g['label']) ?? ''),
      ],
      defaultGateway: asStr(payment['default']),
      sandbox: asBool(payment['sandbox']),
      billing: {
        for (final e in billing.entries)
          if (asStr(e.value) != null) e.key: asStr(e.value)!,
      },
    );
  }

  final List<CartLine> lines;
  final String? subtotal;
  final String? gst;
  final String? total;
  final bool ready;
  final String? reason;
  final bool payable;
  final List<PaymentMethod> gateways;
  final String? defaultGateway;
  final bool sandbox;
  final Map<String, String> billing;

  int get count => lines.length;
}

class OrderLine {
  const OrderLine({this.name = '', this.contestUuid, this.pending = false});

  factory OrderLine.fromJson(Map<String, dynamic> j) => OrderLine(
    name: asStr(j['name']) ?? '',
    contestUuid: asStr(j['contest_uuid']),
    pending: asBool(j['pending']),
  );

  final String name;
  final String? contestUuid;
  final bool pending;
}

/// What checkout answered with.
class CartOrder {
  const CartOrder({this.paid = false, this.lines = const []});

  factory CartOrder.fromJson(Map<String, dynamic> j) => CartOrder(
    paid: asBool(j['paid']),
    lines: [for (final l in asMapList(j['lines'])) OrderLine.fromJson(l)],
  );

  final bool paid;
  final List<OrderLine> lines;
}
