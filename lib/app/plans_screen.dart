import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../providers/friends_provider.dart';
import '../providers/invalidation.dart';
import '../providers/network_providers.dart';
import '../providers/places_provider.dart';
import '../providers/plans_provider.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart' show ApiException;
import '../services/api/plans_api.dart';
import 'widgets.dart';

part 'plan_widgets.dart';

/// Opens the "propose a plan" bottom sheet from anywhere in the app (e.g. the
/// check-in flow, where it's offered as an alternative to marking a place).
/// Returns true when a plan was created.
Future<bool?> showProposePlanSheet(BuildContext context, {FeedUser? friend}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _ProposePlanSheet(friend: friend),
  );
}

/// Plans — propose to meet a friend at a place. Replaces the old "Challenges"
/// concept entirely; the word does not appear anywhere in this surface.
class PlansScreen extends ConsumerStatefulWidget {
  const PlansScreen({super.key});

  @override
  ConsumerState<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends ConsumerState<PlansScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    invalidateAfterPlanMutation(ref.invalidate);
    await Future.wait([
      ref.read(plansProvider.future),
      ref.read(nearbyOpenPlansProvider.future),
    ]).catchError((_) => const <Object>[]);
  }

  Future<void> _openCreate([FeedUser? friend]) =>
      showProposePlanSheet(context, friend: friend);

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(plansProvider.future);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: 'Planes',
              trailing: CircleIconButton(
                icon: Icons.add_rounded,
                tooltip: 'Proponer un plan',
                onTap: () => _openCreate(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                spacingScreen,
                8,
                spacingScreen,
                8,
              ),
              child: AnimatedBuilder(
                animation: _tabController,
                builder: (context, _) => Segmented<int>(
                  options: const [
                    (0, 'Recibidos'),
                    (1, 'Enviados'),
                    (2, 'Cerca'),
                  ],
                  selected: _tabController.index,
                  onChanged: _tabController.animateTo,
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _PlanList(
                    future: mine,
                    received: true,
                    onRefresh: _refresh,
                    onPropose: _openCreate,
                  ),
                  _PlanList(
                    future: mine,
                    received: false,
                    onRefresh: _refresh,
                    onPropose: _openCreate,
                  ),
                  _OpenPlanList(
                    future: ref.watch(nearbyOpenPlansProvider.future),
                    onJoin: (p) => _joinPlan(context, p.planId, p.placeName),
                    onRefresh: _refresh,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
