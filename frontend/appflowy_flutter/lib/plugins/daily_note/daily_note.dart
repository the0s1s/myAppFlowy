import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/startup/plugin/plugin.dart';
import 'package:appflowy/workspace/presentation/home/home_stack.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/view.pbenum.dart';
import 'package:flowy_infra_ui/style_widget/text.dart';
import 'package:flutter/material.dart';

/// A view-less plugin that renders the Daily Note page in the main content
/// area. Modeled on the Blank plugin: it has no backing folder view of its own
/// (the per-day notes are separate Document views), so its [id] is a constant.
class DailyNotePluginBuilder extends PluginBuilder {
  @override
  Plugin build(dynamic data) => DailyNotePlugin();

  @override
  String get menuName => 'Daily Note';

  @override
  FlowySvgData get icon => FlowySvgs.calendar_s;

  @override
  PluginType get pluginType => PluginType.dailyNote;

  @override
  ViewLayoutPB? get layoutType => ViewLayoutPB.Document;
}

/// Not creatable from the "+ new page" menu; it is opened from the sidebar
/// button instead.
class DailyNotePluginConfig implements PluginConfig {
  @override
  bool get creatable => false;
}

class DailyNotePlugin extends Plugin {
  @override
  PluginWidgetBuilder get widgetBuilder => DailyNotePluginWidgetBuilder();

  @override
  PluginId get id => 'DailyNote';

  @override
  PluginType get pluginType => PluginType.dailyNote;
}

class DailyNotePluginWidgetBuilder extends PluginWidgetBuilder
    with NavigationItem {
  @override
  String? get viewName => 'Daily Note';

  @override
  Widget get leftBarItem => const FlowyText.medium('Daily Note');

  @override
  Widget tabBarItem(String pluginId, [bool shortForm = false]) => leftBarItem;

  @override
  Widget buildWidget({
    required PluginContext context,
    required bool shrinkWrap,
    Map<String, dynamic>? data,
  }) =>
      const _DailyNotePlaceholder();

  @override
  List<NavigationItem> get navigationItems => [this];
}

// TODO(daily-note): replaced by the real DailyNotePage in the next commit.
class _DailyNotePlaceholder extends StatelessWidget {
  const _DailyNotePlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Center(child: FlowyText.medium('Daily Note (coming soon)'));
  }
}
