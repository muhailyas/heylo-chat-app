import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class GeminiService {
  static final GeminiService _instance = GeminiService._internal();
  factory GeminiService() => _instance;
  GeminiService._internal();

  GenerativeModel? _model;

  void init() {
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey != null && apiKey.isNotEmpty) {
      // Based on available models list, using the alias for the latest flash model.
      _model = GenerativeModel(model: 'gemini-flash-latest', apiKey: apiKey);
      debugPrint(
        '✅ Gemini Service Initialized with model: gemini-flash-latest',
      );
    } else {
      debugPrint('❌ GEMINI_API_KEY is missing in .env');
    }
  }

  Future<String> ask(String prompt) async {
    if (_model == null) {
      debugPrint('Gemini model is not initialized (likely missing API key).');
      // Mock response if no API key
      await Future.delayed(const Duration(seconds: 1));
      return "Hi! I'm your Heylo AI. To give real answers, please add GEMINI_API_KEY to your .env file. \n\nYour message was: \"$prompt\"";
    }

    try {
      debugPrint('Sending prompt to Gemini: "$prompt"');
      final content = [Content.text(prompt)];
      final response = await _model!.generateContent(content);
      debugPrint('Gemini response received.');
      return response.text ?? "I'm sorry, I couldn't generate a response.";
    } catch (e, stackTrace) {
      debugPrint('Gemini Error during generateContent: $e');
      debugPrint('Stack trace: $stackTrace');
      return "Error: $e";
    }
  }
}
