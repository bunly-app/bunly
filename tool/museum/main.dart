import 'dart:convert';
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

void main() {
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
      final r = await HttpRequest.request(
        '/claim',
        method: 'POST',
        requestHeaders: {'Content-Type': 'application/json'},
        sendData: jsonEncode({'code': code.value}),
      );
      if (r.responseText == 'expired') {
        el('message').text = 'Mã sai hoặc hết hạn. Hãy kiểm tra điện thoại.';
        return;
      }
      point = LessonCheckpoint.parse(
        jsonDecode(r.responseText!) as Map<String, dynamic>,
      );
      storage[key] = jsonEncode(point!.toJson());
      code.value = '';
      render();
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
    for (final suffix in ['', '.done', '.hint', '.retry']) {
      storage.remove('$key$suffix');
    }
    point = null;
    answer.value = '';
    hint = false;
    retried = false;
    render();
  });
}
