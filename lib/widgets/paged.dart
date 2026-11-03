import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'widgets.dart';

/// Scrolling feed over a `page`/`X-Total-Count` endpoint: loads the next page
/// near the bottom, pull to refresh. Give it a new key when filters change.
class PagedFeed<T> extends StatefulWidget {
  final Future<Paged<T>> Function(int page) load;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final List<Widget> header;
  final Widget empty;

  /// Grid layout; null lays items out in a column.
  final SliverGridDelegate? grid;

  const PagedFeed({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.empty,
    this.header = const [],
    this.grid,
  });

  @override
  State<PagedFeed<T>> createState() => _PagedFeedState<T>();
}

class _PagedFeedState<T> extends State<PagedFeed<T>> {
  final _scroll = ScrollController();
  final _items = <T>[];
  int _total = 0;
  int _page = 0;
  bool _loading = false;
  bool _loaded = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_items.length < _total && !_loading && _error == null && _scroll.position.extentAfter < 600) {
        _next();
      }
    });
    _next();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    _generation++;
    setState(() {
      _items.clear();
      _page = 0;
      _total = 0;
      _loaded = false;
      _loading = false;
      _error = null;
    });
    await _next();
  }

  Future<void> _next() async {
    if (_loading) return;
    final generation = _generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await widget.load(_page);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        // An empty page ends paging even if the total claims more.
        _total = page.items.isEmpty ? _items.length : page.total;
        _page++;
        _loaded = true;
      });
      // Short first pages never scroll, so the listener alone would stall.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            _scroll.hasClients &&
            _items.length < _total &&
            !_loading &&
            _error == null &&
            _scroll.position.extentAfter < 600) {
          _next();
        }
      });
    } catch (e) {
      if (mounted && generation == _generation) setState(() { _error = e; });
    } finally {
      if (mounted && generation == _generation) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    color: terra,
    onRefresh: _refresh,
    child: ListView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [...widget.header, ..._body()],
    ),
  );

  List<Widget> _body() {
    if (_items.isEmpty) {
      if (_error != null) return [ErrorView(userMessage(_error), onRetry: _next)];
      if (!_loaded) return const [Padding(padding: EdgeInsets.only(top: 40), child: LoadingView())];
      return [widget.empty];
    }
    return [
      if (widget.grid != null)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: widget.grid!,
          itemCount: _items.length,
          itemBuilder: (c, i) => widget.itemBuilder(c, _items[i]),
        )
      else
        for (final item in _items) widget.itemBuilder(context, item),
      if (_error != null)
        Center(
          child: TextButton.icon(
            onPressed: _next,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text("Couldn't load more. Retry"),
          ),
        )
      else if (_items.length < _total)
        const Padding(
          padding: EdgeInsets.all(20),
          child: Center(
            child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: terra)),
          ),
        ),
    ];
  }
}
