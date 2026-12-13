import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

void main() => runApp(const OrganizerApp());

class OrganizerApp extends StatelessWidget {
  const OrganizerApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Downloads Organizer',
      theme: ThemeData(
        fontFamily: 'Roboto',
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F0C29),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, brightness: Brightness.dark),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String status = 'Ready to organize ✨';
  int sortedCount = 0;
  bool isSorting = false;
  double progress = 0;
  final List<String> history = [];

  final Map<String, Map<String, dynamic>> categories = {
    'Music': {'icon': Icons.music_note, 'color': Color(0xFFEC4899), 'ext': ['mp3','wav','m4a','flac','aac','ogg']},
    'Videos': {'icon': Icons.movie, 'color': Color(0xFFEF4444), 'ext': ['mp4','mkv','mov','avi','webm']},
    'Pictures': {'icon': Icons.photo, 'color': Color(0xFF22C55E), 'ext': ['jpg','jpeg','png','gif','webp','heic']},
    'Documents': {'icon': Icons.description, 'color': Color(0xFF3B82F6), 'ext': ['pdf','doc','docx','txt','xls','xlsx','ppt','pptx']},
    'Archives': {'icon': Icons.archive, 'color': Color(0xFFF59E0B), 'ext': ['zip','rar','7z','tar','gz']},
  };

  Future<void> pickAndSort() async {
    String? dir = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Pick Downloads folder');
    if (dir == null) return;
    setState(() { isSorting = true; progress = 0; status = 'Sorting...'; });

    final folder = Directory(dir);
    final files = folder.listSync().whereType<File>().toList();
    int done = 0;
    int moved = 0;

    for (final file in files) {
      final name = file.path.split('/').last;
      final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
      String? target;
      categories.forEach((cat, info) {
        if ((info['ext'] as List).contains(ext)) target = cat;
      });
      target ??= 'Others';
      final destDir = Directory('${folder.path}/$target');
      if (!await destDir.exists()) await destDir.create();
      try {
        await file.rename('${destDir.path}/$name');
        moved++;
      } catch (_) {}
      done++;
      setState(() { progress = files.isEmpty ? 1 : done / files.length; });
    }

    setState(() {
      isSorting = false;
      sortedCount += moved;
      status = moved == 0 ? 'Nothing to sort — already clean! 🎉' : 'Sorted $moved files! 🎉';
      history.insert(0, '$moved files sorted from $dir');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF0F0C29), Color(0xFF302B63), Color(0xFF24243E)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.folder_special, size: 32, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Downloads', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
                          Text('ORGANIZER', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, letterSpacing: 4, color: Colors.purpleAccent)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.12), borderRadius: BorderRadius.circular(20)),
                      child: Text('$sortedCount sorted', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)]),
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Colors.purple.withOpacity(0.4), blurRadius: 20, offset: const Offset(0, 10))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Your Downloads are messy?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                      const SizedBox(height: 6),
                      const Text('One tap sorts everything into Music, Videos, Pictures, Documents & Archives.', style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 16),
                      if (isSorting) ...[
                        LinearProgressIndicator(value: progress, backgroundColor: Colors.white24, color: Colors.white, minHeight: 8, borderRadius: BorderRadius.circular(10)),
                        const SizedBox(height: 8),
                        Text('${(progress * 100).toInt()}% — $status', style: const TextStyle(color: Colors.white)),
                      ] else ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: pickAndSort,
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.purple, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                            child: const Text('✨ SORT MY DOWNLOADS', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(child: Text(status, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Categories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.6),
                  itemCount: categories.length,
                  itemBuilder: (context, i) {
                    final name = categories.keys.elementAt(i);
                    final info = categories[name]!;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white.withOpacity(0.1))),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: (info['color'] as Color).withOpacity(0.2), borderRadius: BorderRadius.circular(12)), child: Icon(info['icon'] as IconData, color: info['color'] as Color)),
                          const Spacer(),
                          Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('${(info['ext'] as List).length} file types', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 20),
                const Text('Recent Activity', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 10),
                if (history.isEmpty)
                  Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), borderRadius: BorderRadius.circular(16)), child: const Row(children: [Icon(Icons.history, color: Colors.white54), SizedBox(width: 10), Expanded(child: Text('No sorting yet — tap SORT to start', style: TextStyle(color: Colors.white54)))]))
                else
                  ...history.take(5).map((h) => Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(14)), child: Row(children: [const Icon(Icons.check_circle, color: Colors.greenAccent), const SizedBox(width: 10), Expanded(child: Text(h, style: const TextStyle(color: Colors.white)))]))).toList(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
