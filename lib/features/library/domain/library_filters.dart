enum ClipDurationBucket { any, underOneMinute, oneToFive, overFive }

/// Library filters that do not depend on Photos APIs.
abstract final class LibraryFilters {
  static List<T> byDurationBucket<T>({
    required List<T> items,
    required int Function(T item) durationSecondsOf,
    required ClipDurationBucket bucket,
  }) {
    if (bucket == ClipDurationBucket.any) return items;
    return items.where((item) {
      final seconds = durationSecondsOf(item);
      return switch (bucket) {
        ClipDurationBucket.any => true,
        ClipDurationBucket.underOneMinute => seconds < 60,
        ClipDurationBucket.oneToFive => seconds >= 60 && seconds <= 300,
        ClipDurationBucket.overFive => seconds > 300,
      };
    }).toList();
  }

  static String label(ClipDurationBucket bucket) => switch (bucket) {
        ClipDurationBucket.any => 'Any length',
        ClipDurationBucket.underOneMinute => 'Under 1 min',
        ClipDurationBucket.oneToFive => '1–5 min',
        ClipDurationBucket.overFive => 'Over 5 min',
      };
}
