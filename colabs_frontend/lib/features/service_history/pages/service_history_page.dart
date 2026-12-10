import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_strings.dart';
import '../bloc/service_history_bloc.dart';
import '../data/service_history_repository.dart';
import '../models/service_history_grouping.dart';
import '../models/service_history_item.dart';
import '../models/service_history_labels.dart';
import 'widgets/service_history_card.dart';
import 'widgets/service_history_day_header.dart';
import 'widgets/service_history_states.dart';

class ServiceHistoryPage extends StatelessWidget {
  const ServiceHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ServiceHistoryBloc(
        repository: context.read<ServiceHistoryRepository>(),
      )..add(const ServiceHistoryRequested()),
      child: const ServiceHistoryView(),
    );
  }
}

class ServiceHistoryView extends StatelessWidget {
  const ServiceHistoryView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.serviceHistoryTitle)),
      body: BlocBuilder<ServiceHistoryBloc, ServiceHistoryState>(
        builder: (context, state) {
          return switch (state) {
            ServiceHistoryFailure(:final message) => _refreshable(
              context,
              ServiceHistoryStateBody(
                child: ServiceHistoryError(
                  message: message,
                  onRetry: () => context.read<ServiceHistoryBloc>().add(
                    const ServiceHistoryRequested(),
                  ),
                ),
              ),
            ),
            ServiceHistoryLoaded(:final groups) =>
              groups.isEmpty
                  ? _refreshable(
                      context,
                      const ServiceHistoryStateBody(
                        child: ServiceHistoryEmpty(),
                      ),
                    )
                  : _refreshable(context, _HistoryList(groups: groups)),
            _ => const Center(child: CircularProgressIndicator()),
          };
        },
      ),
    );
  }

  Widget _refreshable(BuildContext context, Widget child) {
    return RefreshIndicator(
      onRefresh: () async {
        context.read<ServiceHistoryBloc>().add(const ServiceHistoryRefreshed());
      },
      child: child,
    );
  }
}

class _HistoryList extends StatelessWidget {
  final List<ServiceHistoryDayGroup> groups;

  const _HistoryList({required this.groups});

  @override
  Widget build(BuildContext context) {
    final nowUtc = DateTime.now().toUtc();
    final entries = <_HistoryEntry>[];

    for (final group in groups) {
      entries.add(
        _HistoryEntry.header(
          ServiceHistoryLabels.dayHeader(group.dayUtc, nowUtc: nowUtc),
        ),
      );
      for (final item in group.items) {
        entries.add(_HistoryEntry.item(item));
      }
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSizes.paddingM),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        final header = entry.header;
        if (header != null) {
          return ServiceHistoryDayHeader(label: header);
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.paddingM),
          child: ServiceHistoryCard(item: entry.item!),
        );
      },
    );
  }
}

class _HistoryEntry {
  final String? header;
  final ServiceHistoryItem? item;

  const _HistoryEntry.header(this.header) : item = null;

  const _HistoryEntry.item(this.item) : header = null;
}
