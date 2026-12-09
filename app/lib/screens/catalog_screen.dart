import 'package:material_ui/material_ui.dart';

import '../app_scope.dart';
import '../models/lorcana_card.dart';
import '../widgets/card_grid_tile.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key});

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  List<LorcanaSet> _sets = [];
  String? _setCode;
  String _query = '';
  Future<List<LorcanaCard>>? _cards;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sets.isEmpty && _error == null) _loadSets();
  }

  Future<void> _loadSets() async {
    try {
      final sets = await AppScope.of(context).api.sets();
      if (!mounted) return;
      setState(() {
        _sets = sets;
        _setCode = sets.isEmpty ? null : sets.first.code;
        _reload();
      });
    } catch (e) {
      setState(() => _error = 'Impossible de charger les sets : $e');
    }
  }

  void _reload() {
    final api = AppScope.of(context).api;
    _cards = _query.isNotEmpty
        ? api.search(_query)
        : (_setCode == null ? Future.value(const []) : api.cardsOfSet(_setCode!));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catalogue')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(spacing: 12, runSpacing: 8, children: [
            SizedBox(
              width: 320,
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Rechercher une carte (ex. Elsa)',
                ),
                onSubmitted: (v) => setState(() {
                  _query = v;
                  _reload();
                }),
              ),
            ),
            if (_sets.isNotEmpty)
              DropdownButton<String>(
                value: _setCode,
                items: [
                  for (final s in _sets)
                    DropdownMenuItem(value: s.code, child: Text(s.name)),
                ],
                onChanged: (code) => setState(() {
                  _setCode = code;
                  _query = '';
                  _reload();
                }),
              ),
          ]),
        ),
        Expanded(
          child: _error != null
              ? Center(child: Text(_error!))
              : FutureBuilder<List<LorcanaCard>>(
                  future: _cards,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return Center(child: Text('Erreur : ${snap.error}'));
                    }
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final cards = snap.data!;
                    if (cards.isEmpty) {
                      return const Center(child: Text('Aucune carte'));
                    }
                    return GridView.builder(
                      padding: const EdgeInsets.all(16),
                      gridDelegate: cardGridDelegate(),
                      itemCount: cards.length,
                      itemBuilder: (_, i) => CardGridTile(card: cards[i]),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
