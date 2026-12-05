enum SyncStatus {
  pending('Pending'),
  syncing('Syncing'),
  synced('Synced'),
  failed('Failed');

  const SyncStatus(this.label);

  final String label;
}
