import 'dart:async';
import 'dart:math';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A small document store on Supabase with the same shape the app used on Firebase:
/// every document lives in the `docs` table (path, col, id, data). Writes go through the
/// `doc_write` database function, which applies the security rules and the server logic.
SupabaseClient get sb => Supabase.instance.client;

class Doc {
  final String id;
  final Map<String, dynamic>? _data;
  Doc(this.id, this._data);
  bool get exists => _data != null;
  Map<String, dynamic>? data() => _data;
}

class QuerySnapshot {
  final List<Doc> docs;
  QuerySnapshot(this.docs);
}

final _rnd = Random.secure();
const _chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
String newId() => List.generate(20, (_) => _chars[_rnd.nextInt(_chars.length)]).join();
int _ch = 0;

Doc _row(Map r) => Doc(r['id'] as String, Map<String, dynamic>.from(r['data'] as Map));

/// Re-reads [fetch] whenever a matching row changes (Supabase Realtime).
Stream<T> _live<T>(Future<T> Function() fetch, String column, String value) {
  late StreamController<T> ctl;
  RealtimeChannel? ch;
  Timer? t;
  Future<void> load() async {
    try {
      final v = await fetch();
      if (!ctl.isClosed) ctl.add(v);
    } catch (e) {
      if (!ctl.isClosed) ctl.addError(e);
    }
  }
  ctl = StreamController<T>(onListen: () {
    load();
    ch = sb
        .channel('docs_${_ch++}_${DateTime.now().microsecondsSinceEpoch}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'docs',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: column, value: value),
          callback: (_) {
            t?.cancel();
            t = Timer(const Duration(milliseconds: 120), load);
          },
        )
        .subscribe();
  }, onCancel: () async {
    t?.cancel();
    final c = ch;
    ch = null;
    if (c != null) await sb.removeChannel(c);
    await ctl.close();
  });
  return ctl.stream;
}

class DocRef {
  final String path;
  DocRef(this.path);
  String get id => path.split('/').last;
  Future<Doc> get() async {
    final r = await sb.from('docs').select('id,data').eq('path', path).maybeSingle();
    return r == null ? Doc(id, null) : _row(r);
  }
  Future<void> set(Map<String, dynamic> data) => _w(data, 'set');
  Future<void> update(Map<String, dynamic> data) => _w(data, 'update');
  Future<void> merge(Map<String, dynamic> data) => _w(data, 'merge');
  Future<void> _w(Map<String, dynamic> d, String mode) async {
    await sb.rpc('doc_write', params: {'p_path': path, 'p_data': d, 'p_mode': mode});
  }
  Stream<Doc> snapshots() => _live(get, 'path', path);
}

class Query {
  final String col;
  final List<MapEntry<String, Object?>> _where;
  final String? _order;
  final bool _desc, _last;
  final int? _limit;
  Query(this.col, [this._where = const [], this._order, this._desc = false, this._limit, this._last = false]);

  Query where(String field, {Object? isEqualTo}) => Query(col, [..._where, MapEntry(field, isEqualTo)], _order, _desc, _limit, _last);
  Query orderBy(String field, {bool descending = false}) => Query(col, _where, field, descending, _limit, _last);
  Query limit(int n) => Query(col, _where, _order, _desc, n, false);
  Query limitToLast(int n) => Query(col, _where, _order, _desc, n, true);

  DocRef doc([String? id]) => DocRef('$col/${id ?? newId()}');
  Future<DocRef> add(Map<String, dynamic> data) async {
    final id = await sb.rpc('doc_write', params: {'p_path': col, 'p_data': data, 'p_mode': 'add'});
    return DocRef('$col/$id');
  }

  Future<QuerySnapshot> get() async {
    var q = sb.from('docs').select('id,data').eq('col', col);
    for (final w in _where) {
      q = q.eq('data->>${w.key}', w.value is String ? w.value as String : '${w.value}');
    }
    final rows = await (_order == null
        ? (_limit == null ? q : q.limit(_limit))
        : (() {
            final o = q.order('data->$_order', ascending: _last ? _desc : !_desc, nullsFirst: false);
            return _limit == null ? o : o.limit(_limit);
          })());
    var docs = (rows as List).map((r) => _row(r as Map)).toList();
    if (_order != null) docs = docs.where((d) => d.data()![_order] != null).toList();
    if (_last) docs = docs.reversed.toList();
    return QuerySnapshot(docs);
  }

  Stream<QuerySnapshot> snapshots() => _live(get, 'col', col);
}

class Store {
  DocRef doc(String path) => DocRef(path);
  Query collection(String path) => Query(path);
}
