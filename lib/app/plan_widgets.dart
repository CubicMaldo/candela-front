part of 'plans_screen.dart';

Future<void> _runPlanMutation(
  BuildContext context,
  Future<Object?> Function(PlansApi api) call,
  String done,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  HapticFeedback.lightImpact();
  try {
    await call(container.read(plansApiProvider));
    invalidateAfterPlanMutation(container.invalidate);
    if (context.mounted) showToast(context, done);
  } on ApiException catch (e) {
    if (context.mounted) showToast(context, e.message);
  }
}

Future<void> _joinPlan(BuildContext context, String planId, String place) =>
    _runPlanMutation(
      context,
      (api) => api.joinPlan(planId),
      'Te uniste al plan en $place',
    );

Future<void> _acceptPlan(BuildContext context, Plan plan) => _runPlanMutation(
  context,
  (api) => api.acceptPlan(plan.planId),
  'Plan aceptado con @${plan.creator.username}',
);

Future<void> _declinePlan(BuildContext context, Plan plan) => _runPlanMutation(
  context,
  (api) => api.declinePlan(plan.planId),
  'Plan declinado.',
);

Future<void> _cancelPlan(BuildContext context, Plan plan) => _runPlanMutation(
  context,
  (api) => api.cancelPlan(plan.planId),
  'Plan cancelado.',
);

class _PlanList extends StatelessWidget {
  final Future<MyPlans> future;
  final bool received;
  final Future<void> Function() onRefresh;
  final VoidCallback onPropose;

  const _PlanList({
    required this.future,
    required this.received,
    required this.onRefresh,
    required this.onPropose,
  });

  @override
  Widget build(BuildContext context) {
    return AsyncView<MyPlans>(
      future: future,
      errorTitle: 'No se pudieron cargar los planes',
      loading: const ListSkeleton(),
      builder: (mine) {
        final plans = received ? mine.incoming : mine.outgoing;
        final child = plans.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 90),
                  EmptyState(
                    icon: Icons.calendar_today_outlined,
                    title: received
                        ? 'Sin planes recibidos'
                        : 'Sin planes enviados',
                    message: received
                        ? 'Cuando alguien te proponga un plan, aparecerá aquí'
                        : 'Proponle un plan a un amigo para verlo aquí',
                    action: received
                        ? null
                        : CandelaButton(
                            label: 'Proponer plan',
                            icon: Icons.add_rounded,
                            kind: ButtonKind.secondary,
                            height: 40,
                            expand: false,
                            onTap: onPropose,
                          ),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  spacingScreen,
                  12,
                  spacingScreen,
                  bottomListGap(context),
                ),
                itemCount: plans.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: spacingCardGap),
                itemBuilder: (_, i) =>
                    _PlanCard(plan: plans[i], received: received),
              );
        return RefreshIndicator(
          color: context.palette.t1,
          onRefresh: onRefresh,
          child: child,
        );
      },
    );
  }
}

class _OpenPlanList extends StatelessWidget {
  final Future<List<OpenPlan>> future;
  final ValueChanged<OpenPlan> onJoin;
  final Future<void> Function() onRefresh;

  const _OpenPlanList({
    required this.future,
    required this.onJoin,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return AsyncView<List<OpenPlan>>(
      future: future,
      errorTitle: 'No se pudieron cargar los planes cercanos',
      loading: const ListSkeleton(),
      builder: (plans) {
        final child = plans.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 90),
                  EmptyState(
                    icon: Icons.explore_outlined,
                    title: 'Nada abierto cerca',
                    message:
                        'Cuando alguien publique un plan cerca de ti, aparecerá aquí',
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  spacingScreen,
                  12,
                  spacingScreen,
                  bottomListGap(context),
                ),
                itemCount: plans.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: spacingCardGap),
                itemBuilder: (_, i) => OpenPlanCard(
                  plan: plans[i],
                  showPlace: true,
                  onJoin: () => onJoin(plans[i]),
                ),
              );
        return RefreshIndicator(
          color: context.palette.t1,
          onRefresh: onRefresh,
          child: child,
        );
      },
    );
  }
}

class _PlanCard extends StatelessWidget {
  final Plan plan;
  final bool received;

  const _PlanCard({required this.plan, required this.received});

