import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/coach.dart';
import '../models/lorcana_card.dart';
import '../services/coach_service.dart';

/// Parcours de leçons pour apprendre à jouer un deck, avec quiz et progression.
class LessonsScreen extends StatefulWidget {
  const LessonsScreen({super.key, required this.deckId});
  final String deckId;

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  Set<int> _done = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  Future<void> _load() async {
    final done = await AppScope.of(context).coach.progress.lessonsDone(widget.deckId);
    if (mounted) setState(() => _done = done);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final deck = scope.decks.byId(widget.deckId);
    final theme = Theme.of(context);
    if (deck == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Deck introuvable')));
    }
    final topics = lessonTopics(scope.coach.meta);
    final doneCount = [for (var i = 0; i < topics.length; i++) i].where(_done.contains).length;
    final nextIndex = [for (var i = 0; i < topics.length; i++) i].where((i) => !_done.contains(i)).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text('Leçons · ${deck.name}', overflow: TextOverflow.ellipsis)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Text(
                'Un parcours pas à pas pour maîtriser ton deck : chaque leçon utilise tes cartes '
                'et se termine par un petit quiz.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              Text('$doneCount leçon${doneCount > 1 ? 's' : ''} terminée${doneCount > 1 ? 's' : ''} sur ${topics.length}',
                  style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: topics.isEmpty ? 0 : doneCount / topics.length, minHeight: 8,
                  borderRadius: BorderRadius.circular(4)),
              const SizedBox(height: 12),
              for (final (i, topic) in topics.indexed)
                Card(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: _done.contains(i)
                          ? Colors.green.withValues(alpha: 0.2)
                          : i == nextIndex
                              ? theme.colorScheme.primaryContainer
                              : null,
                      child: _done.contains(i) ? const Icon(Icons.check, color: Colors.green) : Text('${i + 1}'),
                    ),
                    title: Text(topic),
                    subtitle: i == nextIndex ? const Text('Prochaine leçon') : null,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => LessonView(
                            deckId: widget.deckId,
                            index: i,
                            topic: topic,
                            doneTopics: [for (final d in _done) if (d < topics.length) topics[d]],
                          ),
                        ),
                      );
                      await _load();
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Une leçon : texte puis quiz. Elle est gardée sur l'appareil une fois générée.
class LessonView extends StatefulWidget {
  const LessonView({super.key, required this.deckId, required this.index, required this.topic, this.doneTopics = const []});
  final String deckId;
  final int index;
  final String topic;
  final List<String> doneTopics;

  @override
  State<LessonView> createState() => _LessonViewState();
}

class _LessonViewState extends State<LessonView> {
  Lesson? _lesson;
  final _answers = <int, int>{};
  bool _busy = false;
  bool _done = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lesson == null && !_busy && _error == null) _load();
  }

  Future<void> _load({bool regenerate = false}) async {
    final scope = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final progress = scope.coach.progress;
      _done = (await progress.lessonsDone(widget.deckId)).contains(widget.index);
      final cached = regenerate ? null : await progress.cachedLesson(widget.deckId, widget.index);
      if (cached != null) {
        if (mounted) setState(() => _lesson = Lesson.fromJson(cached));
        return;
      }
      final account = scope.account;
      final deck = scope.decks.byId(widget.deckId);
      if (account.client == null || !account.signedIn) {
        throw CoachException('Connecte-toi (onglet Compte) pour utiliser le coach.');
      }
      if (deck == null) throw CoachException('Deck introuvable.');
      final all = await scope.api.allCards();
      final answer = await scope.coach.call(
        client: account.client!,
        mode: 'lesson',
        deck: deck,
        byId: <String, LorcanaCard>{for (final c in all) c.id: c},
        extra: {
          'lesson': {'index': widget.index, 'topic': widget.topic, 'done': widget.doneTopics},
        },
      );
      await progress.cacheLesson(widget.deckId, widget.index, answer);
      if (mounted) {
        setState(() {
          _lesson = Lesson.fromJson(answer);
          _answers.clear();
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finish() async {
    await AppScope.of(context).coach.progress.markLessonDone(widget.deckId, widget.index);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lesson = _lesson;
    final allAnswered = lesson != null && _answers.length == lesson.quiz.length;
    final correct = lesson == null
        ? 0
        : [for (final (i, q) in lesson.quiz.indexed) _answers[i] == q.answer].where((ok) => ok).length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Leçon ${widget.index + 1}'),
        actions: [
          if (lesson != null)
            IconButton(
              tooltip: 'Générer une nouvelle version',
              icon: const Icon(Icons.refresh),
              onPressed: _busy ? null : () => _load(regenerate: true),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: _busy
              ? const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 12),
                    Text('Le coach prépare ta leçon…'),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (_error != null) ...[
                      Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                      const SizedBox(height: 8),
                      FilledButton(onPressed: _load, child: const Text('Réessayer')),
                    ],
                    if (lesson != null) ...[
                      Text(lesson.title, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      if (lesson.intro.isNotEmpty) Text(lesson.intro, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 12),
                      for (final s in lesson.sections) ...[
                        Text(s.title, style: theme.textTheme.titleMedium),
                        const SizedBox(height: 4),
                        for (final item in s.items)
                          Padding(padding: const EdgeInsets.only(left: 8, top: 3), child: Text('• $item')),
                        const SizedBox(height: 12),
                      ],
                      if (lesson.quiz.isNotEmpty) ...[
                        const Divider(),
                        Text('Quiz', style: theme.textTheme.titleLarge),
                        const SizedBox(height: 8),
                        for (final (qi, q) in lesson.quiz.indexed) _QuizCard(
                          number: qi + 1,
                          question: q,
                          picked: _answers[qi],
                          onPick: (a) => setState(() => _answers[qi] = a),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (allAnswered && lesson.quiz.isNotEmpty)
                        Text('Score : $correct/${lesson.quiz.length}',
                            style: theme.textTheme.titleMedium?.copyWith(
                                color: correct == lesson.quiz.length ? Colors.green : theme.colorScheme.primary)),
                      if (lesson.next.isNotEmpty && allAnswered) ...[
                        const SizedBox(height: 8),
                        Text('Pour aller plus loin : ${lesson.next}'),
                      ],
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: allAnswered || lesson.quiz.isEmpty ? _finish : null,
                        icon: const Icon(Icons.check),
                        label: Text(_done
                            ? 'Leçon déjà terminée'
                            : allAnswered || lesson.quiz.isEmpty
                                ? 'Terminer la leçon'
                                : 'Réponds au quiz pour terminer'),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({required this.number, required this.question, required this.picked, required this.onPick});
  final int number;
  final QuizQuestion question;
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('$number. ${question.question}', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final (i, option) in question.options.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                picked == null
                    ? Icons.radio_button_unchecked
                    : i == question.answer
                        ? Icons.check_circle
                        : i == picked
                            ? Icons.cancel
                            : Icons.radio_button_unchecked,
                color: picked == null
                    ? null
                    : i == question.answer
                        ? Colors.green
                        : i == picked
                            ? theme.colorScheme.error
                            : null,
              ),
              title: Text(option),
              onTap: picked == null ? () => onPick(i) : null,
            ),
          if (picked != null && question.explanation.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(question.explanation, style: theme.textTheme.bodySmall),
            ),
        ]),
      ),
    );
  }
}
