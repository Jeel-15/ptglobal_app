import 'package:flutter/material.dart';

import 'network/api_exception.dart';
import 'pip.dart';
import 'theme.dart';
import 'ui.dart';

/// One page of a server list.
class PageResult<T> {
  const PageResult(this.items, this.lastPage, [this.extra = const {}]);
  final List<T> items;
  final int lastPage;

  /// Anything else the list answer carries (categories, types...).
  final Map<String, dynamic> extra;
}

/// A list that loads page after page as the person scrolls, and can be reset
/// when a filter changes. A slow answer to an old filter is thrown away.
class Paged<T> extends ChangeNotifier {
  Paged(this._fetch);
  final Future<PageResult<T>> Function(int page) _fetch;

  final items = <T>[];
  Map<String, dynamic> extra = const {};
  int _page = 0;
  int _last = 1;
  int _request = 0;
  bool loading = false;
  ApiException? error;
  bool _disposed = false;

  bool get hasMore => _page < _last;

  Future<void> reset() {
    _request++;
    items.clear();
    _page = 0;
    _last = 1;
    loading = false;
    return more();
  }

  Future<void> more() async {
    if (loading || (!hasMore && _page > 0)) return;
    final mine = ++_request;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await _fetch(_page + 1);
      if (_disposed || mine != _request) return;
      items.addAll(r.items);
      extra = r.extra;
      _page++;
      _last = r.lastPage;
      loading = false;
    } on ApiException catch (e) {
      if (_disposed || mine != _request) return;
      error = e;
      loading = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Last sliver of a paged list: spinner, retry, "nothing here", and the
/// trigger that loads the next page when it scrolls close.
class PagedFooter extends StatelessWidget {
  const PagedFooter({
    super.key,
    required this.paged,
    required this.emptyTitle,
    required this.emptyBody,
    this.onDark = false,
  });
  final Paged<dynamic> paged;
  final String emptyTitle;
  final String emptyBody;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final p = paged;
    if (p.error != null) {
      return SliverToBoxAdapter(
        child: StateMessage.error(
          p.error!,
          onRetry: p.items.isEmpty ? p.reset : p.more,
          compact: true,
        ),
      );
    }
    if (p.items.isEmpty && !p.loading) {
      return SliverToBoxAdapter(
        child: StateMessage(
          title: emptyTitle,
          body: emptyBody,
          mood: PipMood.shy,
          compact: true,
        ),
      );
    }
    if (p.hasMore && !p.loading) {
      // Built only when it scrolls near: that is the "load more" moment.
      WidgetsBinding.instance.addPostFrameCallback((_) => p.more());
    }
    return SliverToBoxAdapter(
      child: p.loading || p.hasMore
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(
                  color: onDark ? Colors.white : Ptg.teal,
                ),
              ),
            )
          : const SizedBox(height: 12),
    );
  }
}