  static String _who(Plan plan, bool received) {
    if (plan.isOpen) return _peopleGoingLabel(plan.participantCount);
    final other = received ? plan.creator : plan.target;
    return received && plan.status == PlanStatus.pending
        ? 'Te invitó @${other?.username ?? '—'}'
        : 'Con @${other?.username ?? '—'}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isPending = plan.status == PlanStatus.pending;
    return AppCard(
      onTap: () => _showDetail(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.place.name,
                      style: candelaType(
                        size: 17,
                        weight: FontWeight.w500,
                        color: p.t1,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _who(plan, received),
                      style: candelaType(size: 13, color: p.t2),
                    ),
                  ],
                ),
              ),
              if (plan.isLive) ...[
                const SizedBox(width: 12),
                PlanTimeLeft(plan: plan),
              ],
            ],
          ),
          if (plan.message.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(plan.message, style: candelaType(size: 15, color: p.t1)),
          ],
          if (received && isPending && !plan.isOpen) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: CandelaButton(
                    label: 'Declinar',
                    kind: ButtonKind.secondary,
                    height: 40,
                    onTap: () => _declinePlan(context, plan),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: CandelaButton(
                    label: 'Aceptar',
                    height: 40,
                    onTap: () => _acceptPlan(context, plan),
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: PlanStatusPill(status: plan.status)),
                if (!received && isPending)
                  CandelaButton(
                    label: 'Cancelar',
                    kind: ButtonKind.quiet,
                    height: 32,
                    expand: false,
                    onTap: () => _cancelPlan(context, plan),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _peopleGoingLabel(int count) {
    final n = count < 1 ? 1 : count;
    return n == 1 ? 'Plan abierto · 1 va' : 'Plan abierto · $n van';
  }

  void _showDetail(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            spacingScreen,
            0,
            spacingScreen,
            28,
          ),
          child: _PlanDetailBody(plan: plan, received: received),
        ),
      ),
    );
  }
}

/// Mecha burning down over the plan's deadline, with the time left.
class PlanTimeLeft extends StatelessWidget {
  final Plan plan;
  const PlanTimeLeft({required this.plan, super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Mecha(
          left: Mecha.fraction(
            plan.timeLeft,
            Duration(hours: plan.deadlineHours),
          ),
          size: 14,
        ),
        const SizedBox(width: 6),
        Text(
          leftLabel(plan.timeLeft),
          style: candelaType(size: 13, color: p.t2, tabular: true),
        ),
      ],
    );
  }
}

/// Plan state as an icon + label line (no pill).
class PlanStatusPill extends StatelessWidget {
  final PlanStatus status;
  const PlanStatusPill({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (label, color, icon) = switch (status) {
      PlanStatus.pending => (
        'Esperando respuesta',
        p.t2,
        Icons.schedule_rounded,
      ),
      PlanStatus.accepted => ('Aceptado', p.sage, Icons.check_rounded),
      PlanStatus.completed => ('Concretado', p.sage, Icons.check_rounded),
      PlanStatus.failed => ('No concretado', p.t3, null),
      PlanStatus.declined => ('Declinado', p.t3, null),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: candelaType(size: 13, weight: FontWeight.w500, color: color),
        ),
      ],
    );
  }
}

class _PlanDetailBody extends StatelessWidget {
  final Plan plan;
  final bool received;
  const _PlanDetailBody({required this.plan, required this.received});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          plan.place.name,
          style: candelaType(size: 28, weight: FontWeight.w500, color: p.t1),
        ),
        const SizedBox(height: 4),
        Text(
          _PlanCard._who(plan, received),
          style: candelaType(size: 13, color: p.t2),
        ),
        if (plan.message.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(plan.message, style: candelaType(size: 15, color: p.t1)),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: PlanStatusPill(status: plan.status)),
            if (plan.isLive)
              PlanTimeLeft(plan: plan)
            else
              Text(
                'Plazo: ${plan.deadlineHours} h',
                style: candelaType(size: 13, color: p.t3),
              ),
          ],
        ),
      ],
    );
  }
}

