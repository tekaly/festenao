/// The default data id of the forms of a project:
/// `app/<app>/project/<projectId>/data/form`.
const formDataIdDefault = 'form';

/// The store of the forms in a project database.
const formStoreName = 'form';

/// The collection of the results (entries and summaries) in `app/<app>`,
/// read and written by the server only.
const formResultCollectionId = 'form_result';

/// The collection of the entries of a form, under its summary document.
const formEntryCollectionId = 'entry';

/// Api command: the definition of an open form, for anyone.
const apiCommandFormGet = 'form/get';

/// Api command: sends the answers of someone, for anyone.
const apiCommandFormAddEntry = 'form/add_entry';

/// Api command: someone withdraws the entry they sent.
const apiCommandFormDeleteEntry = 'form/delete_entry';

/// Api command: the entries and the summary of a form, for the writers of
/// its project.
const apiCommandFormEntryList = 'form/entry_list';

/// How long someone may withdraw their entry.
const formEntryWithdrawDelay = Duration(hours: 24);

/// The entries [apiCommandFormEntryList] answers when no limit is asked.
const formEntryListLimitDefault = 200;

/// The most entries [apiCommandFormEntryList] answers.
const formEntryListLimitMax = 1000;

/// The longest respondent id and user timestamp of an entry.
const formEntryKeyMaxLength = 100;

/// The entries one respondent id may send in [formEntryRateWindow], on one
/// server instance.
const formEntryRateMax = 20;

/// The window of [formEntryRateMax].
const formEntryRateWindow = Duration(minutes: 10);
