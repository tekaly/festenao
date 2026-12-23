/// What keeps data about the entities of a server out of their document (the
/// answers to the forms of a project, say), and deletes it when one is
/// purged: implemented by a handler of the server
/// (`FestenaoProjectsServerApp.apiHandlers`).
abstract interface class FestenaoEntityPurgeHandler {
  /// Deletes what is kept about the [entityType] (`project`) [entityId] of
  /// [app], which is about to be purged: it is marked deleted, its document
  /// is still there. Does nothing for an app or an entity it does not know.
  ///
  /// The entity is not purged when it throws, the next purge calls it again
  /// (the cron goes on with the other entities).
  Future<void> onEntityPurge({
    required String app,
    required String entityType,
    required String entityId,
  });
}
