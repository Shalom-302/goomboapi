import 'package:equatable/equatable.dart';
import 'package:fpdart/fpdart.dart';

import '../error/failures.dart';

/// Une page d'une liste paginée de l'API :
/// `{items, total, page, size, total_pages}` (CONTRAT §5).
class Paged<T> extends Equatable {
  const Paged({
    required this.items,
    required this.total,
    required this.page,
    required this.size,
  });

  final List<T> items;
  final int total;
  final int page;
  final int size;

  /// Lit l'enveloppe de pagination ; [item] convertit chaque élément.
  static Paged<T> fromJson<T>(
    dynamic json,
    T Function(Map<String, dynamic> json) item,
  ) {
    final map = (json as Map).cast<String, dynamic>();
    final raw = (map['items'] as List?) ?? const [];
    return Paged<T>(
      items: [
        for (final e in raw) item((e as Map).cast<String, dynamic>()),
      ],
      total: (map['total'] as num?)?.toInt() ?? raw.length,
      page: (map['page'] as num?)?.toInt() ?? 1,
      size: (map['size'] as num?)?.toInt() ?? raw.length,
    );
  }

  /// Découpe [all] en pages (mode démonstration).
  static Paged<T> slice<T>(List<T> all, int page, int size) {
    final start = (page - 1) * size;
    final items = start >= all.length
        ? <T>[]
        : all.sublist(start, (start + size).clamp(0, all.length));
    return Paged<T>(items: items, total: all.length, page: page, size: size);
  }

  @override
  List<Object?> get props => [items, total, page, size];
}

/// État d'un écran de liste paginée : les éléments déjà chargés, le total
/// annoncé par le serveur et la page atteinte.
class PagedState<T> extends Equatable {
  const PagedState({
    this.items = const [],
    this.total = 0,
    this.page = 0,
    this.loadingMore = false,
  });

  final List<T> items;
  final int total;
  final int page;
  final bool loadingMore;

  bool get hasMore => items.length < total;

  PagedState<T> copyWith({List<T>? items, int? total, bool? loadingMore}) {
    return PagedState<T>(
      items: items ?? this.items,
      total: total ?? this.total,
      page: page,
      loadingMore: loadingMore ?? this.loadingMore,
    );
  }

  /// Ajoute [next] à la suite des éléments déjà chargés.
  PagedState<T> append(Paged<T> next) {
    return PagedState<T>(
      items: [...items, ...next.items],
      total: next.total,
      page: next.page,
    );
  }

  @override
  List<Object?> get props => [items, total, page, loadingMore];
}

typedef PageFetcher<T> = Future<Either<Failure, Paged<T>>> Function(int page);

/// Charge la première page ; lance le [Failure] en cas d'échec (les
/// contrôleurs `AsyncNotifier` le transforment en état d'erreur).
Future<PagedState<T>> loadFirstPage<T>(PageFetcher<T> fetch) async {
  final result = await fetch(1);
  return result.match(
    (failure) => throw failure,
    (page) => PagedState<T>().append(page),
  );
}

/// Charge la page suivante ; en cas d'échec, garde l'état courant.
Future<PagedState<T>> loadNextPage<T>(
  PagedState<T> current,
  PageFetcher<T> fetch,
) async {
  final result = await fetch(current.page + 1);
  return result.match(
    (_) => current.copyWith(loadingMore: false),
    (page) => current.append(page),
  );
}
