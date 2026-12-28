import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'adapters/device_adapter.dart';
import 'core/rootx_settings.dart';
import 'core/rootx_store.dart';
import 'core/rootx_strings.dart';

class RootxApp extends StatefulWidget {
  const RootxApp({super.key, required this.store});
  final RootxStore store;

  @override
  State<RootxApp> createState() => _RootxAppState();
}

class _RootxAppState extends State<RootxApp> {
  RootxSettings _settings = RootxSettings.defaults;
  List<RootxActivityEntry> _activity = const [];

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      final results = await Future.wait<Object>([
        widget.store.loadSettings(),
        widget.store.loadActivity(),
      ]);
      if (!mounted) return;
      setState(() {
        _settings = results[0] as RootxSettings;
        _activity = results[1] as List<RootxActivityEntry>;
      });
    } catch (_) {
      // Defaults remain usable when the platform preference store is unavailable.
    }
  }

  void _updateSettings(RootxSettings value) {
    setState(() => _settings = value);
    unawaited(widget.store.saveSettings(value).catchError((Object _) {}));
  }

  void _recordActivity(String message, String kind) {
    final next = RootxActivityEntry.add(_activity, message: message, kind: kind);
    setState(() => _activity = next);
    unawaited(widget.store.saveActivity(next).catchError((Object _) {}));
  }

  Future<void> _reset() async {
    await widget.store.reset();
    if (!mounted) return;
    setState(() {
      _settings = RootxSettings.defaults;
      _activity = const [];
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = switch (_settings.theme) {
      'dark' => ThemeMode.dark,
      'auto' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    return MaterialApp(
      title: 'ROOTX',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF84609A),
          brightness: Brightness.light,
        ),
        fontFamily: 'Vazir',
        scaffoldBackgroundColor: Colors.transparent,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFC9A7E6),
          brightness: Brightness.dark,
        ),
        fontFamily: 'Vazir',
        scaffoldBackgroundColor: Colors.transparent,
      ),
      home: Directionality(
        textDirection: _settings.language == 'fa' ? TextDirection.rtl : TextDirection.ltr,
        child: RootxShell(
          settings: _settings,
          activity: _activity,
          onSettingsChanged: _updateSettings,
          onActivity: _recordActivity,
          onReset: _reset,
        ),
      ),
    );
  }
}

const List<_PageSpec> _pages = [
  _PageSpec('home', Icons.grid_view_rounded),
  _PageSpec('devices', Icons.devices_rounded),
  _PageSpec('root', Icons.admin_panel_settings_rounded),
  _PageSpec('unlock', Icons.lock_open_rounded),
  _PageSpec('performance', Icons.speed_rounded),
  _PageSpec('security', Icons.shield_rounded),
  _PageSpec('settings', Icons.tune_rounded),
];

class _PageSpec {
  const _PageSpec(this.keyName, this.icon);
  final String keyName;
  final IconData icon;
}

class RootxShell extends StatefulWidget {
  const RootxShell({
    super.key,
    required this.settings,
    required this.activity,
    required this.onSettingsChanged,
    required this.onActivity,
    required this.onReset,
  });

  final RootxSettings settings;
  final List<RootxActivityEntry> activity;
  final ValueChanged<RootxSettings> onSettingsChanged;
  final void Function(String message, String kind) onActivity;
  final Future<void> Function() onReset;

  @override
  State<RootxShell> createState() => _RootxShellState();
}

class _RootxShellState extends State<RootxShell> {
  int _selectedPage = 0;
  late DeviceAdapter _adapter;
  bool _scanning = false;
  bool _checkingManagers = false;
  String? _deviceReason;
  String? _managerReason;
  String _managerSource = 'live';
  List<DeviceSummary> _devices = const [];
  List<RootManagerInfo> _managers = const [];
  Map<String, Object?>? _telemetry;
  String _bootloaderState = 'unknown';
  String _telemetrySource = 'live';
  String _bootloaderSource = 'live';

  String get _language => widget.settings.language;
  String t(String key) => RootxStrings.text(_language, key);

  @override
  void initState() {
    super.initState();
    _configureAdapter(loadSample: widget.settings.telemetrySample);
  }

