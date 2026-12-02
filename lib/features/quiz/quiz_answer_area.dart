part of 'quiz_player_screen.dart';

class _Pill extends StatelessWidget {
  const _Pill(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Ptg.tintNavy,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(t, style: PtgText.body(12, weight: 800)),
  );
}

// ------------------------------------------------------------ answers

class _AnswerArea extends StatefulWidget {
  const _AnswerArea({required this.q, required this.onChanged});
  final QuizQuestion q;

  /// instant = discrete choice (save now); false = typing (debounce).
  final void Function(bool instant) onChanged;

  @override
  State<_AnswerArea> createState() => _AnswerAreaState();
}

class _AnswerAreaState extends State<_AnswerArea> {
  QuizQuestion get q => widget.q;
  final _ctrls = <String, TextEditingController>{};

  TextEditingController _c(String key, String initial) =>
      _ctrls.putIfAbsent(key, () => TextEditingController(text: initial));

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (q.mode) {
      case 'options':
        return _options();
      case 'blanks':
        return _blanks();
      case 'match':
        return _match();
      case 'ordering':
        return _ordering();
      case 'numeric':
        return _field('numeric', 'Your answer', number: true);
      default:
        return Column(
          children: [
            ..._media(),
            _field(
              'text',
              'Write your answer…',
              lines: q.type == 'short_answer' ? 1 : 6,
            ),
          ],
        );
    }
  }

  Widget _options() => Column(
    children: [
      if (q.multiple)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Select all that apply',
              style: PtgText.body(13, color: Ptg.muted, weight: 800),
            ),
          ),
        ),
      for (var i = 0; i < q.options.length; i++)
        _OptionTile(
          letter: String.fromCharCode(65 + i),
          o: q.options[i],
          on: q.selected.contains(q.options[i].id),
          onTap: () {
            Haptics.tap();
            final id = q.options[i].id;
            if (q.multiple) {
              q.selected.contains(id)
                  ? q.selected.remove(id)
                  : q.selected.add(id);
            } else {
              q.selected = [id];
            }
            widget.onChanged(true);
          },
        ),
    ],
  );

  Widget _blanks() => Column(
    children: [
      for (var i = 0; i < q.blankIds.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextField(
            controller: _c(
              'b${q.blankIds[i]}',
              '${asMap(asMap(q.response['blanks']))['${q.blankIds[i]}'] ?? ''}',
            ),
            style: PtgText.body(16, weight: 700),
            decoration: _dec('Blank ${i + 1}'),
            onChanged: (v) {
              final m = asMap(q.response['blanks']);
              m['${q.blankIds[i]}'] = v;
              q.response['blanks'] = m;
              widget.onChanged(false);
            },
          ),
        ),
    ],
  );

  Widget _match() {
    final matches = asMap(q.response['matches']);
    return Column(
      children: [
        for (final l in q.matchLeft)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Ptg.line, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.$2, style: PtgText.body(15.5, weight: 800)),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: asInt(matches['${l.$1}']),
                  isExpanded: true,
                  decoration: _dec('Match with…'),
                  items: [
                    for (final r in q.matchRight)
                      DropdownMenuItem(
                        value: r.$1,
                        child: Text(r.$2, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) {
                    final m = asMap(q.response['matches']);
                    if (v == null) {
                      m.remove('${l.$1}');
                    } else {
                      m['${l.$1}'] = v;
                    }
                    q.response['matches'] = m;
                    widget.onChanged(true);
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _ordering() {
    final ids = (q.response['order'] is List)
        ? [for (final x in q.response['order'] as List) asInt(x) ?? 0]
        : [for (final o in q.orderItems) o.$1];
    final byId = {for (final o in q.orderItems) o.$1: o.$2};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Drag to put the items in the right order',
          style: PtgText.body(13, color: Ptg.muted, weight: 800),
        ),
        const SizedBox(height: 10),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorderItem: (a, b) {
            final list = [...ids];
            list.insert(b, list.removeAt(a));
            q.response['order'] = list;
            q.orderChosen = true;
            widget.onChanged(true);
          },
          children: [
            for (var i = 0; i < ids.length; i++)
              Container(
                key: ValueKey(ids[i]),
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Ptg.line, width: 1.5),
                ),
                child: Row(
                  children: [
                    Text(
                      '${i + 1}',
                      style: PtgText.display(18, color: Ptg.tealDark),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        byId[ids[i]] ?? '',
                        style: PtgText.body(15.5, weight: 700),
                      ),
                    ),
                    ReorderableDragStartListener(
                      index: i,
                      // Padding makes the handle easy to catch with a thumb.
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(14, 6, 2, 6),
                        child: Icon(
                          Icons.drag_handle_rounded,
                          color: Ptg.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (!q.answered) ...[
          const SizedBox(height: 4),
          Text(
            'Not answered yet. Drag the items, or keep the order shown.',
            style: PtgText.body(13, color: Ptg.muted, weight: 700),
          ),
          const SizedBox(height: 10),
          ChunkyButton.secondary(
            label: 'Keep this order',
            icon: Icons.check_rounded,
            height: 48,
            onPressed: () {
              q.response['order'] = ids;
              q.orderChosen = true;
              widget.onChanged(true);
            },
          ),
        ],
      ],
    );
  }

  List<Widget> _media() => [
    for (final m in q.media)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: m.kind == 'image' || m.kind == 'diagram' || m.kind == 'drawing'
            ? NetImage(m.src, radius: 16, fit: BoxFit.contain, height: 200)
            // Audio and video play here, as on the website: leaving the app in
            // the middle of an exam is the last thing a student needs.
            : m.kind == 'video'
            ? QuestionVideo(key: ValueKey(m.src), src: m.src)
            : m.kind == 'audio'
            ? QuestionAudio(key: ValueKey(m.src), src: m.src)
            : ChunkyButton.secondary(
                label: 'Open ${m.kind}${m.name != null ? ' · ${m.name}' : ''}',
                icon: Icons.open_in_new_rounded,
                height: 48,
                onPressed: () => launchUrl(
                  Uri.parse(m.src),
                  mode: LaunchMode.externalApplication,
                ),
              ),
      ),
  ];

  Widget _field(String key, String hint, {bool number = false, int lines = 1}) {
    return TextField(
      controller: _c(key, '${q.response[key] ?? ''}'),
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      minLines: lines,
      maxLines: lines,
      inputFormatters: number
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]'))]
          : null,
      style: PtgText.body(16, weight: 700),
      decoration: _dec(hint),
      onChanged: (v) {
        q.response[key] = v;
        widget.onChanged(false);
      },
    );
  }

  InputDecoration _dec(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: PtgText.body(15, color: Ptg.muted),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Ptg.line, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: Ptg.teal, width: 2),
    ),
  );
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.letter,
    required this.o,
    required this.on,
    required this.onTap,
  });
  final String letter;
  final QOption o;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Pressable(
      onTap: onTap,
      scale: .98,
      child: AnimatedContainer(
        duration: Ptg.fast,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: on ? Ptg.tintTeal : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: on ? Ptg.teal : Ptg.line,
            width: on ? 2.4 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: on ? Ptg.tealDark.withValues(alpha: .35) : Ptg.line,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Ptg.fast,
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? Ptg.teal : Ptg.tintNavy,
                borderRadius: BorderRadius.circular(11),
              ),
              child: on
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 20,
                    )
                  : Text(letter, style: PtgText.body(14, weight: 850)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (o.imageUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: NetImage(
                        o.imageUrl,
                        height: 120,
                        radius: 12,
                        fit: BoxFit.contain,
                      ),
                    ),
                  if (o.text.isNotEmpty)
                    Text(o.text, style: PtgText.body(16, weight: 700)),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Segments to fill in the quiz header: every question before the current one
/// counts as done, and the current one fills as soon as it is answered. (The
/// progress widget takes a value in *segments*, not a 0..1 fraction.)
@visibleForTesting
double quizProgressValue(int index, bool currentAnswered) =>
    index + (currentAnswered ? 1.0 : 0.0);
