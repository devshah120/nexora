import 'package:flutter/material.dart';

import '../network/paged.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'states.dart';
import '../theme/app_icons.dart';

typedef PageFetcher<T> = Future<Paged<T>> Function(int page);

/// Every list screen in the app: server-side paging with infinite scroll,
/// pull-to-refresh, and skeleton / empty / error states. Change [queryKey]
/// (search text, filters, sort) to reload from page 1.
///
/// Responses are tagged with a generation number so a slow reply for an old
/// search can never overwrite the results of a newer one.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.queryKey,
    this.emptyTitle = 'Nothing here yet',
    this.emptyMessage,
    this.emptyIcon = AppIcons.inbox,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, AppSpace.xxl),
    this.separator = AppSpace.sm,
    this.showTotal = true,
    this.controller,
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Object? queryKey;
  final String emptyTitle;
  final String? emptyMessage;
  final IconData emptyIcon;
  final Widget? header;
  final EdgeInsets padding;
  final double separator;
  final bool showTotal;
  final PagedListController? controller;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

/// Lets a parent force a reload (after an action changed the data).
class PagedListController {
  VoidCallback? _reload;
  void reload() => _reload?.call();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _scroll = ScrollController();
  final List<T> _items = [];
  int _page = 0;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;
  Object? _moreError;
  int _generation = 0;

  /// When the current first page arrived: rows built shortly after it
  /// stagger in; rows scrolled into view later just appear.
  DateTime _shownAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    widget.controller?._reload = _refresh;
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> old) {
    super.didUpdateWidget(old);
    widget.controller?._reload = _refresh;
    if (old.queryKey != widget.queryKey) _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _loading || !_hasMore || _moreError != null) return;
    if (_scroll.position.extentAfter < 600) _load();
  }

  Future<void> _refresh() => _load(reset: true);

  Future<void> _load({bool reset = false}) async {
    final gen = reset ? ++_generation : _generation;
    final nextPage = reset ? 1 : _page + 1;
    setState(() {
      _loading = true;
      if (reset) {
        _error = null;
      }
      _moreError = null;
    });
    try {
      final res = await widget.fetch(nextPage);
      if (!mounted || gen != _generation) return;
      setState(() {
        if (reset) {
          _items.clear();
          _shownAt = DateTime.now();
        }
        _items.addAll(res.items);
        _page = res.page;
        _total = res.total;
        _hasMore = res.hasMore && res.items.isNotEmpty;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _generation) return;
      setState(() {
        _loading = false;
        if (reset || _items.isEmpty) {
          _items.clear();
          _error = e;
        } else {
          _moreError = e;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    Widget body;
    if (_error != null && _items.isEmpty) {
      body = _scrollable(ErrorState(error: _error!, onRetry: _refresh));
    } else if (_loading && _items.isEmpty) {
      body = ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [?header, SkeletonList(padding: widget.padding)],
      );
    } else if (_items.isEmpty) {
      body = _scrollable(EmptyState(title: widget.emptyTitle, message: widget.emptyMessage, icon: widget.emptyIcon));
    } else {
      final extra = header == null ? 0 : 1;
      // Horizontal padding goes on each row (not the ListView) so a header
      // can run edge to edge.
      final side = EdgeInsets.only(left: widget.padding.left, right: widget.padding.right);
      body = ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(bottom: widget.padding.bottom),
        itemCount: _items.length + extra + 1,
        itemBuilder: (context, index) {
          if (header != null && index == 0) return header;
          final i = index - extra;
          if (i == _items.length) return _footer();
          Widget row = widget.itemBuilder(context, _items[i]);
          if (i < 10 && DateTime.now().difference(_shownAt) < const Duration(milliseconds: 700)) {
            row = FadeSlideIn(index: i, child: row);
          }
          return Padding(
            padding: side.copyWith(top: i == 0 ? widget.padding.top : widget.separator),
            child: row,
          );
        },
      );
    }
    return RefreshIndicator(onRefresh: _refresh, color: AppColors.primary, backgroundColor: AppColors.surface, strokeWidth: 2.2, child: body);
  }

  Widget _scrollable(Widget child) => LayoutBuilder(
        builder: (context, c) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ?widget.header,
            ConstrainedBox(constraints: BoxConstraints(minHeight: c.maxHeight * 0.6), child: child),
          ],
        ),
      );

  Widget _footer() {
    if (_moreError != null) return ErrorState(error: _moreError!, onRetry: _load, compact: true);
    if (_hasMore) {
      return const Padding(padding: EdgeInsets.all(AppSpace.xl), child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))));
    }
    if (!widget.showTotal) return const SizedBox(height: AppSpace.lg);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.xl),
      child: Row(children: [
        const Expanded(child: Divider()),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.md), child: Text(_total == 1 ? '1 record' : '$_total records', style: AppText.caption)),
        const Expanded(child: Divider()),
      ]),
    );
  }
}
