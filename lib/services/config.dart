// lib/services/config.dart
class AppConfig {
  // Supabase client-side values (anon key only)
  static const String supabaseUrl = 'https://mieysobkzeerkxucdpos.supabase.co';
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1pZXlzb2JremVlcmt4dWNkcG9zIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQ1NzY5MjQsImV4cCI6MjA4MDE1MjkyNH0.F7POmzBENu1TMZED2HE1kSk-KMy42e2aDN0f-HwDixg';

  // Backend (Node) base URL for API calls. For local testing:
  // http://localhost:3000/api
  static const String backendBaseUrl = 'http://localhost:3000/api';
}