part of 'service_history_bloc.dart';

sealed class ServiceHistoryState {
  const ServiceHistoryState();
}

final class ServiceHistoryInitial extends ServiceHistoryState {
  const ServiceHistoryInitial();
}

final class ServiceHistoryLoading extends ServiceHistoryState {
  const ServiceHistoryLoading();
}

final class ServiceHistoryLoaded extends ServiceHistoryState {
  final List<ServiceHistoryDayGroup> groups;

  const ServiceHistoryLoaded(this.groups);

  bool get isEmpty => groups.isEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceHistoryLoaded && _sameGroups(other.groups, groups);

  @override
  int get hashCode => Object.hashAll(groups);
}

bool _sameGroups(
  List<ServiceHistoryDayGroup> a,
  List<ServiceHistoryDayGroup> b,
) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

final class ServiceHistoryFailure extends ServiceHistoryState {
  final String message;

  const ServiceHistoryFailure(this.message);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServiceHistoryFailure && other.message == message;

  @override
  int get hashCode => message.hashCode;
}