  @override
  void didUpdateWidget(covariant RootxShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.telemetrySample != widget.settings.telemetrySample) {
      _configureAdapter(loadSample: widget.settings.telemetrySample);
    }
  }

  void _configureAdapter({required bool loadSample}) {
    _adapter = loadSample ? SampleDeviceAdapter() : createPlatformDeviceAdapter();
    _devices = const [];
    _managers = const [];
    _telemetry = null;
    _deviceReason = null;
    _managerReason = null;
    _managerSource = 'live';
    _bootloaderState = 'unknown';
    _telemetrySource = 'live';
    _bootloaderSource = 'live';
    _scanning = false;
    _checkingManagers = false;
    if (loadSample) unawaited(_loadSampleData());
  }

  Future<void> _loadSampleData() async {
    final scan = await _adapter.scanDevices();
    final managers = await _adapter.detectRootManagers();
    final metrics = await _adapter.readTelemetry();
    final bootloader = await _adapter.readBootloaderState();
    if (!mounted) return;
    setState(() {
      _devices = scan.data ?? const [];
      _deviceReason = scan.reason;
      _managers = managers.data ?? const [];
      _managerReason = managers.reason;
      _managerSource = managers.source;
      _telemetry = metrics.data;
      _telemetrySource = metrics.source;
      _bootloaderState = bootloader.data ?? 'unknown';
      _bootloaderSource = bootloader.source;
    });
  }

  Future<void> _scanDevices() async {
    setState(() => _scanning = true);
    final result = await _adapter.scanDevices();
    final bootloader = await _adapter.readBootloaderState();
    if (!mounted) return;
    setState(() {
      _scanning = false;
      _bootloaderState = bootloader.data ?? 'unknown';
      _bootloaderSource = bootloader.source;
      _deviceReason = result.reason;
      _devices = result.data ?? const [];
    });
    if (result.supported && (result.data?.isNotEmpty ?? false)) {
      widget.onActivity(t('deviceFound'), 'ok');
    } else {
      widget.onActivity(t('deviceScanUnavailable'), 'warn');
    }
  }

  Future<void> _detectManagers() async {
    setState(() => _checkingManagers = true);
    final result = await _adapter.detectRootManagers();
    if (!mounted) return;
    setState(() {
      _checkingManagers = false;
      _managerReason = result.reason;
      _managerSource = result.source;
      _managers = result.data ?? const [];
    });
    widget.onActivity(
      result.supported ? t('managers') : t('managerScanUnavailable'),
      result.supported ? 'ok' : 'warn',
    );
  }

  void _changeSettings(RootxSettings value) => widget.onSettingsChanged(value);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 980;
    final page = _buildPage();
    return RootxBackdrop(
      settings: widget.settings,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (isWide) {
                return Padding(
                  padding: const EdgeInsets.all(22),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 238,
                        height: (constraints.maxHeight - 44).clamp(0.0, double.infinity).toDouble(),
                        child: _NavigationPanel(
                          selected: _selectedPage,
                          settings: widget.settings,
                          onSelect: _selectPage,
                          label: t,
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          children: [
                            _TopBar(
                              settings: widget.settings,
                              onSettingsChanged: _changeSettings,
                              label: t,
                            ),
                            const SizedBox(height: 18),
                            Expanded(child: page),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: Column(
                  children: [
                    _TopBar(
                      settings: widget.settings,
                      onSettingsChanged: _changeSettings,
                      label: t,
                    ),
                    const SizedBox(height: 14),
                    Expanded(child: page),
                    const SizedBox(height: 8),
                    _MobileNavigation(
                      selected: _selectedPage,
                      settings: widget.settings,
                      onSelect: _selectPage,
                      label: t,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _selectPage(int index) => setState(() => _selectedPage = index);

  Widget _buildPage() {
    switch (_selectedPage) {
      case 0:
        return _HomePage(
          settings: widget.settings,
          devices: _devices,
          telemetry: _telemetry,
          telemetrySource: _telemetrySource,
          activity: widget.activity,
          scanning: _scanning,
          onScan: _scanDevices,
          onNavigate: _selectPage,
          label: t,
        );
      case 1:
        return _DevicesPage(
          settings: widget.settings,
          devices: _devices,
          reason: _deviceReason,
          scanning: _scanning,
          onScan: _scanDevices,
          label: t,
        );
      case 2:
        return _RootPage(
          settings: widget.settings,
          managers: _managers,
          reason: _managerReason,
          source: _managerSource,
          checking: _checkingManagers,
          onDetect: _detectManagers,
          label: t,
        );
      case 3:
        return _UnlockPage(
          settings: widget.settings,
          bootloaderState: _bootloaderState,
          bootloaderSource: _bootloaderSource,
          label: t,
        );
      case 4:
        return _PerformancePage(
          settings: widget.settings,
          telemetry: _telemetry,
          telemetrySource: _telemetrySource,
          label: t,
        );
      case 5:
        return _SecurityPage(settings: widget.settings, label: t);
      case 6:
        return _SettingsPage(
          settings: widget.settings,
          onChanged: _changeSettings,
          onReset: widget.onReset,
          label: t,
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class RootxBackdrop extends StatelessWidget {
  const RootxBackdrop({super.key, required this.settings, required this.child});
  final RootxSettings settings;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: dark
                  ? const [Color(0xFF17151F), Color(0xFF35263D), Color(0xFF482E43)]
                  : const [Color(0xFFD9D4CA), Color(0xFFC99598), Color(0xFF90668D), Color(0xFFC17D69)],
              stops: dark ? const [0, .48, 1] : const [0, .25, .58, 1],
            ),
          ),
        ),
        Positioned(
          left: -100,
          top: 20,
          child: _AmbientGlow(color: const Color(0xFFFFD8ED).withOpacity(dark ? .10 : .38), size: 390),
        ),
        Positioned(
          right: -120,
          bottom: -90,
          child: _AmbientGlow(color: const Color(0xFFFFC1A7).withOpacity(dark ? .09 : .31), size: 430),
        ),
        child,
      ],
    );
  }
}

class _AmbientGlow extends StatelessWidget {
  const _AmbientGlow({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 52, sigmaY: 52),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      );
}

class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.settings,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = 26,
    this.margin,
    this.width,
  });

  final RootxSettings settings;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final EdgeInsetsGeometry? margin;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final factor = settings.glass;
    final blur = settings.transparency ? settings.blur : 0.0;
    final topOpacity = ((dark ? .17 : .46) * factor).clamp(0.0, .85).toDouble();
    final midOpacity = ((dark ? .075 : .22) * factor).clamp(0.0, .65).toDouble();
    final lowOpacity = ((dark ? .30 : .12) * factor).clamp(0.0, .65).toDouble();
    final fill = dark ? const Color(0xFF211C2C) : const Color(0xFFF9EAF2);
    return Container(
      width: width,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(dark ? .24 : .13),
            blurRadius: 38,
            offset: const Offset(0, 18),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: settings.transparency
                    ? [
                        Colors.white.withOpacity(topOpacity),
                        Color.lerp(fill, Colors.white, .35)!.withOpacity(midOpacity),
                        (dark ? const Color(0xFF181323) : const Color(0xFF6C457B)).withOpacity(lowOpacity),
                      ]
                    : [fill, fill.withOpacity(.96)],
              ),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: Colors.white.withOpacity(settings.contrast == 'high' ? .92 : (dark ? .24 : .62)),
                width: 1,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white.withOpacity(dark ? .10 : .35),
                            Colors.transparent,
                            Colors.white.withOpacity(dark ? .025 : .10),
                          ],
                          stops: const [0, .42, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(padding: padding, child: child),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.settings, required this.onSettingsChanged, required this.label});
  final RootxSettings settings;
  final ValueChanged<RootxSettings> onSettingsChanged;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 560;
    return Row(
      children: [
        GlassSurface(
          settings: settings,
          padding: const EdgeInsets.all(9),
          radius: 17,
          child: const Icon(Icons.hexagon_rounded, size: 25, color: Color(0xFF6D4D80)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('ROOTX', style: TextStyle(fontWeight: FontWeight.w900, fontSize: narrow ? 17 : 20, letterSpacing: 3)),
              Text(label('tagline'), style: TextStyle(fontSize: 9, letterSpacing: 1.1, color: Theme.of(context).colorScheme.onSurface.withOpacity(.68))),
            ],
          ),
        ),
        _GlassThemeSelector(
          settings: settings,
          onChanged: (theme) => onSettingsChanged(settings.copyWith(theme: theme)),
          label: label,
        ),
      ],
    );
  }
}

