import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/context.dart';
import '../../app/providers.dart';
import '../../app/settings.dart';
import '../../sync/cloud.dart';
import '../../widgets/common.dart';
import '../groups/group_screen.dart';
import 'invite_code.dart';
import 'scan_screen.dart';
import 'who_are_you_screen.dart';

/// Joins a group with a link, a scanned or a typed code. Shows first which
/// group it is.
class JoinScreen extends ConsumerStatefulWidget {
  const JoinScreen({super.key, this.code});

  final String? code;

  @override
  ConsumerState<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends ConsumerState<JoinScreen> {
  late final _text = TextEditingController(
    text: widget.code == null ? '' : InviteCode.pretty(widget.code!),
  );
  String? _code;
  InvitePreview? _preview;
  String? _problem;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.code case final code?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _look(code));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _look(String text) async {
    if (_busy) return;
    final l = context.l10n;
    final cloud = ref.read(cloudProvider);
    final code = InviteCode.find(text);
    if (cloud == null || code == null) {
      setState(
        () => _problem = cloud == null ? l.sharingUnavailable : l.codeInvalid,
      );
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
      _text.text = InviteCode.pretty(code);
    });
    final preview = await context.attempt(() => cloud.previewInvite(code));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (preview?.status == CodeStatus.ok) {
        _preview = preview;
        _code = code;
      } else if (preview != null) {
        _problem = codeProblem(context, preview.status);
      }
    });
  }

  Future<void> _scan() async {
    final text = await context.push<String>(const ScanScreen());
    if (text != null && mounted) await _look(text);
  }

  Future<void> _join() async {
    final sharing = ref.read(sharingProvider)!;
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context)!;
    setState(() => _busy = true);
    final result = await context.attempt(() => sharing.join(_code!));
    if (!mounted) return;
    setState(() => _busy = false);
    if (result == null) return;
    final (status, groupId) = result;
    if (groupId == null) {
      setState(() {
        _preview = null;
        _problem = codeProblem(context, status);
      });
      return;
    }
    await ref.read(settingsProvider.notifier).setWelcomed();
    final group = await ref.read(storeProvider).group(groupId);
    // Whatever was open below stays open: a link can arrive at any time.
    final next = GroupScreen.route(groupId);
    navigator.replaceWith(route, next);
    // Behind something else the group itself asks, once it is in front.
    if (group?.myMemberId == null && next.isCurrent) {
      await navigator.push(
        MaterialPageRoute<void>(
          settings: next.settings,
          builder: (_) => WhoAreYouScreen(groupId: groupId),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final preview = _preview;
    if (preview != null) {
      return Scaffold(
        appBar: AppBar(),
        body: Lead(
          l.joinQuestion(preview.groupName ?? ''),
          sub: '${l.people(preview.memberCount ?? 0)}\n\n${l.joinPrivacyHint}',
        ),
        bottomNavigationBar: BottomAction(
          label: l.join,
          busy: _busy,
          onPressed: _join,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l.join)),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Lead(l.joinTitle, sub: l.joinHint),
          Padding(
            padding: const EdgeInsets.all(20),
            child: TextField(
              controller: _text,
              enabled: !_busy,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              style: context.text.titleLarge?.copyWith(letterSpacing: 1),
              decoration: InputDecoration(
                labelText: l.code,
                hintText: 'ABCD-EFGH-JKMN',
              ),
              onChanged: (_) => setState(() => _problem = null),
              onSubmitted: _look,
            ),
          ),
          if (_problem != null) Marked(_problem!),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextButton.icon(
                onPressed: _busy ? null : _scan,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(l.scan),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomAction(
        label: l.next,
        busy: _busy,
        onPressed: _text.text.trim().isEmpty ? null : () => _look(_text.text),
      ),
    );
  }
}

String codeProblem(BuildContext context, CodeStatus status) {
  final l = context.l10n;
  return switch (status) {
    CodeStatus.ok => '',
    CodeStatus.invalid => l.codeInvalid,
    CodeStatus.expired => l.codeExpired,
    CodeStatus.revoked => l.codeRevoked,
    CodeStatus.usedUp => l.codeUsedUp,
    CodeStatus.full => l.groupFull,
    CodeStatus.throttled => l.codeThrottled,
  };
}
