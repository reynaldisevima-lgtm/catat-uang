import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/debts_screen.dart';
import 'screens/home_screen.dart';
import 'screens/savings_screen.dart';
import 'screens/stats_screen.dart';
import 'services/ios_native_bridge.dart';
import 'state/finance_store.dart';
import 'theme/pastel_theme.dart';
import 'widgets/animated_icons.dart';
import 'widgets/debt_sheets.dart';
import 'widgets/savings_sheets.dart';
import 'widgets/smart_tools_sheets.dart';
import 'widgets/transaction_sheet.dart';

class CatatUangApp extends StatefulWidget {
  const CatatUangApp({super.key, this.store});

  final FinanceStore? store;

  @override
  State<CatatUangApp> createState() => _CatatUangAppState();
}

class _CatatUangAppState extends State<CatatUangApp> {
  late final FinanceStore _store;
  late final bool _ownsStore;

  @override
  void initState() {
    super.initState();
    if (widget.store != null) {
      _store = widget.store!;
      _ownsStore = false;
    } else {
      _store = FinanceStore();
      _ownsStore = true;
      _store.load();
    }
  }

  @override
  void dispose() {
    if (_ownsStore) {
      _store.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        final isDark = _store.isDarkTheme;
        PastelColors.isDark = isDark;
        final baseTheme = ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: PastelColors.mintPrimary,
            brightness: isDark ? Brightness.dark : Brightness.light,
            surface: PastelColors.cardBg,
          ),
          scaffoldBackgroundColor: PastelColors.creamBg,
          appBarTheme: AppBarTheme(
            backgroundColor: PastelColors.creamBg,
            foregroundColor: PastelColors.ink,
            elevation: 0,
            centerTitle: false,
          ),
          navigationBarTheme: NavigationBarThemeData(
            backgroundColor: PastelColors.cardBg,
            indicatorColor: PastelColors.mintSoft,
            surfaceTintColor: Colors.transparent,
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? PastelColors.mintDeep : PastelColors.muted,
              );
            }),
          ),
        );

        return MaterialApp(
          title: 'CatatUang',
          debugShowCheckedModeBanner: false,
          theme: baseTheme,
          home: KeyedSubtree(
            key: ValueKey<bool>(isDark),
            child: _MainShell(store: _store),
          ),
        );
      },
    );
  }
}

class _MainShell extends StatefulWidget {
  const _MainShell({required this.store});

  final FinanceStore store;

