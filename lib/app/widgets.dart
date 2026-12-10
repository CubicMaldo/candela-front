import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import '../theme.dart';
import '../models.dart';

class CandelaLoader extends StatelessWidget {
  const CandelaLoader({super.key, this.size, this.color, this.strokeWidth = 2});

  const CandelaLoader.centered({super.key})
    : size = null,
      color = null,
      strokeWidth = 2;

  final double? size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final indicator = CircularProgressIndicator(
      color: color ?? context.palette.t2,
      strokeWidth: strokeWidth,
    );
    final sized = size == null
        ? indicator
        : SizedBox(width: size, height: size, child: indicator);
    return Center(
      child: Padding(padding: const EdgeInsets.all(40), child: sized),
    );
  }
}

class Skeleton extends StatefulWidget {
  final Widget child;
  const Skeleton({required this.child, super.key});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(
        begin: 0.45,
        end: 0.9,
      ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut)),
      child: widget.child,
    );
  }
}

class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;
  final bool circle;
  const SkeletonBox({
    this.width,
    this.height = 14,
    this.radius = radiusSmall,
    this.circle = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: circle ? height : width,
      height: height,
      decoration: BoxDecoration(
        color: context.palette.s2,
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

class ListSkeleton extends StatelessWidget {
  final int items;
  const ListSkeleton({this.items = 5, super.key});

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          spacingScreen,
          16,
          spacingScreen,
          16,
        ),
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items,
        separatorBuilder: (_, _) => const Hairline(),
        itemBuilder: (_, _) => const Padding(
          padding: EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              SkeletonBox(height: 32, circle: true),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 140),
                    SizedBox(height: 8),
                    SkeletonBox(width: 90, height: 11),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeleton(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: List.generate(
          3,
          (_) => const Padding(
            padding: EdgeInsets.only(bottom: 2),
            child: AspectRatio(
              aspectRatio: 1 / 1.2,
              child: SkeletonBox(
                height: double.infinity,
                radius: 0,
                width: double.infinity,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La mecha: a ring that burns down. [left] is the remaining fraction (0–1);
/// the lit arc starts at 12 o'clock and runs clockwise, the spent part stays
/// as a faint track.
class Mecha extends StatelessWidget {
  final double left;
  final double size;
  final double strokeWidth;
  final Color? color;
  final bool track;
  final bool core;

  const Mecha({
    required this.left,
    this.size = 16,
    this.strokeWidth = 1.5,
    this.color,
    this.track = true,
    this.core = false,
    super.key,
  });

  /// Fraction of [total] still left in [remaining], for countdowns.
  static double fraction(Duration remaining, Duration total) =>
      total.inSeconds <= 0
      ? 0
      : (remaining.inSeconds / total.inSeconds).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MechaPainter(
          left: left.clamp(0.001, 0.999),
          color: color ?? p.ink,
          track: track ? p.line2 : null,
          strokeWidth: strokeWidth,
          core: core,
        ),
      ),
    );
  }
}

class _MechaPainter extends CustomPainter {
  final double left;
  final Color color;
  final Color? track;
  final double strokeWidth;
  final bool core;

  const _MechaPainter({
    required this.left,
    required this.color,
    required this.track,
    required this.strokeWidth,
    required this.core,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - strokeWidth / 2;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    if (track != null) canvas.drawCircle(c, r, stroke..color = track!);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * left,
      false,
      stroke
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
    if (core) canvas.drawCircle(c, size.width * .17, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_MechaPainter old) =>
      old.left != left ||
      old.color != color ||
      old.track != track ||
      old.strokeWidth != strokeWidth ||
      old.core != core;
}

/// The Candela symbol: a C of wick, open to the right, with the live ember on
/// its upper tip.
class BrandMark extends StatelessWidget {
  final double size;
  final Color? color;
  final Color? point;
  const BrandMark({this.size = 24, this.color, this.point, super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _BrandMarkPainter(color ?? p.t1, point ?? p.ember),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  final Color color;
  final Color point;
  const _BrandMarkPainter(this.color, this.point);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final sw = s * .17;
    final r = s / 2 - sw / 2 - s * .02;
    final c = size.center(Offset.zero);
    const gap = 38 * math.pi / 180;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -gap,
      -(2 * math.pi - 2 * gap),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    final tip = c + Offset(r * math.cos(-gap), r * math.sin(-gap));
    canvas.drawCircle(tip, sw * .75, Paint()..color = point);
  }

  @override
  bool shouldRepaint(_BrandMarkPainter old) =>
      old.color != color || old.point != point;
}

/// "Candela" wordmark with the symbol before it.
class Wordmark extends StatelessWidget {
  final double size;
  const Wordmark({this.size = 56, super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: size * .54),
        SizedBox(width: size * .18),
        Text(
          'Candela',
          style: candelaType(
            size: size,
            weight: FontWeight.w500,
            color: p.t1,
            width: 86,
            letterSpacing: -size * .03,
          ),
        ),
      ],
    );
  }
}

enum ButtonKind { primary, checkIn, secondary, quiet }

class CandelaButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final ButtonKind kind;
  final IconData? icon;
  final double height;
  final bool expand;
  final bool loading;

  const CandelaButton({
    required this.label,
    required this.onTap,
    this.kind = ButtonKind.primary,
    this.icon,
    this.height = 52,
    this.expand = true,
    this.loading = false,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (Color? bg, Color fg, Color? border) = switch (kind) {
      ButtonKind.primary => (p.primary, p.onPrimary, null),
      ButtonKind.checkIn => (p.cta, p.onCta, null),
      ButtonKind.secondary => (null, p.t1, p.line2),
      ButtonKind.quiet => (null, p.t2, null),
    };
    final radius = BorderRadius.circular(
      height >= 48 ? radiusButton : radiusSmall,
    );
    final lead = kind == ButtonKind.checkIn
        ? BrandMark(size: 18, color: fg, point: p.ctaPoint)
        : icon == null
        ? null
        : Icon(icon, size: 18, color: fg);
    final content = loading
        ? SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (lead != null) ...[
                lead,
                SizedBox(width: kind == ButtonKind.checkIn ? 10 : 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: candelaType(
                    size: 15,
                    weight: FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
            ],
          );
    return Opacity(
      opacity: onTap == null && !loading ? .4 : 1,
      child: Material(
        color: bg ?? Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: loading ? null : onTap,
          child: SizedBox(
            height: height,
            width: expand ? double.infinity : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Center(widthFactor: 1, child: content),
            ),
          ),
        ),
      ),
    );
  }
}

/// Round icon button on a surface with a hairline (header actions, map
/// controls, back).
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  const CircleIconButton({
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.tooltip,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: math.max(size, 48),
          height: math.max(size, 48),
          child: Center(
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: p.s1,
                shape: BoxShape.circle,
                border: Border.all(color: p.line),
              ),
              child: Icon(icon, size: 20, color: p.t1),
            ),
          ),
        ),
      ),
    );
  }
}

class CandelaBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  const CandelaBackButton({this.onTap, super.key});

  @override
  Widget build(BuildContext context) => CircleIconButton(
    icon: Icons.chevron_left_rounded,
    tooltip: 'Volver',
    onTap: onTap ?? () => Navigator.maybePop(context),
  );
}

class Segmented<T> extends StatelessWidget {
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;
  const Segmented({
    required this.options,
    required this.selected,
    required this.onChanged,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.dark ? p.s1 : p.s2,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        children: [
          for (final (value, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    if (value == selected) return;
                    HapticFeedback.selectionClick();
                    onChanged(value);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: value == selected ? (p.dark ? p.s2 : p.s1) : null,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: value == selected ? p.liftSoft : null,
                    ),
                    child: Text(
                      label,
                      style: candelaType(
                        size: 13,
                        weight: value == selected
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: value == selected ? p.t1 : p.t2,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Hairline extends StatelessWidget {
  final double inset;
  const Hairline({this.inset = 0, super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: inset),
    child: Container(height: 1, color: context.palette.line),
  );
}

/// Grouped panel: rows on a surface, separated by hairlines.
class Panel extends StatelessWidget {
  final List<Widget> children;
  final double inset;
  const Panel({required this.children, this.inset = 0, super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: p.s1,
        borderRadius: BorderRadius.circular(14),
        border: p.dark ? Border.all(color: p.line) : null,
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Hairline(inset: inset),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Neutral monogram; a photo replaces it when the user has one.
class UserAvatar extends StatelessWidget {
  final String username;
  final double size;
  final String? imageUrl;
  final bool ring;
  final Color? ringColor;

  const UserAvatar({
    required this.username,
    this.size = 32,
    this.imageUrl,
    this.ring = false,
    this.ringColor,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initial = username.isNotEmpty
        ? username.characters.first.toUpperCase()
        : '?';
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.s2,
        border: ring ? Border.all(color: ringColor ?? p.bg, width: 2) : null,
        image: imageUrl != null
            ? DecorationImage(
                image: CachedNetworkImageProvider(imageUrl!),
                fit: BoxFit.cover,
              )
            : null,
      ),
      alignment: Alignment.center,
      child: imageUrl != null
          ? null
          : Text(
              initial,
              style: candelaType(
                size: math.max(11, (size * .42).roundToDouble()),
                weight: FontWeight.w500,
                color: p.t1,
              ),
            ),
    );
  }
}

class AvatarStack extends StatelessWidget {
  final List<String> usernames;
  final double size;
  final Color? ringColor;
  const AvatarStack({
    required this.usernames,
    this.size = 28,
    this.ringColor,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    if (usernames.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      width: size + (usernames.length - 1) * (size - 8),
      height: size,
      child: Stack(
        children: [
          for (var i = 0; i < usernames.length; i++)
            Positioned(
              left: i * (size - 8),
              child: UserAvatar(
                username: usernames[i],
                size: size,
                ring: true,
                ringColor: ringColor,
              ),
            ),
        ],
      ),
    );
  }
}

/// Badge level as metadata text ("Callejero, nivel 2 de 5"). No pill.
class BadgeChip extends StatelessWidget {
  final BadgeLevel badge;
  final bool compact;

  const BadgeChip(this.badge, {this.compact = false, super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      compact
          ? badge.label
          : '${badge.label}, nivel ${badge.index + 1} de ${BadgeLevel.values.length}',
      style: candelaType(size: 13, color: context.palette.t2),
    );
  }
}

/// Card for objects only (a plan, a photo). Lists use rows and hairlines.
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(spacingCard),
    this.onTap,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final card = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: p.s1,
        borderRadius: BorderRadius.circular(radiusCard),
        border: p.dark ? Border.all(color: p.line) : null,
        boxShadow: p.liftSoft,
      ),
      child: child,
    );
    if (onTap == null) return card;
    return GestureDetector(onTap: onTap, child: card);
  }
}

/// Screen title: 34 px display (or 28 px when [large] is false), optional back
/// button on its own row above, optional trailing action.
class ScreenHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final bool showBack;
  final bool padded;
  final bool large;
  const ScreenHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    this.showBack = false,
    this.padded = true,
    this.large = true,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showBack) ...[
          const Align(
            alignment: Alignment.centerLeft,
            child: CandelaBackButton(),
          ),
          const SizedBox(height: 12),
        ],
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: large
                        ? displayType(p.t1)
                        : candelaType(
                            size: 28,
                            weight: FontWeight.w500,
                            color: p.t1,
                          ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 4),
                    Text(subtitle!, style: candelaType(size: 13, color: p.t2)),
                  ],
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ],
    );
    if (!padded) return column;
    return Padding(
      padding: const EdgeInsets.fromLTRB(spacingScreen, 8, spacingScreen, 8),
      child: column,
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: p.t3),
            const SizedBox(height: 16),
            Text(
              title,
              style: candelaType(
                size: 17,
                weight: FontWeight.w500,
                color: p.t1,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                message,
                style: candelaType(size: 15, color: p.t2),
                textAlign: TextAlign.center,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

String _friendlyErrorMessage(dynamic error) {
  if (error == null) return 'Ha ocurrido un error inesperado.';
  final errStr = error.toString().toLowerCase();
  if (errStr.contains('socketexception') ||
      errStr.contains('connection refused') ||
      errStr.contains('connection closed') ||
      errStr.contains('clientexception') ||
      errStr.contains('failed host lookup') ||
      errStr.contains('network is unreachable')) {
    return 'No pudimos conectar con Candela. Revisa tu conexión a internet o intenta de nuevo.';
  }
  if (errStr.contains('timeout')) {
    return 'La respuesta tardó demasiado. Por favor, intenta de nuevo.';
  }
  if (errStr.contains('401') || errStr.contains('unauthorized')) {
    return 'Tu sesión ha expirado. Por favor, inicia sesión nuevamente.';
  }
  if (errStr.contains('404') || errStr.contains('not found')) {
    return 'No pudimos encontrar la información solicitada.';
  }
  if (errStr.contains('500') || errStr.contains('server error')) {
    return 'El servidor tuvo un problema temporal. Intenta en un momento.';
  }
  final raw = error.toString().replaceFirst('Exception: ', '').trim();
  if (raw.isNotEmpty &&
      !raw.contains('\n') &&
      !raw.contains('ClientException') &&
      !raw.contains('Instance of')) {
    return raw;
  }
  return 'Ha ocurrido un problema al obtener los datos. Intenta nuevamente.';
}

class AsyncView<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(T data) builder;
  final String errorTitle;
  final Widget? loading;
  final VoidCallback? onRetry;
  final String retryLabel;

  const AsyncView({
    required this.future,
    required this.builder,
    this.errorTitle = 'No se pudo cargar',
    this.loading,
    this.onRetry,
    this.retryLabel = 'Reintentar',
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return loading ?? const CandelaLoader.centered();
        }
        if (snap.hasError) {
          return EmptyState(
            icon: Icons.cloud_off_outlined,
            title: errorTitle,
            message: _friendlyErrorMessage(snap.error),
            action: onRetry != null
                ? CandelaButton(
                    label: retryLabel,
                    icon: Icons.refresh_rounded,
                    kind: ButtonKind.secondary,
                    height: 40,
                    expand: false,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onRetry!();
                    },
                  )
                : null,
          );
        }
        return builder(snap.data as T);
      },
    );
  }
}

