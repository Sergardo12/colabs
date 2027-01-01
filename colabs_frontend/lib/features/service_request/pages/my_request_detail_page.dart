import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/map_styles.dart';
import '../../../core/utils/date_utils.dart';
import '../bloc/request_map_bloc.dart';
import '../bloc/request_map_event.dart';
import '../bloc/request_map_state.dart';
import '../bloc/service_request_bloc.dart';
import '../bloc/service_request_event.dart';
import '../bloc/service_request_state.dart';
import '../models/service_request_model.dart';
import 'widgets/center_pin.dart';

class MyRequestDetailPage extends StatefulWidget {
  final ServiceRequestModel request;

  const MyRequestDetailPage({super.key, required this.request});

  @override
  State<MyRequestDetailPage> createState() => _MyRequestDetailPageState();
}

class _MyRequestDetailPageState extends State<MyRequestDetailPage>
    with WidgetsBindingObserver {
  GoogleMapController? _mapController;
  final TextEditingController _directionCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  bool _isRequestMode = false;
  Timer? _cameraIdleDebounce;
  bool _ignoreAddressChange = false;
  bool _programmaticMove = false;
  int _lastCameraMoveId = 0;
  late final double _initialLat;
  late final double _initialLng;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _directionCtrl.text = widget.request.direction;
    _descCtrl.text = '';

    final loc = widget.request.location;
    if (loc != null) {
      final coords = loc['coordinates'] as List;
      _initialLat = (coords.last as num).toDouble();
      _initialLng = (coords.first as num).toDouble();
    } else {
      _initialLat = RequestMapState.limaLat;
      _initialLng = RequestMapState.limaLng;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<RequestMapBloc>().add(const LocationSettingsReturned());
    }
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

  void _activateRequestMode() {
    setState(() => _isRequestMode = true);
    final bloc = context.read<RequestMapBloc>();
    bloc.add(
      MapStarted(
        initialLat: _initialLat,
        initialLng: _initialLng,
        prefilledDirection: widget.request.direction,
        fetchCurrentLocation: false,
      ),
    );
  }

  void _cancelRequestMode() {
    setState(() => _isRequestMode = false);
    final bloc = context.read<RequestMapBloc>();
    bloc.add(MapStarted(initialLat: _initialLat, initialLng: _initialLng, fetchCurrentLocation: false));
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

  void _onSubmit(RequestMapState mapState) {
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

    final profileColabId = widget.request.acceptedProposal?.profileColabId;
    context.read<ServiceRequestBloc>().add(
          CreateRequestRequested(
            lat: mapState.pinLat,
            lng: mapState.pinLng,
            direction: _directionCtrl.text.trim(),
            occupationId: widget.request.occupation.id,
            description: _descCtrl.text.trim(),
            profileColabId: profileColabId,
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
    final colab = widget.request.acceptedProposal?.colab;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocListener<ServiceRequestBloc, ServiceRequestState>(
      listener: (context, state) {
        if (state is ServiceRequestCreated) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('¡Solicitud enviada al colaborador! 🎉'),
              backgroundColor: Color(0xFF4CAF50),
            ),
          );
        }
        if (state is ServiceRequestError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message), backgroundColor: Colors.red),
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detalle del servicio'),
          backgroundColor: context.colors.surface,
          foregroundColor: context.colors.textPrimary,
          elevation: 0,
          systemOverlayStyle: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
        ),
        extendBodyBehindAppBar: true,
        body: BlocConsumer<RequestMapBloc, RequestMapState>(
          listenWhen: (p, c) =>
              c.cameraMoveId != p.cameraMoveId ||
              c.address != p.address ||
              c.infoMessageId != p.infoMessageId,
          listener: (context, state) {
            if (state.cameraMoveId != _lastCameraMoveId) {
              _lastCameraMoveId = state.cameraMoveId;
              _moveCamera(state);
            }
            if (_isRequestMode) {
              _syncDirectionText(state.address);
            }
            if (_isRequestMode &&
                state.infoMessage != null &&
                state.infoMessage!.isNotEmpty) {
              final action = _locationAction(state);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.infoMessage!), action: action),
              );
            }
          },
          builder: (context, mapState) {
            final center = LatLng(
              _isRequestMode ? mapState.pinLat : _initialLat,
              _isRequestMode ? mapState.pinLng : _initialLng,
            );
            final markers = <Marker>{
              if (!_isRequestMode)
                Marker(
                  markerId: const MarkerId('request-location'),
                  position: LatLng(_initialLat, _initialLng),
                ),
            };

            return Stack(
              children: [
                Positioned.fill(
                  child: GoogleMap(
                    initialCameraPosition: CameraPosition(target: center, zoom: 14),
                    style: isDark ? MapStyles.dark : MapStyles.light,
                    markers: markers,
                    onMapCreated: (controller) {
                      _mapController = controller;
                    },
                      onCameraMove: _isRequestMode
                          ? (position) {
                              if (_programmaticMove) return;
                              context.read<RequestMapBloc>().add(
                                    MapCameraMoved(
                                      lat: position.target.latitude,
                                      lng: position.target.longitude,
                                    ),
                                  );
                            }
                          : null,
                      onCameraIdle: _isRequestMode
                          ? () {
                              _programmaticMove = false;
                              _cameraIdleDebounce?.cancel();
                              _cameraIdleDebounce = Timer(
                                const Duration(milliseconds: 250),
                                () {
                                  if (!mounted) return;
                                  context
                                      .read<RequestMapBloc>()
                                      .add(const MapCameraIdle());
                                },
                              );
                            }
                          : null,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    myLocationButtonEnabled: false,
                    myLocationEnabled: false,
                    compassEnabled: false,
                    scrollGesturesEnabled: _isRequestMode,
                    zoomGesturesEnabled: _isRequestMode,
                    tiltGesturesEnabled: false,
                    rotateGesturesEnabled: _isRequestMode,
                  ),
                ),
                if (_isRequestMode)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: CenterPin(color: context.colors.primary, size: 44),
                        ),
                      ),
                    ),
                  ),
                if (_isRequestMode)
                  Positioned(
                    right: 16,
                    bottom: 380,
                    child: FloatingActionButton.small(
                      heroTag: 'detail-my-location',
                      onPressed: () => context
                          .read<RequestMapBloc>()
                          .add(const CurrentLocationRequested(force: true)),
                      backgroundColor: context.colors.surface,
                      child:
                          Icon(Icons.my_location, color: context.colors.primary),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 20,
                          offset: Offset(0, -4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSizes.paddingL,
                        AppSizes.paddingM,
                        AppSizes.paddingL,
                        AppSizes.paddingL,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(context).size.height * 0.55,
                        ),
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
                              const SizedBox(height: AppSizes.paddingM),
                              if (colab != null) ...[
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 24,
                                      backgroundColor: context.colors.primary
                                          .withValues(alpha: 0.1),
                                      backgroundImage: colab.imageProfile != null
                                          ? NetworkImage(colab.imageProfile!)
                                          : null,
                                      child: colab.imageProfile == null
                                          ? Icon(Icons.person,
                                              color: context.colors.primary, size: 24)
                                          : null,
                                    ),
                                    const SizedBox(width: AppSizes.paddingM),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${colab.name} ${colab.lastName}',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            widget.request.occupation.name,
                                            style: TextStyle(
                                              color: context.colors.primary,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (widget.request.acceptedProposal != null)
                                      Text(
                                        'S/. ${widget.request.acceptedProposal!.amount}',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: context.colors.primary,
                                        ),
                                      ),
                                  ],
                                ),
                                const Divider(height: AppSizes.paddingL),
                              ],
                              if (!_isRequestMode) ...[
                                _DetailRow(
                                  icon: Icons.location_on_outlined,
                                  value: widget.request.direction,
                                ),
                                const SizedBox(height: AppSizes.paddingS),
                                _DetailRow(
                                  icon: Icons.calendar_today_outlined,
                                  value: AppDate.formatScheduled(
                                      widget.request.scheduledAt ?? widget.request.createdAt),
                                ),
                                const SizedBox(height: AppSizes.paddingS),
                                _DetailRow(
                                  icon: Icons.description_outlined,
                                  value: widget.request.description,
                                ),
                                const SizedBox(height: AppSizes.paddingL),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Volver'),
                                      ),
                                    ),
                                    if (widget.request.status == 'completed') ...[
                                      const SizedBox(width: AppSizes.paddingM),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          onPressed: _activateRequestMode,
                                          icon: const Icon(Icons.refresh, size: 18),
                                          label: const Text('Volver a solicitar'),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                              if (_isRequestMode) ...[
                                TextField(
                                  controller: _directionCtrl,
                                  onChanged: _onDirectionChanged,
                                  decoration: InputDecoration(
                                    hintText: 'Dirección del servicio',
                                    prefixIcon: const Icon(Icons.location_on_outlined),
                                    suffixIcon: (mapState.loadingAddress ||
                                            mapState.loadingSuggestions)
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
                                          color: Colors.black.withOpacity(0.1),
                                          blurRadius: 8,
                                          offset: const Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: ListView.builder(
                                      shrinkWrap: true,
                                      itemCount: mapState.suggestions.length,
                                      itemBuilder: (context, index) {
                                        final s = mapState.suggestions[index];
                                        return ListTile(
                                          dense: true,
                                          leading: Icon(Icons.location_on_outlined,
                                              size: 18, color: context.colors.textSecondary),
                                          title: Text(s.fullText,
                                              maxLines: 2, overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontSize: 13, color: context.colors.textPrimary)),
                                          onTap: () {
                                            FocusScope.of(context).unfocus();
                                            context.read<RequestMapBloc>().add(
                                                  SuggestionSelected(placeId: s.placeId, fullText: s.fullText),
                                                );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                const SizedBox(height: AppSizes.paddingM),
                                TextField(
                                  controller: _descCtrl,
                                  maxLines: 2,
                                  decoration: const InputDecoration(
                                    hintText: 'Describe qué necesitas',
                                  ),
                                ),
                                const SizedBox(height: AppSizes.paddingS),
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
                                const SizedBox(height: AppSizes.paddingM),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: _cancelRequestMode,
                                        child: const Text('Cancelar'),
                                      ),
                                    ),
                                    const SizedBox(width: AppSizes.paddingM),
                                    Expanded(
                                      child: BlocBuilder<ServiceRequestBloc, ServiceRequestState>(
                                        builder: (context, state) {
                                          final isLoading = state is ServiceRequestCreating;
                                          return ElevatedButton(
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
                                                : const Text('Enviar solicitud'),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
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
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String value;

  const _DetailRow({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.colors.primary, size: 18),
        const SizedBox(width: AppSizes.paddingS),
        Expanded(
          child: Text(
            value,
            style: TextStyle(fontSize: 13, color: context.colors.textPrimary),
          ),
        ),
      ],
    );
  }
}
