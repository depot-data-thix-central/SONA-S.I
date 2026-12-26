//lib/presentation/thix_ia/design/sona_language.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'sona_i18n.dart';

const sonaLocales = [Locale('fr'), Locale('en'), Locale('sw')];
const _names = {'fr': 'Français', 'en': 'English', 'sw': 'Kiswahili'};

final sonaLocaleProvider = StateProvider<Locale?>((ref) {
  final code = Supabase.instance.client.auth.currentUser?.userMetadata?['locale'];
  return _names.containsKey(code) ? Locale(code as String) : null;
});

class SxLanguageButton extends ConsumerWidget {
  const SxLanguageButton({super.key});

  Future<void> _select(WidgetRef ref, String code) async {
    ref.read(sonaLocaleProvider.notifier).state = Locale(code);
    final auth = Supabase.instance.client.auth;
    if (auth.currentUser == null) return;
    try {
      await auth.updateUser(UserAttributes(data: {'locale': code}));
    } catch (e) {
      debugPrint('locale not saved: $e');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = Localizations.localeOf(context).languageCode;
    return PopupMenuButton<String>(
      tooltip: Sl.language.of(context),
      icon: const Icon(Icons.translate_rounded),
      onSelected: (code) => _select(ref, code),
      itemBuilder: (_) => [
        for (final e in _names.entries)
          CheckedPopupMenuItem(value: e.key, checked: e.key == current, child: Text(e.value)),
      ],
    );
  }
}
