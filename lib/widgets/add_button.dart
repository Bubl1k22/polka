import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import 'dashed_rect_painter.dart';
import '../services/books/book_loader.dart';

class AddButton extends StatelessWidget {
  final Function(String path) onFilePicked;

  const AddButton({
    super.key,
    required this.onFilePicked,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        // Android providers can return books under arbitrary MIME types.
        // BookLoader detects and validates the contents, including EPUB.
        final formats = const BookLoader().supportedFormats;
        final typeGroup =
            !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                ? const XTypeGroup(label: 'books', mimeTypes: ['*/*'])
                : XTypeGroup(label: 'books', extensions: [
                    ...formats.map((format) => format.extension),
                    'zip'
                  ]);

        final file = await openFile(acceptedTypeGroups: [typeGroup]);

        if (file != null) {
          onFilePicked(file.path);
        }
      },
      child: CustomPaint(
        painter: DashedRectPainter(
          color: AppColors.divider,
          strokeWidth: 2,
          gap: 6,
        ),
        child: Container(
          height: 65,
          alignment: Alignment.center,
          child: Text(
            AppStrings.t('Добавить книги', 'Add books'),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
