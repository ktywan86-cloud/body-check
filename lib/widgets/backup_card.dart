import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/health_provider.dart';
import '../services/backup_file.dart';
import '../services/record_backup.dart';

class BackupCard extends StatefulWidget {
  const BackupCard({super.key});

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('처리하지 못했습니다. 바디체크 백업 JSON 파일과 저장 공간을 확인하세요.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import(String text) async {
    final backup = RecordBackup.decode(text);
    if (!mounted) return;
    final provider = context.read<HealthProvider>();
    final existing = provider.records.map((record) => record.id).toSet();
    final count =
        backup.records.where((record) => !existing.contains(record.id)).length;
    final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('기록 가져오기'),
                content: Text(
                    '현재 프로필에 $count건을 추가합니다.\n중복 ${backup.records.length - count}건은 건너뛰며 기존 기록을 덮어쓰지 않습니다.\n비어 있는 키·목표 설정만 가져옵니다.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('취소')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('가져오기'))
                ]));
    if (accepted != true || !mounted) return;
    final added = await provider.importBackup(backup);
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$added건을 가져왔습니다. 기존 앱의 원본 기록은 유지됩니다.')));
  }

  Future<void> _paste() async {
    final controller = TextEditingController();
    try {
      final text = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('백업 JSON 붙여넣기'),
                  content: SizedBox(
                      width: 440,
                      child: TextField(
                          controller: controller,
                          maxLines: 8,
                          maxLength: 20 * 1024 * 1024,
                          decoration: const InputDecoration(
                              hintText: '이전 앱에서 복사한 JSON'))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('취소')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, controller.text),
                        child: const Text('확인'))
                  ]));
      if (text != null && text.trim().isNotEmpty) await _import(text);
    } finally {
      controller.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('기록 백업 · 코르테스로 이전',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              const Text(
                  '이전 주소의 바디체크에서 내보낸 뒤 코르테스 안의 바디체크에서 가져오세요. 현재 프로필의 기록·사진·키·목표만 포함하며 비밀번호는 포함하지 않습니다. 기록은 이 브라우저에 저장됩니다.'),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (kIsWeb)
                  OutlinedButton.icon(
                      icon: const Icon(Icons.download),
                      label: const Text('파일 내보내기'),
                      onPressed: _busy
                          ? null
                          : () => _run(() => downloadBackup(
                              context.read<HealthProvider>().exportBackup()))),
                OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('JSON 복사'),
                    onPressed: _busy
                        ? null
                        : () => _run(() async {
                              await Clipboard.setData(ClipboardData(
                                  text: context
                                      .read<HealthProvider>()
                                      .exportBackup()));
                              if (mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                        content: Text('백업 JSON을 복사했습니다.')));
                            })),
                if (kIsWeb)
                  OutlinedButton.icon(
                      icon: const Icon(Icons.upload_file),
                      label: const Text('파일 가져오기'),
                      onPressed: _busy
                          ? null
                          : () => _run(() async {
                                final text = await pickBackup();
                                if (text != null) await _import(text);
                              })),
                OutlinedButton(
                    onPressed: _busy ? null : () => _run(_paste),
                    child: const Text('JSON 붙여넣기')),
              ]),
              if (_busy)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator()),
            ])));
  }
}
