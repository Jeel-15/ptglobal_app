import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/field.dart';
import '../../core/network/api_exception.dart';
import '../../core/pip.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../core/util/json.dart';
import '../../core/widgets.dart';
import '../contests/data/contest_models.dart';
import '../contests/presentation/contest_detail_screen.dart';
import '../home/data/dashboard.dart';
import 'cart_models.dart';
import 'cart_state.dart';

/// The website's cart drawer as a screen: Cart -> Billing -> Payment -> Done.
class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartState();
}

enum _Step { cart, billing, payment, done }

const _fields = [
  ('name', 'Full name', TextInputType.name),
  ('email', 'Email', TextInputType.emailAddress),
  ('phone', 'Phone', TextInputType.phone),
  ('address', 'Address', TextInputType.streetAddress),
  ('city', 'City', TextInputType.text),
  ('state', 'State', TextInputType.text),
  ('pincode', 'PIN code', TextInputType.number),
  ('gstin', 'GSTIN (optional, for school invoices)', TextInputType.text),
];

const _autofill = {
  'name': [AutofillHints.name],
  'email': [AutofillHints.email],
  'phone': [AutofillHints.telephoneNumber],
  'address': [AutofillHints.fullStreetAddress],
  'city': [AutofillHints.addressCity],
  'state': [AutofillHints.addressState],
  'pincode': [AutofillHints.postalCode],
};

