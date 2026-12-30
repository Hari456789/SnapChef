// WHAT THIS FILE IS FOR
// Cooking mode: one step at a time in large text, readable from a distance,
// with a countdown timer for the steps that need waiting.

import 'dart:async'; // Timer

import 'package:flutter/services.dart'; // vibration and alert sound
import 'package:material_ui/material_ui.dart';

import '../models/recipe.dart';
import '../widgets/common.dart';

class CookingModeScreen extends StatefulWidget {
  const CookingModeScreen({
    super.key,
    required this.recipe,
    this.now = DateTime.now,
  });

  final Recipe recipe;

  /// Tells the current time. Tests pass their own clock to skip the waiting.
  final DateTime Function() now;

  @override
  State<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends State<CookingModeScreen> {
  final _pages = PageController(); // moves between the steps
  int _index = 0; // the step on screen, counted from 0

  // We store the moment the timer ends rather than counting seconds. The time
  // then stays correct even if the phone pauses the app for a while.
  DateTime? _endsAt; // null = no timer is running
  int _timerStep = 0; // the step that the timer belongs to
  Timer? _ticker; // redraws the countdown

  @override
  void dispose() {
    _ticker?.cancel(); // otherwise it would keep running after leaving
    _pages.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    _pages.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut, // starts fast and ends gently
    );
  }

  void _startTimer(int step) {
    _ticker?.cancel(); // only one timer runs at a time
    setState(() {
      _timerStep = step;
      _endsAt = widget.now().add(
        Duration(minutes: widget.recipe.steps[step].minutes),
      );
    });
    // Twice per second, so the display never appears to skip a second.
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());
  }

  void _stopTimer() {
    _ticker?.cancel();
    setState(() => _endsAt = null);
  }

  void _tick() {
    if (_timeLeft > Duration.zero) {
      setState(() {}); // nothing to change, only redraw the countdown
      return;
    }
    _stopTimer();
    HapticFeedback.vibrate();
    SystemSound.play(SystemSoundType.alert);
    showMessage(context, 'Time is up for step ${_timerStep + 1}!');
  }

  // How long until the timer ends; zero when there is no timer.
  Duration get _timeLeft => _endsAt?.difference(widget.now()) ?? Duration.zero;

  /// Asks before leaving with a running timer.
  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop the timer?'),
        content: const Text('Leaving cooking mode stops the running timer.'),
        actions: [
          TextButton(
            // The value given to pop becomes the result of showDialog.
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep cooking'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    // `leave` is null when the user taps outside the dialog.
    if (leave == true && mounted) Navigator.of(context).pop();
  }

  /// Formats the remaining time as 04:59.
  String get _clock {
    // Round up to full seconds, so a new 5-minute timer starts at 05:00.
    final seconds = (_timeLeft.inMilliseconds / 1000).ceil();
    // padLeft writes 9 as "09"; ~/ divides and drops the remainder.
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(seconds ~/ 60)}:${two(seconds % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final steps = widget.recipe.steps;
    final last = _index == steps.length - 1;

    return PopScope(
      // While a timer runs, leaving must be confirmed, because it would stop.
      canPop: _endsAt == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(); // leaving was blocked, so ask
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.recipe.title),
          // The progress bar fills up as the cook moves through the steps.
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(value: (_index + 1) / steps.length),
          ),
        ),
        body: SafeArea(
          // SafeArea avoids notches and the phone's gesture bar.
          child: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  itemCount: steps.length,
                  // Also called when the user swipes instead of using buttons.
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) => Center(
                    // Scrollable, in case of long steps or very large text.
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Column(
                          children: [
                            Text(
                              'Step ${i + 1} of ${steps.length}',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              steps[i].text,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                height: 1.4,
                              ),
                            ),
                            // Offer a timer only when this step needs one and it
                            // is not already running.
                            if (steps[i].minutes > 0 &&
                                !(_endsAt != null && _timerStep == i)) ...[
                              const SizedBox(height: 24),
                              FilledButton.tonalIcon(
                                onPressed: () => _startTimer(i),
                                icon: const Icon(Icons.timer_outlined),
                                label: Text(
                                  'Start ${steps[i].minutes} min timer',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              // The running timer stays visible on every step.
              if (_endsAt != null)
                Card(
                  color: theme.colorScheme.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    // Shrinks the row if very large text makes it too wide.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined),
                          const SizedBox(width: 8),
                          Text('Step ${_timerStep + 1}'),
                          const SizedBox(width: 12),
                          Text(_clock, style: theme.textTheme.headlineSmall),
                          IconButton(
                            tooltip: 'Stop timer',
                            onPressed: _stopTimer,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 52),
                        ),
                        // Disabled on the first step.
                        onPressed: _index == 0 ? null : () => _goTo(_index - 1),
                        child: const Text('Back'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        // On the last step the button closes cooking mode.
                        onPressed: last
                            // maybePop asks PopScope first; pop would not.
                            ? () => Navigator.of(context).maybePop()
                            : () => _goTo(_index + 1),
                        child: Text(last ? 'Finish' : 'Next'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
