import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tekartik_app_cv_sdb/app_cv_sdb.dart';
import 'package:tekartik_firebase_tools_common/firebase_manager.dart';

import '../object_editor/object_editor_dialogs.dart';
import 'admin_credentials.dart';

/// A screen managing the credentials the admin app holds: add one, edit it,
/// delete it, pick the one the firestore explorer uses.
///
/// A set of credentials is a project id reached as an account logged in on
/// the machine (`firebase login`, `gcloud auth login`, see
/// [AdminCredentialsKind]), or a service account pasted as its json, what is
/// wrong with it said when it is saved rather than on the first request (see
/// [adminServiceAccountError]).
class AdminCredentialsScreen extends StatefulWidget {
  /// Where the credentials live.
  final AdminCredentialsDb credentialsDb;

  /// The accounts logged in on the machine, to pick a project among theirs;
  /// null when the build cannot use them (the web).
  final AdminAccessTokenProvider? accessTokenProvider;

  /// Credentials screen of [credentialsDb].
  const AdminCredentialsScreen({
    super.key,
    required this.credentialsDb,
    this.accessTokenProvider,
  });

  @override
  State<AdminCredentialsScreen> createState() => _AdminCredentialsScreenState();
}

/// What the list says of [credentials] below its name: the project and, for
/// a project id only, how it is reached.
String adminCredentialsSubtitle(AdminCredentials credentials) {
  var projectId = credentials.projectId.v ?? '';
  var kind = credentials.kind;
  return kind.isProjectOnly ? '$projectId (${kind.label})' : projectId;
}

class _AdminCredentialsScreenState extends State<AdminCredentialsScreen> {
  AdminCredentialsDb get credentialsDb => widget.credentialsDb;

  late Future<(List<AdminCredentials>, String?)> _loading = _load();

  Future<(List<AdminCredentials>, String?)> _load() async =>
      (await credentialsDb.list(), await credentialsDb.currentId());

  void _reload() => setState(() {
    _loading = _load();
  });

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _edit({AdminCredentials? credentials, String? id}) async {
    var saved = await goToAdminCredentialsEditScreen(
      context,
      credentialsDb: credentialsDb,
      credentials: credentials,
      id: id,
      accessTokenProvider: widget.accessTokenProvider,
    );
    if (saved) {
      _reload();
    }
  }

  /// Puts the service account json on the clipboard, to paste it in another
  /// admin build or in `festenao_service_account write -`.
  Future<void> _copy(AdminCredentials credentials) async {
    await Clipboard.setData(
      ClipboardData(text: credentials.serviceAccount.v ?? ''),
    );
    _snack('Service account of ${credentials.displayName} copied');
  }

  Future<void> _delete(
    String id,
    String name, {
    required AdminCredentialsKind kind,
  }) async {
    var confirmed = await objectEditorPromptConfirm(
      context,
      title: 'Delete $name',
      message: kind.isProjectOnly
          ? 'The project is removed from this device, the account stays '
                'logged in.'
          : 'The service account is removed from this device.',
      confirmText: 'Delete',
    );
    if (!confirmed) {
      return;
    }
    await credentialsDb.delete(id);
    _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Credentials'),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Reload',
          onPressed: _reload,
        ),
      ],
    ),
    body: FutureBuilder<(List<AdminCredentials>, String?)>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('${snapshot.error}'));
        }
        var data = snapshot.data;
        if (data == null) {
          return const Center(child: CircularProgressIndicator());
        }
        var (list, currentId) = data;
        if (list.isEmpty) {
          return const Center(
            child: Text(
              'No credentials yet, add a project or a service account',
            ),
          );
        }
        return ListView.builder(
          itemCount: list.length,
          itemBuilder: (context, index) {
            var credentials = list[index];
            var id = credentials.ref.key;
            var isCurrent = id == currentId;
            var kind = credentials.kind;
            return ListTile(
              leading: Icon(
                isCurrent
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
              ),
              title: Text(credentials.displayName),
              subtitle: Text(adminCredentialsSubtitle(credentials)),
              trailing: PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert, size: 20),
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  if (!kind.isProjectOnly)
                    const PopupMenuItem(
                      value: 'copy',
                      child: Text('Copy the json'),
                    ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                onSelected: (action) => switch (action) {
                  'edit' => _edit(credentials: credentials, id: id),
                  'copy' => _copy(credentials),
                  'delete' => _delete(id, credentials.displayName, kind: kind),
                  _ => null,
                },
              ),
              onTap: () async {
                await credentialsDb.setCurrentId(isCurrent ? null : id);
                _snack(
                  isCurrent
                      ? 'No credentials selected'
                      : 'Using ${credentials.displayName}',
                );
                _reload();
              },
            );
          },
        );
      },
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Add credentials',
      onPressed: _edit,
      child: const Icon(Icons.add),
    ),
  );
}

