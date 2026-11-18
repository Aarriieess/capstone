import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'models/plans.dart';
import 'models/recipe_catalog.dart';
import 'screens/confirmation_screen.dart';
import 'screens/cooking_screen.dart';
import 'screens/detection_screen.dart';
import 'screens/login_screen.dart';
import 'screens/market_list_screen.dart';
import 'screens/preferences_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/recipe_preview_sheet.dart';
import 'screens/recipes_catalog_screen.dart';
import 'screens/register_screen.dart';
import 'services/auth_service.dart';
import 'services/plans_service.dart';
import 'services/recipe_service.dart';
import 'services/token_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final tokenStorage = TokenStorage();
  final token = await tokenStorage.getAccessToken();
  final initialRoute = token != null ? SakaLutoApp.homeRoute : SakaLutoApp.loginRoute;

  runApp(SakaLutoApp(initialRoute: initialRoute));
}

class SakaLutoApp extends StatelessWidget {
  final String initialRoute;
  const SakaLutoApp({super.key, this.initialRoute = homeRoute});

  static const homeRoute = '/';
  static const loginRoute = '/login';
  static const registerRoute = '/register';
  static const appInfoRoute = '/app-info';
  static const detectionRoute = '/detection';
  static const preferencesRoute = '/preferences';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SangkApp',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B5E20),
          brightness: Brightness.light,
        ).copyWith(surface: Colors.white),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        popupMenuTheme: const PopupMenuThemeData(
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          shape: Border(
            bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE0E0E0)),
          ),
          margin: EdgeInsets.zero,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
      initialRoute: initialRoute,
      routes: {
        homeRoute: (_) => const HomePage(),
        loginRoute: (_) => const LoginScreen(),
        registerRoute: (_) => const RegisterScreen(),
        appInfoRoute: (_) => const AppInfoPage(),
        detectionRoute: (_) => const DetectionScreen(),
        preferencesRoute: (_) => const PreferencesScreen(),
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _plansService = PlansService();
  final _tokenStorage = TokenStorage();
  int _currentIndex = 0;
  int _marketListCount = 0;
  String? _catalogQuery;
  String? _catalogMealType;
  String? _catalogCategory;
  String _catalogSort = 'default';
  final List<RecipeCatalogItem> _recentlyViewed = [];

  @override
  void initState() {
    super.initState();
    _refreshMarketListCount();
  }

  Future<void> _refreshMarketListCount() async {
    try {
      final token = await _tokenStorage.getAccessToken();
      if (token == null || token.isEmpty) {
        if (mounted) setState(() => _marketListCount = 0);
        return;
      }
      final items = await _plansService.listMarketItems();
      if (!mounted) return;
      setState(() => _marketListCount = items.length);
    } catch (_) {
      // Keep badge silent when offline or unauthenticated.
    }
  }

  void _openCatalog({
    String? query,
    String? mealType,
    String? category,
    String sort = 'default',
  }) {
    setState(() {
      _catalogQuery = query;
      _catalogMealType = mealType;
      _catalogCategory = category;
      _catalogSort = sort;
      _currentIndex = 1;
    });
  }

  void _recordRecentlyViewed(RecipeCatalogItem item) {
    setState(() {
      _recentlyViewed.removeWhere((r) => r.recipeId == item.recipeId);
      _recentlyViewed.insert(0, item);
      if (_recentlyViewed.length > 8) {
        _recentlyViewed.removeLast();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _HomeTab(
        recentlyViewed: _recentlyViewed,
        onOpenCatalog: _openCatalog,
        onOpenMarketList: () => setState(() => _currentIndex = 2),
        onRecipeOpened: _recordRecentlyViewed,
      ),
      RecipesCatalogScreen(
        initialQuery: _catalogQuery,
        initialMealType: _catalogMealType,
        initialCategory: _catalogCategory,
        initialSort: _catalogSort,
        onRecipeOpened: _recordRecentlyViewed,
      ),
      const MarketListScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: pages[_currentIndex],
      bottomNavigationBar: SafeArea(
        top: false,
        child: SizedBox(
          height: 86,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ArchedNavBarPainter(
                    borderColor: const Color(0xFF1B5E20),
                    backgroundColor: Colors.white,
                    archTopOffset: 20,
                    archRadius: 34,
                  ),
                ),
              ),
              SizedBox(
                height: 66,
                child: Row(
                  children: [
                    _buildNavItem(
                      index: 0,
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home,
                      label: 'Home',
                    ),
                    _buildNavItem(
                      index: 1,
                      icon: Icons.menu_book_outlined,
                      selectedIcon: Icons.menu_book,
                      label: 'Recipes',
                    ),
                    const SizedBox(width: 76),
                    _buildNavItem(
                      index: 2,
                      icon: Icons.shopping_basket_outlined,
                      selectedIcon: Icons.shopping_basket,
                      label: 'Market List',
                      badgeCount: _marketListCount,
                    ),
                    _buildNavItem(
                      index: 3,
                      icon: Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: 'Profile',
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 4,
                child: Material(
                  color: const Color(0xFF1B5E20),
                  shape: const CircleBorder(),
                  elevation: 2,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.of(context).pushNamed(SakaLutoApp.detectionRoute),
                    child: const Tooltip(
                      message: 'Scan Ingredients',
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: Icon(
                          Icons.camera_alt,
                          size: 28,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData selectedIcon,
    required String label,
    int badgeCount = 0,
  }) {
    final theme = Theme.of(context);
    final isSelected = _currentIndex == index;
    final color = isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;
    final iconWidget = Icon(isSelected ? selectedIcon : icon, color: color, size: 22);

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() => _currentIndex = index);
          _refreshMarketListCount();
        },
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            badgeCount > 0
                ? Badge.count(count: badgeCount, child: iconWidget)
                : iconWidget,
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeTab extends StatefulWidget {
  final List<RecipeCatalogItem> recentlyViewed;
  final void Function({String? query, String? mealType, String? category, String sort}) onOpenCatalog;
  final VoidCallback onOpenMarketList;
  final void Function(RecipeCatalogItem) onRecipeOpened;

  const _HomeTab({
    required this.recentlyViewed,
    required this.onOpenCatalog,
    required this.onOpenMarketList,
    required this.onRecipeOpened,
  });

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  final _searchController = TextEditingController();
  final _recipeService = RecipeService();
  final _plansService = PlansService();

  String? _displayName;
  List<RecipeCatalogItem> _recommended = [];
  List<RecipeCatalogItem> _popular = [];
  UserRecipePlanModel? _activePlan;
  bool _isLoadingFeed = true;

  @override
  void initState() {
    super.initState();
    _loadHomeData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    try {
      final nameFuture = AuthService().getDisplayName().catchError((_) => null);
      final recFuture = _recipeService
          .getCatalog(sort: 'best_for_me')
          .then((r) => r.recipes.take(8).toList())
          .catchError((_) => <RecipeCatalogItem>[]);
      final popFuture = _recipeService
          .getCatalog(sort: 'popular')
          .then((r) => r.recipes.take(8).toList())
          .catchError((_) => <RecipeCatalogItem>[]);
      final activeFuture = _plansService
          .listPlans(status: 'IN_PROGRESS')
          .then((list) => list.isNotEmpty ? list.first : null)
          .catchError((_) => null);

      final results = await Future.wait([nameFuture, recFuture, popFuture, activeFuture]);
      if (!mounted) return;
      setState(() {
        _displayName = results[0] as String?;
        _recommended = results[1] as List<RecipeCatalogItem>;
        _popular = results[2] as List<RecipeCatalogItem>;
        _activePlan = results[3] as UserRecipePlanModel?;
        _isLoadingFeed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingFeed = false);
    }
  }

  Future<void> _openRecipe(RecipeCatalogItem item) async {
    widget.onRecipeOpened(item);
    final detail = await RecipePreviewSheet.show(
      context,
      recipeId: item.recipeId,
      confirmedIngredientIds: const [],
    );
    if (detail != null && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CookingScreen(recipe: detail)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = _displayName != null && _displayName!.isNotEmpty
        ? 'Kumusta, $_displayName!'
        : 'Welcome to SangkApp';

    final featured = _recommended.isNotEmpty
        ? _recommended.first
        : (_popular.isNotEmpty ? _popular.first : null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('SangkApp', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Preferences',
            onPressed: () => Navigator.of(context).pushNamed(SakaLutoApp.preferencesRoute),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadHomeData,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              // 1. Greeting
              Text(
                greeting,
                style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                'Discover Filipino recipes tailored to your ingredients and safety profile.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),

              // 2. Search Bar
              TextField(
                controller: _searchController,
                decoration: const InputDecoration(
                  hintText: 'Search recipes or ingredients...',
                  prefixIcon: Icon(Icons.search),
                ),
                textInputAction: TextInputAction.search,
                onSubmitted: (val) => widget.onOpenCatalog(query: val),
              ),
              const SizedBox(height: 16),

              // Ingredient Search Quick Actions
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: const Text('Scan Ingredients'),
                      onPressed: () => Navigator.of(context).pushNamed(SakaLutoApp.detectionRoute),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.edit_note_outlined),
                      label: const Text('Enter Manually'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ConfirmationScreen(
                              initialDetections: [],
                              isManualEntry: true,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),

              if (_activePlan != null) ...[
                const SizedBox(height: 16),
                Card(
                  color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
                  child: ListTile(
                    leading: Icon(Icons.shopping_basket, color: theme.colorScheme.primary),
                    title: Text(
                      'In Progress: ${_activePlan!.recipeName}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${_activePlan!.marketItems.where((m) => m.isChecked).length}/${_activePlan!.marketItems.length} items bought',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: widget.onOpenMarketList,
                  ),
                ),
              ],

              // 3. Jump Back In (Recently Viewed)
              if (widget.recentlyViewed.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildHorizontalSection(
                  theme,
                  title: 'Jump Back In',
                  items: widget.recentlyViewed,
                ),
              ],

              if (_isLoadingFeed) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ] else ...[
                // 4. Featured Recipe
                if (featured != null) ...[
                  const SizedBox(height: 22),
                  Text(
                    'Featured Recipe',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openRecipe(featured),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (featured.imageUrl != null)
                            SizedBox(
                              height: 160,
                              width: double.infinity,
                              child: Image.network(
                                featured.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: theme.colorScheme.surfaceContainerHighest,
                                  child: const Icon(Icons.restaurant, size: 48),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  featured.name,
                                  style: theme.textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (featured.description != null) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    featured.description!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 6),
                                Text(
                                  '${featured.cookTimeMinutes} min • ${featured.difficulty}'
                                  '${featured.estimatedCost != null ? " • Est. ₱${featured.estimatedCost!.toStringAsFixed(0)}" : ""}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                // 5. Recommended Recipes
                if (_recommended.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildHorizontalSection(
                    theme,
                    title: 'Recommended for You',
                    items: _recommended,
                    onSeeAll: () => widget.onOpenCatalog(sort: 'best_for_me'),
                  ),
                ],

                // 6. Popular Recipes
                if (_popular.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildHorizontalSection(
                    theme,
                    title: 'Popular Recipes',
                    items: _popular,
                    onSeeAll: () => widget.onOpenCatalog(sort: 'popular'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHorizontalSection(
    ThemeData theme, {
    required String title,
    required List<RecipeCatalogItem> items,
    VoidCallback? onSeeAll,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (onSeeAll != null)
              TextButton(onPressed: onSeeAll, child: const Text('See All')),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 190,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, idx) {
              final item = items[idx];
              return SizedBox(
                width: 165,
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _openRecipe(item),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 100,
                          width: double.infinity,
                          child: item.imageUrl != null
                              ? Image.network(
                                  item.imageUrl!,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                                    color: theme.colorScheme.surfaceContainerHighest,
                                    child: const Icon(Icons.restaurant),
                                  ),
                                )
                              : Container(
                                  color: theme.colorScheme.surfaceContainerHighest,
                                  child: const Icon(Icons.restaurant),
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${item.cookTimeMinutes} min • ${item.difficulty}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ArchedNavBarPainter extends CustomPainter {
  final Color borderColor;
  final Color backgroundColor;
  final double archTopOffset;
  final double archRadius;

  const _ArchedNavBarPainter({
    required this.borderColor,
    required this.backgroundColor,
    required this.archTopOffset,
    required this.archRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2;

    final borderPath = Path()
      ..moveTo(0, archTopOffset)
      ..lineTo(centerX - archRadius, archTopOffset)
      ..arcToPoint(
        Offset(centerX + archRadius, archTopOffset),
        radius: Radius.circular(archRadius),
        clockwise: true,
      )
      ..lineTo(size.width, archTopOffset);

    final fillPath = Path.from(borderPath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = backgroundColor
        ..style = PaintingStyle.fill,
    );

    canvas.drawPath(
      borderPath,
      Paint()
        ..color = borderColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ArchedNavBarPainter oldDelegate) {
    return oldDelegate.borderColor != borderColor ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.archTopOffset != archTopOffset ||
        oldDelegate.archRadius != archRadius;
  }
}

class AppInfoPage extends StatelessWidget {
  const AppInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('App information'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Configured API base URL: ${ApiConfig.baseUrl}'),
      ),
    );
  }
}
