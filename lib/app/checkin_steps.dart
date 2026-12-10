part of 'checkin_screen.dart';

/// Neutral full-screen loader shown while a picked place's location resolves.
/// Its black background matches the camera step so the transition into the
/// camera is seamless and the place list never flashes on the preselected flow.
class _PreparingStep extends StatelessWidget {
  const _PreparingStep();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: CandelaLoader(),
    );
  }
}

class _PlaceSelectStep extends ConsumerStatefulWidget {
  final ValueChanged<Place> onSelected;
  const _PlaceSelectStep({required this.onSelected});

  @override
  ConsumerState<_PlaceSelectStep> createState() => _PlaceSelectStepState();
}

class _PlaceSelectStepState extends ConsumerState<_PlaceSelectStep> {
  late Future<List<Place>> _places;
  final _searchCtrl = TextEditingController();
  String _query = '';

  Position? _position;

  @override
  void initState() {
    super.initState();
    _places = _loadPlaces();
  }

  Future<List<Place>> _loadPlaces() async {
    final position = await LocationService.getCurrentPosition();
    if (mounted && position != null) setState(() => _position = position);
    return ref
        .read(placesApiProvider)
        .getNearbyPlaces(
          lat: position?.latitude ?? fallbackLat,
          lon: position?.longitude ?? fallbackLon,
        );
  }