class _GlassThemeSelector extends StatelessWidget {
  const _GlassThemeSelector({required this.settings, required this.onChanged, required this.label});
  final RootxSettings settings;
  final ValueChanged<String> onChanged;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final choices = <(String, IconData)>[
      ('light', Icons.wb_sunny_outlined),
      ('dark', Icons.nightlight_round),
      ('auto', Icons.brightness_auto_rounded),
    ];
    return GlassSurface(
      settings: settings,
      padding: const EdgeInsets.all(4),
      radius: 999,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final choice in choices)
            Tooltip(
              message: label(choice.$1),
              child: GestureDetector(
                onTap: () => onChanged(choice.$1),
                child: AnimatedContainer(
                  duration: Duration(milliseconds: settings.motion ? 240 : 0),
                  curve: Curves.easeOutCubic,
                  width: 42,
                  height: 38,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: settings.theme == choice.$1
                        ? const LinearGradient(colors: [Color(0xDFFFFFFF), Color(0x8FF3D9EF)])
                        : null,
                    border: settings.theme == choice.$1
                        ? Border.all(color: Colors.white.withOpacity(.8))
                        : null,
                    boxShadow: settings.theme == choice.$1
                        ? [const BoxShadow(color: Color(0x244A2A56), blurRadius: 12, offset: Offset(0, 4))]
                        : null,
                  ),
                  child: Icon(
                    choice.$2,
                    size: 19,
                    color: settings.theme == choice.$1
                        ? const Color(0xFF493352)
                        : Theme.of(context).colorScheme.onSurface.withOpacity(.78),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavigationPanel extends StatelessWidget {
  const _NavigationPanel({required this.selected, required this.settings, required this.onSelect, required this.label});
  final int selected;
  final RootxSettings settings;
  final ValueChanged<int> onSelect;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => GlassSurface(
        settings: settings,
        padding: const EdgeInsets.fromLTRB(12, 22, 12, 18),
        radius: 30,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ROOTX', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22, letterSpacing: 3, color: Theme.of(context).colorScheme.onSurface)),
                  Text('DEVICE ECOSYSTEM', style: TextStyle(fontSize: 9, letterSpacing: 1.4, color: Theme.of(context).colorScheme.onSurface.withOpacity(.6))),
                ],
              ),
            ),
            for (var i = 0; i < _pages.length; i++)
              _NavigationItem(
                index: i,
                selected: selected == i,
                icon: _pages[i].icon,
                title: label(_pages[i].keyName),
                onTap: () => onSelect(i),
                settings: settings,
              ),
            const Spacer(),
            Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(.12)),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Text(label('version'), style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(.56))),
            ),
          ],
        ),
      );
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({required this.index, required this.selected, required this.icon, required this.title, required this.onTap, required this.settings});
  final int index;
  final bool selected;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final RootxSettings settings;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? const Color(0xFF493352) : Theme.of(context).colorScheme.onSurface.withOpacity(.82);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: AnimatedContainer(
            duration: Duration(milliseconds: settings.motion ? 220 : 0),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: selected ? const LinearGradient(colors: [Color(0xCFFFFFFF), Color(0x70F4D9EE)]) : null,
              border: selected ? Border.all(color: Colors.white.withOpacity(.72)) : null,
              boxShadow: selected ? const [BoxShadow(color: Color(0x26452A52), blurRadius: 18, offset: Offset(0, 7))] : null,
            ),
            child: Row(
              children: [Icon(icon, size: 19, color: fg), const SizedBox(width: 12), Expanded(child: Text(title, style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: fg)))],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileNavigation extends StatelessWidget {
  const _MobileNavigation({required this.selected, required this.settings, required this.onSelect, required this.label});
  final int selected;
  final RootxSettings settings;
  final ValueChanged<int> onSelect;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => GlassSurface(
        settings: settings,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        radius: 24,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (var i = 0; i < _pages.length; i++)
                GestureDetector(
                  onTap: () => onSelect(i),
                  child: AnimatedContainer(
                    duration: Duration(milliseconds: settings.motion ? 200 : 0),
                    width: 48,
                    height: 47,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(17),
                      gradient: selected == i ? const LinearGradient(colors: [Color(0xDFFFFFFF), Color(0x80F2D7EC)]) : null,
                      border: selected == i ? Border.all(color: Colors.white.withOpacity(.75)) : null,
                    ),
                    child: Tooltip(
                      message: label(_pages[i].keyName),
                      child: Icon(_pages[i].icon, size: 21, color: selected == i ? const Color(0xFF493352) : Theme.of(context).colorScheme.onSurface.withOpacity(.8)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _PageHeading extends StatelessWidget {
  const _PageHeading({required this.title, required this.subtitle, this.trailing});
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(3, 5, 3, 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(.68))),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class _PageScroll extends StatelessWidget {
  const _PageScroll({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(2, 2, 2, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      );
}

class _HomePage extends StatelessWidget {
  const _HomePage({required this.settings, required this.devices, required this.telemetry, required this.telemetrySource, required this.activity, required this.scanning, required this.onScan, required this.onNavigate, required this.label});
  final RootxSettings settings;
  final List<DeviceSummary> devices;
  final Map<String, Object?>? telemetry;
  final String telemetrySource;
  final List<RootxActivityEntry> activity;
  final bool scanning;
  final VoidCallback onScan;
  final ValueChanged<int> onNavigate;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final device = devices.isEmpty ? null : devices.first;
    return _PageScroll(children: [
      _PageHeading(title: label('home'), subtitle: label('tagline')),
      GlassSurface(
        settings: settings,
        padding: const EdgeInsets.all(22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Expanded(child: _SectionLabel(icon: Icons.devices_rounded, title: label('overview'))), _StatePill(text: device == null ? label('notConnected') : label('connected'), good: device != null)]),
            const SizedBox(height: 18),
            Text(device?.name ?? 'ROOTX', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(device == null ? label('noDeviceDetails') : '${device.manufacturer} · ${device.os}', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(.67), fontSize: 12)),
            const SizedBox(height: 18),
            Wrap(spacing: 9, runSpacing: 9, children: [
              _InfoChip(icon: Icons.memory_rounded, label: label('kernel'), value: device?.kernel ?? '—'),
              _InfoChip(icon: Icons.usb_rounded, label: label('transport'), value: device?.transport ?? '—'),
              if (device?.source == 'sample') _InfoChip(icon: Icons.science_outlined, label: label('sample'), value: 'SAMPLE'),
            ]),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: scanning ? null : onScan,
              icon: scanning ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.radar_rounded),
              label: Text(scanning ? '…' : label(device == null ? 'scan' : 'scanAgain')),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _SectionLabel(icon: Icons.bolt_rounded, title: label('quickActions')),
      const SizedBox(height: 10),
      LayoutBuilder(builder: (context, constraints) {
        final columns = constraints.maxWidth > 720 ? 3 : 2;
        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.45,
          children: [
            _QuickAction(settings: settings, icon: Icons.devices_rounded, title: label('devices'), onTap: () => onNavigate(1)),
            _QuickAction(settings: settings, icon: Icons.admin_panel_settings_rounded, title: label('root'), onTap: () => onNavigate(2)),
            _QuickAction(settings: settings, icon: Icons.speed_rounded, title: label('performance'), onTap: () => onNavigate(4)),
          ],
        );
      }),
      const SizedBox(height: 14),
      _PageHeading(title: label('performanceCenter'), subtitle: telemetrySource == 'sample' ? label('sampleWarning') : label('liveUnavailable')),
      _MetricGrid(settings: settings, telemetry: telemetry, source: telemetrySource, label: label),
      const SizedBox(height: 16),
      _SectionLabel(icon: Icons.history_rounded, title: label('activity')),
      const SizedBox(height: 10),
      GlassSurface(
        settings: settings,
        child: activity.isEmpty
            ? Text(label('noActivity'), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(.65), fontSize: 12))
            : Column(children: activity.take(5).map((entry) => _ActivityRow(entry: entry)).toList()),
      ),
    ]);
  }
}

class _DevicesPage extends StatelessWidget {
  const _DevicesPage({required this.settings, required this.devices, required this.reason, required this.scanning, required this.onScan, required this.label});
  final RootxSettings settings;
  final List<DeviceSummary> devices;
  final String? reason;
  final bool scanning;
  final VoidCallback onScan;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('deviceCenter'), subtitle: label('deviceCenterHint'), trailing: FilledButton.tonalIcon(onPressed: scanning ? null : onScan, icon: const Icon(Icons.refresh_rounded), label: Text(label('scan')))),
        if (devices.isEmpty)
          GlassSurface(
            settings: settings,
            child: _EmptyState(
              icon: Icons.usb_off_rounded,
              title: label('notConnected'),
              message: reason == null ? label('noDeviceDetails') : '${label('unsupported')} · $reason',
            ),
          )
        else
          for (final device in devices)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GlassSurface(
                settings: settings,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [const Icon(Icons.phone_android_rounded), const SizedBox(width: 9), Expanded(child: Text(device.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18))), _StatePill(text: device.source == 'sample' ? 'SAMPLE' : label('connected'), good: true)]),
                  const SizedBox(height: 15),
                  _KeyValue(label: label('manufacturer'), value: device.manufacturer),
                  _KeyValue(label: label('model'), value: device.name),
                  _KeyValue(label: label('os'), value: device.os),
                  _KeyValue(label: label('kernel'), value: device.kernel),
                  _KeyValue(label: label('transport'), value: device.transport),
                ]),
              ),
            ),
      ]);
}

