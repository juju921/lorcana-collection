import 'package:material_ui/material_ui.dart';

/// Reflet holographique animé posé sur une carte, pour la version foil.
class FoilShimmer extends StatefulWidget {
  const FoilShimmer({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<FoilShimmer> createState() => _FoilShimmerState();
}

class _FoilShimmerState extends State<FoilShimmer>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(FoilShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final t = _controller.value * 2 - 0.5; // -0.5 → 1.5
                return ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment(-1 + t * 2, -1),
                        end: Alignment(1 + t * 2, 1),
                        colors: const [
                          Color(0x00FFFFFF),
                          Color(0x55FF6EC7),
                          Color(0x5566E0FF),
                          Color(0x55FFF27A),
                          Color(0x558CFF9E),
                          Color(0x00FFFFFF),
                        ],
                        stops: const [0.0, 0.2, 0.4, 0.6, 0.8, 1.0],
                        tileMode: TileMode.mirror,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Texte aux couleurs de l'arc-en-ciel, pour marquer les prix foil.
class FoilText extends StatelessWidget {
  const FoilText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  static const gradient = LinearGradient(
    colors: [
      Color(0xFFFF8FD1),
      Color(0xFF7FDBFF),
      Color(0xFFFFE57F),
      Color(0xFF9DFFB0),
    ],
  );

  @override
  Widget build(BuildContext context) => ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) => gradient.createShader(r),
    child: Text(text, style: style),
  );
}
