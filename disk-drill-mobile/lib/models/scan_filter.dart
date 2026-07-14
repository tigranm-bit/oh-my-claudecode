import 'recoverable_item.dart';

/// A half-open date range [start, end). Null bounds are unbounded.
class DateRange {
  const DateRange({this.start, this.end});

  final DateTime? start;
  final DateTime? end;

  bool contains(DateTime value) {
    if (start != null && value.isBefore(start!)) return false;
    if (end != null && !value.isBefore(end!)) return false;
    return true;
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// How the filtered result set should be ordered.
enum ScanSort { byDate, bySize }

/// An immutable set of filter criteria applied to scan results.
///
/// A null [type] / [source] means "any". [deletedOnly] restricts to items the
/// OS reports as trashed/deleted.
class ScanFilter {
  const ScanFilter({
    this.type,
    this.source,
    this.dateRange,
    this.deletedOnly = false,
    this.sort = ScanSort.byDate,
  });

  final MediaType? type;
  final RecoverySource? source;
  final DateRange? dateRange;
  final bool deletedOnly;
  final ScanSort sort;

  /// Returns true if [item] passes all active criteria (sort is ignored here).
  bool matches(RecoverableItem item) {
    if (type != null && item.type != type) return false;
    if (source != null && item.source != source) return false;
    if (deletedOnly && !item.isDeleted) return false;
    if (dateRange != null && !dateRange!.contains(item.dateModified)) {
      return false;
    }
    return true;
  }

  /// Applies filtering AND sorting to [items], returning a new list.
  List<RecoverableItem> apply(List<RecoverableItem> items) {
    final filtered = items.where(matches).toList();
    switch (sort) {
      case ScanSort.byDate:
        filtered.sort((a, b) => b.dateModified.compareTo(a.dateModified));
        break;
      case ScanSort.bySize:
        filtered.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
        break;
    }
    return filtered;
  }

  ScanFilter copyWith({
    MediaType? type,
    RecoverySource? source,
    DateRange? dateRange,
    bool? deletedOnly,
    ScanSort? sort,
    bool clearType = false,
    bool clearSource = false,
    bool clearDateRange = false,
  }) {
    return ScanFilter(
      type: clearType ? null : (type ?? this.type),
      source: clearSource ? null : (source ?? this.source),
      dateRange: clearDateRange ? null : (dateRange ?? this.dateRange),
      deletedOnly: deletedOnly ?? this.deletedOnly,
      sort: sort ?? this.sort,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScanFilter &&
        other.type == type &&
        other.source == source &&
        other.dateRange == dateRange &&
        other.deletedOnly == deletedOnly &&
        other.sort == sort;
  }

  @override
  int get hashCode => Object.hash(type, source, dateRange, deletedOnly, sort);
}
