import 'package:material_ui/material_ui.dart';

class CardImage extends StatelessWidget {
  const CardImage({super.key, required this.url, this.radius = 8});

  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.style_outlined)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 734 / 1024,
        child: url == null
            ? placeholder
            : Image.network(url!,
                fit: BoxFit.cover,
                // Sur le web, affiche l'image même si son serveur n'envoie pas
                // d'en-têtes CORS.
                webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
                errorBuilder: (_, _, _) => placeholder),
      ),
    );
  }
}
