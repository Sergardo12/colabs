import 'package:flutter/material.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';

class EditColabInfoSection extends StatelessWidget {
  final TextEditingController descriptionController;
  final TextEditingController experienceController;
  final TextEditingController certificationsController;

  const EditColabInfoSection({
    super.key,
    required this.descriptionController,
    required this.experienceController,
    required this.certificationsController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Perfil de colaborador',
          style: TextStyle(
            color:      context.colors.textPrimary,
            fontSize:   AppSizes.fontL,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller: descriptionController,
          maxLines:   3,
          decoration: InputDecoration(
            hintText:           'Descripción de tus servicios',
            alignLabelWithHint: true,
            prefixIcon: Padding(
              padding: const EdgeInsets.only(bottom: 48),
              child: Icon(Icons.description_outlined, color: context.colors.textSecondary),
            ),
          ),
          validator: (v) {
            final value = v?.trim() ?? '';
            if (value.isEmpty) return 'Requerido';
            if (value.length < 10) return 'Mínimo 10 caracteres';
            return null;
          },
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller: experienceController,
          decoration: InputDecoration(
            hintText:   'Años de experiencia',
            prefixIcon: Icon(Icons.work_outline, color: context.colors.textSecondary),
          ),
          validator: (v) => v == null || v.trim().isEmpty ? 'Requerido' : null,
        ),
        const SizedBox(height: AppSizes.paddingM),
        TextFormField(
          controller: certificationsController,
          decoration: InputDecoration(
            hintText:   'Certificaciones (opcional)',
            prefixIcon: Icon(Icons.verified_outlined, color: context.colors.textSecondary),
          ),
        ),
      ],
    );
  }
}