class _RootPage extends StatelessWidget {
  const _RootPage({required this.settings, required this.managers, required this.reason, required this.source, required this.checking, required this.onDetect, required this.label});
  final RootxSettings settings;
  final List<RootManagerInfo> managers;
  final String? reason;
  final String source;
  final bool checking;
  final VoidCallback onDetect;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('rootManager'), subtitle: label('rootUnknown'), trailing: FilledButton.tonalIcon(onPressed: checking ? null : onDetect, icon: const Icon(Icons.search_rounded), label: Text(label('detect')))),
        GlassSurface(
          settings: settings,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _StatusPillWarning(text: label('readonly')),
            const SizedBox(height: 12),
            Text(label('rootCaution'), style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 7),
            Text(label('rootNotSame'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(.68))),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _SectionLabel(icon: Icons.apps_rounded, title: label('managers'))),
          if (source == 'sample') _StatePill(text: 'SAMPLE', good: false),
        ]),
        const SizedBox(height: 10),
        if (managers.isEmpty)
          GlassSurface(settings: settings, child: _EmptyState(icon: Icons.manage_search_rounded, title: label('unknown'), message: reason == null ? label('noDeviceDetails') : '${label('unsupported')} · $reason'))
        else
          for (final manager in managers)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: GlassSurface(
                settings: settings,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(children: [
                  const Icon(Icons.extension_rounded, size: 21),
                  const SizedBox(width: 12),
                  Expanded(child: Text(manager.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                  _StatePill(text: _managerStatus(manager.status, label), good: manager.status == 'installed'),
                ]),
              ),
            ),
      ]);

  String _managerStatus(String status, String Function(String) label) => switch (status) {
        'installed' => label('installed'),
        'not_detected' => label('notDetected'),
        _ => label('unknown'),
      };
}