/// An open plan the user can join, shared by the map's plan sheet and the
/// Plans tab's "Cerca" list. The user's own plans show "Tuyo" instead of the
/// join button, since the API rejects joining your own plan.
class OpenPlanCard extends StatelessWidget {
  final OpenPlan plan;
  final VoidCallback onJoin;
  final bool showPlace;
  const OpenPlanCard({
    required this.plan,
    required this.onJoin,
    this.showPlace = false,
    super.key,
  });

  static String _goingLabel(int count) {
    final n = count < 1 ? 1 : count;
    return n == 1 ? '1 va' : '$n van';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = plan.isMine
        ? 'Tu plan'
        : showPlace
        ? plan.placeName
        : 'Con @${plan.creator.username}';
    final details = [
      if (showPlace && !plan.isMine) 'Con @${plan.creator.username}',
      if (showPlace && plan.isMine) plan.placeName,
      _goingLabel(plan.participantCount),
      countdownLabel(plan.timeLeft),
    ].join(' · ');
    return AppCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: candelaType(
                    size: 17,
                    weight: FontWeight.w500,
                    color: p.t1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  details,
                  style: candelaType(size: 13, color: p.t2, tabular: true),
                ),
                if (plan.message.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    plan.message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: candelaType(size: 15, color: p.t1),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (plan.isMine)
            Text(
              'Tuyo',
              style: candelaType(
                size: 13,
                weight: FontWeight.w500,
                color: p.t3,
              ),
            )
          else
            CandelaButton(
              label: 'Unirme',
              onTap: onJoin,
              height: 40,
              expand: false,
            ),
        ],
      ),
    );
  }
}

void showToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), margin: const EdgeInsets.all(16)),
  );
}

class SlideRightRoute<T> extends CupertinoPageRoute<T> {
  SlideRightRoute({required super.builder});
}
