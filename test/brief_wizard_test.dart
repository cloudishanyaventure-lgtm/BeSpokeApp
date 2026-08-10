import 'package:bespoke_customer/screens/brief_wizard_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('kids round-trip', () {
    test('parses the stored "Boy, 7; Girl, 4" shape', () {
      expect(parseKids('Boy, 7; Girl, 4'), [
        (gender: 'Boy', age: '7'),
        (gender: 'Girl', age: '4'),
      ]);
    });

    test('empty and null read as no kids', () {
      expect(parseKids(null), isEmpty);
      expect(parseKids('  '), isEmpty);
      expect(serializeKids([]), isNull);
    });

    test('a half-filled row survives the round trip', () {
      final rows = parseKids(serializeKids([(gender: 'Girl', age: '')]));
      expect(rows, [(gender: 'Girl', age: '')]);
    });
  });

  group('rooms', () {
    test('second instance is numbered', () {
      expect(instanceLabel('Bedroom', 0), 'Bedroom');
      expect(instanceLabel('Bedroom', 2), 'Bedroom 3');
    });

    test('orders by catalogue, then instance number past nine', () {
      final ordered = orderRooms([
        {'roomType': 'BEDROOM', 'label': 'Bedroom 10'},
        {'roomType': 'KITCHEN', 'label': 'Kitchen'},
        {'roomType': 'BEDROOM', 'label': 'Bedroom 2'},
        {'roomType': 'BEDROOM', 'label': 'Bedroom'},
        {'roomType': 'LIVING_ROOM', 'label': 'Living room'},
      ]);
      expect(ordered.map((r) => r['label']), [
        'Living room',
        'Kitchen',
        'Bedroom',
        'Bedroom 2',
        'Bedroom 10',
      ]);
    });
  });

  test('every wizard field maps to a scalar the server accepts', () {
    // The save replaces the whole scalar set, so a key missing here is a field
    // silently wiped on every save.
    for (final key in ['projectSegment', 'scopeOfWork', 'kidsDetails', 'budgetRange']) {
      expect(briefScalarKeys, contains(key));
    }
  });
}
