import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../api.dart';
import '../core/account.dart';
import '../core/files.dart';
import '../core/format.dart';
import '../core/networks.dart';
import '../core/schedule.dart';
import 'dialogs.dart';
import 'stickers.dart';
import 'voice.dart';
import '../core/i18n.dart';

/// Eingabezeile: Text, Anhänge, Sticker, Sprachnachricht und Termin.
class Composer extends StatefulWidget {
  const Composer(
      {super.key,
      required this.account,
      required this.room,
      required this.input,
      required this.focus,
      required this.reply,
      required this.edit,
      required this.onDone,
      this.others = const [],
      this.onRoom,
      this.onRecording});
  final AccountService account;
  final Room room;
  final TextEditingController input;
  final FocusNode focus;
  final Event? reply, edit;

  /// Antwort oder Bearbeitung ist erledigt oder abgebrochen.
  final VoidCallback onDone;

  /// Alle Chats dieser Person, wenn mehrere zusammengefasst sind.
  final List<Room> others;
  final ValueChanged<Room>? onRoom;

  /// Eine Sprachaufnahme läuft oder ist beendet.
  final ValueChanged<bool>? onRecording;
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  bool _typing = false;
  AudioRecorder? _recorder;
  DateTime? _since;
  Timer? _tick;
  String _mime = '';

  /// Lautstärke der laufenden Aufnahme in Dezibel.
  List<double> _levels = [];

  Room get _room => widget.room;

  @override
  void initState() {
    super.initState();
    widget.input.addListener(_onInput);
  }

  @override
  void dispose() {
    widget.input.removeListener(_onInput);
    if (_typing) _room.setTyping(false).ignore();
    _tick?.cancel();
    if (_recorder != null) widget.onRecording?.call(false);
    _recorder?.cancel().whenComplete(() => _recorder?.dispose()).ignore();
    super.dispose();
  }

