import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() async {
  await dotenv.load(fileName: ".env");

  final supabase = await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  final client = supabase.client;

  print('Cleaning up non-working games...');
  await client.from('marketplace_apps').delete().eq('category', 'Games');

  print('Inserting curated working games...');
  await client.from('marketplace_apps').insert([
    {
      'id': 'game_chess',
      'name': 'Chess Royale',
      'description': 'Master the board in this classic strategy game.',
      'category': 'Games',
      'developer': 'Grandmaster Studio',
      'rating': 4.8,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/3067/3067184.png',
      'app_url': 'https://chess-royale.com/',
    },
    {
      'id': 'game_2048',
      'name': 'Ultimate 2048',
      'description': 'Join the numbers and get to the 2048 tile!',
      'category': 'Games',
      'developer': 'Gabriele Cirulli',
      'rating': 4.5,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/566/566312.png',
      'app_url': 'https://2048game.com/',
    },
    {
      'id': 'game_sudoku',
      'name': 'Sudoku Master',
      'description': 'Thousands of puzzles to sharpen your mind.',
      'category': 'Games',
      'developer': 'Logic Lab',
      'rating': 4.7,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/5110/5110306.png',
      'app_url': 'https://www.sudokumaster.info/',
    },
    {
      'id': 'game_pacman',
      'name': 'Pacman Classic',
      'description': 'The arcade legend returns to your phone.',
      'category': 'Games',
      'developer': 'Retro Bit',
      'rating': 4.9,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/594/594846.png',
      'app_url': 'https://www.google.com/logos/2010/pacman10-i.html',
    },
    {
      'id': 'game_hextris',
      'name': 'Hextris',
      'description': 'Fast-paced puzzle game inspired by Tetris.',
      'category': 'Games',
      'developer': 'HexTeam',
      'rating': 4.4,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/2887/2887106.png',
      'app_url': 'https://hextris.io/',
    },
    {
      'id': 'game_snake',
      'name': 'Snake Retro',
      'description': 'The original mobile gaming experience.',
      'category': 'Games',
      'developer': 'Nokia Vibes',
      'rating': 4.6,
      'icon_url': 'https://cdn-icons-png.flaticon.com/512/3067/3067147.png',
      'app_url': 'https://playsnake.org/',
    },
  ]);

  print('Games updated successfully!');
}
