import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/plugins/daily_note/daily_note.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/tabs/tabs_bloc.dart';
import 'package:appflowy/workspace/presentation/home/home_sizes.dart';
import 'package:appflowy/workspace/presentation/home/menu/menu_shared_state.dart';
import 'package:flowy_infra_ui/flowy_infra_ui.dart';
import 'package:flutter/material.dart';

/// Sidebar entry that opens the view-less Daily Note page in the main content
/// area. Structurally mirrors [SidebarNewPageButton], but instead of creating a
/// folder view it opens the [DailyNotePlugin] via the [TabsBloc].
class SidebarDailyNoteButton extends StatelessWidget {
  const SidebarDailyNoteButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      height: HomeSizes.newPageSectionHeight,
      child: FlowyButton(
        onTap: _openDailyNote,
        leftIcon: const FlowySvg(FlowySvgs.calendar_s),
        leftIconSize: const Size.square(24.0),
        margin: const EdgeInsets.only(left: 4.0),
        iconPadding: 8.0,
        text: const FlowyText.regular('Daily Note', lineHeight: 1.15),
      ),
    );
  }

  /// Opens the Daily Note plugin. Clearing [latestOpenView] matches how Trash
  /// and Blank (the other view-less plugins) are opened.
  void _openDailyNote() {
    getIt<MenuSharedState>().latestOpenView = null;
    getIt<TabsBloc>().add(
      TabsEvent.openPlugin(plugin: DailyNotePlugin()),
    );
  }
}
