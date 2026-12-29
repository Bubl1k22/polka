import 'package:xml/xml.dart';
import '../../models/book_format.dart';
import '../fb2_parser.dart';
import 'book_decoder.dart';
import 'book_source.dart';

class Fb2Decoder implements BookDecoder {
  const Fb2Decoder();
  @override
  BookFormat get format => BookFormat.fb2;
  @override
  bool supports(BookSource source) {
    final archive = source.archive;
    if (archive != null) return findFb2ArchivePath(archive) != null;
    try {
      return XmlDocument.parse(decodeFb2Bytes(source.bytes))
              .rootElement
              .name
              .local ==
          'FictionBook';
    } catch (_) {
      return false;
    }
  }

  @override
  ParsedBook decode(BookSource source, {required String filePath}) {
    final archive = source.archive;
    final bytes = archive == null
        ? source.bytes
        : archive.read(findFb2ArchivePath(archive)!);
    return parseFb2(decodeFb2Bytes(bytes), filePath: filePath);
  }
}
