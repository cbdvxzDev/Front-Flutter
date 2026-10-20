import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:royal_airlines/core/animations/app_motion.dart';
import 'package:royal_airlines/core/theme/app_colors.dart';
import 'package:royal_airlines/core/theme/app_spacing.dart';
import 'package:royal_airlines/core/theme/app_theme.dart';
import 'package:royal_airlines/features/traveler_profile/controller/traveler_preferences_controller.dart';
import 'package:royal_airlines/features/traveler_profile/widgets/preferences_status_card.dart';
import 'package:royal_airlines/models/travel_class.dart';
import 'package:royal_airlines/models/traveler_preferences_model.dart';
import 'package:royal_airlines/shared/widgets/custom_button.dart';
import 'package:royal_airlines/shared/widgets/custom_textfield.dart';
import 'package:royal_airlines/shared/widgets/fade_slide_in.dart';
import 'package:royal_airlines/shared/widgets/section_title.dart';

/// PreferencesSheet
/// ----------------
/// Bottom sheet para declarar/editar las preferencias de viaje
/// (intereses, presupuesto, meses, estilo y clase). Sigue el patrón de
/// `EditProfileSheet`: [StatefulWidget] con [Form], validadores por
/// campo y guardado asíncrono.
///
/// Distingue mensajes de datos INVÁLIDOS (bloquean el guardado, en
/// rojo) de datos INCOMPLETOS (campos opcionales vacíos: nunca se
/// muestran como error).
///
/// El [TravelerPreferencesController] se recibe por parámetro porque
/// este sheet se abre bajo el Navigator raíz, fuera del subtree donde
/// vive el provider scoped de la pestaña "Para ti".
class PreferencesSheet extends StatefulWidget {
  const PreferencesSheet({super.key, required this.controller});

  final TravelerPreferencesController controller;

  @override
  State<PreferencesSheet> createState() => _PreferencesSheetState();
}