/// A screen entering one set of credentials: a label and a project id
/// reached as an account logged in on the machine (the `firebase login` one
/// for a new set), or a label and the service account json.
class AdminCredentialsEditScreen extends StatefulWidget {
  /// Where the credentials live.
  final AdminCredentialsDb credentialsDb;

  /// What is being edited, a new set when null.
  final AdminCredentials? credentials;

  /// The id it is written under, a new one when null.
  final String? id;

  /// The accounts logged in on the machine: with one, the project is picked
  /// among the Firebase projects of the account. Null when the build cannot
  /// use them (the web): the project id is typed.
  final AdminAccessTokenProvider? accessTokenProvider;

  /// Edit screen of [credentials].
  const AdminCredentialsEditScreen({
    super.key,
    required this.credentialsDb,
    this.credentials,
    this.id,
    this.accessTokenProvider,
  });

  @override
  State<AdminCredentialsEditScreen> createState() =>
      _AdminCredentialsEditScreenState();
}

class _AdminCredentialsEditScreenState
    extends State<AdminCredentialsEditScreen> {
  late final _labelController = TextEditingController(
    text: widget.credentials?.label.v ?? '',
  );
  late final _serviceAccountController = TextEditingController(
    text: widget.credentials?.serviceAccount.v ?? '',
  );
  late final _projectIdController = TextEditingController(
    text: (widget.credentials?.kind.isProjectOnly ?? false)
        ? widget.credentials?.projectId.v ?? ''
        : '',
  );

  /// How the project is reached, the `firebase login` account for a new set.
  late var _kind =
      widget.credentials?.kind ?? AdminCredentialsKind.firebaseLogin;
  String? _error;

  /// True while the projects of the account are read.
  var _picking = false;

  @override
  void dispose() {
    _labelController.dispose();
    _serviceAccountController.dispose();
    _projectIdController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _paste() async {
    try {
      var text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (text == null || text.isEmpty) {
        _snack('Nothing on the clipboard');
        return;
      }
      setState(() {
        _serviceAccountController.text = text;
        _error = null;
      });
    } catch (e) {
      _snack('$e');
    }
  }

  /// The access token provider of the account of [_kind], null when it is
  /// not a login or the build cannot use it.
  GoogleAccessTokenProvider? get _loginProvider =>
      _kind.loginAuth == null ? null : widget.accessTokenProvider?.call(_kind);

  /// Lists the Firebase projects of the account of [_kind] and puts the one
  /// picked in the project id.
  Future<void> _pickProject() async {
    var provider = _loginProvider;
    if (provider == null) {
      return;
    }
    setState(() => _picking = true);
    var client = FirebaseManagerClient(tokenProvider: provider);
    try {
      var account = await provider.getAccountDescription();
      var projects = await client.listProjects();
      if (!mounted) {
        return;
      }
      setState(() => _picking = false);
      var picked = await showDialog<String>(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('Projects of $account'),
          children: [
            if (projects.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No Firebase project'),
              ),
            for (var project in projects)
              SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(project.projectId),
                child: ListTile(
                  title: Text(project.projectId),
                  subtitle: project.displayName == null
                      ? null
                      : Text(project.displayName!),
                ),
              ),
          ],
        ),
      );
      if (picked != null && mounted) {
        setState(() {
          _projectIdController.text = picked;
          _error = null;
        });
      }
    } catch (e) {
      _snack('$e');
    } finally {
      client.close();
      if (mounted && _picking) {
        setState(() => _picking = false);
      }
    }
  }

  Future<void> _saveProject() async {
    var projectId = _projectIdController.text.trim();
    var error = adminGcloudProjectIdError(projectId);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    var id = widget.id;
    if (id == null) {
      await widget.credentialsDb.addProject(
        label: _labelController.text,
        projectId: projectId,
        kind: _kind,
      );
    } else {
      await widget.credentialsDb.putProject(
        id,
        label: _labelController.text,
        projectId: projectId,
        kind: _kind,
      );
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _save() async {
    if (_kind.isProjectOnly) {
      return _saveProject();
    }
    var serviceAccount = _serviceAccountController.text;
    var error = adminServiceAccountError(serviceAccount);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    var id = widget.id;
    if (id == null) {
      await widget.credentialsDb.add(
        label: _labelController.text,
        serviceAccount: serviceAccount,
      );
    } else {
      await widget.credentialsDb.put(
        id,
        label: _labelController.text,
        serviceAccount: serviceAccount,
      );
    }
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    var projectId = adminServiceAccountProjectId(
      _serviceAccountController.text,
    );
    var canPick = _loginProvider != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.id == null ? 'New credentials' : 'Credentials'),
        actions: [
          if (!_kind.isProjectOnly)
            IconButton(
              icon: const Icon(Icons.paste),
              tooltip: 'Paste the service account',
              onPressed: _paste,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _labelController,
            decoration: const InputDecoration(
              labelText: 'Label',
              helperText: 'What the list shows, the project id when empty',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var kind in AdminCredentialsKind.values)
                ChoiceChip(
                  label: Text(kind.label),
                  selected: _kind == kind,
                  onSelected: (_) => setState(() {
                    _kind = kind;
                    _error = null;
                  }),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _kind.description,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          const SizedBox(height: 8),
          if (_kind.isProjectOnly)
            TextField(
              controller: _projectIdController,
              decoration: InputDecoration(
                labelText: 'Project id',
                helperText: canPick
                    ? 'The firebase project, my-project, or pick one of the '
                          'account'
                    : 'The firebase project, my-project',
                errorText: _error,
                border: const OutlineInputBorder(),
                suffixIcon: canPick
                    ? (_picking
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : IconButton(
                              icon: const Icon(Icons.list),
                              tooltip: 'Pick a project of the account',
                              onPressed: _pickProject,
                            ))
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            )
          else ...[
            TextField(
              controller: _serviceAccountController,
              maxLines: 12,
              minLines: 6,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              decoration: InputDecoration(
                labelText: 'Service account json, plain or obfuscated',
                errorText: _error,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.cloud_outlined),
              title: const Text('Project'),
              subtitle: Text(projectId ?? 'read from the service account'),
            ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Save',
        onPressed: _save,
        child: const Icon(Icons.save),
      ),
    );
  }
}

/// Pushes an [AdminCredentialsScreen].
Future<void> goToAdminCredentialsScreen(
  BuildContext context, {
  required AdminCredentialsDb credentialsDb,
  AdminAccessTokenProvider? accessTokenProvider,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => AdminCredentialsScreen(
      credentialsDb: credentialsDb,
      accessTokenProvider: accessTokenProvider,
    ),
  ),
);

/// Pushes an [AdminCredentialsEditScreen], answering true when it saved.
Future<bool> goToAdminCredentialsEditScreen(
  BuildContext context, {
  required AdminCredentialsDb credentialsDb,
  AdminCredentials? credentials,
  String? id,
  AdminAccessTokenProvider? accessTokenProvider,
}) async =>
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminCredentialsEditScreen(
          credentialsDb: credentialsDb,
          credentials: credentials,
          id: id,
          accessTokenProvider: accessTokenProvider,
        ),
      ),
    ) ??
    false;
