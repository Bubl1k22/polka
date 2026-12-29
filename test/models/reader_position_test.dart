import 'package:flutter_test/flutter_test.dart';
import 'package:polka/models/reader_position.dart';

void main() {
  test('stored positions restore the original element and offset', () {
    const position = ReaderPosition(12, 340);
    expect(ReaderPosition.tryParse(position.encode()), position);
    expect(
        {position, ReaderPosition.tryParse(position.encode())!}, hasLength(1));
  });
  test('element order takes precedence over offsets', () {
    final positions = [
      const ReaderPosition(2),
      const ReaderPosition(1, 200),
      const ReaderPosition(1, 20)
    ]..sort();
    expect(positions, [
      const ReaderPosition(1, 20),
      const ReaderPosition(1, 200),
      const ReaderPosition(2)
    ]);
  });
  test('malformed, incomplete and negative saved data is rejected', () {
    for (final value in [
      '',
      'not json',
      'null',
      '[]',
      '{}',
      '1',
      '{"element":1}',
      '{"element":-1,"offset":0}',
      '{"element":1,"offset":-2}',
      '{"element":"1","offset":2}',
      '{"element":1.5,"offset":2}'
    ]) {
      expect(ReaderPosition.tryParse(value), isNull, reason: value);
    }
  });
}
