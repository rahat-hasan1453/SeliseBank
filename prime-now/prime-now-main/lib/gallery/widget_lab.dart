import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../design_system/design_system.dart';
import '../features/transactions/data/money_flow.dart';
import '../features/transactions/widgets/money_flow_widget.dart';

/// Review page for new Home widgets before they go on the Dashboard.
/// Open at `/#/widget-lab`. Shows each size on the app background in the
/// current theme; the button at the top switches dark / light.
class WidgetLab extends StatelessWidget {
  const WidgetLab({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    void toast(String m) => showPNToast(context, m);

    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground()),
          LayoutBuilder(
            builder: (context, box) {
              final row = box.maxWidth - PNSpace.gutter * 2;
              final half = (row - PNSpace.gridGap) / 2;
              return SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(PNSpace.gutter, mq.padding.top + 20, PNSpace.gutter, 40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Widget Lab · Money Flow',
                            style: PNTypography.title.copyWith(color: Colors.white),
                          ),
                        ),
                        PNButton.secondary(
                          label: c.isDark ? 'Light' : 'Dark',
                          size: PNButtonSize.sm,
                          onPressed: () {
                            final s = AppScope.of(context);
                            s.themeMode = c.isDark ? ThemeMode.light : ThemeMode.dark;
                          },
                        ),
                      ],
                    ),
                    ...[
                      const _Label('Large · 4×2'),
                      MoneyFlowWidget(
                        flow: mockFlow3Months,
                        large: true,
                        onOpen: () => toast('Opening Transactions'),
                        onSeeAll: () => toast('Transactions · All'),
                        onDownload: () => toast('Download statement · Last 3 months'),
                      ),
                      const _Label('Medium · 2×2'),
                      SizedBox(
                        width: half,
                        child: MoneyFlowWidget(flow: mockFlow3Months, onOpen: () => toast('Opening Transactions')),
                      ),
                    ],
                    const _Label('Small · app icon with Net badge'),
                    SizedBox(
                      width: half,
                      child: Center(
                        child: MoneyFlowIcon(flow: mockFlow3Months, onTap: () => toast('Opening Transactions')),
                      ),
                    ),
                    const _Label('No transactions yet · Large and Medium'),
                    MoneyFlowWidget(flow: mockFlowEmpty, large: true, onAddMoney: () => toast('Add Money')),
                    const SizedBox(height: PNSpace.gridRowGap),
                    SizedBox(
                      width: half,
                      child: const MoneyFlowWidget(flow: mockFlowEmpty),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Text(
      text.toUpperCase(),
      style: PNTypography.caption3Semi.copyWith(
        color: context.pn.isDark ? Colors.white.withValues(alpha: .7) : context.pn.colors.textSecondary,
        letterSpacing: 1,
      ),
    ),
  );
}
