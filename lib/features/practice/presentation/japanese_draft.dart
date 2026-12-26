import 'package:flutter/material.dart';
import '../domain/kana_input.dart';

class JapaneseDraft extends StatelessWidget {
  const JapaneseDraft({
    super.key,
    required this.controller,
    this.focusNode,
    required this.readOnly,
    required this.onChanged,
    this.inputKey,
  });
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool readOnly;
  final ValueChanged<String> onChanged;
  final Key? inputKey;
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, child) {
          final candidate = readOnly ? null : hiraganaCandidate(value.text);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              child!,
              if (candidate != null)
                TextButton.icon(
                  icon: const Icon(Icons.translate, size: 18),
                  label: Text(
                    candidate,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () {
                    controller.value = TextEditingValue(
                      text: candidate,
                      selection: TextSelection.collapsed(
                        offset: candidate.length,
                      ),
                    );
                    onChanged(candidate);
                  },
                ),
            ],
          );
        },
        child: TextField(
          key: inputKey,
          controller: controller,
          focusNode: focusNode,
          readOnly: readOnly,
          enableSuggestions: false,
          autocorrect: false,
          enableIMEPersonalizedLearning: false,
          minLines: 1,
          maxLines: 3,
          style: Theme.of(context).textTheme.titleLarge,
          decoration: const InputDecoration(hintText: 'Câu tiếng Nhật'),
          onChanged: onChanged,
        ),
      );
}
