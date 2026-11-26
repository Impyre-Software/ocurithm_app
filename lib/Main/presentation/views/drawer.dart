import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ocurithm/core/Network/shared.dart';
import 'package:ocurithm/core/theme/theme_cubit.dart';
import 'package:ocurithm/core/theme/theme_state.dart';
import 'package:ocurithm/core/utils/app_style.dart';
import 'package:ocurithm/core/widgets/height_spacer.dart';
import 'package:ocurithm/core/widgets/width_spacer.dart';

import '../../../modules/Login/data/model/login_response.dart';
import '../manger/main_cubit.dart';
import '../manger/main_state.dart';
import '../../../modules/profile/presentation/views/profile_view.dart';

class CustomDrawer extends StatefulWidget {
  const CustomDrawer({super.key});

  @override
  State<CustomDrawer> createState() => _CustomDrawerState();
}

class _CustomDrawerState extends State<CustomDrawer> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// Search (cycle 4 item 4): the pages the user can open whose name, section
  /// or keywords match, as one flat list. Enter opens the first.
  Widget _buildSearchField(BuildContext context, List<DrawerItem> matches, MainCubit cubit) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
      child: TextField(
        controller: _search,
        textInputAction: TextInputAction.go,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (matches.isEmpty) return;
          cubit.currentIndex = matches.first.index;
          Navigator.pop(context);
        },
        decoration: InputDecoration(
          hintText: 'Search pages',
          prefixIcon: const Icon(Icons.search, size: 20),
          suffixIcon: _search.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => setState(_search.clear),
                ),
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context, List<DrawerItem> matches, MainCubit cubit) {
    if (matches.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text('No page matches "${_search.text.trim()}"',
            textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor)),
      );
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? Colors.white : Colors.black;
    return ListView(
      padding: EdgeInsets.zero,
      children: matches
          .map((item) => ListTile(
                dense: true,
                leading: SvgPicture.asset(item.icon,
                    colorFilter: ColorFilter.mode(color, BlendMode.srcIn), width: 22, height: 22),
                title: Text(item.title, style: appStyle(context, 16, color, FontWeight.w600)),
                subtitle: item.group == null ? null : Text(item.group!),
                onTap: () {
                  cubit.currentIndex = item.index;
                  Navigator.pop(context);
                },
              ))
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MainCubit, MainState>(
      builder: (context, state) {
        final mainCubit = MainCubit.get(context);
        final drawerGroups = mainCubit.drawerGroups;
        final searching = _search.text.trim().isNotEmpty;
        final matches = searching
            ? mainCubit.drawerItems.where((item) => item.matches(_search.text)).toList()
            : const <DrawerItem>[];

        return Drawer(
          child: Column(
            children: [
              _buildUserInfo(context),
              _buildSearchField(context, matches, mainCubit),
              Expanded(
                child: searching
                    ? _buildSearchResults(context, matches, mainCubit)
                    : ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: drawerGroups.length,
                  itemBuilder: (context, groupIndex) {
                    final group = drawerGroups[groupIndex];
                    final isExpanded = mainCubit.isGroupExpanded(groupIndex);

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Group header (only if title exists - not for dashboard)
                        if (group.title != null) ...[
                          _buildGroupHeader(
                            context,
                            group,
                            groupIndex,
                            isExpanded,
                            mainCubit,
                          ),
                        ],

                        // Group items with animation
                        _buildGroupItems(
                          context,
                          group,
                          isExpanded,
                          mainCubit,
                        ),

                        // Add spacing between groups (except after last group)
                        if (groupIndex < drawerGroups.length - 1)
                          _buildGroupDivider(group),
                      ],
                    );
                  },
                ),
              ),
              _buildProfileButton(context),
              _buildThemeToggle(context),
              _buildLogoutButton(context, mainCubit),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGroupHeader(
    BuildContext context,
    DrawerGroup group,
    int groupIndex,
    bool isExpanded,
    MainCubit mainCubit,
  ) {
    return InkWell(
      onTap: group.isCollapsible
          ? () => mainCubit.toggleGroupExpansion(groupIndex)
          : null,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                group.title!,
                style: appStyle(
                  context,
                  14,
                  Theme.of(context).primaryColor,
                  FontWeight.w700,
                ),
              ),
            ),
            if (group.isCollapsible)
              AnimatedRotation(
                duration: const Duration(milliseconds: 200),
                turns: isExpanded ? 0.5 : 0.0,
                child: Icon(
                  Icons.keyboard_arrow_down,
                  color: Theme.of(context).primaryColor,
                  size: 20,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupItems(
    BuildContext context,
    DrawerGroup group,
    bool isExpanded,
    MainCubit mainCubit,
  ) {
    // For non-collapsible groups (dashboard), always show items
    if (!group.isCollapsible) {
      return Column(
        children: group.items.map((item) {
          return _buildDrawerItem(context, item, mainCubit, group);
        }).toList(),
      );
    }

    // For collapsible groups, use AnimatedSize for smoother transitions
    return AnimatedSize(
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: isExpanded
          ? Column(
              children: group.items.map((item) {
                return _buildDrawerItem(context, item, mainCubit, group);
              }).toList(),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildDrawerItem(
    BuildContext context,
    DrawerItem item,
    MainCubit mainCubit,
    DrawerGroup group,
  ) {
    final bool isSelected = item.index == mainCubit.currentIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final defaultColor = isDark ? Colors.white : Colors.black;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: group.title != null
          ? const EdgeInsets.symmetric(horizontal: 8)
          : EdgeInsets.zero,
      decoration: group.title != null && isSelected
          ? BoxDecoration(
              color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            )
          : null,
      child: ListTile(
        leading: SvgPicture.asset(
          item.icon,
          color: isSelected ? Theme.of(context).primaryColor : defaultColor,
          width: 24,
          height: 24,
        ),
        title: Text(
          item.title,
          style: appStyle(
            context,
            16,
            isSelected ? Theme.of(context).primaryColor : defaultColor,
            isSelected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
        onTap: () {
          mainCubit.currentIndex = item.index;
          Navigator.pop(context);
        },
        dense: group.title != null, // Make grouped items more compact
      ),
    );
  }

  Widget _buildGroupDivider(DrawerGroup group) {
    return Divider(
      height: group.title == null ? 20 : 16,
      thickness: 1,
      indent: 16,
      endIndent: 16,
    );
  }

  Widget _buildUserInfo(BuildContext context) {
    final user = CacheHelper.getUser("user");
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
      child: Padding(
        padding: EdgeInsets.only(
            top: MediaQuery.of(context).size.height * 0.07, bottom: 20),
        child: Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      height: 70,
                      width: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? Colors.grey.shade800 : Colors.white,
                        boxShadow: [
                          BoxShadow(
                              color: isDark
                                  ? Colors.black.withValues(alpha: 0.3)
                                  : Colors.grey.shade200,
                              spreadRadius: 1,
                              blurRadius: 3,
                              offset: const Offset(0, 0))
                        ],
                      ),
                      child: ClipOval(
                        child: (user?.image != null && user!.image!.isNotEmpty)
                            ? Image.network(
                                user.image!,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _buildInitial(context, user, isDark),
                              )
                            : _buildInitial(context, user, isDark),
                      ),
                    ),
                    const WidthSpacer(size: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            user?.name ?? "Unknown",
                            style: appStyle(
                                context,
                                18,
                                isDark ? Colors.white : Colors.black,
                                FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const HeightSpacer(size: 5),
                          Text(
                            user?.clinic?.name ?? "Clinic",
                            style: appStyle(
                                context,
                                16,
                                isDark ? Colors.grey.shade400 : Colors.grey,
                                FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInitial(BuildContext context, User? user, bool isDark) {
    return Center(
      child: Text(
        user?.name?.isNotEmpty == true ? user!.name![0].toUpperCase() : "U",
        style: appStyle(
          context,
          30,
          isDark ? Colors.grey.shade300 : Colors.grey.shade700,
          FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildThemeToggle(BuildContext context) {
    return BlocBuilder<ThemeCubit, ThemeState>(
      builder: (context, themeState) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            children: [
              Icon(
                themeState.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(width: 10),
              Text(
                themeState.isDarkMode ? "Dark Mode" : "Light Mode",
                style: appStyle(context, 16, Theme.of(context).primaryColor,
                    FontWeight.w600),
              ),
              const Spacer(),
              Switch(
                value: themeState.isDarkMode,
                onChanged: (value) {
                  context.read<ThemeCubit>().toggleTheme();
                },
                activeColor: Theme.of(context).primaryColor,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLogoutButton(BuildContext context, MainCubit cubit) {
    return InkWell(
      onTap: () => cubit.logOut(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20)
            .copyWith(bottom: 30),
        child: Row(
          children: [
            Icon(Icons.logout, color: Theme.of(context).primaryColor),
            const SizedBox(width: 10),
            Text(
              "Log Out",
              style: appStyle(
                  context, 16, Theme.of(context).primaryColor, FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileButton(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.pop(context);
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const ProfileView()),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        child: Row(
          children: [
            Icon(Icons.person_outline, color: Theme.of(context).primaryColor),
            const SizedBox(width: 10),
            Text(
              "Profile",
              style: appStyle(
                context,
                16,
                Theme.of(context).primaryColor,
                FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
