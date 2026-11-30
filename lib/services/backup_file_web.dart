import 'dart:async';
import 'dart:html' as html;

Future<void> downloadBackup(String text) async {
  final blob = html.Blob([text], 'application/json;charset=utf-8');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final a = html.AnchorElement(href: url)
    ..download =
        'body-check-${DateTime.now().toIso8601String().substring(0, 10)}.json';
  html.document.body!.append(a);
  a.click();
  a.remove();
  Timer(const Duration(seconds: 30), () => html.Url.revokeObjectUrl(url));
}

Future<String?> pickBackup() async {
  final input = html.FileUploadInputElement()
    ..accept = '.json,application/json';
  final result = Completer<String?>();
  input.onChange.first.then((_) async {
    final files = input.files;
    if (files == null || files.isEmpty) {
      result.complete(null);
      return;
    }
    if (files.first.size > 20 * 1024 * 1024) {
      result.completeError(const FormatException('백업 파일은 20MB 이하여야 합니다.'));
      return;
    }
    final reader = html.FileReader();
    reader.onLoad.first.then((_) => result.complete(reader.result as String));
    reader.onError.first.then(
        (_) => result.completeError(const FormatException('파일을 읽지 못했습니다.')));
    reader.readAsText(files.first);
  });
  input.on['cancel'].first.then((_) {
    if (!result.isCompleted) result.complete(null);
  });
  input.click();
  return result.future;
}
