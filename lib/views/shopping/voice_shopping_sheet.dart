import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../core/theme/app_theme.dart';
import '../../viewmodels/viewmodels.dart';

class VoiceShoppingSheet extends StatefulWidget {
  const VoiceShoppingSheet({super.key});

  @override
  State<VoiceShoppingSheet> createState() => _VoiceShoppingSheetState();
}

class _VoiceShoppingSheetState extends State<VoiceShoppingSheet> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _transcriptController = TextEditingController();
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
    setState(() => _status = _transcriptController.text.trim().isEmpty
        ? 'You can type or try speaking again.'
        : 'Review and edit your words, then send to your shopping list.');
  }

  Future<void> _sendToShoppingList(String transcript) async {
    final text = transcript.trim();
    if (text.isEmpty || _processing) return;
    setState(() {
      _processing = true;
      _status = 'Processing and adding items to your shopping list…';
    });
    try {
      final vm = context.read<ShoppingViewModel>();
      final extracted = await vm.extractVoiceItems(text);
      if (!mounted) return;
      if (extracted.isEmpty) {
        setState(() => _status = 'No matching food items found. Edit the words or quantities and send again.');
        return;
      }
      var saved = 0;
      for (final item in extracted) {
        final ok = await vm.add(item.name, item.quantity, item.unit);
        if (!ok) break;
        saved++;
      }
      if (!mounted) return;
      if (saved == extracted.length) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${saved} item(s) added to your shopping list.')),
        );
      } else {
        setState(() => _status =
            '${saved} of ${extracted.length} items added. ${vm.error ?? 'Please try sending the remaining items again.'}');
      }
    } catch (error) {
      if (mounted) setState(() => _status = 'Could not process speech: $error');
    } finally {
      if (mounted) setState(() => _processing = false);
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
    final media = MediaQuery.of(context);
    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: media.size.height * 0.88),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Voice Shopping',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
                      ),
                    ),
                    IconButton(
                      tooltip: 'How to use voice shopping',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('How to use'),
                          content: const Text(
                            '1. Press and hold the microphone.\\n'
                            '2. Say food names and quantities in English.\\n'
                            '3. Release, review the words, then send them to your shopping list.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('Got it'),
                            ),
                          ],
                        ),
                      ),
                      icon: const Icon(Icons.help_outline_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _transcriptController,
                  enabled: !_processing && !_listening,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Your recognized words will appear here',
                    helperText: 'You can correct the words or quantities before sending.',
                    border: OutlineInputBorder(),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.cream,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 12),
                Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onLongPressStart: _available && !_processing
                        ? (_) => _startListening()
                        : null,
                    onLongPressEnd: _available && !_processing
                        ? (_) => _stopListening()
                        : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: _listening ? AppColors.primary : AppColors.cream,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.primary, width: 2),
                      ),
                      child: Icon(
                        _listening ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                        size: 34,
                        color: _listening ? Colors.white : AppColors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    _listening
                        ? 'Listening… release when you finish'
                        : _available
                            ? 'Press and hold to talk'
                            : 'Microphone unavailable',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _processing || _listening || _transcriptController.text.trim().isEmpty
                        ? null
                        : () => _sendToShoppingList(_transcriptController.text),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const Text('Add to Shopping List'),
                  ),
                ),
                if (_processing) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(),
                ],
                if (_status.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(_status, style: const TextStyle(fontSize: 12)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
