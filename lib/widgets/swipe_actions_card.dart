import 'package:material_ui/material_ui.dart';

class SwipeAction {
  const SwipeAction({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onPressed;
}

class SwipeActionsCard extends StatefulWidget {
  const SwipeActionsCard({
    required this.actions,
    required this.child,
    this.onCardTap,
    this.margin = const EdgeInsets.only(bottom: 10),
    super.key,
  });

  final List<SwipeAction> actions;
  final VoidCallback? onCardTap;
  final Widget child;
  final EdgeInsetsGeometry margin;

  @override
  State<SwipeActionsCard> createState() => _SwipeActionsCardState();
}

class _SwipeActionsCardState extends State<SwipeActionsCard> {
  static const _actionWidth = 72.0;
  double _dragOffset = 0;
  bool _actionsOpen = false;
  bool _dragging = false;

  double get _actionPaneWidth => _actionWidth * widget.actions.length;

  void _onDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragging = true;
      _dragOffset = (_dragOffset + details.delta.dx)
          .clamp(-_actionPaneWidth, 0)
          .toDouble();
    });
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final shouldOpen =
        velocity < -450 ||
        (velocity.abs() <= 450 && _dragOffset <= -_actionPaneWidth / 2);
    setState(() {
      _dragging = false;
      _actionsOpen = shouldOpen;
      _dragOffset = shouldOpen ? -_actionPaneWidth : 0;
    });
  }

  void _closeActions() {
    setState(() {
      _actionsOpen = false;
      _dragOffset = 0;
    });
  }

  void _handleTap() {
    if (_actionsOpen) {
      _closeActions();
    } else {
      widget.onCardTap?.call();
    }
  }

  void _runAction(VoidCallback action) {
    _closeActions();
    action();
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: widget.margin,
    child: GestureDetector(
      onTap: _handleTap,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                excluding: !_actionsOpen,
                child: IgnorePointer(
                  ignoring: !_actionsOpen,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      for (final action in widget.actions)
                        SizedBox(
                          width: _actionWidth,
                          height: double.infinity,
                          child: Material(
                            color: action.backgroundColor,
                            child: InkWell(
                              onTap: () => _runAction(action.onPressed),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    action.icon,
                                    size: 20,
                                    color: action.foregroundColor,
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    action.label,
                                    style: TextStyle(
                                      color: action.foregroundColor,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: _dragOffset),
              duration: _dragging
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, offset, child) =>
                  Transform.translate(offset: Offset(offset, 0), child: child),
              child: widget.child,
            ),
          ],
        ),
      ),
    ),
  );
}
