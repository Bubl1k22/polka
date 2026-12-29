import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';
import '../services/library_storage.dart';

class SettingsScreen extends StatefulWidget {
  final Widget drawer;
  final Widget hamburgerIcon;

  const SettingsScreen({
    super.key,
    required this.drawer,
    required this.hamburgerIcon,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _fullScreen = false;
  bool _openLastBook = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final fullScreen = prefs.getBool('settings_full_screen') ?? false;
    final openLastBook = await LibraryStorage.getOpenLastBookOnStart();

    if (mounted) {
      setState(() {
        _fullScreen = fullScreen;
        _openLastBook = openLastBook;
      });
    }
  }

  Future<void> _toggleFullScreen(bool value) async {
    setState(() => _fullScreen = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('settings_full_screen', value);

    if (value) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _showLanguageDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          AppStrings.t('Язык интерфейса', 'Interface language'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildLanguageOption(ctx, 'Русский', 'ru', !AppStrings.isEn),
            const SizedBox(height: 10),
            _buildLanguageOption(ctx, 'English', 'en', AppStrings.isEn),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageOption(
      BuildContext ctx, String label, String code, bool isSelected) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        await AppStrings.setLang(code);
        if (ctx.mounted) Navigator.pop(ctx);
        if (mounted) setState(() {});
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          border: isSelected
              ? Border.all(color: AppColors.orange, width: 1.5)
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? AppColors.orange : AppColors.textPrimary,
                fontSize: 15,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
            if (isSelected)
              const Icon(Icons.check_rounded,
                  color: AppColors.orange, size: 20),
          ],
        ),
      ),
    );
  }

  void _showSupportDialog() {
    const telegram = '@your_telegram'; // замени на свой тег или бота
    const email = 'support@polka.app'; // замени на свою почту

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          AppStrings.t('Поддержка', 'Support'),
          style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppStrings.t(
                'Нашли баг или сломанный FB2? Напишите нам:',
                'Found a bug or a broken FB2? Contact us:',
              ),
              style:
                  const TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 16),
            _buildContactRow('Telegram', telegram),
            const SizedBox(height: 10),
            _buildContactRow('Email', email),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppStrings.t('Закрыть', 'Close'),
              style: const TextStyle(color: AppColors.orange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContactRow(String label, String value) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Clipboard.setData(ClipboardData(text: value));
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.t('Скопировано: $value', 'Copied: $value'),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
                Text(value,
                    style: const TextStyle(
                        color: AppColors.textPrimary, fontSize: 14)),
              ],
            ),
            const Icon(Icons.copy_rounded, color: AppColors.orange, size: 18),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, bottom: 10, top: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildSwitchItem({
    required String title,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
              ),
            ),
          ),
          Switch(
            value: value,
            activeColor: AppColors.orange,
            inactiveTrackColor: AppColors.divider,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildTextItem({
    required String title,
    required String trailingText,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
              ),
            ),
            Text(
              trailingText,
              style: TextStyle(
                color:
                    onTap != null ? AppColors.orange : AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: widget.drawer,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: Builder(
          builder: (context) => IconButton(
            icon: widget.hamburgerIcon,
            onPressed: () => Scaffold.of(context).openDrawer(),
          ),
        ),
        title: Text(
          AppStrings.t('Настройки', 'Settings'),
          style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 22),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        children: [
          _buildSectionTitle(AppStrings.t('Общие', 'General')),
          _buildSwitchItem(
            title: AppStrings.t('Полноэкранный режим', 'Full-screen mode'),
            value: _fullScreen,
            onChanged: _toggleFullScreen,
          ),
          _buildSwitchItem(
            title: AppStrings.t(
                'Читать книгу при старте', 'Open last book on start'),
            value: _openLastBook,
            onChanged: (v) {
              setState(() => _openLastBook = v);
              LibraryStorage.saveOpenLastBookOnStart(v);
            },
          ),
          _buildTextItem(
            title: AppStrings.t('Язык интерфейса', 'Interface language'),
            trailingText: AppStrings.isEn ? 'English' : 'Русский',
            onTap: _showLanguageDialog,
          ),
          const SizedBox(height: 12),
          _buildSectionTitle(AppStrings.t('Другое', 'Other')),
          _buildTextItem(
            title: AppStrings.t('Поддержка', 'Support'),
            trailingText: AppStrings.t('Написать', 'Contact'),
            onTap: _showSupportDialog,
          ),
          _buildTextItem(
            title: AppStrings.t('Версия приложения', 'App version'),
            trailingText: '1.0.0',
          ),
        ],
      ),
    );
  }
}