class _CartState extends ConsumerState<CartScreen> {
  Cart? _cart;
  CartOrder _order = const CartOrder();
  String _doneMessage = '';
  ApiException? _error;
  String? _notice;
  Map<String, String> _fieldErr = {};
  _Step _step = _Step.cart;
  bool _busy = false;
  String? _gateway;
  final _billing = {for (final f in _fields) f.$1: TextEditingController()};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _billing.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _apply(Cart cart) {
    // Badge and "Add to cart" buttons elsewhere read the same cart.
    Future.microtask(() {
      if (mounted) ref.invalidate(cartInfoProvider);
    });
    final first = _cart == null;
    _cart = cart;
    _gateway ??= cart.defaultGateway;
    if (first) {
      for (final f in _fields) {
        _billing[f.$1]!.text = cart.billing[f.$1] ?? '';
      }
    }
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final r = await ref.read(apiProvider).get('/cart');
      if (mounted) setState(() => _apply(Cart.fromJson(r.data)));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _change(Future<Cart> Function() call) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final data = await call();
      if (mounted) setState(() => _apply(data));
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _notice =
              e.firstError('category') ?? e.firstError('cart') ?? e.friendly,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Required fields are checked before the payment step, as the website's
  /// form does. The server checks the formats.
  bool _billingFilled() {
    final missing = {
      for (final f in _fields)
        if (f.$1 != 'gstin' && _billing[f.$1]!.text.trim().isEmpty)
          f.$1: 'Required',
    };
    setState(() {
      _fieldErr = missing;
      _notice = missing.isEmpty ? null : 'Please fill the highlighted fields.';
    });
    return missing.isEmpty;
  }

  Future<void> _checkout() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _notice = null;
      _fieldErr = {};
    });
    try {
      final payable = _cart!.payable;
      final r = await ref
          .read(apiProvider)
          .post(
            '/cart/checkout',
            body: {
              'billing': {
                for (final f in _fields)
                  f.$1: _billing[f.$1]!.text.trim().isEmpty
                      ? null
                      : _billing[f.$1]!.text.trim(),
              },
              if (payable) 'gateway': _gateway,
            },
          );
      unawaited(ref.read(dashboardProvider.notifier).refresh());
      if (!mounted) return;
      Haptics.success();
      setState(() {
        _cart = Cart.fromJson(asMap(r.data['cart']));
        _order = CartOrder.fromJson(asMap(r.data['order']));
        _doneMessage = r.message;
        _step = _Step.done;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      final fields = {
        for (final entry in e.errors.entries)
          if (entry.key.startsWith('billing.'))
            entry.key.substring(8): entry.value.first,
      };
      setState(() {
        _fieldErr = fields;
        if (fields.isNotEmpty) _step = _Step.billing;
        _notice =
            e.firstError('cart') ??
            e.firstError('gateway') ??
            e.firstError('contest') ??
            (fields.isNotEmpty
                ? 'Please fix the highlighted fields.'
                : e.friendly);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = _cart;
    const titles = ['Cart', 'Billing', 'Payment', 'Done'];
    return PopScope(
      canPop: _step == _Step.cart || _step == _Step.done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          setState(() => _step = _Step.values[_step.index - 1]);
        }
      },
      child: Scaffold(
        backgroundColor: Ptg.cream,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Text(
            titles[_step.index],
            style: PtgText.display(22, weight: 700),
          ),
        ),
        body: cart == null
            ? _error != null
                  ? StateMessage.error(_error!, onRetry: _load)
                  : const Center(
                      child: CircularProgressIndicator(color: Ptg.teal),
                    )
            : switch (_step) {
                _Step.cart => _items(cart),
                _Step.billing => _form(),
                _Step.payment => _review(cart),
                _Step.done => _done(),
              },
        bottomNavigationBar:
            cart == null || _step == _Step.done || cart.count == 0
            ? null
            : _footer(cart),
      ),
    );
  }

  Widget _footer(Cart cart) {
    final ready = cart.ready;
    final note = _notice ?? (ready ? null : cart.reason);
    Widget row(String label, Object? value, {bool strong = false}) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: PtgText.body(14, weight: strong ? 900 : 700)),
        Text(
          asStr(value) ?? '—',
          style: PtgText.body(14, weight: strong ? 900 : 800),
        ),
      ],
    );
    return Material(
      color: Colors.white,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            10 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row('Subtotal', cart.subtotal),
              row('GST', cart.gst),
              row('Total', cart.total, strong: true),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    note,
                    textAlign: TextAlign.center,
                    style: PtgText.body(13, color: Ptg.danger, weight: 800),
                  ),
                ),
              const SizedBox(height: 8),
              ChunkyButton(
                label: _step != _Step.payment
                    ? 'Continue'
                    : cart.payable
                    ? 'Pay ${cart.total ?? ''}'
                    : 'Join for free',
                height: 50,
                loading: _busy,
                onPressed: !ready
                    ? null
                    : () {
                        if (_step == _Step.payment) {
                          _checkout();
                        } else if (_step == _Step.cart || _billingFilled()) {
                          setState(() {
                            _notice = null;
                            _step = _Step.values[_step.index + 1];
                          });
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _items(Cart cart) {
    final lines = cart.lines;
    if (lines.isEmpty) {
      return const StateMessage(
        title: 'Your cart is empty',
        body: 'Find a quiz, essay, painting or art contest and add it here.',
        mood: PipMood.shy,
      );
    }
    final note = PtgText.body(13, color: Ptg.muted, weight: 700);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        for (final line in lines)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: line.ok ? Ptg.line : Ptg.danger,
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        line.contestName,
                        style: PtgText.display(17, weight: 700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: Ptg.muted,
                      ),
                      onPressed: () => _change(
                        () async => Cart.fromJson(
                          (await ref
                                  .read(apiProvider)
                                  .delete('/cart/items/${line.id}'))
                              .data,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  [
                    line.contestType,
                    line.priceLabel,
                  ].whereType<String>().join(' · '),
                  style: PtgText.body(14, weight: 800),
                ),
                if (line.message != null)
                  Text(
                    line.message!,
                    style: PtgText.body(13, color: Ptg.danger, weight: 800),
                  ),
                if (line.categories.length > 1) ...[
                  const SizedBox(height: 8),
                  Text('Category', style: note),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final c in line.categories)
                        ChoiceChip(
                          label: Text(c.$2),
                          selected: line.categoryId == c.$1,
                          selectedColor: Ptg.tintTeal,
                          onSelected: (_) => _change(
                            () async => Cart.fromJson(
                              (await ref
                                      .read(apiProvider)
                                      .patch(
                                        '/cart/items/${line.id}',
                                        body: {'category_id': c.$1},
                                      ))
                                  .data,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _form() => ListView(
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
    children: [
      Text(
        "We put these on your receipt. A parent's details are fine.",
        style: PtgText.body(13.5, color: Ptg.muted, weight: 700),
      ),
      const SizedBox(height: 12),
      for (final f in _fields)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: PtgField(
            label: f.$2,
            controller: _billing[f.$1]!,
            keyboard: f.$3,
            errorText: _fieldErr[f.$1],
            bottom: 0,
            capitalization: f.$3 == TextInputType.emailAddress
                ? TextCapitalization.none
                : TextCapitalization.words,
            autofill: _autofill[f.$1],
            action: f.$1 == _fields.last.$1
                ? TextInputAction.done
                : TextInputAction.next,
          ),
        ),
    ],
  );

  Widget _review(Cart cart) {
    final payable = cart.payable;
    final text = PtgText.body(14.5, weight: 700);
    String b(String k) => _billing[k]!.text.trim();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text('Order summary', style: PtgText.display(19, weight: 700)),
        for (final line in cart.lines)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(line.contestName, style: text)),
                const SizedBox(width: 10),
                Text(line.priceLabel ?? '', style: text),
              ],
            ),
          ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text('Billing', style: PtgText.display(19, weight: 700)),
            ),
            TextButton(
              onPressed: () => setState(() => _step = _Step.billing),
              child: const Text('Edit'),
            ),
          ],
        ),
        Text(
          [
            b('name'),
            b('email'),
            b('phone'),
            b('address'),
            '${b('city')}, ${b('state')} ${b('pincode')}',
          ].where((v) => v.trim().isNotEmpty).join('\n'),
          style: text,
        ),
        if (payable) ...[
          const SizedBox(height: 18),
          Text('Payment method', style: PtgText.display(19, weight: 700)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final g in cart.gateways)
                ChoiceChip(
                  label: Text(g.label),
                  selected: _gateway == g.code,
                  selectedColor: Ptg.tintTeal,
                  onSelected: (_) => setState(() => _gateway = g.code),
                ),
            ],
          ),
          if (cart.sandbox)
            Text(
              'Sandbox mode — the payment is marked paid instantly.',
              style: PtgText.body(13, color: Ptg.muted, weight: 700),
            ),
        ],
      ],
    );
  }

  Widget _done() {
    final paid = _order.paid;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      children: [
        Icon(
          paid ? Icons.celebration_rounded : Icons.hourglass_top_rounded,
          size: 56,
          color: Ptg.orangeDark,
        ),
        const SizedBox(height: 10),
        Text(
          paid ? "You're in!" : 'Payment pending',
          textAlign: TextAlign.center,
          style: PtgText.display(26, weight: 700),
        ),
        const SizedBox(height: 6),
        Text(
          _doneMessage,
          textAlign: TextAlign.center,
          style: PtgText.body(15, color: Ptg.muted),
        ),
        const SizedBox(height: 16),
        for (final line in _order.lines)
          ListTile(
            title: Text(line.name, style: PtgText.body(15)),
            subtitle: line.pending
                ? const Text('Open to complete the payment')
                : null,
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              FadeUpRoute(
                builder: (_) => ContestDetailScreen(
                  summary: ContestSummary(
                    id: 0,
                    uuid: line.contestUuid,
                    slug: '',
                    name: line.name,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
