import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sh_rec/core/library/session_shelf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('pinned items float above the rest without dropping order inside each group', () {
    final ordered = ShelfOrdering.apply<String>(
      items: const ['a', 'b', 'c', 'd'],
      idOf: (item) => item,
      pins: {'c', 'a'},
      pinnedOnly: false,
    );
    expect(ordered, ['a', 'c', 'b', 'd']);
  });

  test('working set filter keeps pin order from the current sort', () {
    final ordered = ShelfOrdering.apply<String>(
      items: const ['d', 'c', 'b', 'a'],
      idOf: (item) => item,
      pins: {'a', 'c'},
      pinnedOnly: true,
    );
    expect(ordered, ['c', 'a']);
  });

  test('shelf stores pins and trims notes', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SessionShelfStore(
      preferences: await SharedPreferences.getInstance(),
    );

    final pinned = await store.setPinned('clip-1', true);
    expect(pinned.isPinned('clip-1'), isTrue);

    final noted = await store.setNote('clip-1', '  walkthrough  ');
    expect(noted.noteFor('clip-1'), 'walkthrough');

    final long = 'x' * (SessionShelfStore.maxNoteLength + 20);
    final clipped = await store.setNote('clip-1', long);
    expect(clipped.noteFor('clip-1')!.length, SessionShelfStore.maxNoteLength);

    final cleared = await store.forget('clip-1');
    expect(cleared.isPinned('clip-1'), isFalse);
    expect(cleared.noteFor('clip-1'), isNull);
  });

  test('broken note json does not throw', () async {
    SharedPreferences.setMockInitialValues({
      SessionShelfStore.notesKey: '{not json',
      SessionShelfStore.pinsKey: ['keep'],
    });
    final store = SessionShelfStore(
      preferences: await SharedPreferences.getInstance(),
    );
    final snapshot = await store.load();
    expect(snapshot.pins, {'keep'});
    expect(snapshot.notes, isEmpty);
  });
}
