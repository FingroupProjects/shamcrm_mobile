import 'package:crm_task_manager/core/festive/festive.dart';
import 'package:flutter/material.dart';

/// [RefreshIndicator] с теми же параметрами. В новогоднем режиме вместо
/// кружка крутится снежинка, иначе — обычный индикатор.
class FestiveRefreshIndicator extends StatefulWidget {
  const FestiveRefreshIndicator({
    super.key,
    required this.child,
    required this.onRefresh,
    this.displacement = 40.0,
    this.edgeOffset = 0.0,
    this.color,
    this.backgroundColor,
    this.notificationPredicate = defaultScrollNotificationPredicate,
    this.semanticsLabel,
    this.semanticsValue,
    this.strokeWidth = RefreshProgressIndicator.defaultStrokeWidth,
    this.triggerMode = RefreshIndicatorTriggerMode.onEdge,
    this.elevation = 2.0,
  });

  final Widget child;
  final RefreshCallback onRefresh;
  final double displacement;
  final double edgeOffset;
  final Color? color;
  final Color? backgroundColor;
  final ScrollNotificationPredicate notificationPredicate;
  final String? semanticsLabel;
  final String? semanticsValue;
  final double strokeWidth;
  final RefreshIndicatorTriggerMode triggerMode;
  final double elevation;

  @override
  State<FestiveRefreshIndicator> createState() =>
      _FestiveRefreshIndicatorState();
}

class _FestiveRefreshIndicatorState extends State<FestiveRefreshIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  RefreshIndicatorStatus? _status;

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  void _onStatus(RefreshIndicatorStatus? status) {
    if (!mounted) return;
    setState(() => _status = status);
    if (status == RefreshIndicatorStatus.drag ||
        status == RefreshIndicatorStatus.armed ||
        status == RefreshIndicatorStatus.snap ||
        status == RefreshIndicatorStatus.refresh) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Festive.enabled) {
      return RefreshIndicator(
        onRefresh: widget.onRefresh,
        displacement: widget.displacement,
        edgeOffset: widget.edgeOffset,
        color: widget.color,
        backgroundColor: widget.backgroundColor,
        notificationPredicate: widget.notificationPredicate,
        semanticsLabel: widget.semanticsLabel,
        semanticsValue: widget.semanticsValue,
        strokeWidth: widget.strokeWidth,
        triggerMode: widget.triggerMode,
        elevation: widget.elevation,
        child: widget.child,
      );
    }

    final status = _status;
    final visible = status == RefreshIndicatorStatus.drag ||
        status == RefreshIndicatorStatus.armed ||
        status == RefreshIndicatorStatus.snap ||
        status == RefreshIndicatorStatus.refresh;
    final emphasized = status != RefreshIndicatorStatus.drag;
    final colors = Theme.of(context).colorScheme;

    return Stack(
      children: [
        RefreshIndicator.noSpinner(
          onRefresh: widget.onRefresh,
          onStatusChange: _onStatus,
          notificationPredicate: widget.notificationPredicate,
          triggerMode: widget.triggerMode,
          semanticsLabel: widget.semanticsLabel,
          semanticsValue: widget.semanticsValue,
          child: widget.child,
        ),
        Positioned(
          top: widget.edgeOffset + 14,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Center(
              child: AnimatedOpacity(
                opacity: visible ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: AnimatedScale(
                  scale: emphasized ? 1 : 0.8,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.backgroundColor ?? colors.surface,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.15),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: RotationTransition(
                      turns: _spin,
                      child: Icon(
                        Icons.ac_unit_rounded,
                        size: 24,
                        color: widget.color ?? const Color(0xFF4F8EF7),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