class _UnlockPage extends StatelessWidget {
  const _UnlockPage({required this.settings, required this.bootloaderState, required this.bootloaderSource, required this.label});
  final RootxSettings settings;
  final String bootloaderState;
  final String bootloaderSource;
  final String Function(String) label;

  static const vendors = [
    ('Google', 'Pixel devices'),
    ('Xiaomi', 'Mi / Redmi devices'),
    ('OnePlus', 'OnePlus devices'),
    ('Samsung', 'Galaxy devices'),
  ];

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('unlockLab'), subtitle: label('bootloader')),
        GlassSurface(settings: settings, child: Text(label('unlockInfo'), style: const TextStyle(fontSize: 13))),
        const SizedBox(height: 13),
        GlassSurface(
          settings: settings,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _SectionLabel(icon: Icons.lock_outline_rounded, title: label('bootloader')),
            const SizedBox(height: 10),
            Row(children: [Expanded(child: Text(bootloaderState == 'locked' ? label('locked') : bootloaderState == 'unlocked' ? label('unlocked') : label('unknown'))), _StatePill(text: bootloaderSource == 'sample' ? 'SAMPLE' : label(bootloaderState == 'unknown' ? 'unknown' : 'sourceLive'), good: bootloaderState != 'unknown')]),
            const SizedBox(height: 5),
            if (bootloaderState == 'unknown')
              Text(label('unknownReason'), style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.62))),
          ]),
        ),
        const SizedBox(height: 13),
        _SectionLabel(icon: Icons.menu_book_rounded, title: label('officialPath')),
        const SizedBox(height: 10),
        for (final vendor in vendors)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: GlassSurface(settings: settings, padding: const EdgeInsets.all(15), child: Row(children: [
              const Icon(Icons.phone_android_rounded),
              const SizedBox(width: 11),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(vendor.$1, style: const TextStyle(fontWeight: FontWeight.w800)), Text(vendor.$2, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.65)))])),
              _StatePill(text: label('modelDependent'), good: false),
            ])),
          ),
      ]);
}

