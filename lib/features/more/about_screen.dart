import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('About app')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Container(
                  width: 112,
                  height: 112,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.logoBg,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Image.asset('assets/images/app_logo.png'),
                ),
                const SizedBox(height: 20),
                Text(
                  'Xencia',
                  style: AppTheme.titleStyle(size: 26, weight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  'Version 1.0.1',
                  style: AppTheme.bodyStyle(
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Text(
                    'A fast, local-first personal expense tracker crafted for clarity. Every feature is unlocked for everyone with offline SQLite storage, integer minor-unit precision, and zero clutter.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyStyle(
                      size: 14,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
