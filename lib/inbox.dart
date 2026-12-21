part of 'store.dart';

enum DealAction { request, revision, completion, cancellation }

typedef InboxItem = ({RowData deal, DealAction action});

DealAction? actionFor(RowData deal, String student) {
  if (deal['peer_closed'] == true) return null;
  final String peer;
  if (student == deal['requester']) {
    peer = deal['helper'];
  } else if (student == deal['helper']) {
    peer = deal['requester'];
  } else {
    return null;
  }

  if (deal['status'] == 'pending') {
    // A question opens a chat with no approvals. Wait for a proposal.
    final agreed = deal['agreed'] as List;
    if (agreed.contains(student) || !agreed.contains(peer)) return null;
    return (deal['revision'] ?? 1) > 1
        ? DealAction.revision
        : DealAction.request;
  }
  if (deal['status'] != 'active') return null;
  // Completion is blocked until the cancellation is resolved.
  if (deal['cancelling'] != null) {
    return deal['cancelling'] == peer ? DealAction.cancellation : null;
  }
  final finished = deal['finished'] as List;
  if (finished.contains(peer) && !finished.contains(student)) {
    return DealAction.completion;
  }
  return null;
}
