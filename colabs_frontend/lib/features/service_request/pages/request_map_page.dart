import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/map_styles.dart';
import '../../profile/models/occupation_model.dart';
import '../bloc/request_map_bloc.dart';
import '../bloc/request_map_event.dart';
import '../bloc/request_map_state.dart';
import '../bloc/service_request_bloc.dart';
import '../bloc/service_request_event.dart';
import '../bloc/service_request_state.dart';
import '../models/address_suggestion.dart';


class RequestMapPage extends StatefulWidget {
  final OccupationItem? preselectedOccupation;
  final String? prefilledDirection;

  const RequestMapPage({
    super.key,
    this.preselectedOccupation,
    this.prefilledDirection,
  });

  @override
  State<RequestMapPage> createState() => _RequestMapPageState();
}

class _RequestMapPageState extends State<RequestMapPage>
    with WidgetsBindingObserver {
  GoogleMapController? _mapController;
  final TextEditingController _directionCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  OccupationItem? _selectedOccupation;
  Timer? _cameraIdleDebounce;
  bool _ignoreAddressChange = false;
  bool _programmaticMove = false;
  int _lastCameraMoveId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final bloc = context.read<RequestMapBloc>();
    bloc.add(const OccupationsLoadRequested());
    bloc.add(
      MapStarted(
        prefilledDirection: widget.prefilledDirection,
        fetchCurrentLocation: (widget.prefilledDirection ?? '').trim().isEmpty,
      ),
    );
    _preselectFromWidget();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<RequestMapBloc>().add(const LocationSettingsReturned());
    }
  }

  void _preselectFromWidget() {
    final pre = widget.preselectedOccupation;
    if (pre == null || _selectedOccupation != null) return;
    final state = context.read<RequestMapBloc>().state;
    if (state.occupationsStatus != OccupationsStatus.loaded ||
        state.occupations.isEmpty) {
      return;
    }
    setState(() {
      _selectedOccupation = state.occupations.firstWhere(
        (o) => o.id == pre.id,
        orElse: () => state.occupations.first,
      );
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraIdleDebounce?.cancel();
    _directionCtrl.dispose();
    _descCtrl.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _moveCamera(RequestMapState state) {
    final lat = state.cameraTargetLat;
    final lng = state.cameraTargetLng;
    if (lat == null || lng == null) return;
    _programmaticMove = true;
    _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: LatLng(lat, lng), zoom: state.cameraZoom),
      ),
    );
  }

  void _syncDirectionText(String address) {
    if (_directionCtrl.text == address) return;
    _ignoreAddressChange = true;
    _directionCtrl.value = TextEditingValue(
      text: address,
      selection: TextSelection.collapsed(offset: address.length),
    );
    _ignoreAddressChange = false;
  }

  void _onDirectionChanged(String query) {
    if (_ignoreAddressChange) return;
    context.read<RequestMapBloc>().add(AddressQueryChanged(query));
  }

  void _onSuggestionTap(AddressSuggestion item) {
    FocusScope.of(context).unfocus();
    context.read<RequestMapBloc>().add(
          SuggestionSelected(placeId: item.placeId, fullText: item.fullText),
        );
  }

  void _showOccupationPicker() {
    final state = context.read<RequestMapBloc>().state;
    final occupations = state.occupations;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.textSecondary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '¿Qué servicio necesitas?',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: occupations.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No hay ocupaciones disponibles'),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: occupations.length,
                    itemBuilder: (_, index) {
                      final o = occupations[index];
                      return ListTile(
                        leading: const Icon(Icons.build_outlined, size: 20),
                        title: Text(o.name),
                        trailing: _selectedOccupation?.id == o.id
                            ? Icon(Icons.check, color: context.colors.primary)
                            : null,
                        onTap: () {
                          setState(() => _selectedOccupation = o);
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  void _onSubmit(RequestMapState mapState) {
    if (_selectedOccupation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona una ocupación')),
      );
      return;
    }
    if (_directionCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ingresa la dirección')),
      );
      return;
    }
    if (_descCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Describe qué necesitas')),
      );
      return;
    }
    if (!mapState.canSubmit) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            mapState.submitBlockReason ??
                'Confirma el punto moviendo el pin o eligiendo una sugerencia.',
          ),
        ),
      );
      return;
    }

    context.read<ServiceRequestBloc>().add(
          CreateRequestRequested(
            lat: mapState.pinLat,
            lng: mapState.pinLng,
            direction: _directionCtrl.text.trim(),
            occupationId: _selectedOccupation!.id,
            description: _descCtrl.text.trim(),
          ),
        );
  }

  SnackBarAction? _locationAction(RequestMapState state) {
    switch (state.locationAction) {
      case LocationAction.retry:
        return SnackBarAction(
          label: 'Reintentar',
          onPressed: () =>
              context.read<RequestMapBloc>().add(const CurrentLocationRequested()),
        );
      case LocationAction.openAppSettings:
        return SnackBarAction(
          label: 'Abrir ajustes',
          onPressed: () => context
              .read<RequestMapBloc>()
              .add(const LocationSettingsRequested(LocationSettingsTarget.app)),
        );
      case LocationAction.openLocationSettings:
        return SnackBarAction(
          label: 'Activar GPS',
          onPressed: () => context.read<RequestMapBloc>().add(
                const LocationSettingsRequested(LocationSettingsTarget.system),
              ),
        );
      case LocationAction.none:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BlocListener<RequestMapBloc, RequestMapState>(
      listenWhen: (p, c) =>
          c.occupationsStatus == OccupationsStatus.loaded &&
              p.occupationsStatus != OccupationsStatus.loaded ||
          c.cameraMoveId != p.cameraMoveId ||
          c.address != p.address ||
          c.infoMessageId != p.infoMessageId,
      listener: (context, state) {
        if (state.occupationsStatus == OccupationsStatus.loaded) {
          _preselectFromWidget();
        }
        if (state.cameraMoveId != _lastCameraMoveId) {
          _lastCameraMoveId = state.cameraMoveId;
          _moveCamera(state);
        }
        if (state.address.isNotEmpty || state.address != _directionCtrl.text) {
          _syncDirectionText(state.address);
        }
        if (state.infoMessage != null &&
            state.infoMessage!.isNotEmpty &&
            state.infoMessageId != 0) {
          final action = _locationAction(state);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.infoMessage!), action: action),
          );
        }
      },
      child: BlocListener<ServiceRequestBloc, ServiceRequestState>(
        listener: (context, state) {
          if (state is ServiceRequestCreated) {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('¡Solicitud enviada! Buscando colaboradores...'),
                backgroundColor: Color(0xFF4CAF50),
              ),
            );
          }
          if (state is ServiceRequestError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          appBar: AppBar(title: const Text('¿Dónde necesitas el servicio?')),
          body: BlocBuilder<RequestMapBloc, RequestMapState>(
            builder: (context, mapState) {
              if (!mapState.showMap) {
                final text = mapState.loadingLocation
                    ? 'Obteniendo tu ubicación...'
                    : (mapState.loadingAddress
                        ? 'Buscando dirección...'
                        : 'Cargando mapa...');
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: context.colors.primary),
                      const SizedBox(height: 16),
                      Text(text, style: TextStyle(color: context.colors.textSecondary)),
                    ],
                  ),
                );
              }
              final panelHeight = MediaQuery.sizeOf(context).height * 0.365;
              final keyboard = MediaQuery.viewInsetsOf(context).bottom;
              final maxPanelHeight = MediaQuery.sizeOf(context).height -
                  MediaQuery.paddingOf(context).top -
                  kToolbarHeight -
                  keyboard -
                  24;
              final effectivePanelHeight =
                  maxPanelHeight < panelHeight ? maxPanelHeight : panelHeight;
              return Stack(
                children: [
                  Positioned.fill(
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: LatLng(mapState.pinLat, mapState.pinLng),
                        zoom: mapState.cameraZoom,
                      ),
                      style: isDark ? MapStyles.dark : MapStyles.light,
                      onMapCreated: (controller) {
                        _mapController = controller;
                        if (mapState.cameraTargetLat != null) {
                          _moveCamera(mapState);
                        }
                      },
                      onCameraMove: (position) {
                        if (_programmaticMove) return;
                        context.read<RequestMapBloc>().add(
                              MapCameraMoved(
                                lat: position.target.latitude,
                                lng: position.target.longitude,
                              ),
                            );
                      },
                      onCameraIdle: () {
                        final wasProgrammatic = _programmaticMove;
                        _programmaticMove = false;
                        _cameraIdleDebounce?.cancel();
                        _cameraIdleDebounce = Timer(
                          const Duration(milliseconds: 250),
                          () {
                            if (!mounted) return;
                            final state = context.read<RequestMapBloc>().state;
                            if (wasProgrammatic &&
                                !state.hasUserInteracted &&
                                (state.locationIssue == LocationIssue.approximate ||
                                    state.usingFallbackLocation ||
                                    state.requiresConfirmedPoint)) {
                              return;
                            }
                            context.read<RequestMapBloc>().add(const MapCameraIdle());
                          },
                        );
                      },
                      myLocationEnabled: false,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      mapToolbarEnabled: false,
                      compassEnabled: false,
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Align(
                        alignment: const Alignment(0, -0.3),
                        child: Icon(
                          Icons.location_pin,
                          color: const Color(0xFFFF6200),
                          size: 48,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 16,
                    bottom: effectivePanelHeight + 16,
                    child: FloatingActionButton.small(
                      heroTag: 'location',
                      onPressed: () => context
                          .read<RequestMapBloc>()
                          .add(const CurrentLocationRequested(force: true)),
                      backgroundColor: context.colors.surface,
                      child: Icon(Icons.my_location, color: context.colors.primary),
                    ),
                  ),
                  if (mapState.loadingLocation)
                    Positioned.fill(
                      child: ColoredBox(
                        color: context.colors.surface.withValues(alpha: 0.8),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: context.colors.primary,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: keyboard,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: effectivePanelHeight,
                        maxHeight: effectivePanelHeight,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: context.colors.surface,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1A000000),
                              blurRadius: 20,
                              offset: Offset(0, -4),
                            ),
                          ],
                        ),
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                            child: SingleChildScrollView(
                              child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Center(
                                  child: Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: context.colors.textSecondary
                                          .withValues(alpha: 0.3),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                GestureDetector(
                                  onTap: _showOccupationPicker,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: context.colors.quotePanelBackground,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(Icons.build_outlined,
                                            color: context.colors.textSecondary),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Text(
                                            _selectedOccupation?.name ??
                                                '¿Qué servicio necesitas?',
                                            style: TextStyle(
                                              color: _selectedOccupation != null
                                                  ? context.colors.textPrimary
                                                  : context.colors.textSecondary,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        Icon(Icons.keyboard_arrow_down,
                                            color: context.colors.textSecondary),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _directionCtrl,
                                  onChanged: _onDirectionChanged,
                                  textInputAction: TextInputAction.search,
                                  decoration: InputDecoration(
                                    hintText: 'Dirección exacta',
                                    prefixIcon: const Icon(Icons.location_on_outlined),
                                    suffixIcon: (mapState.loadingAddress || mapState.loadingSuggestions)
                                        ? const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: Padding(
                                              padding: EdgeInsets.all(12),
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                          )
                                        : null,
                                  ),
                                ),
                                if (mapState.showSuggestions)
                                  Container(
                                    constraints: const BoxConstraints(maxHeight: 150),
                                    decoration: BoxDecoration(
                                      color: context.colors.surface,
                                      borderRadius: BorderRadius.circular(8),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.1),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: ListView.builder(
                                      shrinkWrap: true,
                                      itemCount: mapState.suggestions.length,
                                      itemBuilder: (context, index) {
                                        final suggestion = mapState.suggestions[index];
                                        return Material(
                                          color: Colors.transparent,
                                          child: ListTile(
                                            leading: Icon(
                                              Icons.location_on_outlined,
                                              color: context.colors.textSecondary,
                                              size: 18,
                                            ),
                                            title: Text(
                                              suggestion.fullText,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: context.colors.textPrimary,
                                              ),
                                            ),
                                            onTap: () => _onSuggestionTap(suggestion),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _descCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    hintText: 'Describe qué necesitas — ayuda al colaborador a cotizar mejor',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'El precio final puede variar según el alcance del trabajo',
                                  style: TextStyle(
                                    color: context.colors.textSecondary,
                                    fontSize: 11,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                if (mapState.submitBlockReason != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    mapState.submitBlockReason!,
                                    style: const TextStyle(
                                      color: Color(0xFFC45D00),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                                const SizedBox(height: 10),
                                BlocBuilder<ServiceRequestBloc, ServiceRequestState>(
                                  builder: (context, state) {
                                    final isLoading = state is ServiceRequestCreating;
                                    return SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton(
                                        onPressed: isLoading || !mapState.canSubmit
                                            ? null
                                            : () => _onSubmit(mapState),
                                        style: ElevatedButton.styleFrom(
                                          disabledBackgroundColor:
                                              isLoading ? context.colors.primary : null,
                                          disabledForegroundColor:
                                              isLoading ? context.colors.white : null,
                                        ),
                                        child: isLoading
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: Colors.white,
                                                ),
                                              )
                                            : const Text('Solicitar servicio'),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
