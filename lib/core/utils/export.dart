import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/widgets.dart' show Rect, Offset, WidgetsBinding;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../features/notes/data/models/note.dart';
import 'text.dart';

String noteMarkdown(Note n) {
  final tags = n.tags.isEmpty ? '' : '\n\n${n.tags.map((t) => '#$t').join(' ')}';
  return '# ${n.displayTitle}\n\n${n.content.trim()}$tags\n';
}

String noteFileBase(Note n) => slugify(n.displayTitle);

/// iPad needs an anchor for the share popover; use the middle of the screen.
Rect? _shareOrigin() {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isEmpty) return null;
  final v = views.first;
  final size = v.physicalSize / v.devicePixelRatio;
  return Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: 1, height: 1);
}

Future<void> _shareBytes(Uint8List bytes, String name, String mime) async {
  await Share.shareXFiles([XFile.fromData(bytes, name: name, mimeType: mime)],
      subject: name, sharePositionOrigin: _shareOrigin());
}

Future<String> exportMarkdown(Note n) async {
  final name = '${noteFileBase(n)}.md';
  await _shareBytes(Uint8List.fromList(utf8.encode(noteMarkdown(n))), name, 'text/markdown');
  return name;
}

Future<String> exportText(Note n) async {
  final name = '${noteFileBase(n)}.txt';
  final body = '${n.displayTitle}\n\n${mdToPlain(n.content)}\n';
  await _shareBytes(Uint8List.fromList(utf8.encode(body)), name, 'text/plain');
  return name;
}

/// The built-in PDF font only covers Latin-1, so other characters are
/// replaced rather than breaking the export.
String _latin(String s) => s
    .replaceAll('—', '-')
    .replaceAll('–', '-')
    .replaceAll('’', "'")
    .replaceAll('‘', "'")
    .replaceAll('“', '"')
    .replaceAll('”', '"')
    .replaceAll('…', '...')
    .replaceAll('•', '-')
    .replaceAll(RegExp(r'[^\x09\x0A\x0D\x20-\x7E\xA0-\xFF]'), '?');

Future<String> exportPdf(Note n) async {
  final doc = pw.Document(title: n.displayTitle);
  final paras = mdToPlain(n.content).split(RegExp(r'\n{2,}'));
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(48),
    build: (ctx) => [
      pw.Text(_latin(n.displayTitle), style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 6),
      pw.Text(_latin('${n.category} - ${shortDate(n.updatedAt)}'),
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
      pw.SizedBox(height: 18),
      for (final p in paras)
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 10),
          child: pw.Text(_latin(p), style: const pw.TextStyle(fontSize: 12, lineSpacing: 4)),
        ),
    ],
  ));
  final bytes = await doc.save();
  final name = '${noteFileBase(n)}.pdf';
  await _shareBytes(bytes, name, 'application/pdf');
  return name;
}

/// All notes as Markdown files in one .zip.
Future<String> exportAll(List<Note> notes) async {
  final archive = Archive();
  final used = <String>{};
  for (final n in notes) {
    var base = noteFileBase(n);
    var name = '$base.md';
    var i = 2;
    while (used.contains(name)) {
      name = '$base-${i++}.md';
    }
    used.add(name);
    final data = utf8.encode(noteMarkdown(n));
    archive.addFile(ArchiveFile(name, data.length, data));
  }
  final zipped = ZipEncoder().encode(archive);
  const name = 'notesgo-export.zip';
  await _shareBytes(Uint8List.fromList(zipped!), name, 'application/zip');
  return name;
}

Future<void> shareText(String text, {String? subject}) =>
    Share.share(text, subject: subject, sharePositionOrigin: _shareOrigin());
