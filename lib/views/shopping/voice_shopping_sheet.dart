import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';

class _VoiceItemDraft {
  _VoiceItemDraft({
    required this.name,
    required this.quantity,
    required this.unit,
  });

  final String name;
  double quantity;
  String unit;
}

class VoiceShoppingSheet extends StatefulWidget {
  const VoiceShoppingSheet({super.key});

  @override
  State<VoiceShoppingSheet> createState() => _VoiceShoppingSheetState();
}

class _VoiceShoppingSheetState extends State<VoiceShoppingSheet> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _transcriptController = TextEditingController();
  final List<_VoiceItemDraft> _drafts = [];
  bool _available = false;
  bool _listening = false;
  bool _processing = false;
  String _status = '';
  String _localeId = 'en_US';

  @override
  void initState() {
    super.initState();
    _initializeSpeech();
  }

  Future<void> _initializeSpeech() async {
    final available = await _speech.initialize(
      onStatus: (status) {
        if (!mounted) return;
        // Do not clear _listening here. speech_to_text can emit
        // "notListening" before the user's long-press is released.
        // _stopListening() owns the transition and transcript extraction.
        if (status == 'listening' && !_listening && !_processing) {
          setState(() => _status = 'Listening… release the button when you finish.');
        }
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          _status = error.errorMsg;
        });
      },
    );
    if (!mounted) return;

    // Lock speech recognition to an English locale. Prefer US English, then
    // another installed English locale so devices without en_US still work.
    var englishLocale = 'en_US';
    if (available) {
      try {
        final locales = await _speech.locales();
        final englishLocales = locales
            .where((locale) => locale.localeId.toLowerCase().startsWith('en'))
            .toList();
        if (englishLocales.isNotEmpty) {
          englishLocale = englishLocales.firstWhere(
            (locale) => locale.localeId.toLowerCase() == 'en_us',
            orElse: () => englishLocales.first,
          ).localeId;
        } else {
          setState(() {
            _available = false;
            _status = 'English speech recognition is not installed on this device. Install an English speech language pack and try again.';
          });
          return;
        }
      } catch (_) {
        // Keep the platform-standard English locale as a safe fallback.
      }
    }

    if (!mounted) return;
    setState(() {
      _available = available;
      _localeId = englishLocale;
      if (!available) {
        _status = 'Speech recognition is unavailable. Check microphone permission and device speech services.';
      } else {
        _status = '';
      }
    });
  }

  Future<void> _startListening() async {
    if (!_available || _processing || _listening) return;
    setState(() {
      _transcriptController.clear();
      _status = 'Listening… release the button when you finish.';
      _listening = true;
    });
    try {
      await _speech.listen(
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _transcriptController.value = TextEditingValue(
              text: result.recognizedWords,
              selection: TextSelection.collapsed(
                offset: result.recognizedWords.length,
              ),
            );
          });
        },
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _status = 'Could not start microphone: $error';
      });
    }
  }

  Future<void> _stopListening() async {
    if (!_listening) return;
    await _speech.stop();
    // Allow the final recognition result callback to update the editable transcript.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() => _listening = false);
    if (_transcriptController.text.trim().isEmpty) {
      setState(() => _status = 'No speech detected. Please try again.');
      return;
    }
    setState(() => _status = 'Review the words below. You can edit them before sending.');
  }

  Future<void> _extractItems(String transcript) async {
    setState(() {
      _processing = true;
      _status = 'Checking for food ingredients and quantities…';
    });
    try {
      final result = await context.read<ShoppingViewModel>().extractVoiceItems(transcript);
      if (!mounted) return;
      if (result.isEmpty) {
        setState(() => _status = 'No valid food ingredients were detected. Try saying “six eggs and two bottles of milk”.');
        return;
      }
      setState(() {
        for (final item in result) {
          final existing = _drafts.indexWhere((draft) =>
              draft.name.toLowerCase() == item.name.toLowerCase() &&
              draft.unit.toLowerCase() == item.unit.toLowerCase());
          if (existing >= 0) {
            _drafts[existing].quantity += item.quantity;
          } else {
            _drafts.add(_VoiceItemDraft(
              name: item.name,
              quantity: item.quantity,
              unit: item.unit,
            ));
          }
        }
        _status = '${result.length} food item(s) detected. Review before adding.';
      });
    } catch (error) {
      if (mounted) setState(() => _status = 'Could not process speech: $error');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _saveItems() async {
    if (_drafts.isEmpty || _processing) return;
    setState(() {
      _processing = true;
      _status = 'Adding confirmed items…';
    });
    final vm = context.read<ShoppingViewModel>();
    final total = _drafts.length;
    var saved = 0;
    for (final item in List<_VoiceItemDraft>.from(_drafts)) {
      final ok = await vm.add(item.name, item.quantity, item.unit);
      if (!ok) break;
      saved++;
    }
    if (!mounted) return;
    setState(() {
      _processing = false;
      if (saved > 0 && saved < total) _drafts.removeRange(0, saved);
    });
    if (saved == total) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$saved item(s) added to your shopping list.')),
      );
    } else {
      setState(() => _status = vm.error ?? 'Some items could not be saved. Please try again.');
    }
  }

  @override
  void dispose() {
    _speech.cancel();
    _transcriptController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Voice Shopping',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900)),
              ),
              IconButton(
                tooltip: 'How to use voice shopping',
                visualDensity: VisualDensity.compact,
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('How to use'),
                    content: const Text('1. Press and hold the microphone.\\n2. Say an ingredient and its quantity.\\n3. Release, review the items, then add them to your list.'),
                    actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Got it'))],
                  ),
                ),
                icon: const Icon(Icons.help_outline_rounded),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: GestureDetector(
              onLongPressStart: (_) => _startListening(),
              onLongPressEnd: (_) => _stopListening(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: _listening ? AppColors.primary : AppColors.cream,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.primary, width: 2),
                ),
                child: Icon(
                  _listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                  size: 38,
                  color: _listening ? Colors.white : AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              _listening
                  ? 'Listening… release when you finish'
                  : 'Press and hold to talk',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          if (_processing) const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
          const SizedBox(height: 12),
          if (_status.isNotEmpty || _transcriptController.text.trim().isNotEmpty)
            Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_status.isNotEmpty)
                Text(_status, style: const TextStyle(fontSize: 13)),
              if (_transcriptController.text.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Review and edit what you said',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transcriptController,
                  enabled: !_processing && !_listening,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Your spoken shopping request appears here…',
                    helperText: 'Correct any words or quantities before sending.',
                    border: OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _processing || _listening ||
                            _transcriptController.text.trim().isEmpty
                        ? null
                        : () => _extractItems(_transcriptController.text.trim()),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Send & process'),
                  ),
                ),
              ],
            ]),
          ),
          if (_drafts.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(child: Text('Detected food items', style: TextStyle(fontWeight: FontWeight.w900))),
              Text('${_drafts.length} items', style: const TextStyle(color: AppColors.muted)),
            ]),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _drafts.length,
                itemBuilder: (context, index) {
                  final item = _drafts[index];
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${item.quantity} ${item.unit}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(
                        tooltip: 'Decrease quantity',
                        onPressed: _processing || item.quantity <= 1 ? null : () => setState(() => item.quantity -= 1),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      IconButton(
                        tooltip: 'Increase quantity',
                        onPressed: _processing ? null : () => setState(() => item.quantity += 1),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                      IconButton(
                        tooltip: 'Remove item',
                        onPressed: _processing ? null : () => setState(() => _drafts.removeAt(index)),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ]),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _processing ? null : _saveItems,
                icon: const Icon(Icons.playlist_add_check_rounded),
                label: Text('Add ${_drafts.length} items to Shopping List'),
              ),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
