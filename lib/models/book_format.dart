/// Format metadata used by the loader, file picker and storage.
class BookFormat {
  final String id;
  final String label;
  final String extension;
  final List<String> mimeTypes;
  const BookFormat(
      {required this.id,
      required this.label,
      required this.extension,
      required this.mimeTypes});
  static const fb2 = BookFormat(
      id: 'fb2',
      label: 'FB2',
      extension: 'fb2',
      mimeTypes: ['application/x-fictionbook+xml', 'application/fb2+xml']);
  static const epub = BookFormat(
      id: 'epub',
      label: 'EPUB',
      extension: 'epub',
      mimeTypes: ['application/epub+zip']);
}
