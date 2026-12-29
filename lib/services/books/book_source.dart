import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'package:archive/archive.dart' show getCrc32;

/// The same input is shared by decoders so an archive is inspected only once.
class BookSource {
  final Uint8List bytes;
  BookSource(this.bytes) {
    if (bytes.isEmpty || bytes.length > 100 * 1024 * 1024) {
      throw const FormatException('Book is empty or exceeds 100 MiB');
    }
  }
  late final BookArchive? archive =
      bytes.length >= 2 && bytes[0] == 0x50 && bytes[1] == 0x4b
          ? BookArchive(bytes)
          : null;
}

class BookArchive {
  static const maxFiles = 10000;
  static const maxExpandedBytes = 256 * 1024 * 1024;
  final Map<String, _BookEntry> _files = {};
  BookArchive(Uint8List bytes) {
    final data = ByteData.sublistView(bytes);
    // Inspect the directory before any decompression. EPUB/FB2 archives below
    // our size/count limits need neither multi-disk ZIP nor ZIP64 containers.
    var end = -1;
    final lower = (bytes.length - 65557).clamp(0, bytes.length);
    for (var i = bytes.length - 22; i >= lower; i--) {
      if (data.getUint32(i, Endian.little) == 0x06054b50 &&
          i + 22 + data.getUint16(i + 20, Endian.little) == bytes.length) {
        end = i;
        break;
      }
    }
    if (end < 0) throw const FormatException('Invalid ZIP directory');
    final count = data.getUint16(end + 10, Endian.little);
    final length = data.getUint32(end + 12, Endian.little);
    final offset = data.getUint32(end + 16, Endian.little);
    if (count > maxFiles)
      throw const FormatException('Too many files in book archive');
    if (data.getUint16(end + 4, Endian.little) != 0 ||
        data.getUint16(end + 6, Endian.little) != 0 ||
        data.getUint16(end + 8, Endian.little) != count ||
        offset + length > end) {
      throw const FormatException('Unsupported ZIP directory');
    }
    var position = offset;
    var expanded = 0;
    for (var index = 0; index < count; index++) {
      if (position + 46 > offset + length ||
          data.getUint32(position, Endian.little) != 0x02014b50) {
        throw const FormatException('Invalid ZIP file header');
      }
      final nameLength = data.getUint16(position + 28, Endian.little);
      final extraLength = data.getUint16(position + 30, Endian.little);
      final commentLength = data.getUint16(position + 32, Endian.little);
      final next = position + 46 + nameLength + extraLength + commentLength;
      if (next > offset + length)
        throw const FormatException('Invalid ZIP entry lengths');
      final flags = data.getUint16(position + 8, Endian.little);
      final method = data.getUint16(position + 10, Endian.little);
      final crc = data.getUint32(position + 16, Endian.little);
      final compressed = data.getUint32(position + 20, Endian.little);
      final size = data.getUint32(position + 24, Endian.little);
      final mode = data.getUint32(position + 38, Endian.little) >> 16;
      final local = data.getUint32(position + 42, Endian.little);
      final nameBytes =
          bytes.sublist(position + 46, position + 46 + nameLength);
      final name = _decodeName(nameBytes, (flags & 0x800) != 0);
      position = next;
      if ((flags & 1) != 0 ||
          (mode & 0xf000) == 0xa000 ||
          ![0, 8].contains(method)) {
        throw const FormatException(
            'Encrypted, linked or unsupported ZIP resource');
      }
      if (name.endsWith('/')) continue;
      expanded += size;
      if (expanded > maxExpandedBytes)
        throw const FormatException('Book archive is too large');
      final path = normalize(name);
      if (_files.containsKey(path))
        throw FormatException('Duplicate archive entry: $path');
      if (local + 30 > offset ||
          data.getUint32(local, Endian.little) != 0x04034b50 ||
          (data.getUint16(local + 6, Endian.little) & 1) != 0 ||
          data.getUint16(local + 8, Endian.little) != method) {
        throw const FormatException('Invalid ZIP local header');
      }
      final start = local +
          30 +
          data.getUint16(local + 26, Endian.little) +
          data.getUint16(local + 28, Endian.little);
      if (start + compressed > offset)
        throw const FormatException('ZIP resource exceeds archive');
      _files[path] = _BookEntry(
          Uint8List.sublistView(bytes, start, start + compressed),
          size,
          method,
          crc);
    }
    if (position != offset + length)
      throw const FormatException('ZIP entry count mismatch');
  }
  Iterable<String> get paths => _files.keys;
  bool contains(String path) => _files.containsKey(path);
  Uint8List read(String path) {
    final entry = _files[path];
    if (entry == null) throw FormatException('Missing book resource: $path');
    return entry.read();
  }

