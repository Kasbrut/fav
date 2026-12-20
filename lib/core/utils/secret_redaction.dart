// Keep the field name but discard the entire tail. Shell quoting, escaped
// quotes, JSON and multi-word values make token-by-token masking unsafe.
final RegExp _secretAssignment = RegExp(
  '(?:password|passwd|passphrase|secret|private[-_ ]?key|psk|'
  'pre[-_ ]?shared[-_ ]?key|token|api[-_ ]?key|authorization|cookie)'
  r'''["']?[ \t]*[:=][ \t]*|Bearer[ \t]+''',
  caseSensitive: false,
);
final RegExp _pemStart = RegExp(
  'BEGIN [A-Z0-9 ]*PRIVATE KEY',
  caseSensitive: false,
);
final RegExp _pemEnd = RegExp(
  'END [A-Z0-9 ]*PRIVATE KEY',
  caseSensitive: false,
);
final RegExp _urlCredential = RegExp(r'://[^\s/@]+@');

/// Redacts known secret assignments and private key material in a message.
String redactSecrets(String line) => redactSecretLines([line]).join('\n');

/// Treat printer output and buffer messages identically, including printers
/// that return embedded newlines. Suppress incomplete quoted values through
/// the end of the event, since the following lines may contain the secret.
List<String> redactSecretLines(Iterable<String> lines) {
  final out = <String>[];
  var inPemBlock = false;
  for (final line in lines.expand((value) => value.split('\n'))) {
    if (inPemBlock) {
      if (_pemEnd.hasMatch(line)) inPemBlock = false;
      continue;
    }
    if (_pemStart.hasMatch(line) || line.contains('PRIVATE KEY')) {
      out.add('<redacted: private key material>');
      inPemBlock = _pemStart.hasMatch(line) && !_pemEnd.hasMatch(line);
      continue;
    }
    final safe = line.replaceAll(_urlCredential, '://<redacted>@');
    final match = _secretAssignment.firstMatch(safe);
    if (match == null) {
      out.add(safe);
      continue;
    }
    out.add('${safe.substring(0, match.end)}<redacted>');
    final value = safe.substring(match.end).trim();
    if (value.isEmpty ||
        ((value.startsWith('"') || value.startsWith("'")) &&
            (value.length < 2 || !value.endsWith(value[0])))) {
      break;
    }
  }
  return out;
}
