import 'dart:convert';
import 'dart:math';
// Pinned Dart 3.9 JS build. No platform plugins or third-party scripts.
// ignore: deprecated_member_use, avoid_web_libraries_in_flutter
import 'dart:html';
import 'package:bunly/features/practice/domain/scene_session.dart';

Element el(String id) => document.getElementById(id)!;
const key = 'bunly.museum.v1';
final storage = window.sessionStorage;
final answer = el('answer') as InputElement;
final code = el('code') as InputElement;
final receive = el('receive') as ButtonElement;
bool hint = false;
bool retried = false;
bool composing = false;
LessonCheckpoint? point;
String nonce() {
  final random = Random.secure();
  return List.generate(
    16,
    (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

// A separate, voluntary exercise after the lesson. Never read the answer.
const samples = {
  'permission': (
    '写真を撮ってもいいですか。',
    'none',
    'Bạn xin phép tự chụp. Người chụp là bạn.',
  ),
  'request': (
    '写真を撮ってください。',
    'wrong_actor',
    'Bạn đang nhờ nhân viên chụp hộ. Đổi ください thành もいいですか để xin phép tự chụp.',
  ),
  'form': ('写真を撮るもいいですか。', 'te_form', 'Đổi 撮る thành 撮って trước もいいですか.'),
};
String? pending;
final buttons = <String, ButtonElement>{};
final sources = <String, String>{};

void selectSample(String id) {
  for (final item in buttons.entries) {
    item.value.attributes['aria-pressed'] = (item.key == id).toString();
  }
  el('explanation').text = samples[id]!.$3;
}

Future<void> explain(String id) async {
  if (point == null || !el('lesson').hidden || pending != null) return;
  if (sources.containsKey(id)) {
    selectSample(id);
    el('source').text = sources[id];
    return;
  }
  final request = nonce();
  pending = request;
  buttons[id]!.attributes['aria-busy'] = 'true';
  el('explanation').text = '';
  el('source').text = 'Đang kiểm tra câu mẫu…';
  var source = 'Không kết nối được · Đối chiếu đáp án mẫu';
  try {
    final r = await HttpRequest.request(
      '/coach',
      method: 'POST',
      requestHeaders: {'Content-Type': 'application/json'},
      sendData: jsonEncode({
        'sceneId': 'museum.permission.v1',
        'turnId': 'photo',
        'sampleId': id,
        'requestId': request,
      }),
    ).timeout(const Duration(seconds: 5));
    final result = jsonDecode(r.responseText!) as Map<String, dynamic>;
    final issue = samples[id]!.$2;
    final accepted =
        result.length == 3 &&
        result['source'] == 'model' &&
        result['issue'] == issue &&
        result['move'] == (issue == 'none' ? 'advance' : 'retry');
    source = accepted
        ? 'Mô hình trên máy tính · Giải thích soạn sẵn'
        : 'Đối chiếu đáp án mẫu';
  } catch (_) {
    // Keep the locally authored comparison if the USB server went away.
  }
  if (pending != request) return;
  pending = null;
  buttons[id]!.attributes.remove('aria-busy');
  sources[id] = source;
  selectSample(id);
  el('source').text = source;
}

void clearComparison() {
  pending = null;
  sources.clear();
  el('compare').attributes.remove('open');
  el('explanation').text = '';
  el('source').text = '';
  for (final b in buttons.values) {
    b.attributes.remove('aria-busy');
    b.attributes['aria-pressed'] = 'false';
  }
}

void render() {
  final done = point != null && storage['$key.done'] == 'yes';
  el('pair').hidden = point != null;
  el('lesson').hidden = point == null || done;
  el('done').hidden = !done;
  el('context').text =
      point?.contextLine ?? 'Bắt đầu bài xin phép chụp ảnh trên điện thoại.';
  el('example').text = hint ? SceneTurn.flash.sample : '';
  el('hint').hidden = hint;
  el('result').text = point?.summary(hint: hint, retried: retried) ?? '';
  el('message').text = '';
  final target = point == null ? code : answer;
  target.attributes.remove('aria-invalid');
  target.parent!.insertBefore(
    el('message'),
    point == null ? receive : el('submit'),
  );
  el('submit').text = retried ? 'Thử lại →' : 'Gửi câu →';
  if (done) {
    el('finish').focus();
  } else if (point != null) {
    answer.focus();
  } else {
    code.focus();
  }
}

// A server response is not proof of delivery. Confirm only after persisting
// the checkpoint in this tab. Reload can retry a lost confirmation.
Future<void> confirm() async {
  final claimId = storage['$key.claim'];
  if (point == null || claimId == null) return;
  try {
    final response = await HttpRequest.request(
      '/confirm',
      method: 'POST',
      requestHeaders: {'Content-Type': 'application/json'},
      sendData: jsonEncode({'claimId': claimId}),
    ).timeout(const Duration(seconds: 4));
    if (storage['$key.claim'] != claimId) return;
    if (response.responseText != 'received') throw const FormatException();
    storage.remove('$key.claim');
    el('receipt').hidden = true;
  } catch (_) {
    if (storage['$key.claim'] != claimId) return;
    el('receipt').text =
        'Chưa báo được cho điện thoại. Tải lại tab để thử xác nhận. Bạn vẫn học tiếp được tại đây.';
    el('receipt').hidden = false;
  }
}

void main() {
  for (final entry in samples.entries) {
    final button = ButtonElement()
      ..type = 'button'
      ..lang = 'ja'
      ..text = entry.value.$1
      ..attributes['aria-pressed'] = 'false'
      ..onClick.listen((_) => explain(entry.key));
    buttons[entry.key] = button;
    el('choices').append(button);
  }
  // Verify storage is available before consuming the one-time ticket.
  try {
    storage['$key.check'] = '1';
    storage.remove('$key.check');
    if (storage.containsKey(key)) {
      point = LessonCheckpoint.parse(
        jsonDecode(storage[key]!) as Map<String, dynamic>,
      );
      hint = storage['$key.hint'] == 'yes';
      retried = storage['$key.retry'] == 'yes';
    }
  } catch (_) {
    receive.disabled = true;
    el('message').text = 'Hãy mở một tab mới có bộ nhớ phiên.';
    return;
  }
  receive.disabled = false;
  render();
  confirm();
  for (final field in [answer, code]) {
    field.onInput.listen((_) {
      el('message').text = '';
      field.attributes.remove('aria-invalid');
    });
  }
  el('pair').onSubmit.listen((event) async {
    event.preventDefault();
    if (receive.disabled || point != null) return;
    receive.disabled = true;
    receive.attributes['aria-busy'] = 'true';
    receive.text = 'Đang nhận bài…';
    el('message').text = '';
    try {
      final claimId = storage['$key.claim'] ?? nonce();
      storage['$key.claim'] = claimId;
      final r = await HttpRequest.request(
        '/claim',
        method: 'POST',
        requestHeaders: {'Content-Type': 'application/json'},
        sendData: jsonEncode({'code': code.value, 'claimId': claimId}),
      ).timeout(const Duration(seconds: 6));
      if (r.responseText == 'expired') {
        el('message').text = 'Mã sai hoặc hết hạn. Hãy kiểm tra điện thoại.';
        return;
      }
      final received = LessonCheckpoint.parse(
        jsonDecode(r.responseText!) as Map<String, dynamic>,
      );
      storage[key] = jsonEncode(received.toJson());
      point = received;
      code.value = '';
      render();
      confirm();
    } catch (e) {
      final status = e is ProgressEvent
          ? (e.target as HttpRequest).status
          : null;
      el('message').text = status == 409
          ? 'Mã đã dùng.'
          : status == 429
          ? 'Hãy thử lại sau một phút.'
          : 'Không nhận được bài. Kiểm tra kết nối.';
    } finally {
      receive.disabled = false;
      receive.attributes.remove('aria-busy');
      receive.text = 'Nhận bài →';
      if (point == null) {
        code.attributes['aria-invalid'] = 'true';
        code.focus();
        code.select();
      }
    }
  });
  answer.addEventListener('compositionstart', (_) => composing = true);
  answer.addEventListener('compositionend', (_) => composing = false);
  el('lesson').onSubmit.listen((event) {
    event.preventDefault();
    if (composing || point == null || el('lesson').hidden) return;
    if ((answer.value ?? '').trim().isEmpty) {
      el('message').text = 'Hãy nhập câu tiếng Nhật trước khi gửi.';
      answer.focus();
      return;
    }
    final verdict = SceneTurn.flash.judge(answer.value ?? '');
    if (verdict == SceneIssue.none) {
      storage['$key.done'] = 'yes';
      answer.value = '';
      render();
    } else {
      retried = true;
      storage['$key.retry'] = 'yes';
      el('message').text = verdict.advice;
      el('submit').text = 'Thử lại →';
      if (verdict != SceneIssue.uncertain) {
        answer.attributes['aria-invalid'] = 'true';
      }
      answer.focus();
    }
  });
  el('hint').onClick.listen((_) {
    hint = true;
    storage['$key.hint'] = 'yes';
    render();
  });
  el('finish').onClick.listen((_) {
    clearComparison();
    el('receipt').hidden = true;
    for (final suffix in ['', '.done', '.hint', '.retry', '.claim']) {
      storage.remove('$key$suffix');
    }
    point = null;
    answer.value = '';
    hint = false;
    retried = false;
    render();
  });
}
