import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

double goalGaugeSweepAngle(num percent) {
  final clamped = percent.clamp(0, 100).toDouble();
  return math.pi * clamped / 100;
}

class GoalGauge extends StatefulWidget {
  final int percent;

  const GoalGauge({super.key, required this.percent});

  @override
  State<GoalGauge> createState() => _GoalGaugeState();
}

class _GoalGaugeState extends State<GoalGauge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant GoalGauge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.percent != widget.percent) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 120,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, _) {
          final animatedPercent = _animation.value * widget.percent;
          final percent = animatedPercent.round();
              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _GoalGaugePainter(
                        percent: animatedPercent,
                        trackColor: context.colors.quotePanelBorder,
                        progressColor: AppChartColors.gaugeProgress,
                      ),
                    ),
                  ),
              Positioned(
                bottom: AppSizes.paddingS,
                child: Text(
                  '$percent%',
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GoalGaugePainter extends CustomPainter {
  final double percent;
  final Color trackColor;
  final Color progressColor;

  const _GoalGaugePainter({
    required this.percent,
    required this.trackColor,
    required this.progressColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = math.min(size.width, size.height) * 0.12;
    final radius = math.min(size.width / 2, size.height) - strokeWidth / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height),
      radius: radius,
    );

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = trackColor;

    final progressPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = progressColor;

    canvas.drawArc(rect, math.pi, math.pi, false, trackPaint);
    final sweepAngle = goalGaugeSweepAngle(percent);
    if (sweepAngle > 0) {
      canvas.drawArc(rect, math.pi, sweepAngle, false, progressPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _GoalGaugePainter oldDelegate) =>
      oldDelegate.percent != percent ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}