class _PerformancePage extends StatelessWidget {
  const _PerformancePage({required this.settings, required this.telemetry, required this.telemetrySource, required this.label});
  final RootxSettings settings;
  final Map<String, Object?>? telemetry;
  final String telemetrySource;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('performanceCenter'), subtitle: telemetrySource == 'sample' ? label('sampleWarning') : label('liveUnavailable')),
        _MetricGrid(settings: settings, telemetry: telemetry, source: telemetrySource, label: label),
        if (telemetry == null) ...[
          const SizedBox(height: 14),
          GlassSurface(settings: settings, child: _EmptyState(icon: Icons.monitor_heart_outlined, title: label('liveUnavailable'), message: label('liveTelemetryUnavailable'))),
        ],
      ]);
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.settings, required this.telemetry, required this.source, required this.label});
  final RootxSettings settings;
  final Map<String, Object?>? telemetry;
  final String source;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      ('cpu', Icons.memory_rounded, '%'),
      ('memory', Icons.storage_rounded, '%'),
      ('storage', Icons.sd_storage_rounded, '%'),
      ('thermal', Icons.thermostat_rounded, '°C'),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth > 700 ? 4 : 2;
      return GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.65,
        children: metrics.map((metric) {
          final raw = telemetry?[metric.$1];
          final display = raw is num ? '${raw.toStringAsFixed(metric.$1 == 'thermal' ? 1 : 0)}${metric.$3}' : '—';
          return GlassSurface(
            settings: settings,
            padding: const EdgeInsets.all(15),
            radius: 22,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Icon(metric.$2, size: 21, color: Theme.of(context).colorScheme.primary),
              Text(label(metric.$1), style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.7))),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: Text(display, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))), if (source == 'sample') const Text('SAMPLE', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w800))]),
            ]),
          );
        }).toList(),
      );
    });
  }
}

