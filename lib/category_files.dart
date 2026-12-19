import 'dart:io';
import 'package:flutter/material.dart';
import 'native_bridge.dart';

class CategoryFilesPage extends StatefulWidget {
  final String folder;
  final String category;
  final IconData icon;
  final Color color;
  final bool isDark;
  final List<String> extensions;
  final Set<String> knownExtensions;

  const CategoryFilesPage({
    super.key,
    required this.folder,
    required this.category,
    required this.icon,
    required this.color,
    required this.isDark,
    required this.extensions,
    required this.knownExtensions,
  });

  @override
  State<CategoryFilesPage> createState() => _CategoryFilesPageState();
}

class _CategoryFilesPageState extends State<CategoryFilesPage> {
  List<File> files = [];
  bool loading = true;
  String query = '';
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _name(String path) => path.split(RegExp(r'[/\\]')).last;

  String _extension(File file) {
    final name = _name(file.path);
    if (!name.contains('.')) return '';
    return name.split('.').last.toLowerCase();
  }

  bool _isTemporary(String name) {
    final lower = name.toLowerCase();
    return lower.startsWith('.') ||
        lower.endsWith('.part') ||
        lower.endsWith('.crdownload') ||
        lower.endsWith('.tmp') ||
        lower.endsWith('.temp') ||
        lower.endsWith('.download');
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }
    try {
      final found = <String, File>{};
      final categoryDir = Directory('${widget.folder}/${widget.category}');
      if (await categoryDir.exists()) {
        await for (final entity
            in categoryDir.list(recursive: true, followLinks: false)) {
          if (entity is File && !_isTemporary(_name(entity.path))) {
            found[entity.path] = entity;
          }
        }
      }
      final root = Directory(widget.folder);
      if (await root.exists()) {
        await for (final entity in root.list(followLinks: false)) {
          if (entity is! File) continue;
          final name = _name(entity.path);
          if (_isTemporary(name)) continue;
          final ext = _extension(entity);
          final matches = widget.category == 'Others'
              ? !widget.knownExtensions.contains(ext)
              : widget.extensions.contains(ext);
          if (matches) {
            found[entity.path] = entity;
          }
        }
      }
      final list = found.values.toList();
      list.sort((a, b) {
        DateTime aTime;
        DateTime bTime;
        try {
          aTime = a.statSync().modified;
        } catch (_) {
          aTime = DateTime.fromMillisecondsSinceEpoch(0);
        }
        try {
          bTime = b.statSync().modified;
        } catch (_) {
          bTime = DateTime.fromMillisecondsSinceEpoch(0);
        }
        return bTime.compareTo(aTime);
      });
      if (!mounted) return;
      setState(() {
        files = list;
        loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        files = [];
        loading = false;
        error =
            'Could not read this folder. Check All files access in Settings.';
      });
    }
  }

  List<File> get _filtered {
    if (query.trim().isEmpty) return files;
    final lower = query.toLowerCase();
    return files
        .where((file) => _name(file.path).toLowerCase().contains(lower))
        .toList();
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year} ${two(date.hour)}:${two(date.minute)}';
  }

  IconData _iconFor(File file) {
    final ext = _extension(file);
    if (['mp3', 'wav', 'm4a', 'flac', 'aac', 'ogg'].contains(ext)) {
      return Icons.music_note;
    }
    if (['mp4', 'mkv', 'mov', 'avi', 'webm'].contains(ext)) {
      return Icons.movie;
    }
    if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'].contains(ext)) {
      return Icons.photo;
    }
    if (['zip', 'rar', '7z', 'tar', 'gz'].contains(ext)) {
      return Icons.archive;
    }
    if (['pdf', 'doc', 'docx', 'txt', 'xls', 'xlsx', 'ppt', 'pptx']
        .contains(ext)) {
      return Icons.description;
    }
    return Icons.insert_drive_file;
  }

  Future<void> _open(File file) async {
    final ok = await NativeBridge.openFile(file.path);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not open ${_name(file.path)}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final visible = _filtered;
    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0F0C29) : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text(widget.category),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(20, 8, 20, 14),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [widget.color, widget.color.withOpacity(0.65)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(widget.icon, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${files.length} files',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        widget.folder,
                        style: const TextStyle(color: Colors.white70),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              onChanged: (value) => setState(() => query = value),
              decoration: InputDecoration(
                hintText: 'Search ${widget.category}',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor:
                    isDark ? Colors.white.withOpacity(0.08) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(error!, textAlign: TextAlign.center),
                        ),
                      )
                    : visible.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    widget.icon,
                                    size: 54,
                                    color: widget.color,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No ${widget.category} files yet',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Sort Downloads or download a new file, then refresh.',
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                            itemCount: visible.length,
                            itemBuilder: (context, index) {
                              final file = visible[index];
                              int size = 0;
                              DateTime modified =
                                  DateTime.fromMillisecondsSinceEpoch(0);
                              try {
                                final stat = file.statSync();
                                size = stat.size;
                                modified = stat.modified;
                              } catch (_) {}
                              final location = file.parent.path == widget.folder
                                  ? 'In Downloads'
                                  : 'Sorted';
                              return Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? Colors.white.withOpacity(0.08)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: ListTile(
                                  leading: Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: widget.color.withOpacity(0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      _iconFor(file),
                                      color: widget.color,
                                    ),
                                  ),
                                  title: Text(
                                    _name(file.path),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${_formatBytes(size)} • ${_formatDate(modified)} • $location',
                                  ),
                                  trailing: const Icon(Icons.open_in_new),
                                  onTap: () => _open(file),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }
}
