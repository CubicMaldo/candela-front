import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/friends_provider.dart';
import '../providers/invalidation.dart';
import '../providers/network_providers.dart';
import '../services/api/users_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart' show ApiException;
import 'widgets.dart';
import 'plans_screen.dart';

class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _searching = false;
  final _searchCtrl = TextEditingController();
  Future<List<UserSearchResult>>? _searchResults;
  Timer? _searchDebounce;
  CancelToken? _searchCancel;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    _searchDebounce?.cancel();
    _searchCancel?.cancel();
    super.dispose();
  }

  Future<void> _socialMutation(
    Future<void> Function(UsersApi api) call,
    String done,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    HapticFeedback.lightImpact();
    try {
      await call(container.read(usersApiProvider));
      invalidateAfterSocialMutation(container.invalidate);
      if (mounted) showToast(context, done);
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  Future<void> _accept(FriendRequest r) => _socialMutation(
    (api) => api.acceptFriendRequest(r.user.userId),
    'Tú y @${r.user.username} ahora son amigos',
  );

  Future<void> _reject(FriendRequest r) => _socialMutation(
    (api) => api.rejectFriendRequest(r.user.userId),
    'Solicitud rechazada.',
  );

  Future<void> _removeFriend(FeedUser friend) async {
    final confirmed = await showAdaptiveDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: const Text('Dejar de ser amigos'),
        content: Text('¿Quieres quitar a @${friend.username} de tus amigos?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.palette.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _socialMutation(
      (api) => api.removeFriend(friend.userId),
      'Ya no son amigos.',
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () => _runSearch(value),
    );
  }

  void _runSearch(String value) {
    if (!mounted) return;
    _searchCancel?.cancel();
    final query = value.trim();
    final cancel = _searchCancel = query.length < 2 ? null : CancelToken();
    setState(() {
      _searchResults = cancel == null
          ? null
          : ref.read(usersApiProvider).searchUsers(query, cancelToken: cancel);
    });
  }

  Future<void> _addFriend(UserSearchResult user) => _socialMutation(
    (api) => api.sendFriendRequest(user.userId),
    'Solicitud enviada a @${user.username}',
  );

  void _openPlanFor(FeedUser friend) {
    showProposePlanSheet(context, friend: friend);
  }

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider.future);
    final requests = ref.watch(friendsProvider).value?.incoming.length ?? 0;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              title: 'Amigos',
              showBack: true,
              trailing: CircleIconButton(
                icon: _searching ? Icons.close_rounded : Icons.search_rounded,
                tooltip: _searching ? 'Cerrar búsqueda' : 'Buscar amigos',
                onTap: () => setState(() {
                  _searching = !_searching;
                  if (!_searching) {
                    _searchCtrl.clear();
                    _searchDebounce?.cancel();
                    _searchCancel?.cancel();
                    _searchResults = null;
                  }
                }),
              ),
            ),
            if (_searching) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  spacingScreen,
                  8,
                  spacingScreen,
                  0,
                ),
                child: _SearchField(
                  controller: _searchCtrl,
                  onChanged: _onSearchChanged,
                  onSubmitted: _runSearch,
                ),
              ),
              if (_searchResults != null)
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      spacingScreen,
                      8,
                      spacingScreen,
                      0,
                    ),
                    child: _SearchResults(
                      future: _searchResults!,
                      onAdd: _addFriend,
                    ),
                  ),
                ),
            ],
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
                  options: [
                    (0, 'Amigos'),
                    (
                      1,
                      requests > 0 ? 'Solicitudes ($requests)' : 'Solicitudes',
                    ),
                  ],
                  selected: _tabController.index,
                  onChanged: _tabController.animateTo,
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [_buildFriends(friends), _buildRequests(friends)],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriends(Future<Friends> future) {
    return AsyncView<Friends>(
      future: future,
      errorTitle: 'No se pudieron cargar tus amigos',
      loading: const ListSkeleton(),
      onRetry: () => ref.invalidate(friendsProvider),
      builder: (data) {
        final friends = data.friends;
        if (friends.isEmpty) {
          return EmptyState(
            icon: Icons.group_outlined,
            title: 'Trae a tu gente',
            message:
                'Busca personas y envía una solicitud para armar tu círculo.',
            action: CandelaButton(
              label: 'Buscar amigos',
              icon: Icons.search_rounded,
              kind: ButtonKind.secondary,
              height: 40,
              expand: false,
              onTap: () => setState(() => _searching = true),
            ),
          );
        }
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            spacingScreen,
            4,
            spacingScreen,
            bottomListGap(context),
          ),
          itemCount: friends.length,
          separatorBuilder: (_, _) => const Hairline(inset: 52),
          itemBuilder: (_, i) => _FriendRow(
            friend: friends[i],
            onProposePlan: () => _openPlanFor(friends[i]),
            onRemove: () => _removeFriend(friends[i]),
          ),
        );
      },
    );
  }

  Widget _buildRequests(Future<Friends> future) {
    return AsyncView<Friends>(
      future: future,
      errorTitle: 'No se pudieron cargar las solicitudes',
      loading: const ListSkeleton(),
      onRetry: () => ref.invalidate(friendsProvider),
      builder: (data) {
        final requests = data.incoming;
        if (requests.isEmpty) {
          return const EmptyState(
            icon: Icons.mark_email_read_outlined,
            title: 'No tienes solicitudes pendientes',
            message: 'Cuando alguien quiera ser tu amigo, lo verás aquí.',
          );
        }
        final p = context.palette;
        return ListView.separated(
          padding: EdgeInsets.fromLTRB(
            spacingScreen,
            4,
            spacingScreen,
            bottomListGap(context),
          ),
          itemCount: requests.length,
          separatorBuilder: (_, _) => const Hairline(inset: 52),
          itemBuilder: (_, i) {
            final r = requests[i];
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserAvatar(username: r.user.username, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: TextSpan(
                            style: candelaType(size: 15, color: p.t2),
                            children: [
                              TextSpan(
                                text: '@${r.user.username} ',
                                style: candelaType(
                                  size: 15,
                                  weight: FontWeight.w500,
                                  color: p.t1,
                                ),
                              ),
                              const TextSpan(text: 'quiere ser tu amigo'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            CandelaButton(
                              label: 'Aceptar',
                              height: 36,
                              expand: false,
                              onTap: () => _accept(r),
                            ),
                            const SizedBox(width: 8),
                            CandelaButton(
                              label: 'Rechazar',
                              kind: ButtonKind.quiet,
                              height: 36,
                              expand: false,
                              onTap: () => _reject(r),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _FriendRow extends StatelessWidget {
  final FeedUser friend;
  final VoidCallback onProposePlan;
  final VoidCallback onRemove;
  const _FriendRow({
    required this.friend,
    required this.onProposePlan,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          UserAvatar(username: friend.username, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '@${friend.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: candelaType(
                    size: 15,
                    weight: FontWeight.w500,
                    color: p.t1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  friend.badgeLevel.label,
                  style: candelaType(size: 13, color: p.t2),
                ),
              ],
            ),
          ),
          CandelaButton(
            label: 'Proponer plan',
            kind: ButtonKind.secondary,
            height: 36,
            expand: false,
            onTap: onProposePlan,
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert_rounded, size: 20, color: p.t2),
            onSelected: (_) => onRemove(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'remove', child: Text('Dejar de ser amigo')),
            ],
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 44,
      child: TextField(
        controller: controller,
        autofocus: true,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: candelaType(size: 15, color: p.t1),
        decoration: InputDecoration(
          hintText: 'Buscar por nombre de usuario',
          hintStyle: candelaType(size: 15, color: p.t3),
          prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.t3),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(radiusMedium),
            borderSide: BorderSide(color: p.line),
          ),
        ),
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  final Future<List<UserSearchResult>> future;
  final ValueChanged<UserSearchResult> onAdd;
  const _SearchResults({required this.future, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FutureBuilder<List<UserSearchResult>>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const CandelaLoader(size: 20);
        }
        final users = snap.data ?? const <UserSearchResult>[];
        if (users.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'No encontramos a nadie con ese nombre.',
              style: candelaType(size: 15, color: p.t2),
            ),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < users.length; i++) ...[
              if (i > 0) const Hairline(inset: 52),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    UserAvatar(username: users[i].username, size: 40),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '@${users[i].username}',
                            style: candelaType(
                              size: 15,
                              weight: FontWeight.w500,
                              color: p.t1,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            users[i].badgeLevel.label,
                            style: candelaType(size: 13, color: p.t2),
                          ),
                        ],
                      ),
                    ),
                    if (users[i].isFriend)
                      Text(
                        'Amigos',
                        style: candelaType(
                          size: 13,
                          weight: FontWeight.w500,
                          color: p.sage,
                        ),
                      )
                    else
                      CandelaButton(
                        label: 'Agregar',
                        height: 36,
                        expand: false,
                        onTap: () => onAdd(users[i]),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
