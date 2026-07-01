import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/diagnosis_model.dart';
import '../models/therapy_model.dart';
import '../l10n/app_localizations.dart';
import '../utils/app_theme.dart';
import 'custom_text_field.dart';
import 'form_label.dart';

class PatientMedicalInfoSection extends StatelessWidget {
  final TextEditingController medicalHistoryController;
  final List<DiagnosisModel> previousDiagnoses;
  final List<TherapyModel> previousTherapies;
  final TextEditingController therapyController;
  final VoidCallback onAddDiagnosisPressed;
  final VoidCallback onAddTherapyPressed;
  final DateTime? selectedNextAppointment;
  final Function({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    required Function(DateTime) onDateSelected,
  }) onSelectDate;
  final VoidCallback onAppointmentsPressed;

  const PatientMedicalInfoSection({
    super.key,
    required this.medicalHistoryController,
    required this.previousDiagnoses,
    required this.previousTherapies,
    required this.therapyController,
    required this.onAddDiagnosisPressed,
    required this.onAddTherapyPressed,
    required this.selectedNextAppointment,
    required this.onSelectDate,
    required this.onAppointmentsPressed,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Medicinska historija
        FormLabel(text: l10n.medicalHistory),
        if (previousDiagnoses.isNotEmpty) ...[
          ...previousDiagnoses.map((diagnosis) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.45),
                  ),
                ),
                child: Text(
                  diagnosis.diagnosisName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppSpacing.fontSizeMd,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.sm),
        ],
        CustomTextField(
          controller: medicalHistoryController,
          hintText: l10n.enterDiagnosis,
          maxLines: 1,
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onAddDiagnosisPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD0D5DB),
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
            child: const Text(
              '+',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Terapije
        FormLabel(text: l10n.therapies),
        if (previousTherapies.isNotEmpty) ...[
          ...previousTherapies.map((therapy) {
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: AppColors.primary.withOpacity(0.45),
                  ),
                ),
                child: Text(
                  therapy.therapyName,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: AppSpacing.fontSizeMd,
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.sm),
        ],
        CustomTextField(
          controller: therapyController,
          hintText: l10n.enterTherapy,
          maxLines: 1,
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: onAddTherapyPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFD0D5DB),
              foregroundColor: AppColors.textPrimary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
            child: const Text(
              '+',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),

        // Naredni zakazan termin
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FormLabel(text: l10n.nextAppointment),
                  InkWell(
                    onTap: () => onSelectDate(
                      context: context,
                      initialDate: selectedNextAppointment ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime(2100),
                      onDateSelected: (date) {
                        // Date is handled in parent widget
                      },
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.border),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            selectedNextAppointment != null
                                ? DateFormat('dd/MM/yyyy').format(selectedNextAppointment!)
                                : '21/11/2024',
                            style: TextStyle(
                              color: selectedNextAppointment != null
                                  ? AppColors.textPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                          Icon(
                            Icons.calendar_today,
                            color: AppColors.primary,
                            size: AppSpacing.md + 4,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            ElevatedButton(
              onPressed: onAppointmentsPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                ),
              ),
              child: Text(
                l10n.appointments.toUpperCase(),
                style: const TextStyle(
                  color: AppColors.textOnPrimary,
                  fontSize: AppSpacing.md,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
