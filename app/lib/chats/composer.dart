import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart';

import '../api.dart';
import '../core/account.dart';
import '../core/device.dart';
import '../core/files.dart';
import '../core/format.dart';
import '../core/fuzzy.dart';
import '../core/link_draft.dart';
import '../core/mentions.dart';
import '../core/networks.dart';
import '../core/outbox.dart';
import '../core/place.dart' show Point;
import '../core/schedule.dart';
import '../core/sticker.dart';
import '../motion.dart';
import '../snippets_page.dart';
import 'avatar.dart';
import 'camera_page.dart';
import 'dialogs.dart';
import 'link_preview.dart';
import 'place_card.dart';
import 'shots.dart';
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
      this.merged = false});
  final AccountService account;

  /// Hierhin wird gesendet. Kann wechseln, wenn mehrere Chats zusammengefasst sind.
  final Room room;
  final TextEditingController input;
  final FocusNode focus;
  final Event? reply, edit;

  /// Antwort oder Bearbeitung ist erledigt oder abgebrochen.
  final VoidCallback onDone;

  /// Mehrere Chats sind zusammengefasst, dann steht das Netzwerk im leeren Feld.
  final bool merged;
  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer> {
  bool _typing = false;

  /// Nach 20 Sekunden vergisst der Server, dass man schreibt. Läuft das hier ab, sagt es die App neu.
  Timer? _typed;
  AudioRecorder? _recorder;
  DateTime? _since;
  Timer? _tick;
  String _mime = '';

  /// Lautstärke der laufenden Aufnahme in Dezibel.
  List<double> _levels = [];

  /// Die letzte davon, von 0 bis 1.
  final _loud = ValueNotifier<double>(0);

  Room get _room => widget.room;

  /// Aus der Liste gewählte Personen. Damit ist bei gleichen Namen klar, wer gemeint ist.
  final _named = <String, String>{};

  /// Chats, deren Mitglieder schon geladen sind oder gerade geladen werden.
  final _asked = <String>{};

  /// Zeile, die gerade markiert ist, und Stelle, an der niemand Vorschläge will.
  int _choice = 0;
  int? _dismissed;

  /// Eine Datei für später wird gerade hochgeladen.
  bool _uploading = false;

  /// Vorschau zum ersten Link im Text.
  final _link = LinkWatcher();

  /// Beendet das Warten auf eingefügte Bilder.
  late final VoidCallback _stopPaste;

  /// Vorschläge zum Getippten: Mitglieder hinter einem @, Textbausteine hinter einem / am Anfang.
  ({int start, List<({String label, User? user, String insert})> items})? get _suggestions {
    final text = widget.input.text, at = widget.input.selection;
    if (!at.isCollapsed || at.baseOffset < 1) return null;
    if (text.startsWith('/') && _dismissed != 0 && widget.edit == null) {
      final query = Fuzzy(text.substring(1, at.baseOffset));
      final fits = [
        for (final s in widget.account.store.snippets)
          if (query.matches(s)) (label: s.replaceAll('\n', ' '), user: null, insert: s),
      ];
      return fits.isEmpty ? null : (start: 0, items: fits.take(6).toList());
    }
    if (!canMention(_room)) return null;
    final found = mentionAt(text, at.baseOffset);
    if (found == null || found.start == _dismissed) return null;
    if (_asked.add(_room.id)) {
      loadMentionable(_room).then((_) => mounted ? setState(() {}) : null).ignore();
    }
    final people = mentionable(_room);
    // Der Name steht schon ganz da.
    if (findMentions(text, people, _named).any((m) => m.start == found.start && m.end < at.baseOffset)) return null;
    final fits = [
      for (final u in suggestMentions(people, found.query))
        (label: u.calcDisplayname().trim(), user: u, insert: '@${u.calcDisplayname().trim()} ')
    ];
    return fits.isEmpty ? null : (start: found.start, items: fits);
  }

  void _pick(int start, ({String label, User? user, String insert}) item) {
    final text = widget.input.text, end = widget.input.selection.baseOffset;
    if (item.user case final u?) _named[item.label] = u.id.toString();
    _dismissed = start;
    _choice = 0;
    final after = text.substring(end);
    widget.input.value = TextEditingValue(
        text: '${text.substring(0, start)}${item.insert}${after.startsWith(' ') ? after.substring(1) : after}',
        selection: TextSelection.collapsed(offset: start + item.insert.length));
    widget.focus.requestFocus();
  }

  /// Pfeile, Tab, Enter und Escape gehören der Vorschlagsliste, solange sie offen ist.
  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final open = _suggestions, key = e.logicalKey;
    if (open == null) {
      if (key != LogicalKeyboardKey.escape || widget.edit == null && widget.reply == null) return KeyEventResult.ignored;
      _cancel();
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed || keyboard.isAltPressed || keyboard.isControlPressed || keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final now = _choice.clamp(0, open.items.length - 1);
    switch (key) {
      case LogicalKeyboardKey.arrowDown:
        setState(() => _choice = (now + 1) % open.items.length);
      case LogicalKeyboardKey.arrowUp:
        setState(() => _choice = (now - 1) % open.items.length);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.tab:
        _pick(open.start, open.items[now]);
      case LogicalKeyboardKey.escape:
        setState(() => _dismissed = open.start);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _cancel() {
    if (widget.edit != null) widget.input.clear();
    widget.onDone();
  }

  @override
  void initState() {
    super.initState();
    _watchLink();
    widget.input.addListener(_onInput);
    _stopPaste = Device.instance.onPastedPicture(() => mounted && widget.focus.hasFocus, (b) => _picture(b, pasted: true));
  }

  @override
  void didUpdateWidget(Composer old) {
    super.didUpdateWidget(old);
    if (old.edit?.eventId != widget.edit?.eventId) _watchLink();
    if (_typing && old.room.id != _room.id) {
      old.room.setTyping(false).ignore();
      _tellTyping();
    }
  }

  void _tellTyping() {
    _typed?.cancel();
    if (_typing) _typed = Timer(const Duration(seconds: 12), () {});
    _room.setTyping(_typing, timeout: 20000).ignore();
  }

  @override
  void dispose() {
    _stopPaste();
    widget.input.removeListener(_onInput);
    _link.dispose();
    _typed?.cancel();
    if (_typing) _room.setTyping(false).ignore();
    _tick?.cancel();
    _recorder?.cancel().whenComplete(() => _recorder?.dispose()).ignore();
    _loud.dispose();
    super.dispose();
  }

  void _watchLink() => _link.watch(widget.input.text, known: switch (widget.edit) { final e? => sentDraft(e), null => null });

  void _onInput() {
    _watchLink();
    final typing = widget.input.text.trim().isNotEmpty && widget.edit == null;
    if (typing != _typing || typing && !(_typed?.isActive ?? false)) {
      _typing = typing;
      _tellTyping();
    }
    // Ist das Zeichen weg, gilt auch das Schließen der Vorschläge nicht mehr.
    final text = widget.input.text;
    if (_dismissed case final d? when d >= text.length || !'@/'.contains(text[d])) _dismissed = null;
    if (text.isEmpty) _choice = 0;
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
    final room = _room, content = textContent(room, text, picked: _named, inReplyTo: reply);
    final link = _link.take();
    widget.input.clear();
    widget.onDone();
    _named.clear();
    await _try(() => widget.account.outbox.message(room, content,
        inReplyTo: reply, edit: edit == null ? null : EventId(edit.eventId), link: link));
  }

  Future<void> _plan() async {
    final text = widget.input.text.trim();
    if (text.isEmpty) return _say(tr('Write the message first, then pick a time.'));
    final room = _room, reply = widget.reply;
    final at = await pickMoment(context);
    if (at == null || !mounted) return;
    final link = _link.take();
    await _try(() async {
      final content = textContent(room, text, picked: _named, inReplyTo: reply);
      await room.client.plan(room, await withLink(room.client, content, link), at, inReplyTo: reply);
      _planned(at);
    }, tr('The scheduled time couldn\'t be saved.'));
  }

  void _planned(DateTime at) {
    widget.account.planned.refresh().ignore();
    _say(tr('Scheduled for {0} at {1}.', [futureDay(at), clock(at)]));
    if (!mounted) return;
    widget.input.clear();
    _named.clear();
    widget.onDone();
  }

  /// Was später gesendet werden soll. Fotos und Dateien nehmen den Text im Feld als Beschriftung mit.
  Future<void> _later() => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) {
        Widget item(IconData icon, String label, Future<void> Function() action) => ListTile(
            leading: Icon(icon),
            title: Text(label),
            onTap: () {
              Navigator.pop(c);
              action();
            });
        return SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (widget.input.text.trim().isNotEmpty) item(Icons.notes, tr('This text'), _plan),
          item(Icons.photo_library_outlined, tr('Photos and videos'), () => _planFiles(FileType.media)),
          item(Icons.description_outlined, tr('Files'), () => _planFiles(FileType.any)),
          if (widget.input.text.trim().isEmpty)
            Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                child: Text(kIsWeb
                    ? tr('To schedule a text, write it first and then right-click or long press the send button.')
                    : tr('To schedule a text, write it first and then long press the send button.'))),
        ]));
      });

  Future<void> _planFiles(FileType type) async {
    final room = _room, reply = widget.reply, text = widget.input.text.trim();
    final picked = await FilePicker.pickFiles(type: type);
    if (picked.isEmpty || !mounted) return;
    final at = await pickMoment(context);
    if (at == null || !mounted) return;
    setState(() => _uploading = true);
    await _try(() async {
      // Sekunden Abstand, damit die Reihenfolge beim Empfänger stimmt.
      var next = at, left = text, answer = reply;
      Future<void> planText() async {
        await room.client.plan(room, textContent(room, left, picked: _named, inReplyTo: answer), next, inReplyTo: answer);
        left = '';
      }

      var done = 0;
      try {
        for (final f in picked) {
          if ((await f.length() ?? 0) > uploadLimit) {
            throw ApiException(tr('{0} is too large. The limit is 95 MB per file.', [f.name]));
          }
          final file = MatrixFile.fromMimeType(bytes: await f.readAsBytes(), name: f.name);
          // Nimmt das Netzwerk keine Beschriftung, geht der Text als eigene Nachricht voraus.
          if (left.isNotEmpty && !room.canCaption(file.msgType, left.length)) {
            await planText();
            answer = null;
            next = next.add(const Duration(seconds: 1));
          }
          await room.client.planFile(room, file, next, caption: left, inReplyTo: answer);
          left = '';
          answer = null;
          next = next.add(const Duration(seconds: 1));
          done++;
        }
      } catch (_) {
        // Was schon geplant ist, muss zu sehen sein.
        widget.account.planned.refresh().ignore();
        if (done > 0) _say(tr('Only {0} of {1} files were scheduled.', [done, picked.length]));
        rethrow;
      }
      _planned(at);
    }, tr('The scheduled time couldn\'t be saved.'));
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _snippets() async {
    final all = widget.account.store.snippets;
    if (all.isEmpty) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SnippetsPage(account: widget.account)));
      return;
    }
    final pick = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (c) => SafeArea(
                child: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final s in all)
                ListTile(title: Text(s, maxLines: 2, overflow: TextOverflow.ellipsis), onTap: () => Navigator.pop(c, s)),
              ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(tr('Edit snippets')),
                  onTap: () => Navigator.of(c).pushReplacement(
                      MaterialPageRoute<void>(builder: (_) => SnippetsPage(account: widget.account)))),
            ]))));
    if (pick == null || !mounted) return;
    final before = widget.input.text;
    final gap = before.isEmpty || before.endsWith(' ') || before.endsWith('\n') ? '' : ' ';
    widget.input.text = '$before$gap$pick';
    widget.focus.requestFocus();
  }

  /// Alles steht sofort im Chat und geht im Hintergrund raus, auch wenn man ihn verlässt.
  Future<void> _files(FileType type) async {
    // Bis zum Schluss kann hier längst ein anderer Chat offen sein.
    final room = _room, reply = widget.reply, done = widget.onDone;
    final outbox = widget.account.outbox, messenger = ScaffoldMessenger.of(context);
    void say(String text) => messenger.mounted ? messenger.showSnackBar(SnackBar(content: Text(text))) : null;
    final picked = await FilePicker.pickFiles(type: type);
    if (picked.isEmpty) return;
    done();
    final sent = <Future<bool>>[];
    await outbox.during(() async {
      for (final f in picked) {
        try {
          if ((await f.length() ?? 0) > uploadLimit) {
            say(tr('{0} is too large. The limit is 95 MB per file.', [f.name]));
            continue;
          }
          final file = MatrixFile.fromMimeType(bytes: await f.readAsBytes(), name: f.name);
          final m = outbox.file(room, file, inReplyTo: sent.isEmpty ? reply : null);
          sent.add(m.sent);
          await m.shown;
        } catch (e, s) {
          Logs().e('Picked file could not be read', e, s);
          say(tr('{0} couldn\'t be read.', [f.name]));
        }
      }
    });
    if ((await Future.wait(sent)).contains(false)) {
      say(notAllSent);
    }
  }

  Future<void> _place() async {
    final room = _room, reply = widget.reply, outbox = widget.account.outbox;
    final here = await showModalBottomSheet<Point>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => PlaceSheet(client: room.client, to: room.title));
    if (here == null) return;
    final m = outbox.place(room, here, inReplyTo: reply);
    if (mounted && reply != null && identical(widget.reply, reply)) widget.onDone();
    if (!await m.sent) _say(tr('Sending failed. Please try again.'));
  }

  /// Browser nehmen meist WebM auf, Android immer MP4.
  static bool _films(Room r) => r.accepts(MessageTypes.Video, kIsWeb ? 'video/webm' : 'video/mp4');
  bool get _camera => _room.canSendType(MessageTypes.Image) || _films(_room);

  /// Foto oder Video aufnehmen. Schon Getipptes geht als Beschriftung mit.
  Future<void> _capture() async {
    final room = _room, reply = widget.reply, done = widget.onDone, typed = widget.edit == null ? widget.input.text : '';
    final outbox = widget.account.outbox, messenger = ScaffoldMessenger.of(context);
    final page = MaterialPageRoute<List<Shot>>(
        fullscreenDialog: true,
        builder: (_) => CameraPage(
            title: room.title,
            photos: room.canSendType(MessageTypes.Image),
            videos: _films(room),
            caption: typed.trim(),
            onGallery: () => _files(FileType.media)));
    widget.focus.unfocus();
    final shots = await Navigator.of(context).push(page);
    if (shots == null || shots.isEmpty) return;
    if (widget.edit == null) done();
    if (mounted && typed.trim().isNotEmpty && widget.input.text == typed) widget.input.clear();
    if (!await sendShots(outbox, room, shots, inReplyTo: reply, gone: page.completed) && messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(notAllSent)));
    }
  }

  Future<void> _poll() async {
    final room = _room;
    final p = await showDialog<({String question, List<String> answers, bool multiple})>(
        context: context, builder: (_) {
          final f = room.features;
          int? limit(String key) => switch (f?[key]) { final int n when n > 0 => n, _ => null };
          return PollDialog(
              most: limit('poll_max_options') ?? 12,
              length: limit('poll_option_max_length'),
              onlyMultiple: f?['poll_multiple_choice_only'] == true);
        });
    if (p == null) return;
    await _try(() => room.startPoll(
        question: p.question,
        answers: [for (final (i, a) in p.answers.indexed) PollAnswer(id: '$i', mText: a)],
        kind: PollKind.disclosed,
        maxSelections: p.multiple ? p.answers.length : 1));
  }

  bool get _stickers => _room.canSendType('m.sticker') || _room.canSendType('m.image');

  Future<void> _sticker() async {
    final room = _room, reply = widget.reply;
    final content = await showModalBottomSheet<Map<String, dynamic>>(
        context: context, showDragHandle: true, builder: (_) => StickerSheet(account: widget.account));
    if (content == null) return;
    if (mounted && reply != null) widget.onDone();
    await _try(() => sendStored(room, content, inReplyTo: reply));
  }

  /// Sticker und GIFs aus der Tastatur gehen sofort raus. Ein Foto aus der Zwischenablage
  /// ist dort schnell versehentlich angetippt, deshalb zeigt die App es erst.
  Future<void> _fromKeyboard(KeyboardInsertedContent c) => _picture(c.data);

  /// Im Browser [pasted] kommt fast alles als PNG an, auch Fotos und Bildschirmfotos mit
  /// durchsichtigem Rand. Ob ein Sticker gemeint war, ist nicht zu erkennen.
  Future<void> _picture(Uint8List? bytes, {bool pasted = false}) => _try(() async {
        final room = _room, reply = widget.reply, outbox = widget.account.outbox;
        if (bytes == null || bytes.isEmpty) throw const FormatException('Empty picture');
        final type = pictureType(bytes);
        if (pasted) {
          if (!room.canSendType(MessageTypes.Image)) return _say(tr('You can\'t send images here.'));
          if (type == null) throw const FormatException('Unknown picture');
        } else if (!room.canSendType(MessageTypes.Sticker) && !room.canSendType(MessageTypes.Image)) {
          return _say(tr('You can\'t send stickers here.'));
        }
        final kind = !pasted
            ? await pictureKind(bytes)
            : type == 'image/gif' ? Picture.gif : Picture.photo;
        if ((pasted || kind == Picture.photo) && !await _confirmPhoto(bytes)) return;
        final Outgoing m = switch (kind) {
          Picture.sticker => outbox.sticker(room, await asSticker(bytes), inReplyTo: reply),
          Picture.gif => outbox.file(room, await asGif(bytes), inReplyTo: reply),
          Picture.photo => outbox.file(room, MatrixFile.fromMimeType(
              bytes: bytes, name: 'image.${type?.split('/').last ?? 'png'}'), inReplyTo: reply),
        };
        if (mounted && reply != null) widget.onDone();
        if (!await m.sent) _say(tr('Sending failed. Please try again.'));
      }, tr('The image couldn\'t be used.'));

  Future<bool> _confirmPhoto(Uint8List bytes) async =>
      mounted &&
      await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                    title: Text(tr('Send this image?')),
                    content: Image.memory(bytes, fit: BoxFit.contain),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                      TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Send'))),
                    ],
                  )) ==
          true;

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
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
                ])));
        return SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 8, children: [
                  if (_camera) item(Icons.photo_camera_outlined, tr('Camera'), const Color(0xFFC2185B), _capture),
                  item(Icons.photo_library_outlined, tr('Gallery'), const Color(0xFF7A4FA3), () => _files(FileType.media)),
                  item(Icons.description_outlined, tr('File'), const Color(0xFF2F5BA8), () => _files(FileType.any)),
                  if (_stickers && widget.edit == null)
                    item(Icons.sticky_note_2_outlined, tr('Sticker'), const Color(0xFF3F6B2A), _sticker),
                  if (_room.can('location_message') && widget.edit == null)
                    item(Icons.location_on_outlined, tr('Location'), const Color(0xFFB3423A), _place),
                  if (_room.can('poll')) item(Icons.poll_outlined, tr('Poll'), const Color(0xFF96690A), _poll),
                  if (widget.edit == null) item(Icons.schedule_send_outlined, tr('Later'), s.primary, _later),
                  item(Icons.short_text, tr('Snippets'), const Color(0xFF00796B), _snippets),
                ])));
      });

  /// Bis die Aufnahme läuft, vergeht ein Moment. Ein zweiter Tipp soll keine weitere beginnen.
  bool _starting = false;

  Future<void> _startVoice() async {
    if (_starting || _recorder != null) return;
    _starting = true;
    try {
      await _record();
    } finally {
      _starting = false;
    }
  }

  Future<void> _record() => _try(() async {
        final r = AudioRecorder();
        try {
          if (!await r.hasPermission()) {
            await r.dispose();
            return _say(tr('Please allow access to the microphone.'));
          }
          final opus = await r.isEncoderSupported(AudioEncoder.opus);
          _mime = opus ? (kIsWeb ? 'audio/webm' : 'audio/ogg') : (kIsWeb ? 'audio/wav' : 'audio/mp4');
          final encoder = opus ? AudioEncoder.opus : (kIsWeb ? AudioEncoder.wav : AudioEncoder.aacLc);
          await r.start(RecordConfig(encoder: encoder, numChannels: 1, sampleRate: 48000, bitRate: 32000),
              path: kIsWeb ? '' : await tempPath('aufnahme'));
        } catch (_) {
          await r.dispose();
          rethrow;
        }
        if (!mounted) {
          // Auch die Zwischendatei muss weg.
          await r.cancel();
          return r.dispose();
        }
        final levels = _levels = [];
        // Endet von selbst, wenn der Rekorder aufgeräumt wird.
        _loud.value = 0;
        r.onAmplitudeChanged(const Duration(milliseconds: 100)).listen((a) {
          levels.add(a.current);
          if (mounted) _loud.value = loudness(a.current);
        }, onError: (_) {});
        setState(() {
          _recorder = r;
          _since = DateTime.now();
          _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => setState(() {}));
        });
      }, tr('The recording couldn\'t start.'));

  Future<void> _endVoice({required bool send}) async {
    final r = _recorder, since = _since;
    if (r == null || since == null) return;
    final room = _room, reply = widget.reply, levels = _levels, mime = _mime, outbox = widget.account.outbox;
    final length = DateTime.now().difference(since).inMilliseconds;
    _tick?.cancel();
    setState(() => _recorder = null);
    await _try(() async {
      final m = await outbox.during<Outgoing?>(() async {
        try {
          if (!send || length < 700) {
            await r.cancel();
            return null;
          }
          final path = await r.stop();
          if (path == null) throw StateError('no recording');
          final bytes = kIsWeb ? await http.readBytes(Uri.parse(path)) : await takeFile(path);
          final ext = mime.split('/').last.replaceFirst('mp4', 'm4a');
          return outbox.file(
              room, MatrixAudioFile(bytes: bytes, name: 'Sprachnachricht.$ext', mimeType: mime, duration: length),
              inReplyTo: reply,
              extraContent: {
                'org.matrix.msc3245.voice': <String, Object?>{},
                'org.matrix.msc1767.audio': {'duration': length, 'waveform': voiceWaveform(levels)},
              });
        } finally {
          await r.dispose();
        }
      });
      if (m == null) return;
      // Die Antwort ist mit dabei. Wer schon die nächste begonnen hat, behält sie.
      if (mounted && reply != null && identical(widget.reply, reply)) widget.onDone();
      if (!await m.sent) _say(tr('Sending failed. Please try again.'));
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
    final size = Motion.of(context, Motion.calm, ms: 160);
    final hasText = widget.input.text.trim().isNotEmpty;
    final recording = _recorder != null;
    final plan = hasText && !recording && widget.edit == null ? _plan : null;
    final voice = _room.canSendType('org.matrix.msc3245.voice') || _room.canSendType('m.audio');
    final speak = !hasText && !recording && voice;
    final symbol = speak ? Icons.mic : widget.edit != null ? Icons.check : Icons.send_rounded;
    // Nur, solange nichts geschrieben ist, danach gehört der Platz dem Text. Beides steht auch unter Anhängen.
    final unwritten = !hasText && widget.edit == null;
    final stickers = unwritten && _stickers;
    // Am Computer reicht der Weg über Anhängen.
    final camera = Device.handheld && unwritten && _camera;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Column(children: [
          Unfold(
              child: _uploading
                  ? const Padding(
                      padding: EdgeInsets.fromLTRB(12, 0, 12, 6), child: LinearProgressIndicator(minHeight: 3))
                  : null),
          Unfold(
              child: switch (_suggestions) { final open? => _suggestionList(open.start, open.items, s), null => null }),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
                child: Material(
                    color: s.surface,
                    borderRadius: BorderRadius.circular(26),
                    clipBehavior: Clip.antiAlias,
                    child: Column(children: [
                      AnimatedSize(
                        duration: size.time,
                        curve: size.curve,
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
                                  onPressed: _cancel),
                            ]))),
                      LinkDraftCard(_link),
                      Swap(
                          // Kommt von dort, wo das Mikrofon war.
                          slide: const Offset(0.15, 0),
                          alignment: Alignment.bottomCenter,
                          child: recording
                              ? SizedBox(
                                  key: const ValueKey('recording'),
                                  height: 52,
                                  child: Row(children: [
                                    IconButton(
                                        tooltip: tr('Discard recording'),
                                        color: s.error,
                                        onPressed: () => _endVoice(send: false),
                                        icon: const Icon(Icons.delete_outline)),
                                    _Loudness(_loud, color: s.error),
                                    const SizedBox(width: 8),
                                    Text(duration(DateTime.now().difference(_since!)), style: t.textTheme.titleMedium),
                                    const SizedBox(width: 12),
                                    Expanded(child: Text(tr('Recording'))),
                                  ]))
                              : LayoutBuilder(key: const ValueKey('field'), builder: (context, box) {
                                  final side = _sideWidth(t);
                                  final before = stickers ? side + 8 : 16.0, after = (camera ? side * 2 : side) + 8;
                                  final below = _needsWidth(context, box.maxWidth, before + after);
                                  // Die Knöpfe liegen über dem Feld. So bleiben sie an ihrem Platz und das Feld behält
                                  // Fokus und Tastatur, wenn der Text die ganze Breite bekommt.
                                  return Stack(alignment: Alignment.bottomCenter, children: [
                                    _Gliding(
                                        start: before,
                                        child: CallbackShortcuts(
                                            bindings: {const SingleActivator(LogicalKeyboardKey.enter): _send},
                                            child: Focus(
                                                canRequestFocus: false,
                                                skipTraversal: true,
                                                onKeyEvent: _onKey,
                                                child: TextField(
                                                    controller: widget.input,
                                                    focusNode: widget.focus,
                                                    contentInsertionConfiguration: ContentInsertionConfiguration(
                                                        // Der erste Eintrag bringt Tastaturen dazu, Sticker wie für WhatsApp zu liefern.
                                                        allowedMimeTypes: const [
                                                          'image/webp.wasticker',
                                                          'image/webp',
                                                          'image/png',
                                                          'image/gif',
                                                        ],
                                                        onContentInserted: _fromKeyboard),
                                                    minLines: 1,
                                                    maxLines: 6,
                                                    textCapitalization: TextCapitalization.sentences,
                                                    decoration: InputDecoration(
                                                        hintText: widget.merged && _room.network != null
                                                            ? tr('Message via {0}', [_room.networkName])
                                                            : tr('Message'),
                                                        border: InputBorder.none,
                                                        contentPadding: below
                                                            ? EdgeInsetsDirectional.fromSTEB(16, 14, 16, side)
                                                            : EdgeInsetsDirectional.fromSTEB(before, 14, after, 14)))))),
                                    Row(children: [
                                      _come(stickers, () => IconButton(
                                            tooltip: tr('Stickers and GIFs'),
                                            color: s.onSurfaceVariant,
                                            onPressed: _sticker,
                                            icon: const Icon(Icons.sticky_note_2_outlined))),
                                      const Spacer(),
                                      _come(camera, () => IconButton(
                                            tooltip: tr('Camera'),
                                            color: s.onSurfaceVariant,
                                            onPressed: _capture,
                                            icon: const Icon(Icons.photo_camera_outlined))),
                                      _side(IconButton(
                                          tooltip: tr('Attach a file'),
                                          color: s.onSurfaceVariant,
                                          onPressed: _attach,
                                          icon: const Icon(Icons.attach_file))),
                                    ]),
                                  ]);
                                })),
                    ]))),
            const SizedBox(width: 6),
            SizedBox.square(
                dimension: 52,
                child: GestureDetector(
                    onSecondaryTap: plan,
                    // Immer derselbe Knopf, nur sein Symbol dreht sich ins nächste.
                    child: IconButton.filled(
                        tooltip: speak
                            ? tr('Record a voice message')
                            : plan == null
                                ? tr('Send')
                                : kIsWeb
                                    ? tr('Send, right-click or long press to schedule')
                                    : tr('Send, long press to schedule'),
                        onLongPress: plan,
                        onPressed: speak
                            ? _startVoice
                            : recording
                                ? () => _endVoice(send: true)
                                : hasText
                                    ? _send
                                    : null,
                        icon: Swap(scale: 0.4, turn: -0.12, child: Icon(key: ValueKey(symbol), symbol))))),
          ]),
        ]),
      ),
    );
  }

  Widget _suggestionList(int start, List<({String label, User? user, String insert})> items, ColorScheme s) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
          color: s.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                for (final (i, item) in items.indexed)
                  ListTile(
                      dense: true,
                      selected: i == _choice.clamp(0, items.length - 1),
                      selectedTileColor: s.surfaceContainerHigh,
                      selectedColor: s.onSurface,
                      leading: switch (item.user) {
                        final u? => A11Avatar(client: _room.client, name: item.label, uri: u.avatarUrl, size: 32),
                        null => const Icon(Icons.short_text),
                      },
                      title: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _pick(start, item)),
              ]))));

  /// Ob eine Zeile neben den Knöpfen umbrechen würde. Dann bekommt der Text die ganze Breite und die
  /// Knöpfe stehen darunter. In breiten Fenstern bringt das kaum etwas und kostet nur Höhe.
  bool _needsWidth(BuildContext context, double width, double taken) {
    final text = widget.input.text;
    if (width > 600 || text.isEmpty) return false;
    final painter = TextPainter(
        text: TextSpan(
            text: text,
            style: Theme.of(context)
                .textTheme
                .bodyLarge
                ?.copyWith(fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null)),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context))
      ..layout();
    // Der Cursor braucht am Zeilenende auch etwas Platz.
    final needed = painter.maxIntrinsicWidth + 4;
    painter.dispose();
    return needed > width - taken;
  }

  /// Breite eines Knopfes mit Rand. Am Computer sind die Knöpfe kleiner.
  double _sideWidth(ThemeData t) => t.materialTapTargetSize == MaterialTapTargetSize.padded ? 52 : 44;

  Widget _side(Widget w) => Padding(padding: const EdgeInsets.all(2), child: w);

  /// Ein Knopf neben dem Feld, der beim Schreiben Platz macht.
  Widget _come(bool on, Widget Function() button) =>
      Swap(scale: 0.6, child: on ? _side(button()) : const SizedBox.shrink());
}

