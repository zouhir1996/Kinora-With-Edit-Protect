import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Pins and short notes kept locally for recordings in Photos.
class ShelfSnapshot {
  const ShelfSnapshot({required this.pins, required this.notes});

  final Set<String> pins;
  final Map<String, String> notes;

  static const empty = ShelfSnapshot(pins: {}, notes: {});

  int get count => pins.length;

  bool isPinned(String id) => pins.contains(id);

  String? noteFor(String id) {
    final note = notes[id];
    if (note == null || note.trim().isEmpty) return null;
    return note;
  }
}

/// Pure ordering used by the library. Pins do not change Photos.
abstract final class ShelfOrdering {
  static List<T> apply<T>({
    required List<T> items,
    required String Function(T item) idOf,
    required Set<String> pins,
    required bool pinnedOnly,
  }) {
    final source = pinnedOnly
        ? items.where((item) => pins.contains(idOf(item))).toList()
        : items.toList();
    if (pinnedOnly || pins.isEmpty) return source;

    final pinned = <T>[];
    final rest = <T>[];
    for (final item in source) {
      if (pins.contains(idOf(item))) {
        pinned.add(item);
      } else {
        rest.add(item);
      }
    }
    return [...pinned, ...rest];
  }
}

class SessionShelfStore {
  SessionShelfStore({SharedPreferences? preferences})
      : _preferences = preferences;

  static final SessionShelfStore instance = SessionShelfStore();

  static const pinsKey = 'kinora_shelf_pins_v1';
  static const notesKey = 'kinora_shelf_notes_v1';
  static const maxNoteLength = 160;

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<ShelfSnapshot> load() async {
    final prefs = await _prefs();
    final pins = (prefs.getStringList(pinsKey) ?? const <String>[]).toSet();
    final notes = _decodeNotes(prefs.getString(notesKey));
    return ShelfSnapshot(pins: pins, notes: notes);
  }

  Future<ShelfSnapshot> setPinned(String id, bool pinned) async {
    final current = await load();
    final pins = {...current.pins};
    if (pinned) {
      pins.add(id);
    } else {
      pins.remove(id);
    }
    final prefs = await _prefs();
    await prefs.setStringList(pinsKey, pins.toList());
    return ShelfSnapshot(pins: pins, notes: current.notes);
  }

  Future<ShelfSnapshot> setNote(String id, String note) async {
    final current = await load();
    final notes = Map<String, String>.from(current.notes);
    final trimmed = note.trim();
    if (trimmed.isEmpty) {
      notes.remove(id);
    } else {
      notes[id] = trimmed.length > maxNoteLength
          ? trimmed.substring(0, maxNoteLength)
          : trimmed;
    }
    final prefs = await _prefs();
    await prefs.setString(notesKey, jsonEncode(notes));
    return ShelfSnapshot(pins: current.pins, notes: notes);
  }

  Future<ShelfSnapshot> forget(String id) async {
    await setPinned(id, false);
    return setNote(id, '');
  }

  static Map<String, String> _decodeNotes(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value.toString()),
      );
    } catch (_) {
      return {};
    }
  }
}
