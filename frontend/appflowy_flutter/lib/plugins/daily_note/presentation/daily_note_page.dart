import 'package:appflowy/features/page_access_level/logic/page_access_level_bloc.dart';
import 'package:appflowy/features/workspace/logic/workspace_bloc.dart';
import 'package:appflowy/generated/flowy_svgs.g.dart';
import 'package:appflowy/plugins/daily_note/application/daily_note_bloc.dart';
import 'package:appflowy/plugins/document/document_page.dart';
import 'package:appflowy/shared/icon_emoji_picker/tab.dart';
import 'package:appflowy/workspace/application/view_info/view_info_bloc.dart';
import 'package:appflowy/workspace/presentation/widgets/date_picker/desktop_date_picker.dart';
import 'package:appflowy_backend/protobuf/flowy-database2/protobuf.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/protobuf.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flowy_infra_ui/flowy_infra_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

/// The Daily Note page shown in the main content area: a week strip, a date
/// header, and either the selected day's document editor or an empty-state card.
class DailyNotePage extends StatelessWidget {
  const DailyNotePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Read the workspace once; the bloc needs it to place the "Daily Notes"
    // folder in the correct section (Private for collab, Public for local).
    final workspace = context.read<UserWorkspaceBloc>().state;
    return BlocProvider(
      create: (_) => DailyNoteBloc(
        workspaceId: workspace.currentWorkspace?.workspaceId ?? '',
        isCollabWorkspace: workspace.isCollabWorkspaceOn,
      )..add(DailyNoteEvent.selectDate(DateTime.now())),
      child: const _DailyNoteView(),
    );
  }
}

class _DailyNoteView extends StatelessWidget {
  const _DailyNoteView();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DailyNoteBloc, DailyNoteState>(
      builder: (context, state) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _WeekStrip(state: state),
              const VSpace(16),
              _DateHeader(date: state.selectedDate),
              const VSpace(16),
              Expanded(child: _Body(state: state)),
            ],
          ),
        );
      },
    );
  }
}

/// The horizontal week strip: a left arrow, 7 day cells, a right arrow, and a
/// calendar button that opens a date picker to jump to any date.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.state});

  final DailyNoteState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<DailyNoteBloc>();
    // The seven dates of the visible week, starting at weekStart (Sunday).
    final days = List.generate(
      7,
      (i) => state.weekStart.add(Duration(days: i)),
    );

    return Row(
      children: [
        const _JumpToDateButton(),
        FlowyIconButton(
          icon: const FlowySvg(FlowySvgs.arrow_left_s),
          onPressed: () => bloc.add(const DailyNoteEvent.prevWeek()),
        ),
        ...days.map(
          (day) => Expanded(
            child: _DayCell(
              date: day,
              isSelected: _isSameDay(day, state.selectedDate),
              onTap: () => bloc.add(DailyNoteEvent.selectDate(day)),
            ),
          ),
        ),
        FlowyIconButton(
          icon: const FlowySvg(FlowySvgs.arrow_right_s),
          onPressed: () => bloc.add(const DailyNoteEvent.nextWeek()),
        ),
      ],
    );
  }
}

/// A single day cell: weekday label above the day number, highlighted when
/// it is the selected date.
class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime date;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSelected ? Colors.white : theme.hintColor;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? theme.colorScheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            FlowyText.regular(DateFormat('EEE').format(date), color: color),
            const VSpace(4),
            FlowyText.medium('${date.day}', color: color),
          ],
        ),
      ),
    );
  }
}

/// A calendar-icon button that opens a date picker to jump to an arbitrary date.
class _JumpToDateButton extends StatefulWidget {
  const _JumpToDateButton();

  @override
  State<_JumpToDateButton> createState() => _JumpToDateButtonState();
}

class _JumpToDateButtonState extends State<_JumpToDateButton> {
  final PopoverController _controller = PopoverController();

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<DailyNoteBloc>();
    return AppFlowyPopover(
      controller: _controller,
      triggerActions: PopoverTriggerFlags.none,
      direction: PopoverDirection.bottomWithLeftAligned,
      constraints: BoxConstraints.loose(const Size(260, 620)),
      offset: const Offset(0, 4),
      child: FlowyIconButton(
        icon: const FlowySvg(FlowySvgs.calendar_s),
        onPressed: _controller.show,
      ),
      popupBuilder: (_) => DesktopAppFlowyDatePicker(
        dateTime: bloc.state.selectedDate,
        isRange: false,
        includeTime: false,
        dateFormat: DateFormatPB.Friendly,
        timeFormat: TimeFormatPB.TwentyFourHour,
        onDaySelected: (selectedDay) {
          bloc.add(DailyNoteEvent.selectDate(selectedDay));
          _controller.close();
        },
      ),
    );
  }
}

/// The large date header (e.g. "Jun 20, 2026") with a "Today" pill when the
/// selected date is today.
class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        FlowyText.semibold(DateFormat('MMM d, y').format(date), fontSize: 32),
        if (_isSameDay(date, DateTime.now())) ...[
          const HSpace(12),
          FlowyText.semibold(
            'Today',
            fontSize: 20,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ],
    );
  }
}

/// The body: a loading spinner, the day's document editor, or an empty state.
class _Body extends StatelessWidget {
  const _Body({required this.state});

  final DailyNoteState state;

  @override
  Widget build(BuildContext context) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    final note = state.currentNote;
    if (note != null) {
      return _EmbeddedDocument(view: note);
    }

    return const _EmptyState();
  }
}

/// Embeds a document editor for [view]. [DocumentPage] expects a [ViewInfoBloc]
/// and a [PageAccessLevelBloc] above it (normally supplied by the document
/// plugin), so we provide them here, scoped to the note's id.
class _EmbeddedDocument extends StatelessWidget {
  const _EmbeddedDocument({required this.view});

  final ViewPB view;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      key: ValueKey(view.id),
      providers: [
        BlocProvider<ViewInfoBloc>(
          create: (_) =>
              ViewInfoBloc(view: view)..add(const ViewInfoEvent.started()),
        ),
        BlocProvider<PageAccessLevelBloc>(
          create: (_) => PageAccessLevelBloc(view: view)
            ..add(const PageAccessLevelEvent.initial()),
        ),
      ],
      child: DocumentPage(
        key: ValueKey(view.id),
        view: view,
        onDeleted: () {},
        tabs: const [
          PickerTabType.emoji,
          PickerTabType.icon,
          PickerTabType.custom,
        ],
      ),
    );
  }
}

/// Shown when the selected date has no note yet: a dashed card with a button
/// to create the daily note.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DottedBorder(
      dashPattern: const [4, 4],
      radius: const Radius.circular(12),
      borderType: BorderType.RRect,
      color: theme.hintColor,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FlowySvg(
              FlowySvgs.calendar_s,
              size: const Size.square(28),
              color: theme.hintColor,
            ),
            const VSpace(12),
            FlowyText.regular('No Daily Note', color: theme.hintColor),
            const VSpace(16),
            FlowyButton(
              useIntrinsicWidth: true,
              radius: BorderRadius.circular(8),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              text: const FlowyText.medium(
                'Create Daily Note',
                color: Colors.white,
              ),
              onTap: () => context
                  .read<DailyNoteBloc>()
                  .add(const DailyNoteEvent.createNoteForSelectedDate()),
            ),
          ],
        ),
      ),
    );
  }
}

/// True when [a] and [b] fall on the same calendar day.
bool _isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;
