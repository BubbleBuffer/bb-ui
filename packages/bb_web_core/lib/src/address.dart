/// The attributes of an element that hold an address.
const addressAttributes = {'href', 'src', 'srcset'};

final _scheme = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*):');

/// Whether a written page may point to [address]: `http`, `https`, `mailto`, a
/// path from one `/`, or a relative address without a scheme.
bool allowedAddress(String address) {
  // A browser drops line breaks and tabs from an address before reading it.
  if (address.codeUnits.any((c) => c < 0x20 || c == 0x7F)) return false;
  // And reads a backslash as a slash.
  final read = address.trim().replaceAll(r'\', '/');
  if (read.startsWith('//')) return false;
  final scheme = _scheme.firstMatch(read)?[1]?.toLowerCase();
  return scheme == null || const {'http', 'https', 'mailto'}.contains(scheme);
}
