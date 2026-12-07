import 'package:crm_task_manager/api/service/api_service.dart';
import 'package:crm_task_manager/bloc/notes/notes_bloc.dart';
import 'package:crm_task_manager/bloc/notes/notes_event.dart';
import 'package:crm_task_manager/bloc/notes/notes_state.dart';
import 'package:crm_task_manager/core/theme/helpers/theme_context_extension.dart';
import 'package:crm_task_manager/models/lead/notes_model.dart';
import 'package:crm_task_manager/screens/event/event_details/event_details_screen.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/add_notes.dart';
import 'package:crm_task_manager/screens/lead/tabBar/lead_details/delete_notes.dart';
import 'package:crm_task_manager/screens/profile/languages/app_localizations.dart';
import 'package:crm_task_manager/widgets/wallpaper_text_plate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

class NotesWidget extends StatefulWidget {
  final int leadId;
  final int? managerId; // Добавляем managerId
  final bool autoFetch;
  NotesWidget(
      {Key? key, required this.leadId, this.managerId, this.autoFetch = true})
      : super(key: key);

  @override
  _NotesWidgetState createState() => _NotesWidgetState();
}

class _NotesWidgetState extends State<NotesWidget> {
  List<Notes> notes = [];
  late ScrollController _scrollController;
  bool _canCreateNotes = false;
  bool _canUpdateNotes = false;
  bool _canDeleteNotes = false;
  final ApiService _apiService = ApiService();

