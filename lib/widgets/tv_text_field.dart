import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class _ShowKeyboardIntent extends Intent {
  const _ShowKeyboardIntent();
}

/// Rend un champ de texte utilisable à la télécommande (Fire TV, Android TV) :
/// - ↑ / ↓ passent au champ précédent / suivant (au lieu de bouger le curseur)
/// - OK ouvre le clavier
/// Sur téléphone, rien ne change.
class TvTextField extends StatelessWidget {
  final Widget child;
  const TvTextField({super.key, required this.child});

  static void showKeyboard() {
    final ctx = FocusManager.instance.primaryFocus?.context;
    final editable = ctx?.findAncestorStateOfType<EditableTextState>();
    editable?.requestKeyboard();
    SystemChannels.textInput.invokeMethod('TextInput.show');
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowDown):
            DirectionalFocusIntent(TraversalDirection.down, ignoreTextFields: false),
        SingleActivator(LogicalKeyboardKey.arrowUp):
            DirectionalFocusIntent(TraversalDirection.up, ignoreTextFields: false),
        SingleActivator(LogicalKeyboardKey.select): _ShowKeyboardIntent(),
        SingleActivator(LogicalKeyboardKey.gameButtonA): _ShowKeyboardIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _ShowKeyboardIntent: CallbackAction<_ShowKeyboardIntent>(onInvoke: (_) {
            showKeyboard();
            return null;
          }),
        },
        child: child,
      ),
    );
  }
}
