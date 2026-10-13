class MorseCodec {
  static const Map<String, String> alphabet = {
    'A': '.-',
    'B': '-...',
    'C': '-.-.',
    'D': '-..',
    'E': '.',
    'F': '..-.',
    'G': '--.',
    'H': '....',
    'I': '..',
    'J': '.---',
    'K': '-.-',
    'L': '.-..',
    'M': '--',
    'N': '-.',
    'O': '---',
    'P': '.--.',
    'Q': '--.-',
    'R': '.-.',
    'S': '...',
    'T': '-',
    'U': '..-',
    'V': '...-',
    'W': '.--',
    'X': '-..-',
    'Y': '-.--',
    'Z': '--..',
    '0': '-----',
    '1': '.----',
    '2': '..---',
    '3': '...--',
    '4': '....-',
    '5': '.....',
    '6': '-....',
    '7': '--...',
    '8': '---..',
    '9': '----.',
    '.': '.-.-.-',
    ',': '--..--',
    '?': '..--..',
    '!': '-.-.--',
    '/': '-..-.',
    '-': '-....-',
    '@': '.--.-.',
  };

  static final Map<String, String> _reverse = {
    for (final entry in alphabet.entries) entry.value: entry.key,
  };

  static List<List<String>> encode(String text) => text
      .trim()
      .toUpperCase()
      .split(RegExp(r'\s+'))
      .map(
        (word) => word
            .split('')
            .where(alphabet.containsKey)
            .map((character) => alphabet[character]!)
            .toList(),
      )
      .where((word) => word.isNotEmpty)
      .toList();

  static String decode(String pattern) => _reverse[pattern] ?? '�';

  static String display(String text) =>
      encode(text).map((word) => word.join('  ')).join('   /   ');
}
