import 'package:flutter/material.dart';
import '../../../service_request/pages/my_requests_page.dart';
import '../widgets/bottom_nav_bar.dart';

class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key});

  @override
  Widget build(BuildContext context) {
    return MyRequestsPage(
      bottomContentPadding: ColabsBottomNav.contentInsetOf(context),
    );
  }
}
