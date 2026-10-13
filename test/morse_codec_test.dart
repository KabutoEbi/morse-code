import 'package:flutter_test/flutter_test.dart';
import 'package:morse_code/morse_codec.dart';

void main() {
  test('encodes words and standard spacing', () {
    expect(MorseCodec.encode('SOS 2'), [
      ['...', '---', '...'],
      ['..---'],
    ]);
    expect(MorseCodec.display('SOS 2'), '...  ---  ...   /   ..---');
  });

  test('decodes supported patterns', () {
    expect(MorseCodec.decode('...'), 'S');
    expect(MorseCodec.decode('---'), 'O');
    expect(MorseCodec.decode('not-morse'), '�');
  });

  test('ignores unsupported characters', () {
    expect(MorseCodec.encode('A あ B'), [
      ['.-'],
      ['-...'],
    ]);
  });
}