class _PreferencesSheetState extends State<PreferencesSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _minController;
  late final TextEditingController _maxController;

  final Set<TravelInterest> _selectedInterests = {};
  final Set<int> _selectedMonths = {};
  TravelStyle? _selectedStyle;
  TravelClass? _selectedClass;

  bool _isSaving = false;
  String? _errorMessage;
  String? _interestsError;

  @override
  void initState() {
    super.initState();
    final prefs = widget.controller.preferences;
    _selectedInterests.addAll(prefs.interests);
    _selectedMonths.addAll(prefs.preferredMonths);
    _selectedStyle = prefs.style;
    _selectedClass = prefs.preferredClass;
    _minController = TextEditingController(
      text: prefs.budgetMin > 0 ? prefs.budgetMin.round().toString() : '',
    );
    _maxController = TextEditingController(
      text: prefs.budgetMax > 0 ? prefs.budgetMax.round().toString() : '',
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  String? _validateBudgetMin(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || value < 0) {
      return 'Ingresa un monto válido';
    }
    return null;
  }

  String? _validateBudgetMax(String? raw) {
    final text = (raw ?? '').trim();
    if (text.isEmpty) return 'Indica tu presupuesto máximo';
    final value = double.tryParse(text);
    if (value == null || value < 0) return 'Ingresa un monto válido';
    final minValue = double.tryParse(_minController.text.trim()) ?? 0;
    if (value < minValue) {
      return 'Debe ser mayor o igual al mínimo';
    }
    return null;
  }

  Future<void> _handleSave() async {
    setState(() => _interestsError = null);

    final formIsValid = _formKey.currentState?.validate() ?? false;
    if (_selectedInterests.isEmpty) {
      setState(() {
        _interestsError = 'Selecciona al menos un tipo de viaje.';
      });
    }
    if (!formIsValid || _selectedInterests.isEmpty) return;

    final candidate = TravelerPreferencesModel(
      interests: _selectedInterests.toList()
        ..sort((a, b) => a.index.compareTo(b.index)),
      budgetMin: double.tryParse(_minController.text.trim()) ?? 0,
      budgetMax: double.tryParse(_maxController.text.trim()) ?? 0,
      preferredMonths: _selectedMonths.toList()..sort(),
      style: _selectedStyle,
      preferredClass: _selectedClass,
    );

    setState(() => _isSaving = true);
    final saved = await widget.controller.save(candidate);
    if (!mounted) return;

    if (saved) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preferencias guardadas'),
          backgroundColor: AppColors.success,
        ),
      );
    } else {
      setState(() {
        _errorMessage = widget.controller.errorMessage ??
            'No se pudieron guardar tus preferencias.';
      });
    }
    if (mounted) setState(() => _isSaving = false);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: AnimatedPadding(
        duration: AppMotion.fast,
        curve: AppMotion.standard,
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppSpacing.radiusXl),
            ),
            boxShadow: AppShadows.floating,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              AppSpacing.lg,
              AppSpacing.screenPadding,
              AppSpacing.xxl,
            ),
            child: Form(
              key: _formKey,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 5,
                      decoration: BoxDecoration(
                        color: AppColors.divider,
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const FadeSlideIn(
                    child: _SheetHeader(),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    child: _errorMessage == null
                        ? const SizedBox.shrink(key: ValueKey('empty-error'))
                        : Padding(
                            key: ValueKey(_errorMessage),
                            padding:
                                const EdgeInsets.only(bottom: AppSpacing.lg),
                            child: _ErrorBanner(message: _errorMessage!),
                          ),
                  ),
                  FadeSlideIn(
                    index: 1,
                    child: _SectionBlock(
                      title: 'Tipos de viaje',
                      isRequired: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              for (final interest in TravelInterest.values)
                                _ToggleChip(
                                  label: interest.label,
                                  selected:
                                      _selectedInterests.contains(interest),
                                  onTap: _isSaving
                                      ? null
                                      : () => setState(() {
                                            if (_selectedInterests
                                                .contains(interest)) {
                                              _selectedInterests
                                                  .remove(interest);
                                            } else {
                                              _selectedInterests.add(interest);
                                            }
                                          }),
                                ),
                            ],
                          ),
                          if (_interestsError != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              _interestsError!,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.error,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    index: 2,
                    child: _SectionBlock(
                      title: 'Presupuesto por viaje (COP)',
                      isRequired: true,
                      child: Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _minController,
                              label: 'Mínimo',
                              hint: 'Ej. 800000',
                              icon: Icons.sell_outlined,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              validator: _validateBudgetMin,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: CustomTextField(
                              controller: _maxController,
                              label: 'Máximo',
                              hint: 'Ej. 2500000',
                              icon: Icons.payments_outlined,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              validator: _validateBudgetMax,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    index: 3,
                    child: _SectionBlock(
                      title: 'Meses en los que puedes viajar',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Opcional, pero ayuda a recomendar destinos en temporada.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              for (var month = 1; month <= 12; month++)
                                _ToggleChip(
                                  label: MonthLabels.short[month - 1],
                                  selected: _selectedMonths.contains(month),
                                  onTap: _isSaving
                                      ? null
                                      : () => setState(() {
                                            if (_selectedMonths
                                                .contains(month)) {
                                              _selectedMonths.remove(month);
                                            } else {
                                              _selectedMonths.add(month);
                                            }
                                          }),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    index: 4,
                    child: _SectionBlock(
                      title: 'Estilo de viaje',
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final style in TravelStyle.values)
                            _ToggleChip(
                              label: style.label,
                              selected: _selectedStyle == style,
                              onTap: _isSaving
                                  ? null
                                  : () => setState(() {
                                        _selectedStyle = _selectedStyle == style
                                            ? null
                                            : style;
                                      }),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  FadeSlideIn(
                    index: 5,
                    child: _SectionBlock(
                      title: 'Clase preferida',
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final travelClass in TravelClass.values)
                            _ToggleChip(
                              label: travelClass.shortLabel,
                              selected: _selectedClass == travelClass,
                              onTap: _isSaving
                                  ? null
                                  : () => setState(() {
                                        _selectedClass =
                                            _selectedClass == travelClass
                                                ? null
                                                : travelClass;
                                      }),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  CustomButton(
                    label: 'Guardar preferencias',
                    icon: Icons.check_rounded,
                    isLoading: _isSaving,
                    onPressed: _handleSave,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.tune_rounded,
            color: AppColors.gold,
            size: 22,
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Preferencias de viaje',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Los intereses y el presupuesto son obligatorios; el resto '
                'puedes dejarlo para después.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionBlock extends StatelessWidget {
  const _SectionBlock({
    required this.title,
    required this.child,
    this.isRequired = false,
  });

  final String title;
  final Widget child;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: SectionTitle(title: title)),
            if (isRequired)
              const Text(
                'Obligatorio',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textTertiary,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        child,
      ],
    );
  }
}

class _ToggleChip extends StatelessWidget {
  const _ToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.standard,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.10)
                : AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.primary : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 18, color: AppColors.error),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
