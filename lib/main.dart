import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

void main() => runApp(const SmartEditApp());

class SmartEditApp extends StatelessWidget {
  const SmartEditApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Smart Edit Studio', debugShowCheckedModeBanner: false,
    theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6750A4), brightness: Brightness.dark), useMaterial3: true, scaffoldBackgroundColor: const Color(0xFF101018)),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState() => _HomePageState(); }
class _HomePageState extends State<HomePage> {
  File? _imageFile; File? _pdfFile; bool _busy = false; String _status = 'Choose a tool to get started';
  final _picker = ImagePicker();

  Future<Directory> _outputDir() async { final d = await getApplicationDocumentsDirectory(); final out = Directory(p.join(d.path, 'SmartEditExports')); if (!await out.exists()) await out.create(recursive: true); return out; }
  void _message(String s) { if (mounted) setState(() => _status = s); }
  Future<void> _run(Future<void> Function() action) async { if (_busy) return; setState(() { _busy = true; _status = 'Working…'; }); try { await action(); } catch (e) { _message('Could not complete operation: ${e.toString()}'); } finally { if (mounted) setState(() => _busy = false); } }

  Future<void> _pickImage() async { final x = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 100); if (x != null) { setState(() { _imageFile = File(x.path); _status = 'Selected ${p.basename(x.path)}'; }); } }
  Future<void> _pickPdf() async { final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf']); if (r?.files.single.path != null) setState(() { _pdfFile = File(r!.files.single.path!); _status = 'Selected ${p.basename(_pdfFile!.path)}'; }); }
  Future<void> _share(File f) async { await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: 'Created with Smart Edit Studio')); }

  Future<void> _localEnhance({required bool strong}) async {
    final f = _imageFile; if (f == null) { _message('Select a photo first.'); return; }
    await _run(() async {
      final decoded = img.decodeImage(await f.readAsBytes()); if (decoded == null) throw Exception('Unsupported or damaged image file.');
      var result = img.adjustColor(decoded, contrast: strong ? 1.18 : 1.08, saturation: 1.06, brightness: 1.02);
      result = img.convolution(result, filter: [0,-1,0,-1,5,-1,0,-1,0], div: 1, offset: 0);
      final out = File(p.join((await _outputDir()).path, 'enhanced_${const Uuid().v4()}.jpg'));
      await out.writeAsBytes(img.encodeJpg(result, quality: 94), flush: true); _message('Enhanced photo saved.'); await _share(out);
    });
  }
  Future<void> _removeBackground() async {
    final f = _imageFile; if (f == null) { _message('Select a photo first.'); return; }
    await _run(() async {
      final prefs = await SharedPreferences.getInstance(); final key = prefs.getString('removebg_key') ?? '';
      if (key.isEmpty) { _message('Background removal needs a remove.bg API key. Open Settings to add one.'); return; }
      final req = http.MultipartRequest('POST', Uri.parse('https://api.remove.bg/v1.0/removebg'))
        ..headers['X-Api-Key'] = key ..fields['size'] = 'auto' ..files.add(await http.MultipartFile.fromPath('image_file', f.path));
      final streamed = await req.send().timeout(const Duration(seconds: 90)); final res = await http.Response.fromStream(streamed);
      if (res.statusCode != 200) throw Exception('Background service returned ${res.statusCode}: ${res.body}');
      final out = File(p.join((await _outputDir()).path, 'background_removed_${const Uuid().v4()}.png'));
      await out.writeAsBytes(res.bodyBytes, flush: true); _message('Transparent PNG created.'); await _share(out);
    });
  }
  Future<void> _aiEndpoint(String keyName, String prefix) async {
    final f = _imageFile; if (f == null) { _message('Select a photo first.'); return; }
    await _run(() async {
      final prefs = await SharedPreferences.getInstance(); final endpoint = (prefs.getString(keyName) ?? '').trim();
      if (endpoint.isEmpty) { _message('Configure the AI endpoint in Settings first.'); return; }
      final req = http.MultipartRequest('POST', Uri.parse(endpoint))..files.add(await http.MultipartFile.fromPath('file', f.path));
      final token = prefs.getString('ai_token') ?? ''; if (token.isNotEmpty) req.headers['Authorization'] = 'Bearer $token';
      final streamed = await req.send().timeout(const Duration(seconds: 120)); final res = await http.Response.fromStream(streamed);
      if (res.statusCode < 200 || res.statusCode >= 300) throw Exception('AI service returned ${res.statusCode}: ${res.body}');
      if (!res.headers['content-type'].toString().contains('image')) throw Exception('AI endpoint must return image bytes (image/png or image/jpeg).');
      final ext = res.headers['content-type']!.contains('png') ? 'png' : 'jpg';
      final out = File(p.join((await _outputDir()).path, '${prefix}_${const Uuid().v4()}.$ext'));
      await out.writeAsBytes(res.bodyBytes, flush: true); _message('$prefix result saved.'); await _share(out);
    });
  }
  Future<void> _compressImage() async {
    final f = _imageFile; if (f == null) { _message('Select a photo first.'); return; }
    await _run(() async { final out = p.join((await _outputDir()).path, 'compressed_${const Uuid().v4()}.jpg'); final bytes = await FlutterImageCompress.compressWithFile(f.path, quality: 78, format: CompressFormat.jpeg); if (bytes == null) throw Exception('Image compression failed.'); final file = File(out); await file.writeAsBytes(bytes); _message('Compressed image saved.'); await _share(file); });
  }
  Future<void> _imagesToPdf() async {
    final files = await _picker.pickMultiImage(imageQuality: 95); if (files.isEmpty) return;
    await _run(() async { final doc = pw.Document(); for (final x in files) { final bytes = await File(x.path).readAsBytes(); final image = pw.MemoryImage(bytes); doc.addPage(pw.Page(build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)))); } final out = File(p.join((await _outputDir()).path, 'photos_${const Uuid().v4()}.pdf')); await out.writeAsBytes(await doc.save(), flush: true); _message('PDF created from ${files.length} photos.'); await _share(out); });
  }
  Future<void> _viewPdf() async { if (_pdfFile == null) { await _pickPdf(); } if (_pdfFile != null && mounted) { Navigator.push(context, MaterialPageRoute(builder: (_) => PdfViewPage(file: _pdfFile!))); } }
  Future<void> _editPdf(String operation) async {
    if (_pdfFile == null) await _pickPdf(); final source = _pdfFile; if (source == null) return;
    await _run(() async {
      final doc = sf.PdfDocument(inputBytes: await source.readAsBytes());
      if (operation == 'rotate') { for (var i = 0; i < doc.pages.count; i++) { doc.pages[i].rotation = sf.PdfPageRotateAngle.rotateAngle90; } }
      if (operation == 'watermark') { for (var i = 0; i < doc.pages.count; i++) { final page = doc.pages[i]; page.graphics.drawString('Smart Edit Studio', sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 22), brush: sf.PdfSolidBrush(sf.PdfColor(150, 150, 150)), bounds: Rect.fromLTWH(40, 40, page.size.width - 80, 40)); } }
      final bytes = await doc.save(); doc.dispose();
      final out = File(p.join((await _outputDir()).path, '${operation}_${const Uuid().v4()}.pdf'));
      await out.writeAsBytes(bytes, flush: true); _message('Edited PDF saved.'); await _share(out);
    });
  }
  Future<void> _mergePdfs() async {
    final selection = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], allowMultiple: true);
    if (selection == null || selection.files.length < 2) { _message('Choose at least two PDF files to merge.'); return; }
    await _run(() async {
      final output = sf.PdfDocument();
      sf.PdfSection? section;
      for (final item in selection.files) {
        if (item.path == null) continue;
        final input = sf.PdfDocument(inputBytes: await File(item.path!).readAsBytes());
        try {
          for (var index = 0; index < input.pages.count; index++) {
            final template = input.pages[index].createTemplate();
            if (section == null || section.pageSettings.size != template.size) {
              section = output.sections!.add();
              section.pageSettings.size = template.size;
              section.pageSettings.margins.all = 0;
            }
            section.pages.add().graphics.drawPdfTemplate(template, const Offset(0, 0));
          }
        } finally {
          input.dispose();
        }
      }
      final bytes = await output.save(); output.dispose(); final out = File(p.join((await _outputDir()).path, 'merged_${const Uuid().v4()}.pdf'));
      await out.writeAsBytes(bytes, flush: true); _message('PDFs merged successfully.'); await _share(out);
    });
  }
  Future<void> _sharePdf() async { if (_pdfFile == null) await _pickPdf(); if (_pdfFile != null) await _share(_pdfFile!); }
  Future<void> _settings() async { if (!mounted) return; await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())); }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Smart Edit Studio', style: TextStyle(fontWeight: FontWeight.bold)), actions: [IconButton(onPressed: _settings, icon: const Icon(Icons.settings_outlined), tooltip: 'Settings')]),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(18), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), gradient: const LinearGradient(colors: [Color(0xFF55418D), Color(0xFF252044)])), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('CREATE. ENHANCE. EDIT.', style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.bold)), const SizedBox(height: 10), const Text('Your all-in-one\nediting workspace', style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)), const SizedBox(height: 14), Text(_status, style: const TextStyle(color: Colors.white70)), if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator())]),),
      const SizedBox(height: 22), const Text('PHOTO TOOLS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)), const SizedBox(height: 12),
      _tile(Icons.photo_library_outlined, 'Choose a photo', 'Select an image from your device', _pickImage),
      if (_imageFile != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.file(_imageFile!, height: 170, fit: BoxFit.cover))),
      _tile(Icons.layers_clear_outlined, 'Background remover', 'Create a transparent PNG using AI', _removeBackground),
      _tile(Icons.auto_awesome, 'Photo enhancer', 'Improve contrast, colour and sharpness', () => _localEnhance(strong: false)),
      _tile(Icons.blur_on, 'AI blur remover', 'Send your image to a configured deblurring model', () => _aiEndpoint('deblur_endpoint', 'deblurred')),
      _tile(Icons.high_quality_outlined, 'AI photo upscaler', 'Use your configured image enhancement model', () => _aiEndpoint('enhance_endpoint', 'upscaled')),
      _tile(Icons.compress, 'Compress photo', 'Reduce image file size', _compressImage),
      const SizedBox(height: 12), const Text('PDF TOOLS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)), const SizedBox(height: 12),
      _tile(Icons.picture_as_pdf_outlined, 'Open / view PDF', 'Choose a PDF and read it', _viewPdf),
      _tile(Icons.image_outlined, 'Images to PDF', 'Combine multiple photos into one PDF', _imagesToPdf),
      _tile(Icons.merge_type, 'Merge PDFs', 'Combine two or more PDF documents', _mergePdfs),
      _tile(Icons.rotate_right, 'Rotate PDF pages', 'Rotate every page by 90 degrees', () => _editPdf('rotate')),
      _tile(Icons.branding_watermark, 'Add PDF watermark', 'Stamp pages with Smart Edit Studio text', () => _editPdf('watermark')),
      _tile(Icons.ios_share, 'Share selected PDF', 'Send an existing PDF to another app', _sharePdf),
      const SizedBox(height: 16), Text('Files are processed on your device except when you use an online AI service. Keep API keys private.', style: TextStyle(color: Colors.white54, fontSize: 12)),
    ])),
  );
  Widget _tile(IconData icon, String title, String subtitle, VoidCallback action) => Card(color: const Color(0xFF1C1B26), margin: const EdgeInsets.only(bottom: 10), child: ListTile(leading: CircleAvatar(backgroundColor: const Color(0xFF332B50), child: Icon(icon, color: const Color(0xFFD2C4FF))), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right), onTap: _busy ? null : action));
}

