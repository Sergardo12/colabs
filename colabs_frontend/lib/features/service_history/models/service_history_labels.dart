import 'package:intl/intl.dart';

import '../../../core/constants/app_strings.dart';
import 'service_history_item.dart';

class ServiceHistoryLabels {
  ServiceHistoryLabels._();

  static const List<String> shortMonths = <String>[
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];

  static final NumberFormat _priceFormat = NumberFormat('#,##0.00', 'en_US');

  /// Encabezado del día en español usando solo componentes UTC.
  ///
  /// Si el año del grupo difiere del año UTC actual, agrega el año.
  static String dayHeader(DateTime dayUtc, {DateTime? nowUtc}) {
    final day = dayUtc.toUtc();
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final month = shortMonths[(day.month - 1).clamp(0, shortMonths.length - 1)];
    final label = '${day.day} $month';
    return day.year == now.year ? label : '$label ${day.year}';
  }

  static String price(double value) =>
      '${AppStrings.serviceHistoryCurrency} ${_priceFormat.format(value)}';

  static String cancellationText({
    required ServiceHistoryViewerRole viewerRole,
    required ServiceHistoryCancelledBy? cancelledBy,
  }) {
    return switch ((viewerRole, cancelledBy)) {
      (
        ServiceHistoryViewerRole.demandante,
        ServiceHistoryCancelledBy.demandante,
      ) =>
        AppStrings.serviceHistoryYouCancelled,
      (
        ServiceHistoryViewerRole.demandante,
        ServiceHistoryCancelledBy.colaborador,
      ) =>
        AppStrings.serviceHistoryColabCancelled,
      (
        ServiceHistoryViewerRole.colaborador,
        ServiceHistoryCancelledBy.colaborador,
      ) =>
        AppStrings.serviceHistoryYouCancelled,
      (
        ServiceHistoryViewerRole.colaborador,
        ServiceHistoryCancelledBy.demandante,
      ) =>
        AppStrings.serviceHistoryDemandCancelled,
      _ => AppStrings.serviceHistoryCancelled,
    };
  }
}
