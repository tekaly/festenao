## Forms as project data (festenao_form_common)

The forms of a festenao project (tkform), on top of the pure Dart core
`festenao_form`:

- `SdbForm` and `FormCatalogSdb`: the stored form and the forms of a project
  database, edited offline and synced like the rest of the project data
  (`app/<app>/project/<projectId>/data/form`).
- `FormServerHandler`: the api commands of a server app. `form/get` gives
  the definition of an open form to anyone, `form/add_entry` checks the
  answers against the stored form and stores them once (sent again corrected,
  they replace the entry for a day), `form/delete_entry` withdraws an entry,
  `form/entry_list` gives the entries and the summary to the writers of the
  project. The forms of a deleted project are not served.
- `FormApiClient`: the same commands from an app or a page.
- `FormFirestoreDatabase`: the results (entries and their summary), kept by
  the server in `app/<app>/form_result`, a collection no security rule
  opens.

Setup `pubspec.yaml`:

```yaml
  festenao_form_common:
    git:
      url: https://github.com/tekaly/festenao
      path: packages/festenao_form_common
```

Details and examples: `skills/festenao-form-common/SKILL.md`.