/// A single plan at `/plans/:planId`, with the actions its state allows.
class PlanDetailScreen extends ConsumerWidget {
  final String planId;
  const PlanDetailScreen({required this.planId, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ScreenHeader(title: 'Plan', showBack: true),
            Expanded(
              child: AsyncView<Plan>(
                future: ref.watch(planDetailProvider(planId).future),
                errorTitle: 'No se pudo cargar el plan',
                loading: const ListSkeleton(),
                onRetry: () => ref.invalidate(planDetailProvider(planId)),
                builder: (plan) => ListView(
                  padding: const EdgeInsets.fromLTRB(
                    spacingScreen,
                    8,
                    spacingScreen,
                    24,
                  ),
                  children: [
                    _PlanDetailBody(
                      plan: plan,
                      received: plan.role != 'creator',
                    ),
                    const SizedBox(height: 24),
                    ..._actions(context, plan),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<Widget> _actions(BuildContext context, Plan plan) {
    if (plan.status != PlanStatus.pending) return const [];
    if (plan.role == 'creator') {
      return [
        CandelaButton(
          label: 'Cancelar plan',
          kind: ButtonKind.secondary,
          onTap: () => _cancelPlan(context, plan),
        ),
      ];
    }
    if (plan.myStatus == 'INVITED') {
      return [
        Row(
          children: [
            Expanded(
              child: CandelaButton(
                label: 'Declinar',
                kind: ButtonKind.secondary,
                onTap: () => _declinePlan(context, plan),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CandelaButton(
                label: 'Aceptar',
                onTap: () => _acceptPlan(context, plan),
              ),
            ),
          ],
        ),
      ];
    }
    if (plan.isOpen && plan.myStatus.isEmpty) {
      return [
        CandelaButton(
          label: 'Unirme',
          onTap: () => _joinPlan(context, plan.planId, plan.place.name),
        ),
      ];
    }
    return const [];
  }
}

class _ProposePlanSheet extends ConsumerStatefulWidget {
  final FeedUser? friend;
  const _ProposePlanSheet({this.friend});

  @override
  ConsumerState<_ProposePlanSheet> createState() => _ProposePlanSheetState();
}

class _ProposePlanSheetState extends ConsumerState<_ProposePlanSheet> {
  FeedUser? _friend;
  Place? _place;
  int _hours = 24;
  PlanVisibility _visibility = PlanVisibility.invite;
  bool _loading = false;
  final _messageCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _friend = widget.friend;
    _visibility = widget.friend != null
        ? PlanVisibility.invite
        : PlanVisibility.friends;
  }

  @override
  void dispose() {
    _messageCtrl.dispose();
    super.dispose();
  }

  bool get _isInvite => _visibility == PlanVisibility.invite;

  bool get _canSubmit =>
      _place != null && !_loading && (!_isInvite || _friend != null);

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() => _loading = true);
    final invalidate = ProviderScope.containerOf(
      context,
      listen: false,
    ).invalidate;
    try {
      await ref
          .read(plansApiProvider)
          .createPlan(
            targetUserId: _isInvite ? _friend!.userId : null,
            placeId: _place!.placeId,
            message: _messageCtrl.text.trim(),
            deadlineHours: _hours,
            visibility: _visibility,
          );
      invalidateAfterPlanMutation(invalidate);
      if (!mounted) return;
      Navigator.pop(context, true);
      showToast(
        context,
        _isInvite
            ? 'Plan enviado a @${_friend!.username}'
            : 'Plan publicado. Que se una la gente',
      );
    } on ApiException catch (e) {
      setState(() => _loading = false);
      if (mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(
        left: spacingScreen,
        right: spacingScreen,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Proponer plan',
              style: candelaType(
                size: 28,
                weight: FontWeight.w500,
                color: p.t1,
              ),
            ),
            const SizedBox(height: 20),
            _label(context, 'Quién puede verlo'),
            Segmented<PlanVisibility>(
              options: const [
                (PlanVisibility.public, 'Público'),
                (PlanVisibility.friends, 'Amigos'),
                (PlanVisibility.invite, 'Invitación'),
              ],
              selected: _visibility,
              onChanged: (v) => setState(() => _visibility = v),
            ),
            const SizedBox(height: 20),
            if (_isInvite) ...[
              _label(context, 'Con quién'),
              Builder(
                builder: (context) {
                  final friends =
                      ref.watch(friendsProvider).value?.friends ??
                      const <FeedUser>[];
                  return SizedBox(
                    height: 76,
                    child: friends.isEmpty
                        ? Center(
                            child: Text(
                              'Aún no tienes amigos para proponer un plan',
                              style: candelaType(size: 13, color: p.t2),
                            ),
                          )
                        : ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: friends.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 14),
                            itemBuilder: (_, i) {
                              final f = friends[i];
                              final sel = f.userId == _friend?.userId;
                              return GestureDetector(
                                onTap: () => setState(() => _friend = f),
                                child: Column(
                                  children: [
                                    UserAvatar(
                                      username: f.username,
                                      size: 48,
                                      ring: sel,
                                      ringColor: p.t1,
                                    ),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      width: 56,
                                      child: Text(
                                        '@${f.username}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textAlign: TextAlign.center,
                                        style: candelaType(
                                          size: 11,
                                          weight: sel
                                              ? FontWeight.w500
                                              : FontWeight.w400,
                                          color: sel ? p.t1 : p.t2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
            _label(context, 'Dónde'),
            Builder(
              builder: (context) {
                final places =
                    (ref.watch(nearbyPlacesProvider).value ?? const <Place>[])
                        .take(4)
                        .toList();
                return Column(
                  children: [
                    for (var i = 0; i < places.length; i++) ...[
                      if (i > 0) const Hairline(inset: 30),
                      InkWell(
                        onTap: () => setState(() => _place = places[i]),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              Icon(
                                places[i].placeId == _place?.placeId
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_off_rounded,
                                size: 18,
                                color: places[i].placeId == _place?.placeId
                                    ? p.t1
                                    : p.t3,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  places[i].name,
                                  style: candelaType(size: 15, color: p.t1),
                                ),
                              ),
                              Text(
                                categoryLabel(places[i].category),
                                style: candelaType(size: 13, color: p.t2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
            _label(context, 'Plazo'),
            Segmented<int>(
              options: const [(24, '24 h'), (48, '48 h'), (72, '72 h')],
              selected: _hours,
              onChanged: (h) => setState(() => _hours = h),
            ),
            const SizedBox(height: 20),
            _label(context, 'Mensaje (opcional)'),
            TextField(
              controller: _messageCtrl,
              maxLines: 2,
              style: candelaType(size: 16, color: p.t1),
              decoration: const InputDecoration(
                hintText: 'Ej: ¿Nos vemos por allá?',
              ),
            ),
            const SizedBox(height: 24),
            CandelaButton(
              label: 'Proponer',
              loading: _loading,
              onTap: _canSubmit ? _submit : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(t, style: candelaType(size: 13, color: context.palette.t2)),
  );
}