/// Das Textfeld. Wechselt sein linker Rand oder seine Höhe, gleitet der Text dorthin. Er ist dabei
/// schon fertig umbrochen, sonst sprängen die Wörter unterwegs hin und her.
class _Gliding extends StatelessWidget {
  const _Gliding({required this.start, required this.child});
  final double start;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final m = Motion.of(context, Motion.calm, ms: 140);
    final side = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return SizedBox(
        width: double.infinity,
        child: AnimatedSize(
            duration: m.time,
            curve: m.curve,
            alignment: Alignment.topCenter,
            child: TweenAnimationBuilder(
                tween: Tween(end: start),
                duration: m.time,
                curve: m.curve,
                builder: (_, now, child) => Transform.translate(offset: Offset((now - start) * side, 0), child: child),
                child: child)));
  }
}

/// Mikrofon mit einem Hof, der mit der Lautstärke wächst. Reduziert das Gerät Animationen, bleibt er stehen.
class _Loudness extends StatelessWidget {
  const _Loudness(this.level, {required this.color});
  final ValueListenable<double> level;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
      dimension: 36,
      child: Stack(alignment: Alignment.center, children: [
        ValueListenableBuilder(
            valueListenable: level,
            builder: (_, now, child) => AnimatedScale(
                scale: stillDevice ? 0.7 : 0.55 + 0.45 * now, duration: const Duration(milliseconds: 120), child: child),
            child: DecoratedBox(
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.18)),
                child: const SizedBox.expand())),
        Icon(Icons.mic, color: color, size: 20),
      ]));
}
