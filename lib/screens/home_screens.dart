import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/material.dart';

import '../ai/chef_ai.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _controller = TextEditingController(text: 'rice, egg, onion');
  String _answer = '';
  bool _loading = false;

  Future<void> _cook() async {
    final ingredients = _controller.text.trim();
    if (ingredients.isEmpty) {
      setState(() => _answer = 'Please enter at least one ingredient.');
      return;
    }

    setState(() {
      _loading = true;
      _answer = '';
    });

    // A good prompt = ROLE + TASK + FORMAT + RULES
    final prompt = '''
ROLE: You are a Kerala home cook.
TASK: Suggest ONE dish using: $ingredients.
FORMAT: dish name, cooking time, then 5 short numbered steps.
RULES: use only common kitchen items; keep it under 120 words.
''';

    try {
      final res = await textModel.generateContent([Content.text(prompt)]);
      if (!mounted) return;
      setState(() => _answer = res.text ?? 'No answer');
    } catch (e) {
      if (!mounted) return;
      setState(() => _answer = 'Error: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SnapChef')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _controller,
            decoration: const InputDecoration(
              labelText: 'What do you have?',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _cook,
            icon: const Icon(Icons.restaurant),
            label: const Text('Cook'),
          ),
          const SizedBox(height: 16),
          if (_loading) const Center(child: CircularProgressIndicator()),
          Text(_answer, style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }
}