class PdfViewPage extends StatelessWidget { final File file; const PdfViewPage({super.key, required this.file}); @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(p.basename(file.path), maxLines: 1, overflow: TextOverflow.ellipsis)), body: PDFView(filePath: file.path, enableSwipe: true, swipeHorizontal: false, autoSpacing: true, pageFling: true, onError: (e) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('PDF error: $e'))))); }

class SettingsPage extends StatefulWidget { const SettingsPage({super.key}); @override State<SettingsPage> createState() => _SettingsPageState(); }
class _SettingsPageState extends State<SettingsPage> {
  final _remove = TextEditingController(); final _token = TextEditingController(); final _enhance = TextEditingController(); final _deblur = TextEditingController(); bool _loaded = false;
  @override void didChangeDependencies() { super.didChangeDependencies(); if (!_loaded) { _loaded = true; SharedPreferences.getInstance().then((p) { if (!mounted) return; setState(() { _remove.text = p.getString('removebg_key') ?? ''; _token.text = p.getString('ai_token') ?? ''; _enhance.text = p.getString('enhance_endpoint') ?? ''; _deblur.text = p.getString('deblur_endpoint') ?? ''; }); }); } }
  Future<void> _save() async { final p = await SharedPreferences.getInstance(); await p.setString('removebg_key', _remove.text.trim()); await p.setString('ai_token', _token.text.trim()); await p.setString('enhance_endpoint', _enhance.text.trim()); await p.setString('deblur_endpoint', _deblur.text.trim()); if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved on this device.'))); Navigator.pop(context); } }
  @override void dispose() { _remove.dispose(); _token.dispose(); _enhance.dispose(); _deblur.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('AI service settings')), body: ListView(padding: const EdgeInsets.all(18), children: [const Text('Background removal', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 6), TextField(controller: _remove, obscureText: true, decoration: const InputDecoration(labelText: 'remove.bg API key', border: OutlineInputBorder())), const SizedBox(height: 18), const Text('AI enhancement / deblur service', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 6), TextField(controller: _enhance, decoration: const InputDecoration(labelText: 'Enhancement endpoint URL', hintText: 'https://your-service/enhance', border: OutlineInputBorder())), const SizedBox(height: 12), TextField(controller: _deblur, decoration: const InputDecoration(labelText: 'Deblur endpoint URL', hintText: 'https://your-service/deblur', border: OutlineInputBorder())), const SizedBox(height: 12), TextField(controller: _token, obscureText: true, decoration: const InputDecoration(labelText: 'Optional Bearer token', border: OutlineInputBorder())), const SizedBox(height: 12), const Text('Custom AI endpoints must accept multipart/form-data with a file field named "file" and return the processed image bytes with an image/png or image/jpeg content type. Never place a private API key in public source code.', style: TextStyle(color: Colors.white70)), const SizedBox(height: 24), FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Save settings'))]));
}