  String? _distanceTo(Place p) => _position == null
      ? null
      : distanceLabel(
          Geolocator.distanceBetween(
            _position!.latitude,
            _position!.longitude,
            p.lat,
            p.lon,
          ),
        );

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.palette;
    return Scaffold(
      body: SafeArea(
        child: AsyncView<List<Place>>(
          future: _places,
          errorTitle: 'No pudimos encontrar lugares',
          builder: (places) {
            var list = places.toList()
              ..sort(
                (a, b) =>
                    b.activeCheckinsCount.compareTo(a.activeCheckinsCount),
              );
            if (_query.isNotEmpty) {
              list = list
                  .where(
                    (p) =>
                        p.name.toLowerCase().contains(_query) ||
                        categoryLabel(
                          p.category,
                        ).toLowerCase().contains(_query),
                  )
                  .toList();
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(
                spacingScreen,
                8,
                spacingScreen,
                24,
              ),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: CircleIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Cerrar',
                    onTap: () => Navigator.maybePop(context),
                  ),
                ),
                const SizedBox(height: 16),
                Text('¿Dónde estás?', style: displayType(c.t1)),
                const SizedBox(height: 8),
                Text(
                  'Solo puedes marcar el lugar donde estás ahora',
                  style: candelaType(size: 15, color: c.t2),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 44,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) =>
                        setState(() => _query = v.trim().toLowerCase()),
                    textInputAction: TextInputAction.search,
                    style: candelaType(size: 15, color: c.t1),
                    decoration: InputDecoration(
                      hintText: 'Buscar un lugar',
                      hintStyle: candelaType(size: 15, color: c.t3),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        size: 18,
                        color: c.t3,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(radiusMedium),
                        borderSide: BorderSide(color: c.line),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (list.isEmpty)
                  const EmptyState(
                    icon: Icons.location_off_outlined,
                    title: 'No encontramos lugares',
                    message: 'Prueba con otro nombre o categoría',
                  )
                else
                  for (var i = 0; i < list.length; i++) ...[
                    if (i > 0) const Hairline(inset: 28),
                    PlaceRow(
                      place: list[i],
                      distance: _distanceTo(list[i]),
                      onTap: () => widget.onSelected(list[i]),
                    ),
                  ],
                const Hairline(),
                InkWell(
                  onTap: () => showProposePlanSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c.s2,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.add_rounded, size: 18, color: c.t1),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '¿Aún no llegas?',
                                style: candelaType(
                                  size: 15,
                                  weight: FontWeight.w500,
                                  color: c.t1,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Propón un plan para verte allá',
                                style: candelaType(size: 13, color: c.t2),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: c.t3,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CameraCaptureStep extends StatefulWidget {
  final Place place;
  final Position position;
  final ValueChanged<XFile> onCaptured;
  final VoidCallback onCancel;
  final VoidCallback? onTimeout;
  const _CameraCaptureStep({
    required this.place,
    required this.position,
    required this.onCaptured,
    required this.onCancel,
    this.onTimeout,
  });

  @override
  State<_CameraCaptureStep> createState() => _CameraCaptureStepState();
}

class _CameraCaptureStepState extends State<_CameraCaptureStep> {
  CameraController? _controller;
  Future<void>? _init;
  bool _capturing = false;
  String? _error;
  int _secondsRemaining = 90;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    _setup();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining <= 1) {
        timer.cancel();
        widget.onTimeout?.call();
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  Future<void> _setup() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(
          () => _error = 'No encontramos una cámara en este dispositivo',
        );
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
      );
      _controller = controller;
      _init = controller.initialize();
      await _init;
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) setState(() => _error = 'No pudimos abrir la cámara');
    }
  }

  Future<void> _shutter() async {
    final controller = _controller;
    if (controller == null || _capturing || !controller.value.isInitialized) {
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      if (mounted) widget.onCaptured(file);
    } catch (_) {
      if (mounted) {
        showToast(context, 'No se pudo tomar la foto. Intenta de nuevo');
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const n = CandelaPalette.night;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: candelaType(size: 15, color: Colors.white),
                ),
              ),
            )
          else if (_init != null)
            FutureBuilder<void>(
              future: _init,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done ||
                    _controller == null ||
                    !_controller!.value.isInitialized) {
                  return const CandelaLoader(color: Colors.white);
                }
                return CameraPreview(_controller!);
              },
            )
          else
            const CandelaLoader(color: Colors.white),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  spacingScreen,
                  8,
                  spacingScreen,
                  0,
                ),
                child: Row(
                  children: [
                    Semantics(
                      button: true,
                      label: 'Cancelar check-in',
                      child: GestureDetector(
                        onTap: widget.onCancel,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: const BoxDecoration(
                            color: _glass,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    TimerPill(secondsRemaining: _secondsRemaining),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  children: [
                    _Glass(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Column(
                        children: [
                          Text(
                            widget.place.name,
                            style: candelaType(
                              size: 15,
                              weight: FontWeight.w500,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          _AccuracyLine(accuracy: widget.position.accuracy),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Semantics(
                      button: true,
                      label: 'Tomar foto',
                      child: GestureDetector(
                        onTap: _error == null ? _shutter : null,
                        child: Container(
                          width: 76,
                          height: 76,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 3),
                          ),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: brasa,
                            ),
                            child: _capturing
                                ? SizedBox.square(
                                    dimension: 22,
                                    child: CircularProgressIndicator(
                                      color: n.bg,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _glass = Color(0x9E121110);

/// Translucent dark pill for controls over the camera and the photo.
class _Glass extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _Glass({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radiusMedium),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(padding: padding, color: _glass, child: child),
      ),
    );
  }
}

class _AccuracyLine extends StatelessWidget {
  final double accuracy;
  const _AccuracyLine({required this.accuracy});

  @override
  Widget build(BuildContext context) {
    const n = CandelaPalette.night;
    final (label, color) = accuracy <= 20
        ? ('Estás aquí', n.sage)
        : accuracy <= 50
        ? ('Ubicación aproximada', n.t1)
        : ('Señal débil, acércate más', n.red);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: candelaType(size: 13, color: color)),
      ],
    );
  }
}

/// The 90-second check-in window as a mecha burning down.
class TimerPill extends StatelessWidget {
  final int secondsRemaining;
  const TimerPill({super.key, required this.secondsRemaining});

  static const window = 90;

  @override
  Widget build(BuildContext context) {
    final urgent = secondsRemaining <= 15;
    return _Glass(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Mecha(
            left: secondsRemaining / window,
            size: 16,
            strokeWidth: 2,
            color: urgent ? CandelaPalette.night.red : Colors.white,
            track: false,
          ),
          const SizedBox(width: 8),
          Text(
            '$secondsRemaining s',
            style: candelaType(
              size: 13,
              weight: FontWeight.w500,
              color: Colors.white,
              tabular: true,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmStep extends ConsumerStatefulWidget {
  final Place place;
  final CheckInInitiation initiation;
  final XFile photo;
  final DateTime capturedAt;
  final VoidCallback onRetake;
  const _ConfirmStep({
    required this.place,
    required this.initiation,
    required this.photo,
    required this.capturedAt,
    required this.onRetake,
  });

  @override
  ConsumerState<_ConfirmStep> createState() => _ConfirmStepState();
}

class _ConfirmStepState extends ConsumerState<_ConfirmStep> {
  bool _permanent = false;
  bool _publishing = false;

  Future<void> _publish() async {
    if (_publishing) return;
    final invalidate = ProviderScope.containerOf(
      context,
      listen: false,
    ).invalidate;
    setState(() => _publishing = true);
    try {
      final uploadUrl = ApiClient.sanitizeUploadUrl(
        widget.initiation.uploadUrl,
      );
      final bytes = await prepareCheckInPhoto(widget.photo.path);
      try {
        await ref
            .read(uploadDioProvider)
            .put<void>(
              uploadUrl,
              data: Stream.value(bytes),
              options: Options(
                headers: {
                  Headers.contentTypeHeader: 'image/jpeg',
                  Headers.contentLengthHeader: bytes.length,
                },
              ),
            );
      } on DioException {
        throw const ApiException(
          message: 'No se pudo subir tu foto. Intenta de nuevo.',
          statusCode: 0,
        );
      }
      final breakdown = await ref
          .read(checkInApiProvider)
          .confirmCheckIn(
            placeId: widget.place.placeId,
            checkinNonce: widget.initiation.checkinNonce,
            photoKey: widget.initiation.photoKey,
            capturedAt: widget.capturedAt,
            photoIsPermanent: _permanent,
          );
      invalidateAfterCheckIn(invalidate);
      if (widget.photo.path.isNotEmpty) {
        try {
          await File(widget.photo.path).delete();
        } catch (_) {}
      }
      if (!mounted) return;
      _showCelebration(breakdown);
      context.pop();
    } on ApiException catch (e) {
      if (!mounted) return;
      showToast(context, e.message);
    } catch (_) {
      if (mounted) {
        showToast(
          context,
          'No se pudo publicar tu check-in. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _showCelebration(PointsBreakdown breakdown) {
    HapticFeedback.heavyImpact();
    final overlay = Overlay.of(context, rootOverlay: true);
    late OverlayEntry entry;
    var removed = false;
    void remove() {
      if (removed) return;
      removed = true;
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (context) =>
          _CelebrationOverlay(breakdown: breakdown, onDismiss: remove),
    );
    overlay.insert(entry);
    Timer(const Duration(seconds: 4), remove);
  }

  @override
  Widget build(BuildContext context) {
    const n = CandelaPalette.night;
    return AlwaysNight(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Column(
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: Image.file(File(widget.photo.path), fit: BoxFit.cover),
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(
                spacingScreen,
                20,
                spacingScreen,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: n.s1,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(radiusSheet),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Guardar en mi historial',
                              style: candelaType(
                                size: 15,
                                weight: FontWeight.w500,
                                color: n.t1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Si no, la foto se apaga con el lugar',
                              style: candelaType(size: 13, color: n.t2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Switch(
                        value: _permanent,
                        onChanged: _publishing
                            ? null
                            : (v) => setState(() => _permanent = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  CandelaButton(
                    label: 'Publicar en ${widget.place.name}',
                    kind: ButtonKind.checkIn,
                    loading: _publishing,
                    onTap: _publishing ? null : _publish,
                  ),
                  const SizedBox(height: 4),
                  CandelaButton(
                    label: 'Repetir foto',
                    kind: ButtonKind.quiet,
                    height: 44,
                    expand: false,
                    onTap: _publishing ? null : widget.onRetake,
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

class _CelebrationOverlay extends StatefulWidget {
  final PointsBreakdown breakdown;
  final VoidCallback onDismiss;
  const _CelebrationOverlay({required this.breakdown, required this.onDismiss});

  @override
  State<_CelebrationOverlay> createState() => _CelebrationOverlayState();
}

class _CelebrationOverlayState extends State<_CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 340),
  )..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.breakdown;
    const n = CandelaPalette.night;
    return Positioned(
      left: spacingScreen,
      right: spacingScreen,
      bottom: 110,
      child: Material(
        color: Colors.transparent,
        child: FadeTransition(
          opacity: _ctrl,
          child: ScaleTransition(
            scale: Tween(begin: 0.85, end: 1.0).animate(
              CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack),
            ),
            alignment: Alignment.bottomCenter,
            child: GestureDetector(
              onTap: widget.onDismiss,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: n.s1,
                  borderRadius: BorderRadius.circular(radiusCard),
                  border: Border.all(color: n.line),
                  boxShadow: n.lift,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: n.cta,
                      ),
                      child: BrandMark(
                        size: 20,
                        color: n.onCta,
                        point: n.ctaPoint,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ahí estás · +${b.total} puntos',
                            style: candelaType(
                              size: 15,
                              weight: FontWeight.w500,
                              color: n.t1,
                              tabular: true,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Base ${b.base} · x${b.multiplier.toStringAsFixed(1)}'
                            '${b.weeklyBonus > 0 ? ' · racha +${b.weeklyBonus}' : ''}'
                            '${b.planBonus > 0 ? ' · plan +${b.planBonus}' : ''}',
                            style: candelaType(
                              size: 13,
                              color: n.t2,
                              tabular: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Uint8List> prepareCheckInPhoto(String path) async {
  final bytes = await FlutterImageCompress.compressWithFile(
    path,
    minWidth: 1600,
    minHeight: 1600,
    quality: 80,
    format: CompressFormat.jpeg,
  );
  if (bytes == null) {
    throw const ApiException(
      message: 'No se pudo procesar tu foto. Intenta de nuevo.',
      statusCode: 0,
    );
  }
  return bytes;
}
