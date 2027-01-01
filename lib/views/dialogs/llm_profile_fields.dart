import 'package:material_ui/material_ui.dart';

import '../../models/llm_models.dart';
import '../../theme/app_theme.dart';

String llmKindLabel(LlmApiKind kind) => switch (kind) {
  LlmApiKind.anthropic => 'Messages (Anthropic)',
  LlmApiKind.openaiCompat => 'Chat Completions',
  LlmApiKind.responses => 'Responses',
  LlmApiKind.gemini => 'Gemini',
};

class LlmBadge extends StatelessWidget {
  const LlmBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: AppText.micro, color: scheme.primary),
      ),
    );
  }
}

class LlmTextField extends StatelessWidget {
  const LlmTextField({
    super.key,
    required this.label,
    required this.controller,
    required this.onChanged,
    this.mono = false,
    this.obscure = false,
    this.keyboardType,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool mono;
  final bool obscure;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final semantic = context.semantic;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: AppText.secondary, color: semantic.muted),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          onChanged: onChanged,
          style: mono
              ? monoStyle(context, size: AppText.secondary)
              : const TextStyle(fontSize: AppText.base),
        ),
      ],
    );
  }
}
