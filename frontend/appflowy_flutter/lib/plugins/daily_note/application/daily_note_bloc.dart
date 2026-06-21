import 'package:appflowy/core/config/kv.dart';
import 'package:appflowy/core/config/kv_keys.dart';
import 'package:appflowy/startup/startup.dart';
import 'package:appflowy/workspace/application/view/view_service.dart';
import 'package:appflowy_backend/log.dart';
import 'package:appflowy_backend/protobuf/flowy-error/errors.pb.dart';
import 'package:appflowy_backend/protobuf/flowy-folder/protobuf.dart';
import 'package:collection/collection.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:intl/intl.dart';

part 'daily_note_bloc.freezed.dart';

/// The name of the container folder that holds every daily note.
const String _dailyNotesFolderName = 'Daily Notes';

/// Drives the Daily Note page: which date is selected, which week is shown, and
/// which document (if any) is the note for that date.
///
/// All daily notes are normal Document views named "YYYY-MM-DD" that live inside
/// a single "Daily Notes" container folder. The folder is created once
/// (find-or-create) and its id is persisted in [KVKeys.dailyNotesFolderId].
class DailyNoteBloc extends Bloc<DailyNoteEvent, DailyNoteState> {
  DailyNoteBloc({
    required this.workspaceId,
    required this.isCollabWorkspace,
  }) : super(DailyNoteState.initial()) {
    on<DailyNoteEvent>((event, emit) async {
      await event.map(
        selectDate: (e) => _load(emit, e.date),
        nextWeek: (_) =>
            _load(emit, state.selectedDate.add(const Duration(days: 7))),
        prevWeek: (_) =>
            _load(emit, state.selectedDate.subtract(const Duration(days: 7))),
        createNoteForSelectedDate: (_) => _create(emit),
      );
    });
  }

  /// The id of the workspace the daily notes belong to (used as the parent of
  /// the "Daily Notes" folder).
  final String workspaceId;

  /// Whether the current workspace is collaborative. Collaborative workspaces
  /// place root views in the Private section; local ones use the Public section.
  final bool isCollabWorkspace;

  /// Selects [date]: updates the visible week and loads its note (or null).
  Future<void> _load(Emitter<DailyNoteState> emit, DateTime date) async {
    final day = _dateOnly(date);
    emit(
      state.copyWith(
        selectedDate: day,
        weekStart: _weekStartOf(day),
        isLoading: true,
      ),
    );

    final folderId = await _ensureFolderId();
    final note = folderId == null ? null : await _findNote(folderId, day);
    emit(_loaded(day, note));
  }

  /// Creates the note for the selected date, then shows it. If a note already
  /// exists for that date it is reused, so the same date never duplicates.
  Future<void> _create(Emitter<DailyNoteState> emit) async {
    final day = state.selectedDate;
    emit(state.copyWith(isLoading: true));

    final folderId = await _ensureFolderId();
    if (folderId == null) {
      emit(_loaded(day, null));
      return;
    }

    // Guard against duplicates in case a note was created elsewhere.
    final existing = await _findNote(folderId, day);
    if (existing != null) {
      emit(_loaded(day, existing));
      return;
    }

    final result = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: folderId,
      name: _isoOf(day),
    );
    final created = result.fold(
      (view) => view,
      (error) {
        Log.error('failed to create daily note: $error');
        return null;
      },
    );
    emit(_loaded(day, created));
  }

  /// Returns the id of the "Daily Notes" folder, creating it if needed.
  ///
  /// The id is cached in key-value storage. If the cached folder was deleted,
  /// [ViewBackendService.getChildViews] fails and we recreate it.
  Future<String?> _ensureFolderId() async {
    final kv = getIt<KeyValueStorage>();
    final stored = await kv.get(KVKeys.dailyNotesFolderId);
    if (stored != null && stored.isNotEmpty) {
      final check = await ViewBackendService.getChildViews(viewId: stored);
      final exists = check.fold((_) => true, (_) => false);
      if (exists) return stored;
    }

    final section =
        isCollabWorkspace ? ViewSectionPB.Private : ViewSectionPB.Public;
    final result = await ViewBackendService.createView(
      layoutType: ViewLayoutPB.Document,
      parentViewId: workspaceId,
      name: _dailyNotesFolderName,
      section: section,
    );
    final folder = result.fold(
      (view) => view,
      (error) {
        Log.error('failed to create Daily Notes folder: $error');
        return null;
      },
    );
    if (folder == null) return null;

    await kv.set(KVKeys.dailyNotesFolderId, folder.id);
    return folder.id;
  }

  /// Finds the note named "YYYY-MM-DD" for [date] inside [folderId], or null.
  Future<ViewPB?> _findNote(String folderId, DateTime date) async {
    final iso = _isoOf(date);
    final result = await ViewBackendService.getChildViews(viewId: folderId);
    return result.fold(
      (views) => views.firstWhereOrNull((view) => view.name == iso),
      (error) {
        Log.error('failed to list daily notes: $error');
        return null;
      },
    );
  }

  /// Builds a fully-resolved state. Using a fresh state (not copyWith) lets us
  /// clear [DailyNoteState.currentNote] back to null, which copyWith cannot do.
  DailyNoteState _loaded(DateTime date, ViewPB? note) => DailyNoteState(
        selectedDate: date,
        weekStart: _weekStartOf(date),
        isLoading: false,
        currentNote: note,
      );
}

/// Drops the time component so dates compare by calendar day.
DateTime _dateOnly(DateTime date) =>
    DateTime(date.year, date.month, date.day);

/// The Sunday that starts the week containing [date].
DateTime _weekStartOf(DateTime date) {
  final day = _dateOnly(date);
  // Dart weekday: Mon=1..Sun=7; `% 7` makes Sunday the first day of the week.
  return day.subtract(Duration(days: day.weekday % 7));
}

/// Formats [date] as the ISO "YYYY-MM-DD" string used for note names.
String _isoOf(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

@freezed
class DailyNoteEvent with _$DailyNoteEvent {
  /// Selects a specific date and loads its note.
  const factory DailyNoteEvent.selectDate(DateTime date) = _SelectDate;

  /// Moves the selected date (and visible week) forward by one week.
  const factory DailyNoteEvent.nextWeek() = _NextWeek;

  /// Moves the selected date (and visible week) back by one week.
  const factory DailyNoteEvent.prevWeek() = _PrevWeek;

  /// Creates the note for the currently selected date.
  const factory DailyNoteEvent.createNoteForSelectedDate() =
      _CreateNoteForSelectedDate;
}

@freezed
class DailyNoteState with _$DailyNoteState {
  const factory DailyNoteState({
    required DateTime selectedDate,
    required DateTime weekStart,
    required bool isLoading,
    ViewPB? currentNote,
    FlowyError? error,
  }) = _DailyNoteState;

  factory DailyNoteState.initial() {
    final today = _dateOnly(DateTime.now());
    return DailyNoteState(
      selectedDate: today,
      weekStart: _weekStartOf(today),
      isLoading: true,
    );
  }
}
