import 'package:equatable/equatable.dart';

enum ServiceHistoryStatus { completed, cancelled, unknown }

ServiceHistoryStatus serviceHistoryStatusFromValue(String? value) =>
    switch (value) {
      'completed' => ServiceHistoryStatus.completed,
      'cancelled' => ServiceHistoryStatus.cancelled,
      _ => ServiceHistoryStatus.unknown,
    };

enum ServiceHistoryViewerRole { demandante, colaborador, unknown }

ServiceHistoryViewerRole serviceHistoryViewerRoleFromValue(String? value) =>
    switch (value) {
      'demandante' => ServiceHistoryViewerRole.demandante,
      'colaborador' => ServiceHistoryViewerRole.colaborador,
      _ => ServiceHistoryViewerRole.unknown,
    };

enum ServiceHistoryCancelledBy { demandante, colaborador, unknown }

ServiceHistoryCancelledBy? serviceHistoryCancelledByFromValue(String? value) {
  if (value == null) return null;
  return switch (value) {
    'demandante' => ServiceHistoryCancelledBy.demandante,
    'colaborador' => ServiceHistoryCancelledBy.colaborador,
    _ => ServiceHistoryCancelledBy.unknown,
  };
}

class ServiceHistoryOccupation extends Equatable {
  final String id;
  final String name;
  final String image;

  const ServiceHistoryOccupation({
    required this.id,
    required this.name,
    required this.image,
  });

  factory ServiceHistoryOccupation.fromJson(Map<String, dynamic> json) {
    return ServiceHistoryOccupation(
      id: _asString(json['id']),
      name: _asString(json['name']),
      image: _asString(json['image']),
    );
  }

  @override
  List<Object?> get props => [id, name, image];
}

class ServiceHistoryItem extends Equatable {
  final String id;
  final ServiceHistoryStatus status;
  final ServiceHistoryViewerRole viewerRole;
  final ServiceHistoryCancelledBy? cancelledBy;
  final ServiceHistoryOccupation occupation;
  final String direction;
  final String description;
  final double finalPrice;
  final DateTime historyDate;

  const ServiceHistoryItem({
    required this.id,
    required this.status,
    required this.viewerRole,
    required this.cancelledBy,
    required this.occupation,
    required this.direction,
    required this.description,
    required this.finalPrice,
    required this.historyDate,
  });

  factory ServiceHistoryItem.fromJson(Map<String, dynamic> json) {
    final occupationJson = json['occupation'];
    final rawPrice = json['finalPrice'];

    return ServiceHistoryItem(
      id: _asString(json['id']),
      status: serviceHistoryStatusFromValue(_asNullableString(json['status'])),
      viewerRole: serviceHistoryViewerRoleFromValue(
        _asNullableString(json['viewerRole']),
      ),
      cancelledBy: serviceHistoryCancelledByFromValue(
        _asNullableString(json['cancelledBy']),
      ),
      occupation: occupationJson is Map
          ? ServiceHistoryOccupation.fromJson(
              Map<String, dynamic>.from(occupationJson),
            )
          : const ServiceHistoryOccupation(id: '', name: '', image: ''),
      direction: _asString(json['direction']),
      description: _asString(json['description']),
      finalPrice: rawPrice is num ? rawPrice.toDouble() : 0,
      historyDate: _parseUtc(json['historyDate']),
    );
  }

  bool get isCancelled => status == ServiceHistoryStatus.cancelled;

  @override
  List<Object?> get props => [
    id,
    status,
    viewerRole,
    cancelledBy,
    occupation,
    direction,
    description,
    finalPrice,
    historyDate,
  ];
}

String _asString(Object? value) => value is String ? value : '';

String? _asNullableString(Object? value) => value is String ? value : null;

DateTime _parseUtc(Object? value) {
  if (value is! String || value.isEmpty) {
    return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
  }
  final hasZone = RegExp(r'(Z|[+-]\d{2}:?\d{2})$').hasMatch(value);
  final parsed = DateTime.tryParse(hasZone ? value : '${value}Z');
  return (parsed ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true))
      .toUtc();
}
