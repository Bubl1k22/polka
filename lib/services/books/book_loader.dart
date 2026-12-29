import 'dart:typed_data';
import '../../models/book_format.dart';
import '../../models/parsed_book.dart';
import 'book_decoder.dart';
import 'book_source.dart';
import 'fb2_decoder.dart';
import 'epub_decoder.dart';

class BookLoader {
  final List<BookDecoder> decoders;
  const BookLoader({this.decoders = const [EpubDecoder(), Fb2Decoder()]});
  List<BookFormat> get supportedFormats =>
      decoders.map((d) => d.format).toList(growable: false);
  ParsedBook load(Uint8List bytes, {String filePath = ''}) {
    try {
      final source = BookSource(bytes);
      for (final decoder in decoders) {
        if (!decoder.supports(source)) continue;
        final book = decoder.decode(source, filePath: filePath);
        if (book.elements.isEmpty)
          throw const BookLoadException(
              BookLoadFailure.invalidBook, 'Book has no readable content');
        return book;
      }
      throw const BookLoadException(
          BookLoadFailure.unsupportedFormat, 'Unsupported book format');
    } on BookLoadException {
      rethrow;
    } catch (error) {
      throw BookLoadException(
          BookLoadFailure.invalidBook, 'Invalid book: $error');
    }
  }
}