  String text(String path) => decodeUnicode(read(path));

  static String _decodeName(List<int> bytes, bool unicode) {
    try {
      return utf8.decode(bytes);
    } on FormatException {
      if (unicode) rethrow;
      // Legacy ZIPs use CP437 when the UTF-8 flag is absent. Some producers
      // omit the flag for UTF-8 too, so prefer a valid UTF-8 name above.
      const high =
          'ÇüéâäàåçêëèïîìÄÅÉæÆôöòûùÿÖÜ¢£¥₧ƒáíóúñÑªº¿⌐¬½¼¡«»░▒▓│┤╡╢╖╕╣║╗╝╜╛┐└┴┬├─┼╞╟╚╔╩╦╠═╬╧╨╤╥╙╘╒╓╫╪┘┌█▄▌▐▀αßΓπΣσµτΦΘΩδ∞φε∩≡±≥≤⌠⌡÷≈°∙·√ⁿ²■ ';
      return bytes
          .map((b) => b < 128 ? String.fromCharCode(b) : high[b - 128])
          .join();
    }
  }

  static String decodeUnicode(Uint8List bytes) {
    if (bytes.length >= 2 &&
        ((bytes[0] == 0xff && bytes[1] == 0xfe) ||
            (bytes[0] == 0xfe && bytes[1] == 0xff))) {
      if (bytes.length.isOdd)
        throw const FormatException('Invalid UTF-16 resource');
      final little = bytes[0] == 0xff;
      return String.fromCharCodes([
        for (var i = 2; i < bytes.length; i += 2)
          little ? bytes[i] | bytes[i + 1] << 8 : bytes[i] << 8 | bytes[i + 1]
      ]);
    }
    return utf8.decode(bytes).replaceFirst(RegExp('^\uFEFF'), '');
  }

  static String normalize(String path) {
    if (path.startsWith('/') || path.contains('\\'))
      throw const FormatException('Invalid archive path');
    final parts = <String>[];
    for (final segment in path.split('/')) {
      if (segment.isEmpty || segment == '.') continue;
      if (segment == '..') {
        if (parts.isEmpty)
          throw const FormatException('Resource escapes book archive');
        parts.removeLast();
      } else {
        parts.add(segment);
      }
    }
    return parts.join('/');
  }

  static String resolve(String baseFile, String reference) {
    final ref = Uri.parse(reference);
    if (ref.hasScheme || ref.hasAuthority || ref.path.startsWith('/')) {
      throw const FormatException('External resources are not supported');
    }
    // Decode before normalization to reject encoded directory traversal too.
    final path = Uri.decodeComponent(ref.path);
    if (path.isEmpty) return normalize(baseFile);
    final slash = baseFile.lastIndexOf('/');
    return normalize(
        '${slash < 0 ? '' : baseFile.substring(0, slash + 1)}$path');
  }
}

class _BookEntry {
  final Uint8List raw;
  final int size;
  final int method;
  final int crc;
  Uint8List? _content;
  _BookEntry(this.raw, this.size, this.method, this.crc);
  Uint8List read() {
    if (_content != null) return _content!;
    final output = _LimitedBytes(size);
    if (method == 0) {
      output.add(raw);
    } else {
      final decoder = ZLibDecoder(raw: true).startChunkedConversion(output);
      // Small input chunks and a bounded output sink stop forged ZIP sizes
      // during inflation, before an attacker can allocate the full expansion.
      for (var start = 0; start < raw.length; start += 4096) {
        decoder.add(Uint8List.sublistView(
            raw, start, (start + 4096).clamp(0, raw.length)));
      }
      decoder.close();
    }
    final result = output.bytes.takeBytes();
    if (result.length != size || getCrc32(result) != crc)
      throw const FormatException('Corrupt book resource');
    return _content = result;
  }
}

class _LimitedBytes extends ByteConversionSinkBase {
  final int limit;
  final BytesBuilder bytes = BytesBuilder(copy: false);
  int count = 0;
  _LimitedBytes(this.limit);
  @override
  void add(List<int> chunk) {
    count += chunk.length;
    if (count > limit)
      throw const FormatException('Resource exceeds declared expanded size');
    bytes.add(chunk);
  }

  @override
  void close() {}
}