  BoxDecoration _cardDecoration(BuildContext context) => BoxDecoration(
        color: context.appColors.surfacePrimary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: context.appColors.borderSubtle,
        ),
      );

  Future<void> _checkPermissions() async {
    final canCreate = await _apiService.hasPermission('notice.create');
    final canUpdate = await _apiService.hasPermission('notice.update');
    final canDelete = await _apiService.hasPermission('notice.delete');
    if (!mounted) return;
    setState(() {
      _canCreateNotes = canCreate;
      _canUpdateNotes = canUpdate;
      _canDeleteNotes = canDelete;
    });
  }

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _scrollController.addListener(_onScroll);
    _checkPermissions();
    if (widget.autoFetch) {
      context.read<NotesBloc>().add(FetchNotes(widget.leadId));
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels ==
            _scrollController.position.maxScrollExtent &&
        !context.read<NotesBloc>().allNotesFetched) {
      context
          .read<NotesBloc>()
          .add(FetchMoreNotes(widget.leadId, (notes.length / 20).ceil()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotesBloc, NotesState>(
      builder: (context, state) {
        if (state is NotesLoading) {
          // Можно добавить индикатор загрузки, если нужно
        } else if (state is NotesLoaded) {
          notes = state.notes;
        } else if (state is NotesError) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLocalizations.of(context)!.translate(state.message),
                  style: TextStyle(
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: context.appColors.buttonDangerFg,
                  ),
                ),
                behavior: SnackBarBehavior.floating,
                margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                backgroundColor: context.appColors.error,
                elevation: 3,
                padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                duration: Duration(seconds: 3),
              ),
            );
          });
        }

        return _buildNotesList(notes);
      },
    );
  }

  Widget _buildNotesList(List<Notes> notes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitleRow(AppLocalizations.of(context)!.translate('notice')),
        SizedBox(height: 8),
        if (notes.isEmpty)
          _buildEmptyState()
        else
          Container(
            height: 300,
            child: ListView.builder(
              controller: _scrollController,
              itemCount: notes.length,
              itemBuilder: (context, index) {
                return _buildNoteItem(notes[index]);
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Container(
        decoration: _cardDecoration(context),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SizedBox(height: 0),
                Text(
                  AppLocalizations.of(context)!.translate('empty'),
                  style: TextStyle(
                    fontSize: 16,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w500,
                    color:
                        context.appColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNoteItem(Notes note) {
    final formattedDate = note.date != null
        ? DateFormat('dd.MM.yyyy HH:mm')
            .format(DateTime.parse(note.date!).add(Duration(hours: 5)))
        : null;
    final createDate = note.createDate != null
        ? DateFormat('dd.MM.yyyy HH:mm')
            .format(DateTime.parse(note.createDate!).add(Duration(hours: 5)))
        : AppLocalizations.of(context)!.translate('');
    return GestureDetector(
      onTap: _canUpdateNotes ? () => _showEditNoteDialog(note) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Container(
          decoration: _cardDecoration(context),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // В тёмной теме заметка светлая, в светлой — обычная.
                // Цвет не красим: у файлов уже свой рисунок.
                Image.asset(
                  context.isDarkTheme
                      ? 'assets/icons/leads/notes_dark.png'
                      : 'assets/icons/leads/notes.png',
                  width: 24,
                  height: 24,
                ),
                SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        note.title,
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w700,
                          color: context.appColors.textPrimary,
                        ),
                      ),
                      if (formattedDate != null) ...[
                        SizedBox(height: 4),
                        Text(
                          "${AppLocalizations.of(context)!.translate('date_reminder')} $formattedDate",
                          style: TextStyle(
                            fontSize: 14,
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w500,
                            color: context.appColors.textSecondary,
                          ),
                        ),
                      ],
                      SizedBox(height: 4),
                      Text(
                        AppLocalizations.of(context)!
                                .translate('created_at_contact') +
                            createDate,
                        style: TextStyle(
                          fontSize: 14,
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w500,
                          color: context.appColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_canDeleteNotes)
                  IconButton(
                    icon: Icon(Icons.delete, color: context.appColors.error),
                    onPressed: () => _showDeleteNoteDialog(note),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Row _buildTitleRow(String title) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        WallpaperTextPlate(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w700,
              color: context.appColors.textPrimary,
            ),
          ),
        ),
        if (_canCreateNotes)
          Builder(
            builder: (buttonContext) => TextButton(
              onPressed: () => _showAddTypeMenu(buttonContext),
              style: TextButton.styleFrom(
                foregroundColor: context.appColors.buttonPrimaryFg,
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                backgroundColor: context.appColors.buttonPrimaryBg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                AppLocalizations.of(context)!.translate('add'),
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w500,
                  color: context.appColors.buttonPrimaryFg,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _showAddTypeMenu(BuildContext buttonContext) async {
    final button = buttonContext.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(buttonContext).context.findRenderObject() as RenderBox?;
    if (button == null || overlay == null) return;

    final topLeft = button.localToGlobal(
      Offset(0, button.size.height + 6),
      ancestor: overlay,
    );
    final bottomRight = button.localToGlobal(
      button.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final colors = context.appColors;
    final localizations = AppLocalizations.of(context)!;

    PopupMenuItem<bool> item(bool isComment, IconData icon, String label) {
      return PopupMenuItem<bool>(
        value: isComment,
        child: Row(
          children: [
            Icon(icon, size: 20, color: colors.buttonPrimaryBg),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    final isComment = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromPoints(topLeft, bottomRight),
        Offset.zero & overlay.size,
      ),
      color: colors.surfacePrimary,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.borderSubtle),
      ),
      items: [
        item(false, Icons.event_note_outlined,
            localizations.translate('notice_type_event')),
        item(true, Icons.edit_outlined,
            localizations.translate('notice_type_comment')),
      ],
    );

    if (!mounted || isComment == null) return;
    _showAddNoteDialog(isComment: isComment);
  }

  void _showAddNoteDialog({bool isComment = false}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: context.appColors.surfacePrimary,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: CreateNotesDialog(
            leadId: widget.leadId,
            managerId: widget.managerId, // Передаем managerId
            isComment: isComment,
          ),
        );
      },
    );
  }

  void _showEditNoteDialog(Notes note) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => EventDetailsScreen(
          noticeId: note.id,
          source: 'Lead', // Добавляем параметр source
        ),
      ),
    );
  }

  void _showDeleteNoteDialog(Notes note) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return DeleteNoteDialog(note: note, leadId: widget.leadId);
      },
    );
  }
}
