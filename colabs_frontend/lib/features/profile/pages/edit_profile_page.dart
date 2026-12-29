import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../bloc/edit_profile_bloc.dart';
import '../bloc/edit_profile_event.dart';
import '../bloc/edit_profile_state.dart';
import 'widgets/edit_personal_info_section.dart';
import 'widgets/edit_colab_info_section.dart';
import 'widgets/edit_occupations_section.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey         = GlobalKey<FormState>();
  final _nameCtrl        = TextEditingController();
  final _lastNameCtrl    = TextEditingController();
  final _phoneCtrl       = TextEditingController();
  final _dateBirthCtrl   = TextEditingController();
  final _descriptionCtrl = TextEditingController();
  final _experienceCtrl  = TextEditingController();
  final _certCtrl        = TextEditingController();

  String? _selectedGender;
  final List<String> _selectedOccupationIds = [];
  bool _controllersInitialized = false;

  @override
  void initState() {
    super.initState();
    context.read<EditProfileBloc>().add(const EditProfileLoadRequested());
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _lastNameCtrl.dispose();
    _phoneCtrl.dispose();
    _dateBirthCtrl.dispose();
    _descriptionCtrl.dispose();
    _experienceCtrl.dispose();
    _certCtrl.dispose();
    super.dispose();
  }

  void _initializeControllers(EditProfileLoaded state) {
    if (_controllersInitialized) return;
    _controllersInitialized = true;

    _nameCtrl.text      = state.user.name;
    _lastNameCtrl.text  = state.user.lastName;
    _phoneCtrl.text     = state.user.phoneNumber;
    _dateBirthCtrl.text = state.user.dateBirth ?? '';
    const allowedGenders = ['male', 'female', 'other'];
    _selectedGender = allowedGenders.contains(state.user.gender)
        ? state.user.gender
        : null;

    final colab = state.colab;
    if (colab != null) {
      _descriptionCtrl.text = colab.description;
      _experienceCtrl.text  = colab.experience;
      _selectedOccupationIds
        ..clear()
        ..addAll(colab.occupations.map((o) => o.id));
    }
  }

  void _onSubmit(EditProfileLoaded state) {
    if (state.isColab && _selectedOccupationIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Selecciona al menos una ocupación'),
          backgroundColor: context.colors.error,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    final dateBirth = _dateBirthCtrl.text.trim();
    final cert      = _certCtrl.text.trim();
    final isColab   = state.isColab;

    context.read<EditProfileBloc>().add(
      EditProfileSubmitted(
        name:        _nameCtrl.text.trim(),
        lastName:    _lastNameCtrl.text.trim(),
        phoneNumber: _phoneCtrl.text.trim(),
        dateBirth:   dateBirth.isEmpty ? null : dateBirth,
        gender:      _selectedGender,
        description: isColab ? _descriptionCtrl.text.trim() : null,
        experience:  isColab ? _experienceCtrl.text.trim() : null,
        certifications: isColab ? (cert.isEmpty ? null : cert) : null,
        occupationIds:  isColab ? List<String>.from(_selectedOccupationIds) : const [],
      ),
    );
  }

  void _toggleOccupation(String id) {
    setState(() {
      if (_selectedOccupationIds.contains(id)) {
        _selectedOccupationIds.remove(id);
      } else {
        _selectedOccupationIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<EditProfileBloc, EditProfileState>(
      listener: (context, state) {
        if (state is EditProfileSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Perfil actualizado correctamente'),
              backgroundColor: context.colors.primary,
            ),
          );
          Navigator.pop(context, true);
        }
        if (state is EditProfileError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: context.colors.error,
            ),
          );
        }
        if (state is EditProfileSubmitFailure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.message),
              backgroundColor: context.colors.error,
            ),
          );
        }
      },
      child: Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(
          backgroundColor: context.colors.surface,
          elevation:       0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: context.colors.textPrimary),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            'Editar perfil',
            style: TextStyle(
              color:      context.colors.textPrimary,
              fontSize:   AppSizes.fontXL,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: BlocBuilder<EditProfileBloc, EditProfileState>(
          builder: (context, state) {
            if (state is EditProfileLoading || state is EditProfileSubmitting) {
              return Center(
                child: CircularProgressIndicator(color: context.colors.primary),
              );
            }

            if (state is EditProfileError) {
              return Center(
                child: Text(
                  state.message,
                  style: TextStyle(color: context.colors.error),
                ),
              );
            }

            if (state is EditProfileLoaded) {
              _initializeControllers(state);
              return _buildForm(state);
            }

            if (state is EditProfileSubmitFailure) {
              return _buildForm(state.loaded);
            }

            return const SizedBox.shrink();
          },
        ),
      ),
    );
  }

  Widget _buildForm(EditProfileLoaded state) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSizes.paddingL),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EditPersonalInfoSection(
              nameController:      _nameCtrl,
              lastNameController:  _lastNameCtrl,
              phoneController:     _phoneCtrl,
              dateBirthController: _dateBirthCtrl,
              selectedGender:      _selectedGender,
              onGenderChanged:     (v) => setState(() => _selectedGender = v),
            ),
            if (state.isColab) ...[
              const SizedBox(height: AppSizes.paddingL),
              EditColabInfoSection(
                descriptionController: _descriptionCtrl,
                experienceController:  _experienceCtrl,
                certificationsController: _certCtrl,
              ),
              const SizedBox(height: AppSizes.paddingL),
              EditOccupationsSection(
                occupations:       state.availableOccupations,
                selectedIds:       _selectedOccupationIds,
                onToggle:          _toggleOccupation,
              ),
            ],
            const SizedBox(height: AppSizes.paddingXL),
            SizedBox(
              width:  double.infinity,
              height: AppSizes.buttonHeight,
              child: ElevatedButton(
                onPressed: () => _onSubmit(state),
                child: Text(
                  'Guardar cambios',
                  style: TextStyle(
                    color:      context.colors.white,
                    fontSize:   AppSizes.fontL,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSizes.paddingXL),
          ],
        ),
      ),
    );
  }
}
