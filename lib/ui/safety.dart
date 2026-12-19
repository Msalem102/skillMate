part of '../main.dart';

Future<void> reportMember(BuildContext context, RowData person) async {
  var reason = '';
  final submitted = await showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text('Report ${firstName(person)}'),
      content: TextField(
        maxLength: 500,
        minLines: 2,
        maxLines: 5,
        decoration: const InputDecoration(
          hintText: 'Tell the reviewer what happened',
        ),
        onChanged: (value) => reason = value.trim(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog),
          child: const Text('Back'),
        ),
        TextButton(
          onPressed: () {
            if (reason.length < 3) {
              toast(dialog, 'Describe what happened in at least 3 characters.');
              return;
            }
            Navigator.pop(dialog, reason);
          },
          child: const Text('Send report'),
        ),
      ],
    ),
  );
  if (!context.mounted || submitted == null) return;
  final id = await act(context, 'report', {
    'subject': person['id'],
    'reason': submitted,
  });
  if (context.mounted && id != null) toast(context, 'Report sent for review.');
}

Widget reportAction(BuildContext context, RowData person) => IconButton(
  tooltip: 'Report member',
  onPressed: () => reportMember(context, person),
  icon: const Icon(Icons.flag_outlined),
);

Future<void> requestClosure(BuildContext context) async {
  final ok = await confirm(
    context,
    'Request account closure? A reviewer will check open deals and reserved minutes before removing your profile.',
    'Request closure',
  );
  if (!ok || !context.mounted) return;
  final id = await act(context, 'request_closure', {});
  if (context.mounted && id != null) {
    toast(context, 'Closure request sent for review.');
  }
}

// Replace the whole navigation stack, including any open deal or conversation.
class RestrictedAccount extends StatelessWidget {
  const RestrictedAccount({super.key});
  @override
  Widget build(BuildContext context) => Material(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This account is suspended or closed.'),
            TextButton(onPressed: store.leave, child: const Text('Sign out')),
          ],
        ),
      ),
    ),
  );
}