class _SecurityPage extends StatelessWidget {
  const _SecurityPage({required this.settings, required this.label});
  final RootxSettings settings;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('securityCenter'), subtitle: label('privacy')),
        GlassSurface(
          settings: settings,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.shield_moon_rounded, size: 34),
            const SizedBox(height: 13),
            Text(label('securityNote'), style: const TextStyle(fontWeight: FontWeight.w700, height: 1.6)),
            const SizedBox(height: 14),
            _SecurityRow(icon: Icons.lock_outline_rounded, text: label('noSilent')),
            _SecurityRow(icon: Icons.visibility_outlined, text: label('readOnlyDefault')),
            _SecurityRow(icon: Icons.phonelink_lock_rounded, text: label('respectPermissions')),
          ]),
        ),
        const SizedBox(height: 12),
        GlassSurface(settings: settings, child: _SectionLabel(icon: Icons.storage_rounded, title: label('localStorage'))),
      ]);
}

class _SettingsPage extends StatelessWidget {
  const _SettingsPage({required this.settings, required this.onChanged, required this.onReset, required this.label});
  final RootxSettings settings;
  final ValueChanged<RootxSettings> onChanged;
  final Future<void> Function() onReset;
  final String Function(String) label;

  @override
  Widget build(BuildContext context) => _PageScroll(children: [
        _PageHeading(title: label('settingsTitle'), subtitle: label('about')),
        GlassSurface(
          settings: settings,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _SectionLabel(icon: Icons.palette_outlined, title: label('theme')),
            const SizedBox(height: 12),
            _GlassThemeSelector(settings: settings, onChanged: (v) => onChanged(settings.copyWith(theme: v)), label: label),
            const SizedBox(height: 23),
            _SliderSetting(
              title: label('glass'),
              hint: label('glassHint'),
              value: settings.glass,
              min: rootxMinGlass,
              max: rootxMaxGlass,
              divisions: 16,
              display: settings.glass.toStringAsFixed(2),
              onChanged: (v) => onChanged(settings.copyWith(glass: v)),
            ),
            const SizedBox(height: 14),
            _SliderSetting(
              title: label('blur'),
              hint: label('blurHint'),
              value: settings.blur,
              min: rootxMinBlur,
              max: rootxMaxBlur,
              divisions: 48,
              display: settings.blur.toStringAsFixed(0),
              onChanged: (v) => onChanged(settings.copyWith(blur: v)),
            ),
            const SizedBox(height: 13),
            _SettingSwitch(title: label('transparency'), value: settings.transparency, onChanged: (v) => onChanged(settings.copyWith(transparency: v))),
            _SettingSwitch(title: label('motion'), value: settings.motion, onChanged: (v) => onChanged(settings.copyWith(motion: v))),
            _SettingSwitch(title: label('contrast'), value: settings.contrast == 'high', onChanged: (v) => onChanged(settings.copyWith(contrast: v ? 'high' : 'normal'))),
            const Divider(height: 28),
            Text(label('language'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 7),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'fa', label: Text(label('persian'))),
                ButtonSegment(value: 'en', label: Text(label('english'))),
              ],
              selected: {settings.language},
              onSelectionChanged: (set) => onChanged(settings.copyWith(language: set.first)),
            ),
            const Divider(height: 28),
            _SettingSwitch(
              title: label('sampleMode'),
              subtitle: label('sampleModeHint'),
              value: settings.telemetrySample,
              onChanged: (v) => onChanged(settings.copyWith(telemetrySample: v)),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        GlassSurface(
          settings: settings,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label('about'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(label('version'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(.65))),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(label('reset')),
                    content: Text(label('resetConfirm')),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: Text(label('cancel'))),
                      FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(label('reset'))),
                    ],
                  ),
                );
                if (confirmed == true) await onReset();
              },
              icon: const Icon(Icons.restart_alt_rounded),
              label: Text(label('reset')),
            ),
          ]),
        ),
      ]);
}