  void _onInput() {
    final typing = widget.input.text.trim().isNotEmpty && widget.edit == null;
    if (typing != _typing) {
      _typing = typing;
      _room.setTyping(typing, timeout: 20000).ignore();
    }
    setState(() {});
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _try(Future<void> Function() action, [String? message]) async {
    try {
      await action();
    } on ApiException catch (e) {
      _say(e.message);
    } catch (e, s) {
      Logs().e('Action failed', e, s);
      _say(message ?? tr('Sending failed. Please try again.'));
    }
  }

  Future<void> _send() async {
    final text = widget.input.text.trim();
    if (text.isEmpty) return;
    final reply = widget.reply, edit = widget.edit;
    widget.input.clear();
    widget.onDone();
    await _try(() => _room.sendTextEvent(text,
        inReplyTo: reply, editEventId: edit == null ? null : EventId(edit.eventId), parseCommands: false));
  }

  Future<void> _plan() async {
    final text = widget.input.text.trim();
    if (text.isEmpty) return _say(tr('Write the message first, then pick a time.'));
    final at = await pickMoment(context);
    if (at == null) return;
    await _try(() async {
      await _room.client.plan(_room, text, at);
      widget.input.clear();
      _say(tr('Scheduled for {0} at {1}.', [futureDay(at), clock(at)]));
    }, tr('The scheduled time couldn\'t be saved.'));
  }

  Future<void> _files(FileType type) async {
    for (final f in await FilePicker.pickFiles(type: type)) {
      await _try(() async {
        if ((await f.length() ?? 0) > uploadLimit) return _say(tr('{0} is too large. The limit is 95 MB per file.', [f.name]));
        await _room.sendFileEvent(MatrixFile.fromMimeType(bytes: await f.readAsBytes(), name: f.name),
            inReplyTo: widget.reply);
        widget.onDone();
      });
    }
  }

  Future<void> _poll() async {
    final p = await showDialog<({String question, List<String> answers, bool multiple})>(
        context: context, builder: (_) => const PollDialog());
    if (p == null) return;
    await _try(() => _room.startPoll(
        question: p.question,
        answers: [for (final (i, a) in p.answers.indexed) PollAnswer(id: '$i', mText: a)],
        kind: PollKind.disclosed,
        maxSelections: p.multiple ? p.answers.length : 1));
  }

  Future<void> _sticker() async {
    final content = await showModalBottomSheet<Map<String, dynamic>>(
        context: context, showDragHandle: true, builder: (_) => StickerSheet(account: widget.account));
    if (content == null) return;
    await _try(() => sendSticker(_room, content));
  }

  Future<void> _attach() => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        final s = Theme.of(context).colorScheme;
        Widget item(IconData icon, String label, Color color, Future<void> Function() action) => InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () {
              Navigator.pop(c);
              action();
            },
            child: SizedBox(
                width: 92,
                height: 96,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  CircleAvatar(radius: 26, backgroundColor: color, foregroundColor: Colors.white, child: Icon(icon)),
                  const SizedBox(height: 8),
                  Text(label),
                ])));
        return SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
                  item(Icons.photo_library_outlined, tr('Gallery'), const Color(0xFF7A4FA3), () => _files(FileType.media)),
                  item(Icons.description_outlined, tr('File'), const Color(0xFF2F5BA8), () => _files(FileType.any)),
                  if (_room.can('poll')) item(Icons.poll_outlined, tr('Poll'), const Color(0xFF96690A), _poll),
                  item(Icons.schedule_send_outlined, tr('Later'), s.primary, _plan),
                ])));
      });

  Future<void> _startVoice() => _try(() async {
        final r = AudioRecorder();
        if (!await r.hasPermission()) {
          await r.dispose();
          return _say(tr('Please allow access to the microphone.'));
        }
        final opus = await r.isEncoderSupported(AudioEncoder.opus);
        _mime = opus ? (kIsWeb ? 'audio/webm' : 'audio/ogg') : (kIsWeb ? 'audio/wav' : 'audio/mp4');
        final encoder = opus ? AudioEncoder.opus : (kIsWeb ? AudioEncoder.wav : AudioEncoder.aacLc);
        await r.start(RecordConfig(encoder: encoder, numChannels: 1, sampleRate: 48000, bitRate: 32000),
            path: kIsWeb ? '' : await tempPath('aufnahme'));
        if (!mounted) return r.dispose();
        final levels = _levels = [];
        // Endet von selbst, wenn der Rekorder aufgeräumt wird.
        r.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) => levels.add(a.current), onError: (_) {});
        widget.onRecording?.call(true);
        setState(() {
          _recorder = r;
          _since = DateTime.now();
          _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
        });
      }, tr('The recording couldn\'t start.'));

  Future<void> _endVoice({required bool send}) async {
    final r = _recorder, since = _since;
    if (r == null || since == null) return;
    final length = DateTime.now().difference(since).inMilliseconds;
    _tick?.cancel();
    setState(() => _recorder = null);
    widget.onRecording?.call(false);
    await _try(() async {
      try {
        if (!send || length < 700) return await r.cancel();
        final path = await r.stop();
        if (path == null) throw StateError('no recording');
        final bytes = kIsWeb ? await http.readBytes(Uri.parse(path)) : await takeFile(path);
        final ext = _mime.split('/').last.replaceFirst('mp4', 'm4a');
        await _room.sendFileEvent(
            MatrixAudioFile(bytes: bytes, name: 'Sprachnachricht.$ext', mimeType: _mime, duration: length),
            inReplyTo: widget.reply,
            extraContent: {
              'org.matrix.msc3245.voice': <String, Object?>{},
              'org.matrix.msc1767.audio': {'duration': length, 'waveform': voiceWaveform(_levels)},
            });
        widget.onDone();
      } finally {
        await r.dispose();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    if (!_room.canSendDefaultMessages) {
      return SafeArea(
          top: false,
          child: Padding(padding: EdgeInsets.all(16), child: Text(tr('You can\'t write here.'), textAlign: TextAlign.center)));
    }
    final quote = widget.edit ?? widget.reply;
    final hasText = widget.input.text.trim().isNotEmpty;
    final recording = _recorder != null;
    final voice = _room.canSendType('org.matrix.msc3245.voice') || _room.canSendType('m.audio');
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(children: [
          if (widget.others.length > 1)
            Align(
                alignment: Alignment.centerLeft,
                child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(spacing: 6, children: [
                      for (final r in widget.others)
                        ChoiceChip(
                            showCheckmark: false,
                            avatar: switch (r.network) {
                              final n? => ExcludeSemantics(child: NetworkLogo(n, size: 16)),
                              null => null,
                            },
                            label: Text(r.network?.name ?? r.title),
                            selected: r.id == _room.id,
                            onSelected: (_) => widget.onRoom?.call(r)),
                    ]))),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
                child: Material(
                    color: s.surface,
                    borderRadius: BorderRadius.circular(26),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        alignment: Alignment.topCenter,
                        child: quote == null ? const SizedBox(width: double.infinity) : Container(
                            margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                            padding: const EdgeInsets.only(left: 12),
                            decoration: BoxDecoration(
                                color: s.surfaceContainerHigh, borderRadius: BorderRadius.circular(14)),
                            child: Row(children: [
                              Icon(widget.edit != null ? Icons.edit_outlined : Icons.reply, size: 20, color: s.primary),
                              const SizedBox(width: 10),
                              Expanded(child: Text(preview(quote), maxLines: 1, overflow: TextOverflow.ellipsis)),
                              IconButton(
                                  tooltip: tr('Cancel'),
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    if (widget.edit != null) widget.input.clear();
                                    widget.onDone();
                                  }),
                            ]))),
                      if (recording)
                        SizedBox(
                            height: 52,
                            child: Row(children: [
                              IconButton(
                                  tooltip: tr('Discard recording'),
                                  color: s.error,
                                  onPressed: () => _endVoice(send: false),
                                  icon: const Icon(Icons.delete_outline)),
                              Icon(Icons.mic, color: s.error, size: 20),
                              const SizedBox(width: 8),
                              Text(duration(DateTime.now().difference(_since!)), style: t.textTheme.titleMedium),
                              const SizedBox(width: 12),
                              Expanded(child: Text(tr('Recording'))),
                            ]))
                      else
                        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          if (_room.canSendType('m.sticker') || _room.canSendType('m.image'))
                            _side(IconButton(
                                tooltip: tr('Stickers and GIFs'),
                                color: s.onSurfaceVariant,
                                onPressed: _sticker,
                                icon: const Icon(Icons.sticky_note_2_outlined))),
                          Expanded(
                              child: CallbackShortcuts(
                                  bindings: {const SingleActivator(LogicalKeyboardKey.enter): _send},
                                  child: TextField(
                                      controller: widget.input,
                                      focusNode: widget.focus,
                                      minLines: 1,
                                      maxLines: 6,
                                      textCapitalization: TextCapitalization.sentences,
                                      decoration: InputDecoration(
                                          hintText: widget.others.length > 1 && _room.network != null
                                              ? tr('Message via {0}', [_room.network!.name])
                                              : tr('Message'),
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 14))))),
                          _side(IconButton(
                              tooltip: tr('Attach a file'),
                              color: s.onSurfaceVariant,
                              onPressed: _attach,
                              icon: const Icon(Icons.attach_file))),
                        ]),
                    ]))),
            const SizedBox(width: 6),
            SizedBox.square(
                dimension: 52,
                child: hasText || recording || !voice
                    ? IconButton.filled(
                        tooltip: hasText ? tr('Send, long press to schedule') : tr('Send'),
                        onLongPress: hasText && widget.edit == null ? _plan : null,
                        onPressed: recording
                            ? () => _endVoice(send: true)
                            : hasText
                                ? _send
                                : null,
                        icon: Icon(widget.edit != null ? Icons.check : Icons.send_rounded))
                    : IconButton.filled(
                        tooltip: tr('Record a voice message'), onPressed: _startVoice, icon: const Icon(Icons.mic))),
          ]),
        ]),
      ),
    );
  }

  Widget _side(Widget w) => Padding(padding: const EdgeInsets.all(2), child: w);
}
