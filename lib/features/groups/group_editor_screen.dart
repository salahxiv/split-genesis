import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../app/catalog.dart';
import '../../app/context.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../data/store.dart';
import '../../domain/models.dart';
import '../../widgets/common.dart';
import '../../widgets/form_scope.dart';
import '../../widgets/money_input.dart';
import 'group_screen.dart';

const maxNameLength = 60;

/// Creates a group. Only a name is needed; everybody else can be added now or
/// add themselves with an invitation.
class GroupEditorScreen extends ConsumerStatefulWidget {
  const GroupEditorScreen({super.key});

  @override
  ConsumerState<GroupEditorScreen> createState() => _GroupEditorScreenState();
}

class _GroupEditorScreenState extends ConsumerState<GroupEditorScreen> {
  final _name = TextEditingController();
  late final _me = TextEditingController(text: ref.read(settingsProvider).name);
  final _others = [TextEditingController()];
  final _focus = [FocusNode()];
  late var _currency = ref.read(settingsProvider).currency;
  var _icon = 'trip';
  late final Object _atStart;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _atStart = (_me.text, _currency, _icon);
  }

  @override
  void dispose() {
    for (final c in [_name, _me, ..._others]) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  List<String> get _people => [
    for (final c in [_me, ..._others])
      if (c.text.trim().isNotEmpty) c.text.trim(),
  ];

  bool get _hasDuplicates {
    final names = _people.map((n) => n.toLowerCase());
    return names.toSet().length != names.length;
  }

  bool get _canSave =>
      _name.text.trim().isNotEmpty &&
      _me.text.trim().isNotEmpty &&
      !_hasDuplicates;

  void _addPerson() {
    setState(() {
      _others.add(TextEditingController());
      _focus.add(FocusNode());
    });
    _focus.last.requestFocus();
  }

  bool get _changed =>
      _name.text.trim().isNotEmpty ||
      _others.any((c) => c.text.trim().isNotEmpty) ||
      (_me.text, _currency, _icon) != _atStart;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    const uuid = Uuid();
    final id = uuid.v4();
    final people = _people;
    final ids = [for (final _ in people) uuid.v4()];
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    final store = ref.read(storeProvider);
    final done = await context.save(
      () => store.createGroup(
        id: id,
        myMemberId: ids.first,
        writes: [
          Write(
            EntryType.group,
            id,
            GroupInfo(
              id: id,
              name: _name.text.trim(),
              currency: _currency,
              icon: _icon,
            ).toJson(),
          ),
          for (final (i, name) in people.indexed)
            Write(
              EntryType.member,
              ids[i],
              Member(id: ids[i], name: name).toJson(),
            ),
        ],
      ),
    );
    if (!mounted) return;
    if (!done) {
      setState(() => _saving = false);
      return;
    }
    final settings = ref.read(settingsProvider);
    if (settings.name.isEmpty) {
      await ref.read(settingsProvider.notifier).setName(people.first);
    }
    navigator.replaceWith(route, GroupScreen.route(id));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    Widget field(
      TextEditingController c, {
      required String label,
      FocusNode? focus,
      VoidCallback? onDone,
      bool autofocus = false,
    }) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: TextField(
        controller: c,
        focusNode: focus,
        autofocus: autofocus,
        maxLength: maxNameLength,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: InputDecoration(labelText: label, counterText: ''),
        onChanged: (_) => setState(() {}),
        onEditingComplete: onDone,
      ),
    );

    return FormScope(
      changed: _changed,
      saving: _saving,
      child: Scaffold(
        appBar: AppBar(
          leading: const CloseFormButton(),
          title: Text(l.newGroup),
        ),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            field(_name, label: l.groupName, autofocus: true),
            SectionTitle(l.whoIsIn),
            field(_me, label: l.yourName),
            for (final (i, c) in _others.indexed)
              field(
                c,
                label: l.personNumber(i + 2),
                focus: _focus[i],
                onDone: i == _others.length - 1 ? _addPerson : null,
              ),
            if (_hasDuplicates) Marked(l.nameTaken),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton.icon(
                  onPressed: _addPerson,
                  icon: const Icon(Icons.add),
                  label: Text(l.addPerson),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(l.addLaterHint, style: context.text.bodySmall),
            ),
            SectionTitle(l.currency),
            ListTile(
              title: Text(_currency),
              subtitle: Text(l.groupCurrencyHint),
              trailing: const Icon(Icons.expand_more),
              onTap: () async {
                final code = await pickCurrency(context, selected: _currency);
                if (code != null) setState(() => _currency = code);
              },
            ),
            SectionTitle(l.kindOfGroup),
            IconChoice(
              selected: _icon,
              onSelected: (key) => setState(() => _icon = key),
            ),
          ],
        ),
        bottomNavigationBar: BottomAction(
          label: l.createGroup,
          busy: _saving,
          onPressed: _canSave ? _save : null,
        ),
      ),
    );
  }
}

class IconChoice extends StatelessWidget {
  const IconChoice({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    child: Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final i in groupIcons)
          IconChip(
            icon: i.icon,
            label: i.label(context.l10n),
            selected: groupIconOf(selected) == i,
            onSelected: () => onSelected(i.key),
          ),
      ],
    ),
  );
}