class _SliderSetting extends StatelessWidget {
  const _SliderSetting({required this.title, required this.hint, required this.value, required this.min, required this.max, required this.divisions, required this.display, required this.onChanged});
  final String title;
  final String hint;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))), Text(display, style: const TextStyle(fontWeight: FontWeight.w700))]),
        const SizedBox(height: 3),
        Text(hint, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.62))),
        Slider(value: value.clamp(min, max).toDouble(), min: min, max: max, divisions: divisions, onChanged: onChanged),
      ]);
}

class _SettingSwitch extends StatelessWidget {
  const _SettingSwitch({required this.title, required this.value, required this.onChanged, this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 10)),
        value: value,
        onChanged: onChanged,
      );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(children: [Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14))]);
}

class _StatePill extends StatelessWidget {
  const _StatePill({required this.text, required this.good});
  final String text;
  final bool good;

  @override
  Widget build(BuildContext context) {
    final color = good ? const Color(0xFF20775E) : const Color(0xFF926020);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withOpacity(.11), borderRadius: BorderRadius.circular(999), border: Border.all(color: color.withOpacity(.28))),
      child: Text(text, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Theme.of(context).brightness == Brightness.dark ? Color.lerp(color, Colors.white, .45) : color)),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: Colors.white.withOpacity(.19), borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.white.withOpacity(.34))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14), const SizedBox(width: 6), Text('$label: $value', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600))]),
      );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.settings, required this.icon, required this.title, required this.onTap});
  final RootxSettings settings;
  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GlassSurface(
        settings: settings,
        padding: const EdgeInsets.all(13),
        radius: 20,
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Row(children: [
              Icon(icon, size: 21),
              const SizedBox(width: 9),
              Expanded(child: Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
            ]),
          ),
        ),
      );
}

class _KeyValue extends StatelessWidget {
  const _KeyValue({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [Expanded(child: Text(label, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.62))), flex: 2), Expanded(child: Text(value, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)), flex: 3)]),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.title, required this.message});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Column(children: [
        Icon(icon, size: 34, color: Theme.of(context).colorScheme.primary.withOpacity(.8)),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(.65))),
      ]);
}

class _StatusPillWarning extends StatelessWidget {
  const _StatusPillWarning({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Row(children: [
        const Icon(Icons.info_outline_rounded, color: Color(0xFF926020)),
        const SizedBox(width: 8),
        Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ]);
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.entry});
  final RootxActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = switch (entry.kind) {
      'ok' => const Color(0xFF248264),
      'warn' => const Color(0xFF9A6A23),
      'error' => const Color(0xFFAD3D55),
      _ => Theme.of(context).colorScheme.primary,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(children: [Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 10), Expanded(child: Text(entry.message, style: const TextStyle(fontSize: 11))), Text('${entry.at.toLocal().hour.toString().padLeft(2, '0')}:${entry.at.toLocal().minute.toString().padLeft(2, '0')}', style: TextStyle(fontSize: 9, color: Theme.of(context).colorScheme.onSurface.withOpacity(.55)))]),
    );
  }
}

class _SecurityRow extends StatelessWidget {
  const _SecurityRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 7), child: Row(children: [Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 10), Expanded(child: Text(text, style: const TextStyle(fontSize: 12)))]));
}
