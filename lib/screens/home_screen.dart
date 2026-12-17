import 'dart:io';
import 'dart:ui';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:flutter/material.dart';
import '../ble_theme.dart';
import '../services/ble_log_service.dart';
import 'tabs/ble_scanner_tab.dart';
import 'tabs/ble_guide_tab.dart';
import 'tabs/ble_inspector_tab.dart';
import 'tabs/ble_diagnostics_tab.dart';
import 'tabs/ble_advertiser_tab.dart';
import 'tabs/ble_log_tab.dart';

// ══════════════════════════════════════════════════════════════
// HOME SCREEN – Main scaffold with 4 tabs
// ══════════════════════════════════════════════════════════════

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late final TabController _tabCtrl;
  final BleLogService _logService = BleLogService();
  String? _diagRemoteId;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
    _tabCtrl.addListener(() {
      if (!_tabCtrl.indexIsChanging) setState(() {});
    });
    _checkBleAdapter();
  }

  Future<void> _checkBleAdapter() async {
    try {
      await FlutterBluePlus.adapterState.first;
      if (mounted) setState(() {});

      // Listen for adapter state changes
      FlutterBluePlus.adapterState.listen((s) {
        if (mounted) {
          setState(() {});
          if (s == BluetoothAdapterState.off) {
            _logService.warning('Bluetooth adapter turned OFF', tag: 'SYS');
            _showBleOffBanner();
          } else if (s == BluetoothAdapterState.on) {
            _logService.info('Bluetooth adapter turned ON', tag: 'SYS');
            ScaffoldMessenger.of(context).clearSnackBars();
          }
        }
      });
    } catch (e) {
      _logService.error('BLE adapter check failed: $e', tag: 'SYS');
    }
  }

  void _showBleOffBanner() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: BleTheme.accentRed.withValues(alpha: 0.9),
        content: const Row(
          children: [
            Icon(Icons.bluetooth_disabled, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'Bluetooth is off — please enable it',
              style: TextStyle(color: Colors.white),
            ),
          ],
        ),
        action: SnackBarAction(
          label: Platform.isAndroid ? 'Enable' : 'Settings',
          textColor: Colors.white,
          onPressed: () async {
            if (Platform.isAndroid) {
              try {
                // Native Android intent: gracefully asks "App wants to turn on Bluetooth"
                await FlutterBluePlus.turnOn();
              } catch (_) {}
            } else {
              // iOS strictly prohibits programmatic BT toggling. Native graceful fallback.
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please enable Bluetooth via Control Center',
                      style: TextStyle(color: Colors.white)),
                  backgroundColor: Color(0xFF161618),
                  duration: Duration(seconds: 3),
                ),
              );
            }
          },
        ),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  void _navigateToInspector(String remoteId) {
    setState(() {
      _diagRemoteId = '$remoteId|${DateTime.now().millisecondsSinceEpoch}';
    });
    _tabCtrl.animateTo(1);
  }

  void _navigateToDiagnostics(String remoteId) {
    setState(() {
      _diagRemoteId = remoteId;
    });
    _tabCtrl.animateTo(2);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  static const _tabs = [
    (Icons.radar_rounded, 'Scanner'),
    (Icons.explore_rounded, 'Inspector'),
    (Icons.bar_chart_rounded, 'Diag'),
    (Icons.cell_tower_rounded, 'Advertise'),
    (Icons.list_alt_rounded, 'Logs'),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: BleTheme.bg,
      body: Stack(
        children: [
          Column(
            children: [
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        width: 34, height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                        ),
                        child: const Icon(Icons.bluetooth_rounded, color: Colors.white, size: 19),
                      ),
                      const SizedBox(width: 11),
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('R2 BLE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 19, letterSpacing: -0.3)),
                          Text('Bluetooth Low Energy', style: TextStyle(color: BleTheme.textSecondary, fontSize: 11.5)),
                        ],
                      ),
                      const Spacer(),
                      StreamBuilder<BluetoothAdapterState>(
                        stream: FlutterBluePlus.adapterState,
                        builder: (context, snap) {
                          final state = snap.data ?? BluetoothAdapterState.unknown;
                          final isOn = state == BluetoothAdapterState.on;
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: (isOn ? BleTheme.accentGreen : BleTheme.accentRed).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: (isOn ? BleTheme.accentGreen : BleTheme.accentRed).withValues(alpha: 0.35)),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(isOn ? Icons.bluetooth_rounded : Icons.bluetooth_disabled_rounded, size: 13, color: isOn ? BleTheme.accentGreen : BleTheme.accentRed),
                              const SizedBox(width: 4),
                              Text(isOn ? 'ON' : state.name.toUpperCase(), style: TextStyle(fontSize: 10, color: isOn ? BleTheme.accentGreen : BleTheme.accentRed, fontWeight: FontWeight.w700)),
                            ]),
                          );
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.menu_book_outlined, color: BleTheme.textSecondary, size: 21),
                        tooltip: 'BLE Guide',
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const Scaffold(
                            backgroundColor: BleTheme.bg,
                            body: SafeArea(child: BleGuideTab()),
                          )));
                        },
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 92),
                  child: TabBarView(
                    controller: _tabCtrl,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      BleScannerTab(logService: _logService, onConnectTap: _navigateToInspector, onDiagnoseTap: _navigateToDiagnostics),
                      BleInspectorTab(key: _diagRemoteId != null ? ValueKey('insp_$_diagRemoteId') : null, logService: _logService, initialRemoteId: _diagRemoteId ?? ''),
                      BleDiagnosticsTab(key: _diagRemoteId != null ? ValueKey('diag_$_diagRemoteId') : null, logService: _logService, initialDeviceId: _diagRemoteId),
                      BleAdvertiserTab(logService: _logService),
                      BleLogTab(logService: _logService),
                    ],
                  ),
                ),
              ),
            ],
          ),
          // Expanding dynamic capsule dock — frosted liquid glass
          Positioned(
            left: 16, right: 16, bottom: 14 + bottomInset,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1C1C1E).withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, 8))],
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (int i = 0; i < _tabs.length; i++)
                        _DockItem(
                          icon: _tabs[i].$1,
                          label: _tabs[i].$2,
                          selected: _tabCtrl.index == i,
                          onTap: () => _tabCtrl.animateTo(i),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DockItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _DockItem({required this.icon, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: selected ? 15 : 13, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 20, color: selected ? Colors.black : BleTheme.textSecondary),
          AnimatedSize(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutCubic,
            child: selected
                ? Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Text(label, style: const TextStyle(color: Colors.black, fontSize: 12.5, fontWeight: FontWeight.w700)),
                  )
                : const SizedBox.shrink(),
          ),
        ]),
      ),
    );
  }
}
