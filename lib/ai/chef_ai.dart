import 'package:firebase_ai/firebase_ai.dart';

const kModelName = 'gemini-3.6-flash'; // exact name from the docs

final textModel = FirebaseAI.googleAI().generativeModel(model: kModelName);