import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../bloc/suggestion_service_bloc.dart';
import '../bloc/suggestion_service_event.dart';
import '../bloc/suggestion_service_state.dart';
import '../data/support_repository.dart';

class SuggestionServicePage extends StatelessWidget {
  const SuggestionServicePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SuggestionServiceBloc(
        repository: context.read<SupportRepository>(),
      )..add(const SuggestionServiceStarted()),
      child: const _SuggestionServiceView(),
    );
  }
}

class _SuggestionServiceView extends StatefulWidget {
  const _SuggestionServiceView();

  @override
  State<_SuggestionServiceView> createState() => _SuggestionServiceViewState();
}

class _SuggestionServiceViewState extends State<_SuggestionServiceView>
    with WidgetsBindingObserver {
  final _descCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<SuggestionServiceBloc>().add(
        const SuggestionServiceResumed(),
      );
    }
  }

  void _submit() {
    final description = _descCtrl.text.trim();
    FocusScope.of(context).unfocus();

    if (description.length < SuggestionServiceBloc.minDescriptionLength) {
      _showSnackBar('Escribe al menos 3 caracteres');
      return;
    }

    context.read<SuggestionServiceBloc>().add(
      SuggestionServiceSubmitted(description),
    );
  }

  void _onStateChange(SuggestionServiceState state) {
    if (state.status == SuggestionServiceStatus.sent) {
      _descCtrl.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Â¡Gracias por tu sugerencia!'),
            backgroundColor: Color(0xFF4CAF50),
          ),
        );
      return;
    }

    if (state.status == SuggestionServiceStatus.failure &&
        state.errorMessage != null) {
      _showSnackBar(state.errorMessage!);
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SuggestionServiceBloc, SuggestionServiceState>(
      listenWhen: (previous, current) =>
          previous.status != current.status ||
          previous.errorId != current.errorId,
      listener: (context, state) => _onStateChange(state),
      child: Scaffold(
        appBar: AppBar(title: const Text('Servicio')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSizes.paddingL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Â¿QuÃ© servicio le gustarÃ­a encontrar?',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSizes.paddingS),
                Text(
                  'CuÇ¸ntanos quÇ¸ servicio buscas y no encontraste en Colabs.',
                  style: TextStyle(color: context.colors.textSecondary),
                ),
                const SizedBox(height: AppSizes.paddingXL),
                TextField(
                  controller: _descCtrl,
                  minLines: 5,
                  maxLines: 5,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(
                      SuggestionServiceBloc.maxDescriptionLength,
                    ),
                  ],
                  decoration: const InputDecoration(
                    hintText: 'Ej: Servicio de fotografÃ­a para eventos...',
                  ),
                ),
                const SizedBox(height: AppSizes.paddingS),
                Text(
                  'M��nimo 3 caracteres y mǭximo 500.',
                  style: TextStyle(
                    color: context.colors.textSecondary,
                    fontSize: AppSizes.fontS,
                  ),
                ),
                const SizedBox(height: AppSizes.paddingL),
                BlocBuilder<SuggestionServiceBloc, SuggestionServiceState>(
                  builder: (context, state) => _SubmitButton(
                    state: state,
                    onPressed: _submit,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubmitButton extends StatelessWidget {
  final SuggestionServiceState state;
  final VoidCallback onPressed;

  const _SubmitButton({required this.state, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    final isBusy =
        state.status == SuggestionServiceStatus.loading || state.isSending;
    final isBlocked =
        isBusy ||
        state.status == SuggestionServiceStatus.sent ||
        state.isCooldown;

    return SizedBox(
      width: double.infinity,
      height: AppSizes.buttonHeight,
      child: ElevatedButton(
        onPressed: isBlocked ? null : onPressed,
        style: ElevatedButton.styleFrom(
          padding: EdgeInsets.zero,
          backgroundColor: primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: state.isCooldown
              ? primary.withValues(alpha: 0.35)
              : primary,
          disabledForegroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSizes.radiusL),
          ),
        ),
        child: isBusy
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : state.isCooldown
                ? _CooldownContent(
                    primary: primary,
                    progress: state.cooldownProgress,
                    label:
                        'Enviar otra en ${_formatCooldown(state.remainingSeconds)}',
                  )
                : const Text('Enviar sugerencia'),
      ),
    );
  }
}

class _CooldownContent extends StatelessWidget {
  final Color primary;
  final double progress;
  final String label;

  const _CooldownContent({
    required this.primary,
    required this.progress,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.radiusL),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progress,
              heightFactor: 1,
              child: ColoredBox(color: primary),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSizes.paddingM),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppSizes.fontM,
                    fontWeight: FontWeight.w600,
                    shadows: [
                      Shadow(color: Colors.black54, blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _formatCooldown(int seconds) {
  final safeSeconds = seconds < 0 ? 0 : seconds;
  final hours = safeSeconds ~/ 3600;
  final minutes = (safeSeconds % 3600) ~/ 60;
  final remainingSeconds = safeSeconds % 60;

  if (hours >= 1) {
    return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
  }

  return '${minutes.toString().padLeft(2, '0')}:'
      '${remainingSeconds.toString().padLeft(2, '0')}';
}


