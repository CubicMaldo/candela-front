import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/network_providers.dart';
import 'package:flutter/material.dart';
import '../theme.dart';
import '../models.dart';
import '../services/auth_service.dart' show ApiException;
import 'widgets.dart' show CandelaButton, showToast;

/// Shows a dialog to report inappropriate content, users, or places
/// per FRONTEND_GUIDE.md §9 (POST /api/reports).
Future<bool?> showReportDialog(
  BuildContext context, {
  required String targetType,
  required String targetId,
  String? targetName,
}) {
  return showDialog<bool>(
    context: context,
    builder: (_) => _ReportDialog(
      targetType: targetType,
      targetId: targetId,
      targetName: targetName,
    ),
  );
}

class _ReportDialog extends ConsumerStatefulWidget {
  final String targetType;
  final String targetId;
  final String? targetName;

  const _ReportDialog({
    required this.targetType,
    required this.targetId,
    this.targetName,
  });

  @override
  ConsumerState<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends ConsumerState<_ReportDialog> {
  static const _reasons = [
    ('Contenido inapropiado', 'INAPPROPRIATE_CONTENT'),
    ('Acoso o intimidación', 'HARASSMENT'),
    ('Spam o publicidad', 'SPAM'),
    ('Contenido falso o engañoso', 'FAKE_CONTENT'),
    ('Otro motivo', 'OTHER'),
  ];

  String _selectedReason = 'INAPPROPRIATE_CONTENT';
  final _commentCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final commentText = _commentCtrl.text.trim();
      await ref
          .read(miscApiProvider)
          .createReport(
            CreateReportRequest(
              targetType: widget.targetType,
              targetId: widget.targetId,
              reason: _selectedReason,
              comment: commentText.isEmpty ? null : commentText,
            ),
          );
      if (!mounted) return;
      Navigator.pop(context, true);
      showToast(context, 'Gracias por avisarnos. Revisaremos el reporte.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showToast(context, e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showToast(context, 'No se pudo enviar el reporte. Inténtalo de nuevo.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    final typeLabel = switch (widget.targetType.toUpperCase()) {
      'PHOTO' => 'esta foto',
      'USER' =>
        widget.targetName != null ? '@${widget.targetName}' : 'este usuario',
      'PLACE' => widget.targetName ?? 'este lugar',
      _ => 'este contenido',
    };

    return AlertDialog(
      backgroundColor: p.s1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radiusSheet),
      ),
      title: Text(
        'Denunciar $typeLabel',
        style: candelaType(size: 17, weight: FontWeight.w500, color: p.t1),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ayúdanos a mantener la comunidad segura.',
              style: candelaType(size: 13, color: p.t2),
            ),
            const SizedBox(height: 14),
            Text(
              'Motivo',
              style: candelaType(
                size: 13,
                weight: FontWeight.w500,
                color: p.t2,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radiusMedium),
                border: Border.all(color: p.line2),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  value: _selectedReason,
                  dropdownColor: p.s1,
                  items: [
                    for (final (label, code) in _reasons)
                      DropdownMenuItem(
                        value: code,
                        child: Text(
                          label,
                          style: candelaType(size: 15, color: p.t1),
                        ),
                      ),
                  ],
                  onChanged: _submitting
                      ? null
                      : (v) {
                          if (v != null) setState(() => _selectedReason = v);
                        },
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Detalles adicionales (opcional)',
              style: candelaType(
                size: 13,
                weight: FontWeight.w500,
                color: p.t2,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _commentCtrl,
              maxLines: 3,
              enabled: !_submitting,
              style: candelaType(size: 15, color: p.t1),
              decoration: const InputDecoration(
                hintText: 'Cuéntanos qué sucedió...',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        CandelaButton(
          label: 'Enviar denuncia',
          height: 40,
          expand: false,
          loading: _submitting,
          onTap: _submitting ? null : _submit,
        ),
      ],
    );
  }
}
