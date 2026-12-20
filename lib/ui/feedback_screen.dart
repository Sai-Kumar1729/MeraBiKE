import 'package:material_ui/material_ui.dart';

import '../app/app_state.dart';
import '../data/community.dart';
import 'components.dart';
import 'theme/app_theme.dart';
import 'theme/tokens.dart';

/// Settings → Send feedback (owner, v4.1.4: "in-app feedback"). One box;
/// it goes to the MeraBiKE team with the rider's name, bike and the app
/// version. Offered only in builds with a cloud.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _form = GlobalKey<FormState>();
  final _text = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    final state = AppScope.read(context);
    try {
      await state.sendFeedback(_text.text);
      state.track('feedback_sent');
      if (!mounted) return;
      tell(
        context,
        'Thank you! Your feedback is on its way.',
        icon: Icons.favorite_rounded,
      );
      Navigator.pop(context);
    } on CommunityException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Send feedback')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(Space.screen),
          children: [
            Text(
              'What do you like? What would make MeraBiKE better? Something '
              'not working?',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: Space.lg),
            TextFormField(
              controller: _text,
              minLines: 5,
              maxLines: 10,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Your feedback',
                alignLabelWithHint: true,
              ),
              validator: (text) =>
                  (text ?? '').trim().isEmpty ? 'Write a few words' : null,
            ),
            if (_error case final error?) ...[
              const SizedBox(height: Space.md),
              AttentionRow(
                icon: Icons.cloud_off_rounded,
                tone: Tone.caution,
                title: 'Not sent',
                subtitle: error,
              ),
            ],
            const SizedBox(height: Space.lg),
            BrandButton(label: 'Send', busy: _sending, onPressed: _send),
            const SizedBox(height: Space.md),
            Text(
              'Sent with your name, your bike and the app version, so we can '
              'look into it.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Brand.of(context).muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
