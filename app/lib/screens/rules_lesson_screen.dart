import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/rules_lessons.dart';
import 'offline_coach_screen.dart' show rulesDoneKey;

/// Une leçon des règles, suivie de son quiz. La leçon est marquée terminée
/// quand toutes les réponses du quiz sont justes.
class RulesLessonScreen extends StatefulWidget {
  const RulesLessonScreen({super.key, required this.index});
  final int index;

  @override
  State<RulesLessonScreen> createState() => _RulesLessonScreenState();
}

class _RulesLessonScreenState extends State<RulesLessonScreen> {
  final Map<int, int> _answers = {};

  RulesLesson get _lesson => rulesLessons[widget.index];

  bool get _allRight =>
      _answers.length == _lesson.quiz.length &&
      _answers.entries.every((e) => _lesson.quiz[e.key].correct == e.value);

  Future<void> _answer(int q, int a) async {
    setState(() => _answers[q] = a);
    if (_allRight) {
      final p = await SharedPreferences.getInstance();
      final done = {...?p.getStringList(rulesDoneKey), '${widget.index}'};
      await p.setStringList(rulesDoneKey, done.toList());
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = _lesson;
    final hasNext = widget.index + 1 < rulesLessons.length;
    return Scaffold(
      appBar: AppBar(title: Text('Leçon ${widget.index + 1} · ${lesson.title}', overflow: TextOverflow.ellipsis)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              Text(lesson.summary, style: theme.textTheme.titleMedium),
              for (final (title, paragraphs) in lesson.sections) ...[
                const SizedBox(height: 16),
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final p in paragraphs)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('•  '),
                      Expanded(child: Text(p)),
                    ]),
                  ),
              ],
              const SizedBox(height: 20),
              const Divider(),
              Text('Quiz', style: theme.textTheme.titleMedium),
              for (final (qi, q) in lesson.quiz.indexed)
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(q.question, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 6),
                      for (final (ai, a) in q.answers.indexed)
                        _AnswerTile(
                          text: a,
                          state: _answers[qi] == null
                              ? null
                              : ai == q.correct
                                  ? true
                                  : _answers[qi] == ai
                                      ? false
                                      : null,
                          onTap: () => _answer(qi, ai),
                        ),
                      if (_answers[qi] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${_answers[qi] == q.correct ? 'Bonne réponse ! ' : 'Pas tout à fait. '}${q.explanation}',
                            style: TextStyle(color: _answers[qi] == q.correct ? Colors.green : Colors.orange),
                          ),
                        ),
                    ]),
                  ),
                ),
              if (_allRight) ...[
                const SizedBox(height: 12),
                Row(children: [
                  const Icon(Icons.emoji_events, color: Colors.green),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Leçon terminée, bravo !')),
                  if (hasNext)
                    FilledButton(
                      onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(
                        builder: (_) => RulesLessonScreen(index: widget.index + 1),
                      )),
                      child: const Text('Leçon suivante'),
                    ),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({required this.text, required this.state, required this.onTap});
  final String text;

  /// true : bonne réponse révélée, false : mauvaise réponse choisie.
  final bool? state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: Icon(
          state == true
              ? Icons.check_circle
              : state == false
                  ? Icons.cancel
                  : Icons.radio_button_unchecked,
          color: state == true
              ? Colors.green
              : state == false
                  ? Colors.red
                  : null,
        ),
        title: Text(text),
        onTap: onTap,
      );
}
