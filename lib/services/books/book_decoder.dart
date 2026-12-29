import '../../models/book_format.dart';
import '../../models/parsed_book.dart';
import 'book_source.dart';

/// New formats implement this interface and register with BookLoader.
abstract interface class BookDecoder {
  BookFormat get format;
  bool supports(BookSource source);
  ParsedBook decode(BookSource source, {required String filePath});
}

enum BookLoadFailure { unsupportedFormat, invalidBook, encryptedBook }

class BookLoadException implements Exception {
  final BookLoadFailure reason;
  final String message;
  const BookLoadException(this.reason, this.message);
  @override
  String toString() => message;
}
