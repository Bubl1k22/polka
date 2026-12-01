import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_strings.dart';

class AppDrawer extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;

  const AppDrawer({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(left: 16, bottom: 24),
                child: Image.asset(
                  'assets/images/logo.png',
                  height: 44, // подкрути под себя (40–52)
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    _buildDrawerItem(0, Icons.grid_view_rounded,
                        AppStrings.t('Моя библиотека', 'My Library'), context),
                    _buildDrawerItem(1, Icons.favorite_border_rounded,
                        AppStrings.t('Избранное', 'Favorites'), context),
                    _buildDrawerItem(2, Icons.brush_outlined,
                        AppStrings.t('Авторы', 'Authors'), context),
                    _buildDrawerItem(3, Icons.delete_outline_rounded,
                        AppStrings.t('Корзина', 'Trash'), context),
                    _buildDrawerItem(4, Icons.settings_outlined,
                        AppStrings.t('Настройки', 'Settings'), context),
                    _buildDrawerItem(5, Icons.check_box_outlined,
                        AppStrings.t('Прочитанные', 'Finished'), context),
                    _buildDrawerItem(6, Icons.collections_bookmark_outlined,
                        AppStrings.t('Коллекции', 'Collections'), context),
                    _buildDrawerItem(7, Icons.bar_chart_rounded,
                        AppStrings.t('Статистика', 'Statistics'), context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerItem(
      int index, IconData icon, String title, BuildContext context) {
    final isActive = selectedIndex == index;
    final color = isActive ? AppColors.orange : AppColors.textPrimary;

    return ListTile(
      leading: Icon(icon, color: color, size: 24),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: isActive ? FontWeight.bold : FontWeight.w400,
          color: color,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      onTap: () {
        onItemSelected(index);
        Navigator.pop(context);
      },
    );
  }
}
