import 'dart:async';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'native_bridge.dart';

class PermissionSetupPage extends StatefulWidget {
  final bool isDark;
  final Color themeColor;
  final VoidCallback onDone;
  final bool autoRequestNotifications;

  const PermissionSetupPage({
    super.key,
    required this.isDark,
    required this.themeColor,
    required this.onDone,
    this.autoRequestNotifications = true,
  });

  @override
  State<PermissionSetupPage> createState() => _PermissionSetupPageState();
}

class _PermissionSetupPageState extends State<PermissionSetupPage>
    with WidgetsBindingObserver {
  PermissionStatus? status;
  bool overlayEnabled = false;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load(auto: true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load({bool auto = false}) async {
    final result = await NativeBridge.permissionStatus();
    final overlay = await NativeBridge.getSetting('overlay_enabled');
    if (!mounted) return;
    setState(() {
      status = result;
      overlayEnabled = overlay == 'true';
      loading = false;
    });
    if (auto &&
        widget.autoRequestNotifications &&
        NativeBridge.isAndroid &&
        !result.notifications) {
      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      await NativeBridge.requestNotifications();
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) await _load();
    }
  }

  Future<void> _request(Future<bool> Function() action) async {
    await action();
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) await _load();
  }

  Future<void> _setOverlay(bool value) async {
    setState(() => overlayEnabled = value);
    await NativeBridge.setSetting('overlay_enabled', value.toString());
    if (value && status?.overlay != true) {
      await _request(NativeBridge.requestOverlay);
    }
  }

  Future<void> _continue() async {
    await NativeBridge.setSetting('permission_setup_done', 'true');
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final textColor = isDark ? Colors.white : Colors.black;
    final subColor = isDark ? Colors.white70 : Colors.black54;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F0C29) : const Color(0xFFF8F7FF),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.themeColor, const Color(0xFFEC4899)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.verified_user,
                  color: Colors.white,
                  size: 34,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Set up permissions',
                style: TextStyle(
                  color: textColor,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Android needs All files access before the app can sort the real Downloads folder. The other permissions help background sorting stay alive and visible.',
                style: TextStyle(color: subColor, height: 1.4),
              ),
              const SizedBox(height: 20),
              if (loading) const LinearProgressIndicator(),
              if (!loading) ...[
                _PermissionTile(
                  icon: Icons.folder_special,
                  title: 'All files access',
                  subtitle: 'Required to sort Downloads directly',
                  granted: status?.allFiles ?? false,
                  isDark: isDark,
                  color: widget.themeColor,
                  onPressed: () => _request(NativeBridge.requestAllFiles),
                ),
                _PermissionTile(
                  icon: Icons.notifications_active,
                  title: 'Notifications',
                  subtitle: 'Shows the background watcher status',
                  granted: status?.notifications ?? false,
                  isDark: isDark,
                  color: Colors.orange,
                  onPressed: () => _request(NativeBridge.requestNotifications),
                ),
                _PermissionTile(
                  icon: Icons.layers,
                  title: 'Appear on top',
                  subtitle: 'Optional floating alert after a file is sorted',
                  granted: status?.overlay ?? false,
                  isDark: isDark,
                  color: Colors.pink,
                  onPressed: () => _request(NativeBridge.requestOverlay),
                ),
                _PermissionTile(
                  icon: Icons.battery_charging_full,
                  title: 'Battery unrestricted',
                  subtitle: 'Optional, helps the watcher keep running',
                  granted: status?.battery ?? false,
                  isDark: isDark,
                  color: Colors.green,
                  onPressed: () => _request(NativeBridge.requestBattery),
                ),
                Container(
                  decoration: BoxDecoration(
                    color:
                        isDark ? Colors.white.withOpacity(0.08) : Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: SwitchListTile(
                    value: overlayEnabled,
                    onChanged: _setOverlay,
                    secondary: const Icon(Icons.auto_awesome),
                    title: const Text('Floating sorted alerts'),
                    subtitle: const Text(
                      'Show a small alert over other apps after sorting',
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: widget.themeColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    'Downloads folder: ${NativeBridge.defaultDownloadsPath}',
                    style: TextStyle(color: textColor),
                  ),
                ),
                if (NativeBridge.isAndroid && status?.allFiles != true) ...[
                  const SizedBox(height: 12),
                  Text(
                    'You can continue now and allow All files access later from the Settings gear.',
                    style: TextStyle(color: subColor),
                  ),
                ],
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _continue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: widget.themeColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  final bool isDark;
  final Color themeColor;
  final String folder;
  final bool watcherOn;
  final VoidCallback onToggleTheme;
  final ValueChanged<Color> onThemeColor;
  final Future<void> Function(String folder) onFolderChanged;
  final Future<bool> Function(bool value) onWatcherChanged;
  final Future<void> Function() onAddCustomCategory;

  const SettingsPage({
    super.key,
    required this.isDark,
    required this.themeColor,
    required this.folder,
    required this.watcherOn,
    required this.onToggleTheme,
    required this.onThemeColor,
    required this.onFolderChanged,
    required this.onWatcherChanged,
    required this.onAddCustomCategory,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  late bool isDark;
  late Color themeColor;
  late String folder;
  late bool watcherOn;
  PermissionStatus? status;
  bool overlayEnabled = false;
  String sortedCount = '0';

  @override
  void initState() {
    super.initState();
    isDark = widget.isDark;
    themeColor = widget.themeColor;
    folder = widget.folder;
    watcherOn = widget.watcherOn;
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _load();
    }
  }

  Future<void> _load() async {
    final result = await NativeBridge.permissionStatus();
    final overlay = await NativeBridge.getSetting('overlay_enabled');
    final sorted = await NativeBridge.getSetting('sorted_count');
    if (!mounted) return;
    setState(() {
      status = result;
      overlayEnabled = overlay == 'true';
      sortedCount = sorted ?? '0';
      watcherOn = result.backgroundRunning || watcherOn;
    });
  }

  Future<void> _request(Future<bool> Function() action) async {
    await action();
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) await _load();
  }

  Future<void> _setFolder(String path) async {
    setState(() => folder = path);
    await widget.onFolderChanged(path);
  }

  Future<void> _pickFolder() async {
    final dir = await FilePicker.platform.getDirectoryPath();
    if (dir != null) {
      await _setFolder(dir);
    }
  }

  Future<void> _setWatcher(bool value) async {
    final result = await widget.onWatcherChanged(value);
    if (!mounted) return;
    setState(() => watcherOn = result);
    await _load();
  }

  Future<void> _setOverlay(bool value) async {
    setState(() => overlayEnabled = value);
    await NativeBridge.setSetting('overlay_enabled', value.toString());
    if (value && status?.overlay != true) {
      await _request(NativeBridge.requestOverlay);
    }
  }

  Widget _section(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          color: isDark ? Colors.white : Colors.black,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.08) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200,
        ),
      ),
      child: Column(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = <Color>[
      const Color(0xFF8B5CF6),
      const Color(0xFFEC4899),
      const Color(0xFF3B82F6),
      const Color(0xFF22C55E),
      const Color(0xFFF59E0B),
      const Color(0xFFEF4444),
    ];
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F0C29) : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          _section('Folder'),
          _card([
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.folder),
              title: const Text('Current folder'),
              subtitle: Text(folder),
            ),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () =>
                        _setFolder(NativeBridge.defaultDownloadsPath),
                    icon: const Icon(Icons.download),
                    label: const Text('Use Downloads'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickFolder,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Pick folder'),
                  ),
                ),
              ],
            ),
          ]),
          _section('Background sorting'),
          _card([
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: watcherOn,
              onChanged: _setWatcher,
              secondary: const Icon(Icons.visibility),
              title: const Text('Background watcher'),
              subtitle: Text(
                status?.backgroundRunning == true
                    ? 'Running now in the background'
                    : 'Auto-sort new files even when the app is closed',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: overlayEnabled,
              onChanged: _setOverlay,
              secondary: const Icon(Icons.layers),
              title: const Text('Floating sorted alerts'),
              subtitle: const Text('Appear on top after sorting a file'),
            ),
          ]),
          _section('Permissions'),
          _PermissionTile(
            icon: Icons.folder_special,
            title: 'All files access',
            subtitle: 'Required for the real Downloads folder',
            granted: status?.allFiles ?? false,
            isDark: isDark,
            color: themeColor,
            onPressed: () => _request(NativeBridge.requestAllFiles),
          ),
          _PermissionTile(
            icon: Icons.notifications_active,
            title: 'Notifications',
            subtitle: 'Background watcher notification',
            granted: status?.notifications ?? false,
            isDark: isDark,
            color: Colors.orange,
            onPressed: () => _request(NativeBridge.requestNotifications),
          ),
          _PermissionTile(
            icon: Icons.layers,
            title: 'Appear on top',
            subtitle: 'Floating sorted alerts',
            granted: status?.overlay ?? false,
            isDark: isDark,
            color: Colors.pink,
            onPressed: () => _request(NativeBridge.requestOverlay),
          ),
          _PermissionTile(
            icon: Icons.battery_charging_full,
            title: 'Battery unrestricted',
            subtitle: 'Helps background sorting keep running',
            granted: status?.battery ?? false,
            isDark: isDark,
            color: Colors.green,
            onPressed: () => _request(NativeBridge.requestBattery),
          ),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PermissionSetupPage(
                  isDark: isDark,
                  themeColor: themeColor,
                  autoRequestNotifications: false,
                  onDone: () {
                    if (Navigator.canPop(context)) {
                      Navigator.pop(context);
                    }
                  },
                ),
              ),
            ),
            icon: const Icon(Icons.verified_user),
            label: const Text('Review permission setup'),
          ),
          _section('Appearance'),
          _card([
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: isDark,
              onChanged: (value) {
                setState(() => isDark = value);
                widget.onToggleTheme();
              },
              secondary: Icon(isDark ? Icons.dark_mode : Icons.light_mode),
              title: const Text('Dark theme'),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: colors.map((color) {
                final selected = color.value == themeColor.value;
                return GestureDetector(
                  onTap: () {
                    setState(() => themeColor = color);
                    widget.onThemeColor(color);
                  },
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? Colors.white : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: selected
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                );
              }).toList(),
            ),
          ]),
          _section('Rules and app'),
          _card([
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.add_circle),
              title: const Text('Add custom category'),
              subtitle: const Text('Create your own sorting rule'),
              trailing: const Icon(Icons.chevron_right),
              onTap: widget.onAddCustomCategory,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.check_circle),
              title: const Text('Total sorted'),
              trailing: Text('$sortedCount files'),
            ),
            if (NativeBridge.isAndroid)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.settings_applications),
                title: const Text('Android app settings'),
                subtitle: const Text('Open system settings for this app'),
                trailing: const Icon(Icons.open_in_new),
                onTap: NativeBridge.openAppSettings,
              ),
          ]),
        ],
      ),
    );
  }
}

class _PermissionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final bool isDark;
  final Color color;
  final VoidCallback onPressed;

  const _PermissionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.isDark,
    required this.color,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.08) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: isDark ? Colors.white60 : Colors.black54,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (granted)
            const Icon(Icons.check_circle, color: Colors.green)
          else
            TextButton(onPressed: onPressed, child: const Text('Allow')),
        ],
      ),
    );
  }
}