  @override
  State<_MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<_MainShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  bool _pinCheckedOnce = false;
  bool _isLocked = false;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    IosNativeBridge.setOnBankNotifReceived(() {
      widget.store.syncNativeBankNotifs();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.store.syncNativeBankNotifs();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    IosNativeBridge.setOnBankNotifReceived(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      widget.store.syncNativeBankNotifs();
      if (widget.store.hasPin && _backgroundedAt != null) {
        final elapsed = DateTime.now().difference(_backgroundedAt!).inSeconds;
        if (elapsed >= 60 && mounted) {
          setState(() => _isLocked = true);
        }
      }
      _backgroundedAt = null;
    }
  }

  void _selectTab(int idx) {
    if (_tabIndex == idx) return;
    HapticFeedback.selectionClick();
    setState(() => _tabIndex = idx);
  }

  void _onFabPressed() {
    HapticFeedback.lightImpact();
    switch (_tabIndex) {
      case 2:
        showDebtFormSheet(context, store: widget.store);
      case 3:
        showSavingsGoalSheet(context, store: widget.store);
      default:
        showTransactionSheet(context, store: widget.store);
    }
  }

  String _fabLabel() {
    switch (_tabIndex) {
      case 2:
        return 'Hutang';
      case 3:
        return 'Target';
      default:
        return 'Catat';
    }
  }

  Color _fabColor() {
    switch (_tabIndex) {
      case 2:
        return const Color(0xFF8B5CF6);
      case 3:
        return PastelColors.savings;
      default:
        return PastelColors.mintDeep;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isTablet = screenWidth >= 720;

    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        if (!widget.store.isLoaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!_pinCheckedOnce) {
          _pinCheckedOnce = true;
          if (widget.store.hasPin) {
            _isLocked = true;
          }
        }

        if (_isLocked && widget.store.hasPin) {
          return PinLockOverlay(
            store: widget.store,
            onUnlocked: () => setState(() => _isLocked = false),
          );
        }

        final pages = IndexedStack(
          index: _tabIndex,
          children: [
            HomeScreen(
              store: widget.store,
              onJumpToTab: _selectTab,
            ),
            StatsScreen(store: widget.store),
            DebtsScreen(store: widget.store),
            SavingsScreen(store: widget.store),
          ],
        );

        final fab = FloatingActionButton.extended(
          onPressed: _onFabPressed,
          elevation: 0,
          highlightElevation: 0,
          backgroundColor: _fabColor(),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(
            _fabLabel(),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        );

        if (isTablet) {
          return Scaffold(
            floatingActionButton: fab,
            body: SafeArea(
              child: Row(
                children: [
                  NavigationRail(
                    selectedIndex: _tabIndex,
                    onDestinationSelected: _selectTab,
                    labelType: NavigationRailLabelType.all,
                    backgroundColor: PastelColors.cardBg,
                    indicatorColor: PastelColors.mintSoft,
                    leading: const Padding(
                      padding: EdgeInsets.only(top: 12, bottom: 16),
                      child: AnimatedPastelMascot(size: 46),
                    ),
                    destinations: [
                      NavigationRailDestination(
                        icon: BouncyNavIcon(
                          icon: Icons.account_balance_wallet_outlined,
                          selected: false,
                          activeColor: PastelColors.mintDeep,
                        ),
                        selectedIcon: BouncyNavIcon(
                          icon: Icons.account_balance_wallet_rounded,
                          selected: true,
                          activeColor: PastelColors.mintDeep,
                        ),
                        label: const Text('Beranda'),
                      ),
                      NavigationRailDestination(
                        icon: BouncyNavIcon(
                          icon: Icons.pie_chart_outline_rounded,
                          selected: false,
                          activeColor: Color(0xFFDB2777),
                        ),
                        selectedIcon: const BouncyNavIcon(
                          icon: Icons.pie_chart_rounded,
                          selected: true,
                          activeColor: Color(0xFFDB2777),
                        ),
                        label: const Text('Statistik'),
                      ),
                      NavigationRailDestination(
                        icon: BouncyNavIcon(
                          icon: Icons.handshake_outlined,
                          selected: false,
                          activeColor: Color(0xFF7C3AED),
                        ),
                        selectedIcon: const BouncyNavIcon(
                          icon: Icons.handshake_rounded,
                          selected: true,
                          activeColor: Color(0xFF7C3AED),
                        ),
                        label: const Text('Hutang'),
                      ),
                      NavigationRailDestination(
                        icon: BouncyNavIcon(
                          icon: Icons.savings_outlined,
                          selected: false,
                          activeColor: PastelColors.savings,
                        ),
                        selectedIcon: BouncyNavIcon(
                          icon: Icons.savings_rounded,
                          selected: true,
                          activeColor: PastelColors.savings,
                        ),
                        label: const Text('Tabungan'),
                      ),
                    ],
                  ),
                  VerticalDivider(
                    width: 1,
                    color: PastelColors.cardBorder,
                  ),
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 740),
                        child: pages,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          body: pages,
          floatingActionButton: fab,
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: PastelColors.cardBorder, width: 1),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: _selectTab,
              destinations: [
                NavigationDestination(
                  icon: BouncyNavIcon(
                    icon: Icons.account_balance_wallet_outlined,
                    selected: false,
                    activeColor: PastelColors.mintDeep,
                  ),
                  selectedIcon: BouncyNavIcon(
                    icon: Icons.account_balance_wallet_rounded,
                    selected: true,
                    activeColor: PastelColors.mintDeep,
                  ),
                  label: 'Beranda',
                ),
                NavigationDestination(
                  icon: BouncyNavIcon(
                    icon: Icons.pie_chart_outline_rounded,
                    selected: false,
                    activeColor: Color(0xFFDB2777),
                  ),
                  selectedIcon: BouncyNavIcon(
                    icon: Icons.pie_chart_rounded,
                    selected: true,
                    activeColor: Color(0xFFDB2777),
                  ),
                  label: 'Statistik',
                ),
                NavigationDestination(
                  icon: BouncyNavIcon(
                    icon: Icons.handshake_outlined,
                    selected: false,
                    activeColor: Color(0xFF7C3AED),
                  ),
                  selectedIcon: BouncyNavIcon(
                    icon: Icons.handshake_rounded,
                    selected: true,
                    activeColor: Color(0xFF7C3AED),
                  ),
                  label: 'Hutang',
                ),
                NavigationDestination(
                  icon: BouncyNavIcon(
                    icon: Icons.savings_outlined,
                    selected: false,
                    activeColor: PastelColors.savings,
                  ),
                  selectedIcon: BouncyNavIcon(
                    icon: Icons.savings_rounded,
                    selected: true,
                    activeColor: PastelColors.savings,
                  ),
                  label: 'Tabungan',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
