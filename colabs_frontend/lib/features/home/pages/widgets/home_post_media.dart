import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';

class HomePostMedia extends StatefulWidget {
  final List<String> media;
  final double height;

  const HomePostMedia({
    super.key,
    required this.media,
    this.height = 220,
  });

  @override
  State<HomePostMedia> createState() => _HomePostMediaState();
}

class _HomePostMediaState extends State<HomePostMedia> {
  late final PageController _controller;
  int _current = 0;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.media.isEmpty) return const SizedBox.shrink();

    if (widget.media.length == 1) {
      return SizedBox(
        height: widget.height,
        width: double.infinity,
        child: _image(context, widget.media.first),
      );
    }

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.media.length,
            onPageChanged: (index) => setState(() => _current = index),
            itemBuilder: (context, index) => _image(context, widget.media[index]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.media.length, (index) {
                final active = index == _current;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 8 : 6,
                  height: active ? 8 : 6,
                  decoration: BoxDecoration(
                    color: active
                        ? context.colors.white
                        : context.colors.white.withOpacity(0.55),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.25),
                        blurRadius: 2,
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _image(BuildContext context, String url) {
    return Image.network(
      url,
      width: double.infinity,
      height: widget.height,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Container(
        width: double.infinity,
        height: widget.height,
        color: context.colors.background,
        alignment: Alignment.center,
        child: Icon(
          Icons.image_not_supported_outlined,
          color: context.colors.textSecondary,
          size: 48,
        ),
      ),
    );
  }
}
