import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'native_bridge.dart';
import 'permission_settings.dart';
import 'category_files.dart';

void main() => runApp(const OrganizerApp());

class OrganizerApp extends StatefulWidget {
  const OrganizerApp({super.key});
  @override
  State<OrganizerApp> createState() => _OrganizerAppState();
}

class _OrganizerAppState extends State<OrganizerApp> {
  bool isDark = true;
  Color themeColor = const Color(0xFF8B5CF6);
  bool loadingStartup = true;
  bool showPermissionSetup = false;
  bool showOnboarding = false;

  @override
  void initState() {
    super.initState();
    _loadStartup();
  }

  Future<void> _loadStartup() async {
    final permissionDone =
        await NativeBridge.getSetting('permission_setup_done');
    final onboardingDone = await NativeBridge.getSetting('onboarding_done');
    final savedDark = await NativeBridge.getSetting('is_dark');
    final savedColor = await NativeBridge.getSetting('theme_color');
    if (!mounted) return;
    setState(() {
      loadingStartup = false;
      showPermissionSetup = NativeBridge.isAndroid && permissionDone != 'true';
      showOnboarding = onboardingDone != 'true';
      isDark = savedDark == null ? true : savedDark == 'true';
      final parsedColor = int.tryParse(savedColor ?? '');
      if (parsedColor != null) themeColor = Color(parsedColor);
    });
  }

  void _toggleTheme() {
    setState(() => isDark = !isDark);
    NativeBridge.setSetting('is_dark', isDark.toString());
  }

  void _setThemeColor(Color color) {
    setState(() => themeColor = color);
    NativeBridge.setSetting('theme_color', color.value.toString());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Downloads Organizer',
      theme: ThemeData(
        brightness: isDark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor:
            isDark ? const Color(0xFF0F0C29) : const Color(0xFFF8F7FF),
        colorScheme: ColorScheme.fromSeed(
            seedColor: themeColor,
            brightness: isDark ? Brightness.dark : Brightness.light),
        useMaterial3: true,
      ),
      home: loadingStartup
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : showPermissionSetup
              ? PermissionSetupPage(
                  isDark: isDark,
                  themeColor: themeColor,
                  onDone: () => setState(() => showPermissionSetup = false),
                )
              : showOnboarding
                  ? OnboardingPage(
                      onDone: () async {
                        await NativeBridge.setSetting(
                          'onboarding_done',
                          'true',
                        );
                        if (mounted) {
                          setState(() => showOnboarding = false);
                        }
                      },
                      isDark: isDark,
                    )
                  : HomePage(
                      isDark: isDark,
                      themeColor: themeColor,
                      onToggleTheme: _toggleTheme,
                      onThemeColor: _setThemeColor,
                    ),
    );
  }
}

// ---------- ONBOARDING ----------
class OnboardingPage extends StatefulWidget {
  final VoidCallback onDone;
  final bool isDark;
  const OnboardingPage({super.key, required this.onDone, required this.isDark});
  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _pc = PageController();
  int _idx = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [
      {
        'icon': Icons.folder_open,
        'title': 'Messy Downloads?',
        'desc':
            'Photos, songs, PDFs and ZIPs all mixed in one folder. Finding anything is painful.'
      },
      {
        'icon': Icons.auto_awesome,
        'title': 'One Tap Sort',
        'desc':
            'Tap SORT MY DOWNLOADS and everything flies into Music, Videos, Pictures, Documents & Archives.'
      },
      {
        'icon': Icons.visibility,
        'title': 'Watcher + Undo',
        'desc':
            'Turn on Watcher to auto-sort new files. Made a mistake? Tap Undo to bring them back.'
      },
    ];
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
              Color(0xFF0F0C29),
              Color(0xFF302B63),
              Color(0xFF24243E)
            ])),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pc,
                  onPageChanged: (i) => setState(() => _idx = i),
                  itemCount: pages.length,
                  itemBuilder: (c, i) {
                    final p = pages[i];
                    return Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                              padding: const EdgeInsets.all(28),
                              decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.12),
                                  shape: BoxShape.circle),
                              child: Icon(p['icon'] as IconData,
                                  size: 72, color: Colors.white)),
                          const SizedBox(height: 28),
                          Text(p['title'] as String,
                              style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white),
                              textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          Text(p['desc'] as String,
                              style: const TextStyle(
                                  fontSize: 16, color: Colors.white70),
                              textAlign: TextAlign.center),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                      3,
                      (i) => Container(
                          margin: const EdgeInsets.all(4),
                          width: _idx == i ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: _idx == i ? Colors.white : Colors.white38,
                              borderRadius: BorderRadius.circular(10))))),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_idx < 2) {
                        _pc.nextPage(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeInOut);
                      } else {
                        widget.onDone();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.purple,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16))),
                    child: Text(_idx < 2 ? 'NEXT →' : 'START ORGANIZING ✨',
                        style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ),
              TextButton(
                  onPressed: widget.onDone,
                  child: const Text('Skip',
                      style: TextStyle(color: Colors.white70))),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------- HOME ----------
