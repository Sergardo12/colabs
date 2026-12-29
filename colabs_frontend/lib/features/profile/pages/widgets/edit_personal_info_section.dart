import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class EditPersonalInfoSection extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController lastNameController;
  final TextEditingController phoneController;
  final TextEditingController dateBirthController;
  final String? selectedGender;
  final ValueChanged<String?> onGenderChanged;

  const EditPersonalInfoSection({
    super.key,
    required this.nameController,
    required this.lastNameController,
    required this.phoneController,
    required this.dateBirthController,
    required this.selectedGender,
    required this.onGenderChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Información personal',
          style: TextStyle(
            color:      context.colors.textPrimary,
            fontSize:   AppSizes.fontL,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller:  nameController,
          decoration: InputDecoration(
            hintText:   'Nombre',
            prefixIcon: Icon(Icons.person_outline, color: context.colors.textSecondary),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller:  lastNameController,
          decoration: InputDecoration(
            hintText:   'Apellido',
            prefixIcon: Icon(Icons.person_outline, color: context.colors.textSecondary),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller:   phoneController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            hintText:   'Teléfono',
            prefixIcon: Icon(Icons.phone_outlined, color: context.colors.textSecondary),
          ),
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return 'Requerido';
            if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(value)) {
              return 'Número de teléfono inválido';
            }
            return null;
          },
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller:   dateBirthController,
          readOnly:     true,
          decoration: InputDecoration(
            hintText:   'Fecha de nacimiento (YYYY-MM-DD)',
            prefixIcon: Icon(Icons.calendar_today_outlined, color: context.colors.textSecondary),
            suffixIcon: Icon(Icons.calendar_month_outlined, color: context.colors.textSecondary),
          ),
          onTap: () async {
            final now = DateTime.now();
            final current = DateTime.tryParse(dateBirthController.text.trim());
            final firstDate = DateTime(1900);
            final initial = current != null &&
                    !current.isAfter(now) &&
                    !current.isBefore(firstDate)
                ? current
                : DateTime(now.year - 18, now.month, now.day);
            final picked = await showDatePicker(
              context:     context,
              initialDate: initial,
              firstDate:   firstDate,
              lastDate:    now,
            );
            if (picked != null) {
              dateBirthController.text = _formatIsoDate(picked);
            }
          },
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return null;
            final parsed = DateTime.tryParse(value);
            if (parsed == null || _formatIsoDate(parsed) != value) {
              return 'Fecha inválida (YYYY-MM-DD)';
            }
            if (parsed.isAfter(DateTime.now())) {
              return 'La fecha no puede ser futura';
            }
            return null;
          },
        ),
        const SizedBox(height: AppSizes.paddingM),
        DropdownButtonFormField<String>(
          value: selectedGender,
          decoration: InputDecoration(
            hintText:   'Género',
            prefixIcon: Icon(Icons.wc_outlined, color: context.colors.textSecondary),
          ),
          items: const [
            DropdownMenuItem(value: 'male',   child: Text('Masculino')),
            DropdownMenuItem(value: 'female', child: Text('Femenino')),
            DropdownMenuItem(value: 'other',  child: Text('Otro')),
          ],
          onChanged: onGenderChanged,
        ),
      ],
    );
  }

  String _formatIsoDate(DateTime date) {
    final year  = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day   = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
