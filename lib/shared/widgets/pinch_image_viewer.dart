import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';

class PinchImageViewer extends StatelessWidget {
  const PinchImageViewer({
    super.key,
    required this.filePath,
    this.title = 'Receipt attachment',
  });

  final String filePath;
  final String title;

  static Future<void> open(BuildContext context, String filePath) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PinchImageViewer(filePath: filePath),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final file = File(filePath);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: AppColors.textPrimary,
        title: Text(title),
      ),
      body: Center(
        child: file.existsSync()
            ? InteractiveViewer(
                minScale: 0.8,
                maxScale: 5.0,
                child: Image.file(file, fit: BoxFit.contain),
              )
            : const Text(
                'Image file not found on device.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
      ),
    );
  }
}