class HomePage extends StatefulWidget {
  final bool isDark;
  final Color themeColor;
  final VoidCallback onToggleTheme;
  final Function(Color) onThemeColor;
  const HomePage(
      {super.key,
      required this.isDark,
      required this.themeColor,
      required this.onToggleTheme,
      required this.onThemeColor});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  String fileName(String path) => path.split(RegExp(r'[/\\]')).last;
  String status = 'Ready to organize ✨';
  int sortedCount = 0;
  bool isSorting = false;
  double progress = 0;
  String? pickedFolder;
  bool watcherOn = false;
  bool backgroundRunning = false;
  Timer? watcherTimer;
  List<Map<String, String>> lastMoves = [];
  List<String> history = [];
  Map<String, int> storageStats = {};
  List<File> duplicates = [];

  Map<String, Map<String, dynamic>> categories = {
    'Music': {
      'icon': Icons.music_note,
      'color': const Color(0xFFEC4899),
      'ext': ['mp3', 'wav', 'm4a', 'flac', 'aac', 'ogg']
    },
    'Videos': {
      'icon': Icons.movie,
      'color': const Color(0xFFEF4444),
      'ext': ['mp4', 'mkv', 'mov', 'avi', 'webm']
    },
    'Pictures': {
      'icon': Icons.photo,
      'color': const Color(0xFF22C55E),
      'ext': ['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic']
    },
    'Documents': {
      'icon': Icons.description,
      'color': const Color(0xFF3B82F6),
      'ext': ['pdf', 'doc', 'docx', 'txt', 'xls', 'xlsx', 'ppt', 'pptx']
    },
    'Archives': {
      'icon': Icons.archive,
      'color': const Color(0xFFF59E0B),
      'ext': ['zip', 'rar', '7z', 'tar', 'gz']
    },
    'Others': {
      'icon': Icons.folder,
      'color': const Color(0xFF64748B),
      'ext': <String>[],
    },
  };

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    watcherTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadHomeState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshNativeState();
    }
  }

  Future<void> loadHomeState() async {
    final savedFolder = await NativeBridge.getSetting('watcher_folder');
    final savedSorted = await NativeBridge.getSetting('sorted_count');
    final customJson = await NativeBridge.getSetting('custom_categories_json');
    final permission = await NativeBridge.permissionStatus();
    if (!mounted) return;
    setState(() {
      pickedFolder = savedFolder ?? NativeBridge.defaultDownloadsPath;
      sortedCount = int.tryParse(savedSorted ?? '') ?? 0;
      watcherOn = permission.backgroundRunning;
      backgroundRunning = permission.backgroundRunning;
      if (customJson != null && customJson.isNotEmpty) {
        try {
          final decoded = jsonDecode(customJson);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              final name = key.toString();
              if (!categories.containsKey(name) && value is List) {
                categories[name] = {
                  'icon': Icons.folder,
                  'color': widget.themeColor,
                  'ext': value.map((e) => e.toString()).toList(),
                };
              }
            });
          }
        } catch (_) {}
      }
    });
    await updateStats();
  }

  Future<void> refreshNativeState() async {
    final permission = await NativeBridge.permissionStatus();
    final savedSorted = await NativeBridge.getSetting('sorted_count');
    if (!mounted) return;
    setState(() {
      backgroundRunning = permission.backgroundRunning;
      watcherOn = permission.backgroundRunning ||
          (watcherOn && !NativeBridge.isAndroid);
      final parsed = int.tryParse(savedSorted ?? '');
      if (parsed != null) sortedCount = parsed;
    });
    await updateStats();
  }

  Future<void> saveCustomCategories() async {
    final defaults = {
      'Music',
      'Videos',
      'Pictures',
      'Documents',
      'Archives',
      'Others',
    };
    final custom = <String, List<String>>{};
    categories.forEach((name, info) {
      if (!defaults.contains(name)) {
        custom[name] = List<String>.from(info['ext'] as List);
      }
    });
    await NativeBridge.setSetting(
      'custom_categories_json',
      jsonEncode(custom),
    );
  }

  Future<void> useDownloads() async {
    final path = NativeBridge.defaultDownloadsPath;
    if (mounted) {
      setState(() {
        pickedFolder = path;
        status = 'Using Downloads folder';
      });
    }
    await NativeBridge.setSetting('watcher_folder', path);
    await updateStats();
  }

  Future<void> setFolderFromSettings(String path) async {
    if (mounted) {
      setState(() {
        pickedFolder = path;
        status = 'Folder: ${fileName(path)}';
      });
    }
    await NativeBridge.setSetting('watcher_folder', path);
    await updateStats();
  }

  Future<bool> setWatcherFromSettings(bool value) async {
    await toggleWatcher(value);
    return watcherOn || backgroundRunning;
  }

  Future<void> openPermissionSetup() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PermissionSetupPage(
          isDark: widget.isDark,
          themeColor: widget.themeColor,
          autoRequestNotifications: false,
          onDone: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            }
          },
        ),
      ),
    );
    await refreshNativeState();
  }

  Future<void> openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          isDark: widget.isDark,
          themeColor: widget.themeColor,
          folder: pickedFolder ?? NativeBridge.defaultDownloadsPath,
          watcherOn: watcherOn || backgroundRunning,
          onToggleTheme: widget.onToggleTheme,
          onThemeColor: widget.onThemeColor,
          onFolderChanged: setFolderFromSettings,
          onWatcherChanged: setWatcherFromSettings,
          onAddCustomCategory: addCustomCategory,
        ),
      ),
    );
    await refreshNativeState();
  }

  Future<void> openCategory(String name) async {
    final info = categories[name]!;
    final known = <String>{};
    categories.forEach((category, data) {
      if (category != 'Others') {
        known.addAll(List<String>.from(data['ext'] as List));
      }
    });
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryFilesPage(
          folder: pickedFolder ?? NativeBridge.defaultDownloadsPath,
          category: name,
          icon: info['icon'] as IconData,
          color: info['color'] as Color,
          isDark: widget.isDark,
          extensions: List<String>.from(info['ext'] as List),
          knownExtensions: known,
        ),
      ),
    );
    await refreshNativeState();
  }

  Future<void> pickFolder() async {
    String? dir = await FilePicker.platform.getDirectoryPath();
    if (dir != null) {
      setState(() {
        pickedFolder = dir;
        status = 'Folder: ${fileName(dir)}';
      });
      await NativeBridge.setSetting('watcher_folder', dir);
    }
    await updateStats();
  }

  Future<void> updateStats() async {
    if (pickedFolder == null) return;
    final Map<String, int> stats = {};
    for (final cat in categories.keys) {
      final d = Directory('${pickedFolder!}/$cat');
      int total = 0;
      if (await d.exists()) {
        await for (final e in d.list(recursive: true)) {
          if (e is File) {
            try {
              total += await e.length();
            } catch (_) {}
          }
        }
      }
      stats[cat] = total;
    }
    if (!mounted) return;
    setState(() => storageStats = stats);
  }

  String formatBytes(int b) {
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    if (b < 1024 * 1024 * 1024)
      return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
    return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  Future<void> pickAndSort() async {
    if (pickedFolder == null) await useDownloads();
    if (NativeBridge.isAndroid &&
        pickedFolder == NativeBridge.defaultDownloadsPath) {
      final permission = await NativeBridge.permissionStatus();
      if (!permission.allFiles) {
        if (mounted) {
          setState(
              () => status = 'Allow All files access in the Settings gear');
        }
        await openPermissionSetup();
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      isSorting = true;
      progress = 0;
      status = 'Sorting...';
    });
    int moved = 0;
    final List<Map<String, String>> moves = [];
    try {
      final folder = Directory(pickedFolder!);
      final files = folder.listSync().whereType<File>().toList();
      int done = 0;
      for (final file in files) {
        final name = fileName(file.path);
        final ext =
            name.contains('.') ? name.split('.').last.toLowerCase() : '';
        final temporary = name.startsWith('.') ||
            ['part', 'crdownload', 'tmp', 'temp', 'download'].contains(ext);
        if (!temporary) {
          String target = 'Others';
          categories.forEach((cat, info) {
            if ((info['ext'] as List).contains(ext)) target = cat;
          });
          final destDir = Directory('${folder.path}/$target');
          if (!await destDir.exists()) {
            await destDir.create(recursive: true);
          }
          var destPath = '${destDir.path}/$name';
          if (File(destPath).existsSync()) {
            final dot = name.lastIndexOf('.');
            final base = dot > 0 ? name.substring(0, dot) : name;
            final extension = dot > 0 ? name.substring(dot) : '';
            var index = 1;
            while (File(destPath).existsSync()) {
              destPath = '${destDir.path}/$base ($index)$extension';
              index++;
            }
          }
          bool success = false;
          try {
            await file.rename(destPath);
            success = true;
          } catch (_) {
            try {
              await file.copy(destPath);
              await file.delete();
              success = true;
            } catch (_) {}
          }
          if (success) {
            moves.add({'from': destPath, 'to': file.path});
            moved++;
          }
        }
        done++;
        if (mounted) {
          setState(() {
            progress = files.isEmpty ? 1 : done / files.length;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() =>
            status = 'Could not read folder. Check permissions in Settings.');
      }
    }
    if (!mounted) return;
    setState(() {
      isSorting = false;
      sortedCount += moved;
      lastMoves = moves;
      status = moved == 0
          ? (status.startsWith('Could not')
              ? status
              : 'Nothing to sort, already clean!')
          : 'Sorted $moved files!';
      if (moved > 0) {
        history.insert(0, '$moved files sorted from $pickedFolder');
      }
    });
    await NativeBridge.setSetting('sorted_count', sortedCount.toString());
    await updateStats();
  }

  Future<void> undoLast() async {
    if (lastMoves.isEmpty) {
      setState(() => status = 'Nothing to undo');
      return;
    }
    int restored = 0;
    for (final m in lastMoves) {
      try {
        final f = File(m['from']!);
        if (await f.exists()) {
          await f.rename(m['to']!);
          restored++;
        }
      } catch (_) {}
    }
    setState(() {
      sortedCount = (sortedCount - restored).clamp(0, 999999);
      lastMoves = [];
      status = 'Undid $restored files ↩️';
      history.insert(0, 'Undid $restored files');
    });
    await NativeBridge.setSetting('sorted_count', sortedCount.toString());
    await updateStats();
  }

  Future<void> toggleWatcher(bool v) async {
    watcherTimer?.cancel();
    if (!v) {
      if (NativeBridge.isAndroid) {
        await NativeBridge.stopBackgroundWatcher();
      }
      if (mounted) {
        setState(() {
          watcherOn = false;
          backgroundRunning = false;
          status = 'Watcher OFF';
        });
      }
      return;
    }
    if (pickedFolder == null) await useDownloads();
    final folder = pickedFolder!;
    if (NativeBridge.isAndroid) {
      final permission = await NativeBridge.permissionStatus();
      if (!permission.allFiles) {
        if (mounted) {
          setState(() {
            watcherOn = false;
            status = 'Allow All files access first';
          });
        }
        await openPermissionSetup();
        return;
      }
      await NativeBridge.setSetting('watcher_folder', folder);
      final started = await NativeBridge.startBackgroundWatcher(folder);
      await Future.delayed(const Duration(milliseconds: 600));
      final refreshed = await NativeBridge.permissionStatus();
      if (!mounted) return;
      setState(() {
        watcherOn = started;
        backgroundRunning = refreshed.backgroundRunning;
        status = started
            ? 'Background watcher ON'
            : 'Could not start background watcher';
      });
      return;
    }
    if (mounted) {
      setState(() {
        watcherOn = true;
        status = 'Watcher ON, watching $folder';
      });
    }
    watcherTimer = Timer.periodic(const Duration(seconds: 5), (t) async {
      if (!isSorting) await pickAndSort();
    });
  }

  Future<void> findDuplicates() async {
    if (pickedFolder == null) await useDownloads();
    if (NativeBridge.isAndroid &&
        pickedFolder == NativeBridge.defaultDownloadsPath) {
      final permission = await NativeBridge.permissionStatus();
      if (!permission.allFiles) {
        if (mounted) {
          setState(
              () => status = 'Allow All files access in the Settings gear');
        }
        await openPermissionSetup();
        return;
      }
    }
    if (pickedFolder == null) return;
    final Map<String, File> seen = {};
    final List<File> dups = [];
    final root = Directory(pickedFolder!);
    await for (final e in root.list(recursive: true)) {
      if (e is File) {
        final name = fileName(e.path);
        int size = 0;
        try {
          size = await e.length();
        } catch (_) {}
        final key = '$name-$size';
        if (seen.containsKey(key)) {
          dups.add(e);
        } else {
          seen[key] = e;
        }
      }
    }
    setState(() {
      duplicates = dups;
      status = dups.isEmpty
          ? 'No duplicates found ✅'
          : 'Found ${dups.length} duplicates!';
    });
    if (dups.isNotEmpty) {
      showDialog(
          context: context,
          builder: (c) => AlertDialog(
                title: Text('Found ${dups.length} duplicates'),
                content: SizedBox(
                    height: 200,
                    width: 300,
                    child: ListView(
                        children:
                            dups.map((f) => Text(fileName(f.path))).toList())),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: const Text('Keep')),
                  ElevatedButton(
                      onPressed: () async {
                        for (final f in dups) {
                          try {
                            await f.delete();
                          } catch (_) {}
                        }
                        Navigator.pop(c);
                        setState(() {
                          duplicates = [];
                          status = 'Duplicates cleaned 🧹';
                        });
                        await updateStats();
                      },
                      child: const Text('Delete Duplicates')),
                ],
              ));
    }
  }

  Future<void> addCustomCategory() async {
    final nameCtrl = TextEditingController();
    final extCtrl = TextEditingController();
    await showDialog(
        context: context,
        builder: (c) => AlertDialog(
              title: const Text('Add Custom Category'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Name e.g. Work')),
                TextField(
                    controller: extCtrl,
                    decoration: const InputDecoration(
                        labelText:
                            'Extensions e.g. pdf,docx (comma separated)')),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Cancel')),
                ElevatedButton(
                    onPressed: () {
                      if (nameCtrl.text.isNotEmpty) {
                        setState(() {
                          categories[nameCtrl.text.trim()] = {
                            'icon': Icons.folder,
                            'color': widget.themeColor,
                            'ext': extCtrl.text
                                .split(',')
                                .map((e) => e.trim().toLowerCase())
                                .where((e) => e.isNotEmpty)
                                .toList()
                          };
                          status = 'Added ${nameCtrl.text} category ✨';
                        });
                      }
                      Navigator.pop(c);
                    },
                    child: const Text('Add')),
              ],
            ));
    await saveCustomCategories();
    await updateStats();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
            gradient: isDark
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                        Color(0xFF0F0C29),
                        Color(0xFF302B63),
                        Color(0xFF24243E)
                      ])
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                        Color(0xFFF8F7FF),
                        Color(0xFFE0E7FF),
                        Color(0xFFFCE7F3)
                      ])),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.folder_special,
                          size: 32, color: Colors.white)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('Downloads',
                            style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                color: isDark ? Colors.white : Colors.black)),
                        Text('ORGANIZER PRO',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 3,
                                color: widget.themeColor))
                      ])),
                  IconButton(
                      onPressed: openSettings,
                      icon: Icon(Icons.settings,
                          color: isDark ? Colors.white : Colors.black)),
                  IconButton(
                      onPressed: widget.onToggleTheme,
                      icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode,
                          color: isDark ? Colors.white : Colors.black)),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  _chip('$sortedCount sorted', Icons.check_circle),
                  const SizedBox(width: 8),
                  _chip(
                      pickedFolder == null
                          ? 'No folder'
                          : fileName(pickedFolder!),
                      Icons.folder),
                  const Spacer(),
                  _chip(watcherOn ? 'Watcher ON 👀' : 'Watcher OFF',
                      watcherOn ? Icons.visibility : Icons.visibility_off),
                ]),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                      gradient: LinearGradient(
                          colors: [widget.themeColor, const Color(0xFFEC4899)]),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                            color: widget.themeColor.withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 10))
                      ]),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Your Downloads are messy?',
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.white)),
                        const SizedBox(height: 6),
                        const Text(
                            'One tap sorts everything. Watcher auto-sorts new files. Undo brings them back.',
                            style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 14),
                        if (isSorting) ...[
                          ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: LinearProgressIndicator(
                                  value: progress,
                                  backgroundColor: Colors.white24,
                                  color: Colors.white,
                                  minHeight: 10)),
                          const SizedBox(height: 8),
                          Text('${(progress * 100).toInt()}% — $status',
                              style: const TextStyle(color: Colors.white)),
                        ] else ...[
                          Row(children: [
                            Expanded(
                                child: ElevatedButton(
                                    onPressed: pickAndSort,
                                    style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.white,
                                        foregroundColor: Colors.purple,
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 15),
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14))),
                                    child: const Text('✨ SORT MY DOWNLOADS',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w900)))),
                          ]),
                          const SizedBox(height: 8),
                          Row(children: [
                            Expanded(
                                child: OutlinedButton.icon(
                                    onPressed: useDownloads,
                                    icon: const Icon(Icons.download, size: 16),
                                    label: const Text('Use Downloads'),
                                    style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                            color: Colors.white54)))),
                            const SizedBox(width: 8),
                            Expanded(
                                child: OutlinedButton.icon(
                                    onPressed: undoLast,
                                    icon: const Icon(Icons.undo, size: 16),
                                    label: const Text('Undo'),
                                    style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: const BorderSide(
                                            color: Colors.white54)))),
                          ]),
                          const SizedBox(height: 6),
                          Center(
                              child: Text(status,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600),
                                  textAlign: TextAlign.center)),
                        ],
                      ]),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                      child: _actionCard(
                          'Watcher',
                          watcherOn ? 'ON background' : 'OFF tap to enable',
                          Icons.visibility, () {
                    toggleWatcher(!watcherOn);
                  }, watcherOn ? Colors.green : Colors.grey)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _actionCard(
                          'Duplicates',
                          duplicates.isEmpty
                              ? 'Find duplicates'
                              : '${duplicates.length} found',
                          Icons.copy_all,
                          findDuplicates,
                          Colors.orange)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                      child: _actionCard('Custom Rule', 'Add category',
                          Icons.add_circle, addCustomCategory, Colors.blue)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: _actionCard(
                          'Theme',
                          isDark
                              ? 'Dark • Tap for Light'
                              : 'Light • Tap for Dark',
                          Icons.palette,
                          widget.onToggleTheme,
                          widget.themeColor)),
                ]),
                const SizedBox(height: 18),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Categories',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black)),
                      TextButton(
                          onPressed: addCustomCategory,
                          child: const Text('+ Add')),
                    ]),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.45),
                  itemCount: categories.length,
                  itemBuilder: (c, i) {
                    final name = categories.keys.elementAt(i);
                    final info = categories[name]!;
                    final bytes = storageStats[name] ?? 0;
                    return InkWell(
                        onTap: () => openCategory(name),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withOpacity(0.08)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                    color: isDark
                                        ? Colors.white.withOpacity(0.1)
                                        : Colors.grey.shade200),
                                boxShadow: isDark
                                    ? null
                                    : [
                                        BoxShadow(
                                            color:
                                                Colors.black.withOpacity(0.05),
                                            blurRadius: 10)
                                      ]),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                      padding: const EdgeInsets.all(8),
                                      decoration: BoxDecoration(
                                          color: (info['color'] as Color)
                                              .withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      child: Icon(info['icon'] as IconData,
                                          color: info['color'] as Color)),
                                  const Spacer(),
                                  Text(name,
                                      style: TextStyle(
                                          color: isDark
                                              ? Colors.white
                                              : Colors.black,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16)),
                                  Text(
                                      '${(info['ext'] as List).length} types • ${formatBytes(bytes)}',
                                      style: TextStyle(
                                          color: isDark
                                              ? Colors.white54
                                              : Colors.grey,
                                          fontSize: 12))
                                ])));
                  },
                ),
                const SizedBox(height: 18),
                Text('Storage Stats',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black)),
                const SizedBox(height: 10),
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withOpacity(0.06)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total sorted'),
                            Text('$sortedCount files',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold))
                          ]),
                      const SizedBox(height: 6),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Total size in categories'),
                            Text(
                                formatBytes(storageStats.values
                                    .fold(0, (a, b) => a + b)),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold))
                          ]),
                      const SizedBox(height: 8),
                      TextButton.icon(
                          onPressed: updateStats,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Refresh Stats')),
                    ])),
                const SizedBox(height: 18),
                Text('Recent Activity',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black)),
                const SizedBox(height: 10),
                if (history.isEmpty)
                  Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withOpacity(0.06)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16)),
                      child: Row(children: [
                        Icon(Icons.history,
                            color: isDark ? Colors.white54 : Colors.grey),
                        const SizedBox(width: 10),
                        const Expanded(
                            child: Text('No sorting yet — tap SORT to start'))
                      ]))
                else
                  ...history
                      .take(5)
                      .map((h) => Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14)),
                          child: Row(children: [
                            const Icon(Icons.check_circle, color: Colors.green),
                            const SizedBox(width: 10),
                            Expanded(child: Text(h))
                          ])))
                      .toList(),
                const SizedBox(height: 20),
                Center(
                    child: Text(
                        'PRO • Undo • Watcher • Custom Rules • Duplicates • Themes',
                        style: TextStyle(
                            color: isDark ? Colors.white38 : Colors.grey,
                            fontSize: 12))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _chip(String t, IconData icon) {
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
              child: Text(t,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis))
        ]));
  }

  Widget _actionCard(
      String title, String sub, IconData icon, VoidCallback onTap, Color c) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color:
                  widget.isDark ? Colors.white.withOpacity(0.08) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: widget.isDark
                      ? Colors.white.withOpacity(0.1)
                      : Colors.grey.shade200)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: c),
            const SizedBox(height: 8),
            Text(title,
                style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: widget.isDark ? Colors.white : Colors.black)),
            Text(sub,
                style: TextStyle(
                    fontSize: 12,
                    color: widget.isDark ? Colors.white54 : Colors.grey))
          ])),
    );
  }
}
